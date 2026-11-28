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
    P.names, P.namesDB, P.questZones = names, Q.zoneDB, questZones
end

-- Reusable metadata only; no mutation of Questie's Journey indexes.
function P.Build(tick)
    if P.records then return end
    tick = tick or noop
    P.BuildZones(tick)
    local records, byLevel = {}, {}
    local ids = sortedKeys(Q.db.QuestPointers)
    local get = Q.db.QueryQuestSingle
    for _, id in ipairs(ids) do
        local zone = P.questZones[id]
        if zone == nil then zone = P.Zone(get(id, "zoneOrSort")) end
        local level = get(id, "questLevel")
        records[id] = {name = get(id, "name") or ("Quest " .. id), level = level, minimum = get(id, "requiredLevel"), zone = zone or nil}
        if type(level) == "number" then
            byLevel[level] = byLevel[level] or {}
            byLevel[level][#byLevel[level] + 1] = id
        end
        tick()
    end
    -- Publish only a finished build, so cancellation cannot expose half an index.
    P.records, P.ids, P.byLevel = records, ids, byLevel
    P.locations, P.destinations = {}, {}
    P.previous, P.following, P.byDestination = nil, nil, nil
end

-- Recommendations and the zone picker never need chain edges.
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
        if status and status ~= "completed" then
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
            rows[#rows + 1] = node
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
    if id and P.names[id] then return {id} end
    if query == "stv" and Q.zoneDB.zoneIDs.STRANGLETHORN_VALE then
        id = P.Zone(Q.zoneDB.zoneIDs.STRANGLETHORN_VALE)
        if P.names[id] then return {id} end
    end
    local exact, partial = {}, {}
    for area, name in pairs(P.names) do
        if name:lower() == query then exact[#exact + 1] = area
        elseif name:lower():find(query, 1, true) then partial[#partial + 1] = area end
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
    local sources, seen, locations = {}, {}, {}
    local function addSource(text, kind, entry, zone)
        if seen[text] then return end
        sources[#sources + 1], seen[text] = text, true
        local get = kind == "npc" and Q.db.QueryNPCSingle or Q.db.QueryObjectSingle
        local spawns = get(entry, "spawns") or {}
        for _, area in ipairs(sortedKeys(spawns)) do
            if P.Zone(area) == zone then
                local map = Q.zoneDB:GetUiMapIdByAreaId(area)
                for _, coord in ipairs(spawns[area]) do
                    local x, y = coord[1], coord[2]
                    if type(map) == "number" and map > 0 and type(x) == "number" and type(y) == "number"
                        and x >= 0 and x <= 100 and y >= 0 and y <= 100 then
                        locations[#locations + 1] = {label = text, area = area, map = map, x = x, y = y, kind = kind, id = entry}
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
                addSource(text, kind, entry, area)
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
                if area ~= target then addSource(text, "npc", npc, area) end
            end
        end
        for _, object in pairs(Q.db.QueryItemSingle(item, "objectDrops") or {}) do source("object", object, name .. " in ") end
        for _, vendor in pairs(Q.db.QueryItemSingle(item, "vendors") or {}) do source("npc", vendor, name .. " from ") end
    end
    table.sort(sources)
    table.sort(locations, function(a,b) return a.label < b.label end)
    return sources, locations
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
        ManualTooltipData = {Title = P.records[id].name,
            Body = {{"Pickup:", location.label}, {"Location:", string.format("%.1f, %.1f (known spawn)", location.x, location.y)},
                {"QuestOverlap:", "Clear using the Outside pickups panel."}}, disableShiftToRemove = true}}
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
            local pickups, locations = P.Pickups(id, target)
            if #pickups > 0 then rows[#rows + 1] = {id = id, pickups = pickups, locations = locations, route = routes[id]} end
        end
        tick()
    end
    table.sort(rows, function(a,b)
        if a.pickups[1] ~= b.pickups[1] then return a.pickups[1] < b.pickups[1] end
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
    if command == "chain" then
        local id = tonumber(argument)
        local rows = id and P.Chain(id, tick) or {}
        return {kind = "chain", id = id, level = level, rows = rows}
    end
    if command == "next" then
        P.Build(tick)
        return {kind = "next", level = level, rows = P.Recommend(level, tick)}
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

local cache, cacheLevel, generation = {}, nil, 0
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
    return cache[cacheKey(command, argument)]
end

local frame, job = CreateFrame("Frame"), nil
local function finish(data, err)
    local callback = job and job.callback
    if data and job and job.cacheKey and job.generation == generation then cache[job.cacheKey] = data end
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
        if coroutine.status(job.worker) == "dead" then finish(result); return end
        if debugprofilestop() - started >= 1.5 then return end
    end
end

function P.Request(command, argument, callback, owner, useCache)
    if not (Q.ready or Q.plannerReady) or not Q.zoneDB then callback(nil, "Waiting for Questie and QuestOverlap to finish loading. Try Refresh shortly."); return end
    local level = sessionLevel()
    if type(level) ~= "number" or level < 1 then callback(nil, "Your level is not available yet."); return end
    local key = useCache and cacheKey(command, argument)
    if key and cache[key] then
        if job then finish(nil, "Replaced by another planner request.") end
        callback(cache[key]); return
    end
    if Q.Call(InCombatLockdown) then callback(nil, "Use the planner after combat."); return end
    if job then finish(nil, "Replaced by another planner request.") end
    job = {callback = callback, owner = owner, cacheKey = key, generation = generation,
        worker = coroutine.create(function() return P.Query(command, argument or "", level, coroutine.yield) end)}
    frame:SetScript("OnUpdate", step)
end

SLASH_QUESTOVERLAP1 = "/qo"
SLASH_QUESTOVERLAP2 = "/questoverlap"
SlashCmdList.QUESTOVERLAP = function(message)
    local command, argument = message:match("^%s*(%S*)%s*(.-)%s*$")
    command = command:lower()
    if command == "" and Q.ToggleUI then Q.ToggleUI(); return end
    if command == "more" then
        if job then say("Still checking quests; please wait.") else more() end
        return
    end
    if command ~= "next" and command ~= "zone" then
        say("/qo next - best zones within 3 levels; /qo zone Riverglades - outside pickups leading there; /qo more - next results.")
        return
    end
    if command == "zone" and argument == "" then say("Choose a zone: /qo zone Riverglades (partial names work)."); return end
    report, page = {}, 1
    say("Checking quest data...")
    P.Request(command, argument, chatResult, "chat")
end
