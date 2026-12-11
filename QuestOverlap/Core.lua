local _, Q = ...

-- Only public values may be tested, indexed, compared or formatted on Forever.
function Q.Public(value)
    if issecretvalue and issecretvalue(value) then return false end
    return not (type(value) == "table" and issecrettable and issecrettable(value))
end

function Q.Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d = pcall(fn, ...)
    if not ok then return nil end
    if not Q.Public(a) then a = nil end
    if not Q.Public(b) then b = nil end
    if not Q.Public(c) then c = nil end
    if not Q.Public(d) then d = nil end
    return a, b, c, d
end

local function contains(list, value)
    for _, id in pairs(list or {}) do if id == value then return true end end
    return false
end

-- The installed provider owns race masks (including Forever's >32-bit races),
-- prerequisites, corrected objectives and localized names. Never edit its tables.
function Q.Bind(db, player, corrections, blacklist, tracker)
    Q.db, Q.player, Q.corrections, Q.blacklist, Q.tracker = db, player, corrections, blacklist, tracker
    Q.index, Q.itemMobs, Q.repeatKinds = {}, {}, {}
end

-- Questie 12.19 moved area names from TrackerUtils to ZoneDB (dot syntax).
-- Keep the old colon-method fallback; these are AreaTable IDs, not UiMap IDs.
function Q.ZoneName(area)
    if type(area) ~= "number" or area <= 0 then return nil end
    local function usable(name) return type(name) == "string" and name:find("%S") ~= nil end
    local name = Q.Call(Q.zoneDB and Q.zoneDB.GetZoneName, area)
    if usable(name) then return name end
    name = Q.Call(Q.tracker and Q.tracker.GetZoneNameByID, Q.tracker, area)
    if usable(name) then return name end
    name = Q.Call(C_Map and C_Map.GetAreaInfo, area)
    if usable(name) then return name end
end

-- Follow item containers too: e.g. a quest item inside a bag dropped by a mob.
-- Cache only completed root walks, so cycles cannot poison another item's cache.
function Q.ItemSources(itemID)
    if Q.itemMobs[itemID] then return Q.itemMobs[itemID] end
    local result, seen = {}, {}
    local function visit(id)
        if seen[id] then return end
        seen[id] = true
        for _, npc in pairs(Q.db.QueryItemSingle(id, "npcDrops") or {}) do result[npc] = true end
        for _, container in pairs(Q.db.QueryItemSingle(id, "itemDrops") or {}) do visit(container) end
    end
    visit(itemID)
    Q.itemMobs[itemID] = result
    return result
end

local function add(npcID, questID, kind)
    if type(npcID) ~= "number" or npcID <= 0 then return end
    local quests = Q.index[npcID]
    if not quests then quests = {}; Q.index[npcID] = quests end
    -- A direct objective wins over an incidental loot match for the same mob.
    -- Keep one scalar per edge rather than allocating item lists for every drop.
    if quests[questID] ~= true then quests[questID] = kind or true end
end

function Q.IndexQuest(id)
    local objectives = Q.db.QueryQuestSingle(id, "objectives") or {}
    for _, objective in pairs(objectives[1] or {}) do add(objective[1], id) end
    for _, objective in pairs(objectives[3] or {}) do
        -- Questie item class 12 is a quest item. Other/unknown item classes can
        -- connect ordinary loot (cloth, gems, potions) to unrelated turn-ins.
        local kind = Q.db.QueryItemSingle(objective[1], "class") == 12 and true or "loot"
        for npc in pairs(Q.ItemSources(objective[1])) do add(npc, id, kind) end
    end
    for _, objective in pairs(objectives[5] or {}) do
        for _, npc in pairs(objective[1] or {}) do add(npc, id) end
        if objective[2] then add(objective[2], id) end
    end
end

-- Same flag semantics as the installed Forever QuestieDB helpers. Cache static
-- classification only; availability is still checked against live state.
function Q.RepeatKind(id)
    if Q.repeatKinds[id] ~= nil then return Q.repeatKinds[id] or nil end
    local flags = Q.db.QueryQuestSingle(id, "questFlags") or 0
    local special = Q.db.QueryQuestSingle(id, "specialFlags") or 0
    local kind
    if flags % 8192 >= 4096 then kind = "Daily"
    elseif flags % 65536 >= 32768 then kind = "Weekly"
    elseif flags % 131072 >= 65536 then kind = "Monthly"
    elseif special % 2 >= 1 then kind = special % 8 >= 4 and "Monthly" or "Repeatable" end
    Q.repeatKinds[id] = kind or false
    return kind
end

local function matchedItems(id, npcID)
    local names, seen = {}, {}
    for _, objective in pairs((Q.db.QueryQuestSingle(id, "objectives") or {})[3] or {}) do
        local item = objective[1]
        if not seen[item] and Q.ItemSources(item)[npcID] then
            seen[item] = true
            names[#names + 1] = Q.db.QueryItemSingle(item, "name") or ("Item " .. item)
        end
    end
    table.sort(names)
    return #names > 0 and table.concat(names, ", ") or nil
end

local function done(id)
    return Q.Call(C_QuestLog.IsQuestFlaggedCompleted, id) == true
        or (Questie.db.char.complete[id] and true or false)
end

local function active(id)
    return Q.Call(C_QuestLog.IsOnQuest, id)
end

-- Questie's Forever acceptance registry includes collapsed/hidden log entries.
-- Probe only logged IDs and readiness, never objectives or the quest database.
function Q.QuestLogSignature()
    if not Q.activeQuests and QuestieLoader then
        Q.activeQuests = Q.Call(QuestieLoader.ImportModule, QuestieLoader, "ActiveQuests")
    end
    local logged = Q.activeQuests and Q.Call(Q.activeQuests.GetAll)
    if type(logged) ~= "table" then return nil end
    local parts, count = {}, 0
    for id in pairs(logged) do
        count = count + 1
        if count > 128 or not Q.Public(id) or type(id) ~= "number" or id <= 0 or id >= math.huge then return nil end
        local present = active(id)
        if type(present) ~= "boolean" then return nil end
        if present then
            local ready = Q.Call(C_QuestLog.ReadyForTurnIn, id)
            if type(ready) ~= "boolean" then return nil end
            parts[#parts + 1] = id .. (ready and ":ready" or ":active")
        end
    end
    table.sort(parts)
    return table.concat(parts, ";")
end

-- Check permanent exclusions before IsDoableVerbose: its first failure can be
-- "level too low", hiding a later check for an already completed follow-up.
local function excluded(id, level)
    local db, get = Q.db, Q.db.QueryQuestSingle
    if not Q.player.HasRequiredRace(get(id, "requiredRaces"))
        or not Q.player.HasRequiredClass(get(id, "requiredClasses")) then return true end
    local hidden = Q.corrections.hiddenQuests[id]
    if hidden and hidden ~= Q.blacklist.HIDE_ON_MAP then return true end
    local maximum = get(id, "requiredMaxLevel")
    if maximum and maximum > 0 and level > maximum then return true end
    local spell = get(id, "requiredSpell")
    if spell and spell < 0 and Q.compat and Q.Call(Q.compat.IsSpellKnown, -spell) == true then return true end
    local maxRep = get(id, "requiredMaxRep")
    if maxRep and Q.reputation then
        local _, _, belowMax = Q.Call(Q.reputation.HasFactionAndReputationLevel, Q.reputation, nil, maxRep)
        if belowMax == false then return true end
    end
    for _, field in ipairs({"nextQuestInChain", "breadcrumbForQuestId"}) do
        local other = get(id, field)
        if other and other > 0 and (done(other) or active(other)) then return true end
    end
    local untilID = get(id, "availableUntilCompleted")
    if untilID and untilID > 0 and done(untilID) then return true end
    if db:IsExclusiveQuestInQuestLogOrComplete(get(id, "exclusiveTo")) then return true end
    return false
end

-- A future chain must still have a reachable prerequisite branch. Use Questie's
-- group semantics: positive group entries may be satisfied by an exclusive quest.
local function reachable(id, level, visiting, depth)
    if done(id) or active(id) then return true end
    if depth > 32 or visiting[id] then return false end
    if not Q.db.QueryQuestSingle(id, "name") or excluded(id, level) then return false end
    visiting[id] = true
    local single = Q.db.QueryQuestSingle(id, "preQuestSingle")
    local possible = true
    if single and next(single) and not Q.db:IsPreQuestSingleFulfilled(single) then
        possible = false
        for _, pre in pairs(single) do
            if reachable(pre, level, visiting, depth + 1) then possible = true; break end
        end
    elseif not single then
        local group = Q.db.QueryQuestSingle(id, "preQuestGroup")
        for _, pre in pairs(group or {}) do
            if not Q.db:IsPreQuestGroupFulfilled({pre}) then
                local branch = reachable(math.abs(pre), level, visiting, depth + 1)
                if not branch and pre > 0 then
                    for _, alternative in pairs(Q.db.QueryQuestSingle(pre, "exclusiveTo") or {}) do
                        if reachable(alternative, level, visiting, depth + 1) then branch = true; break end
                    end
                end
                if not branch then possible = false; break end
            end
        end
    end
    visiting[id] = nil
    return possible
end

local futureReasons = {
    LEVEL_TOO_LOW = "", NO_PREQUESTSINGLE = "prerequisite", NO_PREQUESTGROUP = "prerequisites",
    PARENT_INACTIVE = "parent quest", ENABLING_QUEST_MISSING = "prerequisite",
    MISSING_REPUTATION = "reputation", PROFESSION_SKILL = "profession skill",
    PROFESSION_RANK = "profession rank", SPELL_MISSING = "spell",
    MISSING_ACHIEVEMENT = "achievement", BREADCRUMB_ACTIVE = "finish breadcrumb",
    DISABLED_BY = "quest restriction", INACTIVE_DAILY = "not offered", MISSING_DAILY = "not offered",
}

function Q.Status(id)
    if done(id) then return nil end
    local onQuest = active(id)
    if onQuest == true then
        if Q.Call(C_QuestLog.ReadyForTurnIn, id) == true then return nil end
        return "active"
    end
    -- Unknown/restricted live state must not be advertised as an available quest.
    if onQuest ~= false then return nil end
    local level = Q.Call(UnitLevel, "player")
    if type(level) ~= "number" or excluded(id, level) then return nil end
    -- 12.19 removed the unused debugPrint parameter. Request text in both
    -- signatures, without asking newer Questie to build every requirement.
    local _, _, reason = Q.Call(Q.db.IsDoableVerbose, id, true, true, false)
    local states = Q.db.DoableStates
    if reason == states.AVAILABLE or reason == states.PARENT_ACTIVE then
        return "available"
    end
    for name, label in pairs(futureReasons) do
        if states[name] ~= nil and reason == states[name] then
            if reachable(id, level, {}, 0) then return "future", label end
            return nil
        end
    end
end

-- The planner can show history and turn-ins without changing tooltip filtering.
function Q.PlannerStatus(id)
    local get = Q.db.QueryQuestSingle
    if not Q.player.HasRequiredRace(get(id, "requiredRaces"))
        or not Q.player.HasRequiredClass(get(id, "requiredClasses")) then return nil end
    local hidden = Q.corrections.hiddenQuests[id]
    if hidden and hidden ~= Q.blacklist.HIDE_ON_MAP then return nil end
    if done(id) then return "completed" end
    if active(id) == true then
        return Q.Call(C_QuestLog.ReadyForTurnIn, id) == true and "ready" or "active"
    end
    return Q.Status(id)
end

local function matches(objective, npcID)
    if objective.Type == "monster" then return objective.Id == npcID end
    if objective.Type == "killcredit" then
        return objective.RootId == npcID or contains(objective.IdList, npcID)
    end
    if objective.Type == "item" and objective.Id then return Q.ItemSources(objective.Id)[npcID] end
    return false
end

function Q.Progress(quest, npcID)
    local native = Q.Call(C_QuestLog.GetQuestObjectives, quest.Id)
    if type(native) ~= "table" then return nil end
    local lines, seen = {}, {}
    -- GetQuest.ObjectiveData includes Forever's objective-order corrections.
    for index, objective in pairs(quest.ObjectiveData or {}) do
        if matches(objective, npcID) then
            local row = native[index]
            if Q.Public(row) and type(row) == "table" then
                local kind, finished, n, total, text = row.type, row.finished, row.numFulfilled, row.numRequired, row.text
                if Q.Public(kind) and Q.Public(finished) and Q.Public(n) and Q.Public(total) and Q.Public(text)
                    and type(n) == "number" and type(total) == "number" and total > 0
                    and finished == false and n < total
                    and (kind == objective.Type or (objective.Type == "killcredit" and kind == "monster")) then
                    local label = type(text) == "string" and text ~= "" and text or (objective.Text or "Objective") .. ": " .. n .. "/" .. total
                    if not label:find("%d+%s*/%s*%d+") then label = label .. ": " .. n .. "/" .. total end
                    if not seen[label] then lines[#lines + 1] = label; seen[label] = true end
                end
            end
        end
    end
    if #lines > 0 then return table.concat(lines, "; ") end
end

function Q.Giver(id)
    local starts = Q.db.QueryQuestSingle(id, "startedBy") or {}
    local faction = Q.Call(UnitFactionGroup, "player")
    local best, bestID, bestRank
    for kind = 1, 3 do
        local query = kind == 1 and Q.db.QueryNPCSingle or kind == 2 and Q.db.QueryObjectSingle or Q.db.QueryItemSingle
        for _, starterID in pairs(starts[kind] or {}) do
            local friendly = kind == 1 and query(starterID, "friendlyToFaction") or nil
            if not friendly or friendly == "AH" or friendly == (faction == "Alliance" and "A" or "H") then
                local name = query(starterID, "name")
                local zone = kind ~= 3 and query(starterID, "zoneID") or nil
                if not zone or zone <= 0 then
                    zone = nil
                    if kind ~= 3 then
                        for area in pairs(query(starterID, "spawns") or {}) do
                            if area > 0 and (not zone or area < zone) then zone = area end
                        end
                    end
                end
                local zoneName = zone and Q.ZoneName(zone)
                local rank = kind * 2 + (zoneName and 0 or 1)
                if name and (not bestRank or rank < bestRank or (rank == bestRank and starterID < bestID)) then
                    best = (kind == 3 and "Starts with " or "From ") .. name .. (zoneName and " - " .. zoneName or "")
                    bestRank, bestID = rank, starterID
                end
            end
        end
    end
    return best
end

-- Compact hover reads cached match kinds and static repeat flags. Giver and
-- matched-item names are deferred to Shift; no client reward requests are made.
local categoryOrder = {quest = 1, repeatable = 2, loot = 3}
function Q.AvailableRows(npcID, details)
    local rows, get = {}, Q.db.QueryQuestSingle
    for id in pairs(Q.index[npcID] or {}) do
        if Q.Status(id) == "available" then
            local name = get(id, "name")
            if name then
                local repeatKind = Q.RepeatKind(id)
                local category = repeatKind and "repeatable" or Q.index[npcID][id] == "loot" and "loot" or "quest"
                local row = {id = id, name = name, category = category, repeatKind = repeatKind}
                if details then
                    row.level, row.minimum, row.detail = get(id, "questLevel"), get(id, "requiredLevel"), Q.Giver(id)
                    row.items = matchedItems(id, npcID)
                end
                rows[#rows + 1] = row
            end
        end
    end
    table.sort(rows, function(a,b)
        if a.category ~= b.category then return categoryOrder[a.category] < categoryOrder[b.category] end
        return a.name == b.name and a.id < b.id or a.name < b.name
    end)
    return rows
end

local order = {active = 1, available = 2, future = 3}
function Q.Rows(npcID)
    local rows = {}
    for id in pairs(Q.index[npcID] or {}) do
        local status, reason = Q.Status(id)
        if status then
            local quest = Q.db.GetQuest(id)
            if quest and quest.name then
                local detail = status == "active" and Q.Progress(quest, npcID) or nil
                if status ~= "active" or detail then
                    if status == "available" then detail = Q.Giver(id) end
                    local minimum = Q.db.QueryQuestSingle(id, "requiredLevel")
                    rows[#rows + 1] = {id = id, name = quest.name, status = status, detail = detail,
                        minimum = minimum, level = Q.db.QueryQuestSingle(id, "questLevel"), reason = reason}
                end
            end
        end
    end
    table.sort(rows, function(a, b)
        if a.status ~= b.status then return order[a.status] < order[b.status] end
        if a.name ~= b.name then return a.name < b.name end
        return a.id < b.id
    end)
    return rows
end
