local _, Q = ...
local P = {}
Q.Planner = P
local noop = function() end

function P.Zone(area)
    if type(area) ~= "number" or area <= 0 then return nil end
    local seen = {}
    while not seen[area] do
        seen[area] = true
        local parent = Q.zoneDB:GetParentZoneId(area)
        if not parent or parent <= 0 or parent == area then break end
        area = parent
    end
    -- Forever's area->map overrides cover subzones missing from the parent map.
    -- AreaTable IDs and UiMap IDs are different namespaces.
    local map = Q.Call(Q.zoneDB.GetUiMapIdByAreaId, Q.zoneDB, area)
    if type(map) == "number" and map > 0 then
        local canonical = Q.Call(Q.zoneDB.GetAreaIdByUiMapId, Q.zoneDB, map)
        if type(canonical) == "number" and canonical > 0 then area = canonical end
    end
    return area
end

local function zoneName(area)
    return P.names[area] or Q.Call(Q.tracker.GetZoneNameByID, Q.tracker, area) or ("Area " .. area)
end

local function sortedKeys(set)
    local list = {}; for id in pairs(set or {}) do list[#list + 1] = id end
    table.sort(list)
    return list
end

local function pickerName(name)
    if type(name) ~= "string" then return false end
    local text = name:lower():match("^%s*(.-)%s*$")
    return text ~= "" and not text:match("^%*") and not text:match("^unknown")
        and not text:match("^unkown") and not text:match("^area %d+$")
        and not text:find("on map dungeon", 1, true)
end

-- The picker does not need quest names, requirements or chain metadata.
function P.BuildZones(tick)
    if P.names and P.namesDB == Q.zoneDB then return end
    tick = tick or noop
    local names, areas, questZones = {}, {}, {}
    for _, area in pairs(Q.zoneDB.zoneIDs or {}) do
        local zone = P.Zone(area)
        if zone then areas[zone] = true end
        tick()
    end
    -- Include geographic quest categories missing from the zone enum, while
    -- retaining this one field for the later quest metadata build.
    for id in pairs(Q.db.QuestPointers) do
        local zone = P.Zone(Q.db.QueryQuestSingle(id, "zoneOrSort"))
        questZones[id] = zone or false
        if zone then areas[zone] = true end
        tick()
    end
    for area in pairs(areas) do
        names[area] = Q.Call(Q.tracker.GetZoneNameByID, Q.tracker, area) or ("Area " .. area)
        tick()
    end
    -- Questie's Forever lookup includes new continents/zones. Do not copy a
    -- Classic continent list or infer geography from the player's location.
    local localization = QuestieLoader and Q.Call(QuestieLoader.ImportModule, QuestieLoader, "l10n")
    local groups, groupNames = {}, {}
    for category = 1, 8 do
        local title = localization and localization.continentLookup and localization.continentLookup[category]
        local entries = localization and localization.zoneCategoryLookup and localization.zoneCategoryLookup[category]
        if title and entries then
            groupNames[category] = title
            for area in pairs(entries) do
                local zone = P.Zone(area)
                if zone and names[zone] and not groups[zone] then groups[zone] = category end
                tick()
            end
        end
    end
    local dungeons = Q.Call(Q.zoneDB.GetDungeons, Q.zoneDB) or {}
    for area, dungeon in pairs(dungeons) do
        local zone, parent = P.Zone(area), P.Zone(dungeon[3])
        if zone and parent and groups[parent] then groups[zone] = groups[parent] end
        tick()
    end
    groupNames[99] = "Other zones"
    P.names, P.namesDB, P.questZones = names, Q.zoneDB, questZones
    P.zoneGroups, P.groupNames = groups, groupNames
end

-- Reusable metadata only; no mutation of Questie's Journey indexes.
function P.Build(tick)
    if P.records then return end
    tick = tick or noop
    P.BuildZones(tick)
    local records, byLevel, byZone = {}, {}, {}
    local ids = sortedKeys(Q.db.QuestPointers)
    local get = Q.db.QueryQuestSingle
    for _, id in ipairs(ids) do
        local zone = P.questZones[id]
        if zone == nil then zone = P.Zone(get(id, "zoneOrSort")) end
        local level = get(id, "questLevel")
        records[id] = {name = get(id, "name") or ("Quest " .. id), level = level, minimum = get(id, "requiredLevel"), zone = zone or nil}
        if zone then byZone[zone] = byZone[zone] or {}; byZone[zone][#byZone[zone] + 1] = id end
        if type(level) == "number" then
            byLevel[level] = byLevel[level] or {}
            byLevel[level][#byLevel[level] + 1] = id
        end
        tick()
    end
    -- Publish only a finished build, so cancellation cannot expose half an index.
    P.records, P.ids, P.byLevel, P.byZone = records, ids, byLevel, byZone
    P.locations, P.destinations = {}, {}
    P.previous, P.following, P.byDestination = nil, nil, nil
end

-- Chain edges are built only for chain-related queries, including reward plans.
function P.BuildChains(tick)
    if P.previous then return end
    tick = tick or noop
    local previous, following, get = {}, {}, Q.db.QueryQuestSingle
    local function link(from, to)
        if type(from) ~= "number" or type(to) ~= "number" or from <= 0 or to <= 0 or from == to then return end
        previous[to] = previous[to] or {}
        previous[to][from] = true
        following[from] = following[from] or {}
        following[from][to] = true
    end
    for _, id in ipairs(P.ids) do
        local single = get(id, "preQuestSingle")
        for _, pre in pairs(single or get(id, "preQuestGroup") or {}) do link(math.abs(pre), id) end
        for _, pre in pairs(get(id, "breadcrumbs") or {}) do link(pre, id) end
        for _, child in pairs(get(id, "childQuests") or {}) do link(id, child) end
        link(get(id, "parentQuest"), id)
        link(get(id, "availableStartingWith"), id)
        link(id, get(id, "nextQuestInChain"))
        link(id, get(id, "breadcrumbForQuestId"))
        tick()
    end
    for id, parents in pairs(previous) do previous[id] = sortedKeys(parents) end
    for id, children in pairs(following) do following[id] = sortedKeys(children) end
    P.previous, P.following = previous, following
end

-- Follow only the selected starter's descendants. Branches are possibilities,
-- not a promise that completing this starter alone satisfies every prerequisite.
function P.Chain(id, tick)
    tick = tick or noop
    P.Build(tick)
    P.BuildChains(tick)
    if not P.records[id] then return {} end
    local rows, queue, seen = {}, {{id = id, depth = 0}}, {[id] = true}
    local cursor = 1
    while cursor <= #queue do
        local node = queue[cursor]
        cursor = cursor + 1
        local status, reason = Q.PlannerStatus(node.id)
        if status then
            node.status, node.reason = status, reason
            local get = Q.db.QueryQuestSingle
            node.prerequisites = {}
            local single, group = get(node.id, "preQuestSingle"), get(node.id, "preQuestGroup")
            node.requiresAny = single and next(single) ~= nil
            for _, pre in pairs(single or group or {}) do
                node.prerequisites[#node.prerequisites + 1] = {id = math.abs(pre), exact = pre < 0}
            end
            table.sort(node.prerequisites, function(a,b) return a.id < b.id end)
            node.optional = (get(node.id, "breadcrumbForQuestId") or 0) > 0
            node.exclusive = next(get(node.id, "exclusiveTo") or {}) ~= nil
            node.parentQuest = get(node.id, "parentQuest")
            node.enablingQuest = get(node.id, "availableStartingWith")
            node.dungeon = Q.db.IsDungeonQuest and Q.db.IsDungeonQuest(node.id)
            node.raid = Q.db.IsRaidQuest and Q.db.IsRaidQuest(node.id)
            node.zoneName = P.records[node.id].zone and zoneName(P.records[node.id].zone)
            if status ~= "completed" then rows[#rows + 1] = node end
            for _, child in ipairs(P.following[node.id] or {}) do
                if P.records[child] and not seen[child] then
                    seen[child] = true
                    queue[#queue + 1] = {id = child, depth = node.depth + 1, from = node.id}
                end
            end
        end
        tick()
    end
    return rows
end

function P.FindZones(query)
    query = query:lower():match("^%s*(.-)%s*$")
    local id = tonumber(query)
    if id and pickerName(P.names[id]) then return {id} end
    if query == "stv" and Q.zoneDB.zoneIDs.STRANGLETHORN_VALE then
        id = P.Zone(Q.zoneDB.zoneIDs.STRANGLETHORN_VALE)
        if P.names[id] then return {id} end
    end
    local exact, partial = {}, {}
    for area, name in pairs(P.names) do
        if pickerName(name) then
            if name:lower() == query then exact[#exact + 1] = area
            elseif name:lower():find(query, 1, true) then partial[#partial + 1] = area end
        end
    end
    local result = #exact > 0 and exact or partial
    table.sort(result, function(a,b) return P.names[a] == P.names[b] and a < b or P.names[a] < P.names[b] end)
    return result
end

function P.Locations(kind, id)
    local key = kind .. ":" .. id
    if P.locations[key] then return P.locations[key] end
    local query = kind == "npc" and Q.db.QueryNPCSingle or Q.db.QueryObjectSingle
    local areas = {}
    for area in pairs(query(id, "spawns") or {}) do
        local zone = P.Zone(area)
        if zone then areas[zone] = true end
    end
    if not next(areas) then
        local zone = P.Zone(query(id, "zoneID"))
        if zone then areas[zone] = true end
    end
    P.locations[key] = areas
    return areas
end

local function addAreas(to, from)
    for area in pairs(from) do to[area] = true end
end

-- Item objectives can be obtained from several sources. Do not claim a trip is
-- required just because a generic material happens to drop in the selected zone.
local function itemAreas(id, seen)
    if seen[id] then return {}, false end
    seen[id] = true
    local get, areas, known = Q.db.QueryItemSingle, {}, true
    if next(get(id, "vendors") or {}) or next(get(id, "questRewards") or {}) then known = false end
    for _, npc in pairs(get(id, "npcDrops") or {}) do
        local locations = P.Locations("npc", npc)
        if not next(locations) then known = false end
        addAreas(areas, locations)
    end
    for _, object in pairs(get(id, "objectDrops") or {}) do
        local locations = P.Locations("object", object)
        if not next(locations) then known = false end
        addAreas(areas, locations)
    end
    for _, container in pairs(get(id, "itemDrops") or {}) do
        local locations, certain = itemAreas(container, seen)
        if not certain then known = false end
        addAreas(areas, locations)
    end
    seen[id] = nil
    return areas, known and next(areas) ~= nil
end

local function singleZone(areas)
    local zone = next(areas)
    if zone and not next(areas, zone) then return zone end
end

local function destinations(id)
    if P.destinations[id] then return P.destinations[id] end
    local get = Q.db.QueryQuestSingle
    local result = {}
    local function add(zone, reason)
        if zone and not result[zone] then result[zone] = reason end
    end
    local finishers = get(id, "finishedBy") or {}
    local finishAreas, allKnown = {}, true
    for kind = 1, 2 do
        for _, entry in pairs(finishers[kind] or {}) do
            local areas = P.Locations(kind == 1 and "npc" or "object", entry)
            if not next(areas) then allKnown = false end
            addAreas(finishAreas, areas)
        end
    end
    if allKnown then add(singleZone(finishAreas), "turn-in") end
    add(P.records[id].zone, "zone quest")
    local objectives = get(id, "objectives") or {}
    for kind = 1, 2 do
        for _, objective in pairs(objectives[kind] or {}) do
            add(singleZone(P.Locations(kind == 1 and "npc" or "object", objective[1])), "objective")
        end
    end
    for _, objective in pairs(objectives[3] or {}) do
        local areas, known = itemAreas(objective[1], {})
        if known then add(singleZone(areas), "item objective") end
    end
    for _, objective in pairs(objectives[5] or {}) do
        local areas, known = {}, true
        local credits = objective[1] or {objective[2]}
        for _, npc in pairs(credits) do
            local locations = P.Locations("npc", npc)
            if not next(locations) then known = false end
            addAreas(areas, locations)
        end
        if known then add(singleZone(areas), "objective") end
    end
    local trigger = get(id, "triggerEnd")
    if trigger and trigger[2] then
        local areas = {}
        for area in pairs(trigger[2]) do local zone = P.Zone(area); if zone then areas[zone] = true end end
        add(singleZone(areas), "objective")
    end
    P.destinations[id] = result
    return result
end

function P.Destination(id, target)
    return destinations(id)[target]
end

function P.BuildDestinations(tick)
    if P.byDestination then return end
    tick = tick or noop
    local index = {}
    for _, id in ipairs(P.ids) do
        for zone, reason in pairs(destinations(id)) do
            index[zone] = index[zone] or {}
            index[zone][id] = reason
        end
        tick()
    end
    P.byDestination = index
end

function P.Recommend(level, tick)
    tick = tick or noop
    local counts = {}
    local candidates = {}
    for difficulty = level - 3, level + 3 do
        if difficulty ~= -1 then
            for _, id in ipairs(P.byLevel[difficulty] or {}) do candidates[#candidates + 1] = id end
        end
    end
    for _, id in ipairs(P.byLevel[-1] or {}) do candidates[#candidates + 1] = id end
    for _, id in ipairs(candidates) do
        local record = P.records[id]
        local difficulty = record.level == -1 and level or record.level
        local zone = record.zone
        if zone and type(difficulty) == "number" and math.abs(difficulty - level) <= 3
            and not Q.zoneDB.IsDungeonZone(zone)
            and not (Q.db.IsDungeonQuest and Q.db.IsDungeonQuest(id))
            and not (Q.db.IsRaidQuest and Q.db.IsRaidQuest(id))
            and not (Q.db.IsRepeatable and Q.db.IsRepeatable(id)) then
            local state = Q.Status(id)
            if state == "available" or state == "active" then
                local row = counts[zone] or {zone = zone, name = zoneName(zone), available = 0, active = 0, total = 0}
                row[state], row.total = row[state] + 1, row.total + 1
                counts[zone] = row
            end
        end
        tick()
    end
    local rows = {}; for _, row in pairs(counts) do rows[#rows + 1] = row end
    table.sort(rows, function(a,b)
        if a.total ~= b.total then return a.total > b.total end
        if a.available ~= b.available then return a.available > b.available end
        if a.name ~= b.name then return a.name < b.name end
        return a.zone < b.zone
    end)
    return rows
end

-- Totals are for one zone only. Traverse outside steps, but never charge their
-- rewards to this zone. An ambiguous branch and its descendants are omitted
-- conservatively, even if another root can also reach them.
function P.RewardPlans(rows, tick, level)
    tick = tick or noop
    level = level or Q.Call(UnitLevel, "player") or 0
    P.BuildChains(tick)
    local states, allowed, ambiguous, optional = {}, {}, {}, {}
    local function inspect(id)
        if allowed[id] ~= nil then return allowed[id] end
        local state, reason = Q.PlannerStatus(id)
        states[id] = state
        local record = P.records[id]
        allowed[id] = record ~= nil and state ~= nil
            and (state == "completed" or (record.minimum or 0) <= level)
            and (state ~= "future" or reason == "prerequisite" or reason == "prerequisites"
                or reason == "parent quest" or reason == "finish breadcrumb")
            and not (Q.db.IsRepeatable and Q.db.IsRepeatable(id))
            and not (Q.db.IsDungeonQuest and Q.db.IsDungeonQuest(id))
            and not (Q.db.IsRaidQuest and Q.db.IsRaidQuest(id))
            and not (record.zone and Q.zoneDB.IsDungeonZone(record.zone))
        ambiguous[id] = next(Q.db.QueryQuestSingle(id, "exclusiveTo") or {}) ~= nil
        optional[id] = (Q.db.QueryQuestSingle(id, "breadcrumbForQuestId") or 0) > 0
        if state == "future" then
            -- IsDoableVerbose can stop at a prerequisite before these checks.
            local spell = Q.db.QueryQuestSingle(id, "requiredSpell")
            if spell and spell ~= 0 then
                local known = Q.compat and Q.Call(Q.compat.IsSpellKnown, math.abs(spell))
                if known == nil or (spell > 0) ~= known then allowed[id] = false end
            end
            local private = Q.db.private
            if private and private.CheckAchievementRequirements
                and Q.Call(private.CheckAchievementRequirements, private, id) ~= true then allowed[id] = false end
        end
        return allowed[id]
    end
    for _, row in ipairs(rows) do
        local queue, seen, excluded, roots = {}, {}, {}, {}
        for _, id in ipairs(P.byZone[row.zone] or {}) do
            if inspect(id) and (states[id] == "available" or states[id] == "active" or states[id] == "ready") then
                queue[#queue + 1] = {id = id}; roots[id] = true
            end
            tick()
        end
        local plan = {ids = {}, starts = 0, active = 0, future = 0, omitted = 0, minimum = 0, stages = {}, logged = {}, zone = row.zone}
        local cursor = 1
        while cursor <= #queue do
            local node = queue[cursor]; cursor = cursor + 1
            local id = node.id
            if inspect(id) then
                local blocked = node.blocked or ambiguous[id]
                if (blocked and not excluded[id]) or (not blocked and not seen[id]) then
                    if blocked then excluded[id] = true else seen[id] = true end
                    if not blocked then plan.minimum = math.max(plan.minimum, P.records[id].minimum or 0) end
                    for _, child in ipairs(P.following[id] or {}) do
                        queue[#queue + 1] = {id = child, blocked = blocked}
                    end
                end
            end
            tick()
        end
        for id in pairs(excluded) do
            if P.records[id].zone == row.zone and states[id] ~= "completed" then plan.omitted = plan.omitted + 1 end
        end
        -- Resolve all prerequisites without changing Questie's completion data.
        -- Stages prevent credit from a starter's kills being reused by its later quest.
        local function finished(pre, alternatives)
            pre = math.abs(pre)
            inspect(pre)
            if states[pre] == "completed" then return 0 end
            if plan.stages[pre] then return plan.stages[pre] + 1 end
            if alternatives then
                for _, other in ipairs(Q.db.QueryQuestSingle(pre, "exclusiveTo") or {}) do
                    inspect(other)
                    if states[other] == "completed" then return 0 end
                end
            end
        end
        local function unlock(id)
            local get, stage = Q.db.QueryQuestSingle, 0
            local single, group = get(id, "preQuestSingle"), get(id, "preQuestGroup")
            local linked = (single and #single > 0) or (group and #group > 0)
            if single and #single > 0 then
                local earliest
                for _, pre in ipairs(single) do
                    local at = finished(pre)
                    if at then earliest = math.min(earliest or at, at) end
                end
                if not earliest then return nil end
                stage = earliest
            end
            for _, pre in ipairs(group or {}) do
                local at = finished(pre, pre > 0)
                if not at then return nil end
                stage = math.max(stage, at)
            end
            for _, field in ipairs({"parentQuest", "availableStartingWith"}) do
                local pre = get(id, field)
                if pre and pre > 0 then
                    linked = true
                    inspect(pre)
                    if field == "parentQuest" and states[pre] == "completed" then return nil end
                    local at = plan.stages[pre]
                    if states[pre] == "active" or states[pre] == "ready"
                        or (field == "availableStartingWith" and states[pre] == "completed") then at = 0 end
                    if not at then return nil end
                    stage = math.max(stage, at)
                end
            end
            -- A next-quest/child edge alone is not proof of availability. The
            -- queried status must be a prerequisite lock and a parent included.
            if not linked then
                local earliest
                for _, pre in ipairs(P.previous[id] or {}) do
                    local at = finished(pre)
                    if at then earliest = math.min(earliest or at, at) end
                end
                if not earliest then return nil end
                stage = math.max(stage, earliest)
            end
            return stage
        end
        local candidates = sortedKeys(seen)
        for _, id in ipairs(candidates) do
            if roots[id] and not excluded[id] and not optional[id] then plan.stages[id] = 0 end
        end
        local changed = true
        while changed do
            changed = false
            for _, id in ipairs(candidates) do
                if not plan.stages[id] and not excluded[id] and not optional[id] then
                    local stage = states[id] == "completed" and 0 or unlock(id)
                    if stage then plan.stages[id] = stage; changed = true end
                end
                tick()
            end
        end
        for _, id in ipairs(candidates) do
            if not excluded[id] and not optional[id] and P.records[id].zone == row.zone
                and states[id] ~= "completed" and plan.stages[id] then
                plan.ids[#plan.ids + 1] = id
                local difficulty = P.records[id].level
                if difficulty == -1 then difficulty = level end -- Questie scaling quests.
                if type(difficulty) == "number" and difficulty > 0 then
                    plan.levelLow = math.min(plan.levelLow or difficulty, difficulty)
                    plan.levelHigh = math.max(plan.levelHigh or difficulty, difficulty)
                end
                if states[id] == "available" then plan.starts = plan.starts + 1
                elseif states[id] == "active" or states[id] == "ready" then plan.active = plan.active + 1; plan.logged[id] = true
                else plan.future = plan.future + 1 end
                plan.minimum = math.max(plan.minimum, P.records[id].minimum or 0)
                if Q.Rewards then Q.Rewards.Read(id) end -- Static XP only; no client requests.
            end
            if optional[id] and not excluded[id] and P.records[id].zone == row.zone and states[id] ~= "completed" then plan.omitted = plan.omitted + 1 end
            tick()
        end
        row.rewardPlan = plan
    end
end

function P.LevelText(id)
    local record = P.records[id]
    local level = record.level
    local minimum = record.minimum
    return "Quest level " .. (level == -1 and "scales" or type(level) == "number" and level > 0 and level or "unknown")
        .. " | Requires level " .. (type(minimum) == "number" and minimum > 0 and minimum or "unknown")
end

function P.Acceptance(id, status, reason, level)
    if status == "completed" then return "Completed - already turned in" end
    if status == "ready" then return "Ready to turn in - already accepted" end
    if status == "active" then return "Active - already accepted" end
    if status == "available" then return "Available - can accept now" end
    local minimum = P.records[id].minimum
    local why = {}
    if type(minimum) == "number" and type(level) == "number" and minimum > level then
        why[#why + 1] = "requires level " .. minimum .. " (you are " .. level .. ")"
    end
    if reason and reason ~= "" then why[#why + 1] = reason end
    if #why == 0 then why[1] = "requirements not met" end
    return "Locked - cannot accept: " .. table.concat(why, "; ")
end

-- Show relevant history as well as remaining work. Counts used for ranking stay
-- separate: completed, ready-to-turn-in and locked quests cannot inflate them.
function P.ZoneQuests(target, tick, statusLookup)
    tick = tick or noop
    P.BuildDestinations(tick)
    statusLookup = statusLookup or Q.PlannerStatus
    local rows, counts = {}, {active = 0, available = 0, future = 0, completed = 0, ready = 0}
    for _, id in ipairs(sortedKeys(P.byDestination[target])) do
        local status, reason = statusLookup(id)
        if status then
            counts[status] = counts[status] + 1
            rows[#rows + 1] = {id = id, status = status, reason = reason, destination = P.byDestination[target][id]}
        end
        tick()
    end
    local order = {active = 1, available = 2, ready = 3, future = 4, completed = 5}
    table.sort(rows, function(a,b)
        if a.status ~= b.status then return order[a.status] < order[b.status] end
        local x, y = P.records[a.id], P.records[b.id]
        if (x.level or 0) ~= (y.level or 0) then return (x.level or 0) < (y.level or 0) end
        if x.name ~= y.name then return x.name < y.name end
        return a.id < b.id
    end)
    return rows, counts
end

function P.Pickups(id, target)
    local starts = Q.db.QueryQuestSingle(id, "startedBy") or {}
    local sources, seen, locations, groups = {}, {}, {}, {}
    local function addSource(text, kind, entry, zone, giver)
        if seen[text] then return end
        sources[#sources + 1], seen[text] = text, true
        groups[#groups + 1] = {zone = zone, zoneName = zoneName(zone), giver = giver, label = text,
            key = zone .. ":" .. kind .. ":" .. entry .. ":" .. giver}
        local get = kind == "npc" and Q.db.QueryNPCSingle or Q.db.QueryObjectSingle
        local spawns = get(entry, "spawns") or {}
        for _, area in ipairs(sortedKeys(spawns)) do
            if P.Zone(area) == zone then
                local map = Q.zoneDB:GetUiMapIdByAreaId(area)
                for _, coord in ipairs(spawns[area]) do
                    local x, y = coord[1], coord[2]
                    if type(map) == "number" and map > 0 and type(x) == "number" and type(y) == "number"
                        and x >= 0 and x <= 100 and y >= 0 and y <= 100 then
                        locations[#locations + 1] = {label = text, area = area, map = map, x = x, y = y, kind = kind, id = entry,
                            groupKey = groups[#groups].key}
                        return -- One representative spawn per pickup source and zone.
                    end
                end
            end
        end
    end
    local faction = Q.Call(UnitFactionGroup, "player")
    local function source(kind, entry, prefix)
        local get = kind == "npc" and Q.db.QueryNPCSingle or Q.db.QueryObjectSingle
        local friendly = kind == "npc" and get(entry, "friendlyToFaction")
        if friendly and friendly ~= "AH" and friendly ~= (faction == "Alliance" and "A" or "H") then return end
        local name = get(entry, "name")
        if not name then return end
        for area in pairs(P.Locations(kind, entry)) do
            if area ~= target then
                local text = (prefix or "") .. name .. " - " .. zoneName(area)
                addSource(text, kind, entry, area, (prefix or "") .. name)
            end
        end
    end
    for _, entry in pairs(starts[1] or {}) do source("npc", entry) end
    for _, entry in pairs(starts[2] or {}) do source("object", entry) end
    for _, item in pairs(starts[3] or {}) do
        local name = Q.db.QueryItemSingle(item, "name") or ("Item " .. item)
        -- Drop mobs are often hostile; friendliness only filters quest givers.
        for npc in pairs(Q.ItemSources(item)) do
            local mobName = Q.db.QueryNPCSingle(npc, "name") or ("NPC " .. npc)
            for area in pairs(P.Locations("npc", npc)) do
                local text = name .. " (drop: " .. mobName .. ") - " .. zoneName(area)
                if area ~= target then addSource(text, "npc", npc, area, name .. " (drop: " .. mobName .. ")") end
            end
        end
        for _, object in pairs(Q.db.QueryItemSingle(item, "objectDrops") or {}) do source("object", object, name .. " in ") end
        for _, vendor in pairs(Q.db.QueryItemSingle(item, "vendors") or {}) do source("npc", vendor, name .. " from ") end
    end
    table.sort(sources)
    table.sort(groups, function(a,b)
        if a.zoneName ~= b.zoneName then return a.zoneName < b.zoneName end
        if a.giver ~= b.giver then return a.giver < b.giver end
        return a.key < b.key
    end)
    table.sort(locations, function(a,b)
        local preferred = groups[1] and groups[1].key
        if (a.groupKey == preferred) ~= (b.groupKey == preferred) then return a.groupKey == preferred end
        return a.label < b.label
    end)
    return sources, locations, groups
end

-- Reuse the graph and destination indexes, reading only this starter's reachable
-- descendants. Reward reads here are static or previously cached, never requests.
function P.DetourRewards(summary, tick, cachedOnly)
    if not Q.Rewards then return end
    local best, seen = {}, {}
    local function offer(id, text, priority)
        if seen[text] then return end
        seen[text] = true
        best[#best + 1] = {text = P.records[id].name .. " - " .. text, priority = priority, id = id}
        table.sort(best, function(a,b)
            if a.priority ~= b.priority then return a.priority > b.priority end
            if a.id ~= b.id then return a.id < b.id end
            return a.text < b.text
        end)
        if #best > 2 then best[3] = nil end
    end
    for _, id in ipairs(summary.ids) do
        local reward
        if cachedOnly then reward = Q.Rewards.values[id] else reward = Q.Rewards.Read(id) end
        if reward then
            for _, item in ipairs(reward.items) do offer(id, "Item: " .. item.name, 4) end
            for _, item in ipairs(reward.choices) do offer(id, "Choice: " .. item.name, 3) end
            for _, rep in ipairs(reward.reputation) do
                if rep.value ~= 0 then offer(id, "Base rep: " .. (rep.value > 0 and "+" or "") .. rep.value .. " " .. rep.name, 2) end
            end
            if reward.xp and reward.xp > 0 then offer(id, "XP estimate: " .. reward.xp, 1) end
        end
        if tick then tick() end
    end
    summary.rewards = {}
    for _, entry in ipairs(best) do summary.rewards[#summary.rewards + 1] = entry.text end
end

function P.Detour(id, target, tick, statusLookup)
    tick, statusLookup = tick or noop, statusLookup or Q.PlannerStatus
    local result = {count = 0, minimum = 0, rewards = {}, ids = {}}
    local queue, seen = {{id = id, minimum = 0}}, {[id] = true}
    local cursor = 1
    while cursor <= #queue do
        local node = queue[cursor]; cursor = cursor + 1
        local record = P.records[node.id]
        local state = record and statusLookup(node.id)
        if state then
            local minimum = math.max(node.minimum, record.minimum or 0)
            if state ~= "completed" and P.byDestination[target] and P.byDestination[target][node.id] then
                result.count = result.count + 1
                result.ids[#result.ids + 1] = node.id
                result.minimum = math.max(result.minimum, minimum)
            end
            for _, child in ipairs(P.following[node.id] or {}) do
                if not seen[child] then
                    seen[child] = true
                    queue[#queue + 1] = {id = child, minimum = minimum}
                end
            end
        end
        tick()
    end
    P.DetourRewards(result, tick)
    return result
end

-- A single scoped Questie pin; never clear Questie's own search/manual markers.
local mapModule, pinnedID
function P.ClearMapPin()
    if Q.Call(InCombatLockdown) then return false, "Clear the pickup pin after combat." end
    if mapModule and pinnedID then
        local ok = pcall(mapModule.UnloadManualFrames, mapModule, pinnedID, "QuestOverlap")
        if not ok then return false, "Questie could not clear the pickup pin." end
    end
    pinnedID = nil
    return true
end

function P.ShowPickup(id, location)
    if Q.Call(InCombatLockdown) then return false, "Show the pickup on the map after combat." end
    if not location then return false, "No known pickup coordinates for this quest." end
    if not Q.compat or type(Q.compat.OpenWorldMap) ~= "function" then return false, "Questie's map opener is unavailable." end
    mapModule = mapModule or (QuestieLoader and Q.Call(QuestieLoader.ImportModule, QuestieLoader, "QuestieMap"))
    if not mapModule or type(mapModule.DrawManualIcon) ~= "function" then return false, "Questie's map pins are unavailable." end
    local profile = Questie and Questie.db and Questie.db.profile
    if profile and (profile.enabled == false or profile.enableMapIcons == false) then
        return false, "Enable Questie's world map icons to show pickup pins."
    end
    if Q.Call(Q.compat.OpenWorldMap, location.map) ~= true then return false, "Could not open the pickup map." end
    local cleared, err = P.ClearMapPin()
    if not cleared then return false, err end
    local entry = location.kind == "object" and -location.id or location.id
    local data = {id = entry, Name = location.label, Type = "manual", IsObjectiveNote = false,
        Icon = "Interface\\Icons\\INV_Misc_Book_09", GetIconScale = function() return 1 end,
        ManualTooltipData = {Title = P.records and P.records[id] and P.records[id].name
                or Q.db.QueryQuestSingle(id, "name") or ("Quest " .. id),
            Body = {{(location.purpose or "Pickup") .. ":", location.label}, {"Location:", string.format("%.1f, %.1f (known spawn)", location.x, location.y)},
                {"QuestOverlap:", "Clear using Clear map pin in the panel."}}, disableShiftToRemove = true}}
    -- Track the ID before drawing so a partial failure can be cleaned up too.
    pinnedID = entry
    local ok, icon = pcall(mapModule.DrawManualIcon, mapModule, data, location.area, location.x, location.y, "QuestOverlap")
    if not ok or not icon then P.ClearMapPin(); return false, "Questie could not draw this pickup pin." end
    return true
end

-- Reverse breadth-first traversal finds every currently available entry point,
-- including a later step when the player has already finished the original root.
-- Exclusive/sibling relations are not chain edges. One shortest path is shown.
function P.Inbound(target, tick, statusLookup)
    tick = tick or noop
    P.BuildDestinations(tick)
    P.BuildChains(tick)
    statusLookup = statusLookup or Q.Status
    local states, routes, queue = {}, {}, {}
    local function stateOf(id)
        if states[id] ~= nil then return states[id] or nil end
        local state = P.records[id] and statusLookup(id)
        if state == "completed" or state == "ready" then state = nil end
        states[id] = state or false
        return state
    end
    for _, id in ipairs(sortedKeys(P.byDestination[target])) do
        local state = stateOf(id)
        if state then
            routes[id] = {destination = id, hops = 0, reason = P.byDestination[target][id]}
            queue[#queue + 1] = id
        end
        tick()
    end
    local cursor = 1
    while cursor <= #queue do
        local id = queue[cursor]
        cursor = cursor + 1
        for _, pre in ipairs(P.previous[id] or {}) do
            if not routes[pre] and stateOf(pre) then
                local route = routes[id]
                routes[pre] = {destination = route.destination, hops = route.hops + 1, reason = route.reason, nextID = id}
                queue[#queue + 1] = pre
            end
            tick()
        end
    end
    local rows = {}
    for _, id in ipairs(queue) do
        if states[id] == "available" and routes[id] then
            local pickups, locations, groups = P.Pickups(id, target)
            if #pickups > 0 then
                if Q.Rewards then Q.Rewards.Read(id) end -- Cache pickup XP in the bounded worker.
                rows[#rows + 1] = {id = id, pickups = pickups, locations = locations, groups = groups,
                    route = routes[id], detour = P.Detour(id, target, tick, statusLookup)}
            end
        end
        tick()
    end
    table.sort(rows, function(a,b)
        local x, y = a.groups[1], b.groups[1]
        if x.zoneName ~= y.zoneName then return x.zoneName < y.zoneName end
        if x.giver ~= y.giver then return x.giver < y.giver end
        if x.key ~= y.key then return x.key < y.key end
        return a.id < b.id
    end)
    return rows
end

local function say(text)
    DEFAULT_CHAT_FRAME:AddMessage("|cffffcc00QuestOverlap:|r " .. text)
end

local function questText(id)
    -- Plain names avoid assuming a quest-hyperlink payload from another client.
    return P.records[id].name .. " [" .. id .. "]"
end

local report, page = {}, 1
local function more()
    if page > #report then say("No more results. Run /qo next or /qo zone <zone> for fresh results."); return end
    local last = math.min(page + 4, #report)
    say("Results " .. page .. "-" .. last .. " of " .. #report .. ":")
    for i = page, last do
        for _, line in ipairs(report[i]) do say(line) end
    end
    page = last + 1
    if page <= #report then say("/qo more for the next page.") end
end

-- One shared query path for the panel and optional chat commands.
function P.Query(command, argument, level, tick)
    if command == "onyxia" then return Q.Guides.Query(level, argument, tick) end
    if command == "chain" then
        local id = tonumber(argument)
        local rows = id and P.Chain(id, tick) or {}
        return {kind = "chain", id = id, level = level, rows = rows}
    end
    if command == "next" then
        P.Build(tick)
        local rows = P.Recommend(level, tick)
        P.RewardPlans(rows, tick, level)
        return {kind = "next", level = level, rows = rows}
    end
    P.BuildZones(tick)
    local matches = P.FindZones(command == "zones" and "" or argument)
    if command == "zones" or #matches ~= 1 then
        return {kind = "zones", rows = matches, search = command == "zones" and "" or argument}
    end
    local target = matches[1]
    P.Build(tick)
    -- Both panels share each relevant quest's live-state check for this query.
    local states = {}
    local function statusLookup(id)
        if not states[id] then
            local status, reason = Q.PlannerStatus(id)
            states[id] = {status, reason}
        end
        return states[id][1], states[id][2]
    end
    local quests, counts = P.ZoneQuests(target, tick, statusLookup)
    return {kind = "zone", zone = target, name = zoneName(target), level = level,
        quests = quests, counts = counts, rows = P.Inbound(target, tick, statusLookup)}
end

local function chatResult(data, err)
    if not data then say(err); return end
    local result = {}
    if data.kind == "next" then
        local rows, level = data.rows, data.level
        say("Quest levels " .. math.max(1,level - 3) .. "-" .. (level + 3) .. "; available + unfinished in log. Dungeon/raid and repeatable quests excluded.")
        if #rows == 0 then say("No eligible zone quests in this level range.") end
        for i, row in ipairs(rows) do
            result[#result + 1] = {(i == 1 and "Recommended: " or "") .. row.name .. " - " .. row.total .. " quests (" .. row.available .. " available, " .. row.active .. " in log). /qo zone " .. row.name}
        end
    elseif data.kind == "zones" then
        local matches = data.rows
        if #matches == 0 then say("No known zone matches '" .. data.search .. "'. Use a zone name or AreaTable ID.")
        else
            say("Several zones match. Choose one by name or ID:")
            for _, area in ipairs(matches) do result[#result + 1] = {zoneName(area) .. " - /qo zone " .. area} end
        end
    else
        local rows = data.rows
        say(data.name .. ": " .. #rows .. " available quests to pick up in other zones. Later chain steps may have additional requirements.")
        for _, row in ipairs(rows) do
            local route = row.route
            local lines = {"|cffffff00" .. questText(row.id) .. "|r"}
            for _, pickup in ipairs(row.pickups) do lines[#lines + 1] = "  Pick up: " .. pickup end
            lines[#lines + 1] = "  -> " .. questText(route.destination) .. " (" .. route.reason .. (route.hops > 0 and "; " .. route.hops .. " follow-up steps" or "; direct") .. ")."
            result[#result + 1] = lines
        end
        if #rows == 0 then say("No known eligible outside pickups. Locked, completed, already accepted, or unknown-location quests are not listed.") end
    end
    report, page = result, 1
    if #report > 0 then more() end
end

local cache, cacheLevel, generation, stateRevision = {}, nil, 0, 0
function P.MarkStatesDirty()
    stateRevision = stateRevision + 1 -- Hidden pages do no work until requested.
end
function P.InvalidateCache(level)
    cache, generation = {}, generation + 1
    if Q.Rewards then Q.Rewards.Invalidate() end
    if type(level) == "number" and level > 0 then cacheLevel = level end
end

local function sessionLevel()
    local level = Q.Call(UnitLevel, "player")
    if type(level) ~= "number" or level < 1 then return nil end
    -- PLAYER_LEVEL_UP can precede UnitLevel's update by one frame.
    if cacheLevel and level < cacheLevel then return cacheLevel end
    if level ~= cacheLevel then P.InvalidateCache(level) end
    return level
end

local function cacheKey(command, argument)
    return command .. ":" .. (argument or ""):lower():match("^%s*(.-)%s*$")
end

function P.Cached(command, argument)
    if not sessionLevel() then return nil end
    local data = cache[cacheKey(command, argument)]
    if data and (data.kind == "zones" or data.stateRevision == stateRevision) then return data end
end

-- Result tables contain only plain, acyclic data. Preserve object identity when
-- an unrelated character change produces exactly the same visible result.
local function sameResult(a, b)
    if type(a) ~= type(b) then return false end
    if type(a) ~= "table" then return a == b end
    for key, value in pairs(a) do
        if key ~= "stateRevision" and not sameResult(value, b[key]) then return false end
        coroutine.yield()
    end
    for key in pairs(b) do
        if key ~= "stateRevision" and a[key] == nil then return false end
        coroutine.yield()
    end
    return true
end

local function queryJob(current)
    local data = P.Query(current.command, current.argument, current.level, coroutine.yield)
    if current.previous and data.kind == "next" then
        -- Keep the session's recommendations/order; only refresh their counts.
        local byZone, rows, missing = {}, {}, {}
        for _, row in ipairs(data.rows) do byZone[row.zone] = row end
        for _, old in ipairs(current.previous.rows) do
            local row = byZone[old.zone]
            if not row then
                row = {zone = old.zone, name = old.name, available = 0, active = 0, total = 0}
                missing[#missing + 1] = row
            end
            rows[#rows + 1] = row
        end
        -- A retained zone can still have available starts outside the +/-3
        -- ranking range even after its last level-appropriate quest is done.
        if #missing > 0 then P.RewardPlans(missing, coroutine.yield, current.level) end
        data.rows = rows
    end
    data.stateRevision = current.stateRevision
    if current.previous and sameResult(data, current.previous) then
        -- Only acknowledge the revision in finish(), once the worker knows it
        -- still represents current state. Never mutate a snapshot mid-query.
        return current.previous
    end
    return data
end

local frame, job = CreateFrame("Frame"), nil
local function finish(data, err)
    local callback = job and job.callback
    if data and job and job.cacheKey and job.generation == generation then
        data.stateRevision = job.stateRevision
        cache[job.cacheKey] = data
    end
    job = nil
    frame:SetScript("OnUpdate", nil)
    -- Clear ownership before invoking a callback which might start another query.
    if callback then callback(data, err) end
end

function P.Cancel(owner)
    if job and job.owner == owner then
        job = nil
        frame:SetScript("OnUpdate", nil)
    end
end
local function step()
    if Q.Call(InCombatLockdown) then
        finish(nil, "Planner stopped for combat. Refresh afterward.")
        return
    end
    local started = debugprofilestop()
    -- The time budget bounds frame impact; the cap only guards a broken clock.
    for _ = 1, 1024 do
        local ok, result = coroutine.resume(job.worker)
        if not ok then finish(nil, "Planner could not read Questie's data: " .. tostring(result)); return end
        if coroutine.status(job.worker) == "dead" then
            if job.command ~= "zones" and job.stateRevision ~= stateRevision then
                -- Finish reusable index construction before retrying live state;
                -- event bursts must not continually restart a cold database build.
                job.stateRevision = stateRevision
                job.worker = coroutine.create(function() return queryJob(job) end)
            else finish(result); return end
        end
        if debugprofilestop() - started >= 1.5 then return end
    end
end

function P.Request(command, argument, callback, owner, useCache)
    if not (Q.ready or Q.plannerReady) or not Q.zoneDB then callback(nil, "Waiting for Questie and QuestOverlap to finish loading. Try Refresh shortly."); return end
    local level = sessionLevel()
    if type(level) ~= "number" or level < 1 then callback(nil, "Your level is not available yet."); return end
    local key = useCache and cacheKey(command, argument)
    if key and P.Cached(command, argument) then
        if job then finish(nil, "Replaced by another planner request.") end
        callback(cache[key]); return
    end
    if Q.Call(InCombatLockdown) then
        if key and cache[key] then callback(cache[key])
        else callback(nil, "Use the planner after combat.") end
        return
    end
    if job then finish(nil, "Replaced by another planner request.") end
    job = {callback = callback, owner = owner, cacheKey = key, generation = generation,
        command = command, argument = argument or "", level = level, previous = key and cache[key], stateRevision = stateRevision}
    job.worker = coroutine.create(function() return queryJob(job) end)
    frame:SetScript("OnUpdate", step)
end

SLASH_QUESTOVERLAP1 = "/qo"
SLASH_QUESTOVERLAP2 = "/questoverlap"
SlashCmdList.QUESTOVERLAP = function(message)
    local command, argument = message:match("^%s*(%S*)%s*(.-)%s*$")
    command = command:lower()
    if command == "" and Q.ToggleUI then Q.ToggleUI(); return end
    if command == "onyxia" and Q.OpenOnyxia then Q.OpenOnyxia(argument); return end
    if command == "more" then
        if job then say("Still checking quests; please wait.") else more() end
        return
    end
    if command ~= "next" and command ~= "zone" then
        say("/qo onyxia - attunement guide; /qo next - best zones within 3 levels; /qo zone Riverglades - outside pickups leading there; /qo more - next results.")
        return
    end
    if command == "zone" and argument == "" then say("Choose a zone: /qo zone Riverglades (partial names work)."); return end
    report, page = {}, 1
    say("Checking quest data...")
    P.Request(command, argument, chatResult, "chat")
end
