local _, Q = ...
local G = {}
Q.Guides = G

-- Authored route notes, not a bundled quest database. IDs select live Forever
-- Questie records for names, levels, eligibility, XP and map coordinates.
local helendis = "Helendis Riverhorn - Morgan's Vigil, Burning Steppes"
local maxwell = "Marshal Maxwell - Morgan's Vigil, Burning Steppes"
local solomon = "Magistrate Solomon - Lakeshire town hall, Redridge Mountains"
local bolvar = "Highlord Bolvar Fordragon - Stormwind Keep"
local windsor = "Marshal Windsor - prison cell, Blackrock Depths (BRD)"
local haleh = "Haleh - above Mazthoril, Winterspring"
local goretooth = "Warlord Goretooth - Kargath, Badlands"
local thrall = "Thrall - Grommash Hold, Valley of Wisdom, Orgrimmar"
local rexxar = "Rexxar - patrol through Desolace, between Stonetalon and Feralas"
local myranda = "Myranda the Hag - Sorrow Hill, Western Plaguelands"
local emberstrife = "Emberstrife - his den in the southern Wyrmbog, Dustwallow Marsh"
local kibler = "Kibler - Flame Crest cave, Burning Steppes"
local bijou = "Bijou - inside Lower Blackrock Spire (LBRS)"
local lexlort = "Lexlort - Kargath, Badlands"
local galamav = "Galamav the Marksman - Kargath, Badlands"
local warosh = "Warosh - inside LBRS"

-- Each row: quest ID (or equivalent IDs), fallback name, pickup, turn-in, route note.
local alliance = {
    {4182, "Dragonkin Menace", helendis, helendis,
        "Start at level 48. Kill the required black dragonkin in Burning Steppes; some are elite. Return before taking the first True Masters handoff."},
    {4183, "The True Masters (1/6)", helendis, solomon,
        "Take Helendis's letter to Lakeshire. Accept the next quest with the same name."},
    {4184, "The True Masters (2/6)", solomon, bolvar,
        "Carry Solomon's plea to Stormwind Keep."},
    {4185, "The True Masters (3/6)", bolvar, bolvar,
        "Speak to Lady Katrana Prestor in the Keep, finish her dialogue, then report to Bolvar."},
    {4186, "The True Masters (4/6)", bolvar, solomon,
        "Deliver Bolvar's decree back to Lakeshire."},
    {4223, "The True Masters (5/6)", solomon, maxwell,
        "Return to Morgan's Vigil in Burning Steppes."},
    {4224, "The True Masters (6/6)", maxwell, maxwell,
        "Visit Ragged John at Flame Crest in northern Burning Steppes, hear his account of Windsor, then return to Maxwell."},
    {4241, "Marshal Windsor", maxwell, windsor,
        "BRD visit 1: enter the prison and find Windsor. Arrange access to his cell with your group; High Interrogator Gerstahn drops the Prison Cell Key."},
    {4242, "Abandoned Hope", windsor, maxwell,
        "Leave BRD and turn this in at Morgan's Vigil. Finish this handoff before farming A Crumpled Up Note."},
    {4264, "A Crumpled Up Note", "A Crumpled Up Note - dropped by enemies inside BRD", windsor,
        "Requires level 50 and Abandoned Hope. BRD visit 2: loot the note, use it to accept the quest, and bring it to Windsor's cell. No fixed pickup pin: this is a dungeon drop."},
    {4282, "A Shred of Hope", windsor, windsor,
        "Accept before killing General Angerforge and Golem Lord Argelmach. Loot both pieces of information, then return to Windsor in the same dungeon."},
    {4322, "Jail Break!", windsor, maxwell,
        "Coordinate with the group and clear the prison route before starting Windsor's escort. Follow his stops for equipment and prisoners; after success, report to Maxwell outside the dungeon."},
    {6402, "Stormwind Rendezvous", maxwell, "Reginald Windsor - Stormwind gates",
        "Travel to Stormwind's gates and speak to Squire Rowe to summon Windsor. Turn in to Windsor when he arrives."},
    {{99435, 6403}, "The Great Masquerade", "Squire Rowe / Reginald Windsor - Stormwind gates", bolvar,
        "Forever has equivalent Rowe and Windsor versions; complete the one offered. Follow Windsor to the Keep and let the confrontation finish, then speak to Bolvar. Ask Rowe if Windsor needs to be summoned again."},
    {6501, "The Dragon's Eye", bolvar, haleh,
        "Travel into Mazthoril's cave in Winterspring and use the teleport rune at the back to reach Haleh above it. The map pin marks Haleh, not the cave entrance."},
    {6502, "Drakefire Amulet", haleh, haleh,
        "Upper Blackrock Spire (UBRS): accept this quest before the run, kill General Drakkisath and loot his blood. Return to Haleh for the Drakefire Amulet. Keep it in your bags for Onyxia."},
}
local horde = {
    {98325, "Blood and Thunder", goretooth, goretooth,
        "Forever introduction at level 55: speak to Goretooth and complete his dialogue/handoff. If Warlord's Command is already offered or underway, continue with that quest.", intro = true},
    {4903, "Warlord's Command", goretooth, goretooth,
        "Before LBRS: finish Goretooth's dialogue and use Warlord Goretooth's Command if given the item. Pick up the optional LBRS extras before travelling. In LBRS kill Omokk, Voone and Wyrmthalak, and collect the Important Blackrock Documents. Return to Kargath."},
    {4941, "Eitrigg's Wisdom", goretooth, thrall,
        "Travel to Orgrimmar. Speak to Eitrigg in Grommash Hold first, then turn in to Thrall."},
    {4974, "For The Horde!", thrall, thrall,
        "UBRS visit 1: complete the Rend event and loot Warchief Rend Blackhand's head. Return to Thrall. Arrange a group with access through the UBRS door (Seal of Ascension)."},
    {6566, "What the Wind Carries", thrall, thrall,
        "Stay with Thrall and finish his story/dialogue. Take The Champion of the Horde before leaving Orgrimmar."},
    {6567, "The Champion of the Horde", thrall, rexxar,
        "Find Rexxar on his long north-south patrol through Desolace. A map pin is only a known location, not his live position."},
    {6568, "The Testament of Rexxar", rexxar, myranda,
        "Take Rexxar's letter to Myranda at Sorrow Hill in Western Plaguelands. Accept Oculus Illusions before your next UBRS visit."},
    {6569, "Oculus Illusions", myranda, myranda,
        "UBRS visit 2: gather 20 Black Dragonspawn Eyes, then return to Myranda for the disguise. This need not be a full clear; confirm your own objective is complete."},
    {6570, "Emberstrife", myranda, emberstrife,
        "Go to Emberstrife's den in Dustwallow. Use the Amulet of Draconic Subversion inside the den so you can speak to him. Take all three initial Test of Skulls quests before leaving."},
    {6582, "The Test of Skulls, Scryer", emberstrife, emberstrife,
        "Parallel group: accept Scryer, Somnus and Chronalis together and do them in any order. With a group, kill Scryer in Mazthoril, Winterspring, and loot his skull."},
    {6583, "The Test of Skulls, Somnus", emberstrife, emberstrife,
        "Parallel group: hunt Somnus around the eastern Swamp of Sorrows with a group and loot his skull. No return to Emberstrife is needed between these first three dragon kills."},
    {6584, "The Test of Skulls, Chronalis", emberstrife, emberstrife,
        "Parallel group: kill Chronalis at the Caverns of Time in Tanaris and loot his skull. Return to Emberstrife in disguise and turn in all three skull quests to unlock Axtroz."},
    {6585, "The Test of Skulls, Axtroz", emberstrife, emberstrife,
        "Only after all three earlier skull hand-ins: accept Axtroz, travel toward Grim Batol in eastern Wetlands, and kill him with a group. Bring his skull back to Emberstrife in disguise."},
    {6601, "Ascension...", emberstrife, rexxar,
        "Take the Dull Drakefire Amulet back to Rexxar in Desolace. You need his next quest before collecting Drakkisath's blood; the disguise will not solve the UBRS handoff."},
    {6602, "Blood of the Black Dragon Champion", rexxar, rexxar,
        "UBRS visit 3: kill General Drakkisath, loot the blood for your quest, then find Rexxar again for the Drakefire Amulet. Keep the amulet in your bags for Onyxia."},
}
local extras = {
    {4724, "The Pack Mistress", galamav, galamav,
        "Before entering LBRS, pick this up in Kargath alongside Warlord's Command and Operative Bijou. Kill Halycon during your run and return to Galamav afterward."},
    {4981, "Operative Bijou", lexlort, bijou,
        "Pick up in Kargath before travelling. Inside LBRS, find Bijou and turn in; take Bijou's Belongings immediately."},
    {4862, "En-Ay-Es-Tee-Why", kibler, kibler,
        "Before entering LBRS, visit Flame Crest for both Kibler quests. Collect 15 Spire Spider Eggs in the spider area; return to Kibler after the run."},
    {4729, "Kibler's Exotic Pets", kibler, kibler,
        "Take the Empty Worg Pup Cage with you. Capture a living Bloodaxe Worg Pup in LBRS; do not kill it first. Return the caged pup to Kibler."},
    {4867, "Urok Doomhowl", warosh, warosh,
        "Inside LBRS, accept from Warosh and read his scroll. Save Omokk's Head and collect the Roughshod Pike. Use both at Urok's tribute pile to start the event; loot Warosh's Mojo and return to Warosh before leaving. Agree this optional event with the group."},
    {4982, "Bijou's Belongings", bijou, bijou,
        "After Operative Bijou: find her belongings on the lower floor and return to Bijou INSIDE LBRS. Take her report quest before you leave."},
    {4983, "Bijou's Reconnaissance Report", bijou, lexlort,
        "After returning the belongings: carry Bijou's report back to Lexlort in Kargath. Combine that trip with the Warlord's Command and Pack Mistress hand-ins."},
}
local winterfall = {
    {8464, "Winterfall Activity", "Salfa - Winterspring exit of Timbermaw Hold", "Salfa - Winterspring exit of Timbermaw Hold",
        "Optional leveling follow-up, not an attunement requirement. Pick up before grinding: kill 8 Winterfall Shaman, 8 Den Watchers and 8 Ursa, then return to Salfa."},
    {5082, "Threat of the Winterfall", "Donova Snowden - Frostfire Hot Springs, Winterspring", "Donova Snowden - Frostfire Hot Springs, Winterspring",
        "Pick up before grinding if unfinished: kill 8 Winterfall Pathfinders, 8 Den Watchers and 8 Totemics, then return to Donova. Shared Den Watcher kills can advance both quests while both are active."},
}
G.routes = {Alliance = alliance, Horde = horde, lbrs = extras, winterfall = winterfall}

local function locations(id, field, purpose, tick)
    local result = {}
    local sources = Q.db.QueryQuestSingle(id, field) or {}
    for kind = 1, 2 do
        local get = kind == 1 and Q.db.QueryNPCSingle or Q.db.QueryObjectSingle
        for _, entry in ipairs(sources[kind] or {}) do
            local spawns = get(entry, "spawns") or {}
            local areas = {}; for area in pairs(spawns) do areas[#areas + 1] = area end
            table.sort(areas)
            local found
            for _, area in ipairs(areas) do
                local map = Q.Call(Q.zoneDB.GetUiMapIdByAreaId, Q.zoneDB, area)
                for _, coord in ipairs(spawns[area]) do
                    local x, y = coord[1], coord[2]
                    if type(map) == "number" and map > 0 and type(x) == "number" and type(y) == "number"
                        and x >= 0 and x <= 100 and y >= 0 and y <= 100 then
                        local zone = Q.Call(Q.tracker.GetZoneNameByID, Q.tracker, area) or ("Area " .. area)
                        result[#result + 1] = {id = entry, kind = kind == 1 and "npc" or "object", area = area,
                            map = map, x = x, y = y, purpose = purpose,
                            label = (get(entry, "name") or ("Source " .. entry)) .. " - " .. zone}
                        found = true; break
                    end
                    tick()
                end
                if found then break end
                tick()
            end
            tick()
        end
    end
    return result
end

local rank = {completed = 6, ready = 5, active = 4, available = 3, future = 2, unknown = 1}
function G.Query(level, route, tick)
    tick = tick or function() end
    if route == "pickup" then return G.PickupRoute(level, tick) end
    local faction = Q.Call(UnitFactionGroup, "player")
    local data = {kind = "guide", faction = faction, level = level, rows = {}, completed = 0, xp = 0, xpKnown = 0, remaining = 0}
    if faction ~= "Alliance" and faction ~= "Horde" then
        data.message = "Your faction is not available yet. Use Refresh once your character has loaded."
        return data
    end
    route = route == "winterfall" and route or route == "lbrs" and faction == "Horde" and route or "attunement"
    data.route = route
    local steps = route == "attunement" and G.routes[faction] or G.routes[route]
    for index, spec in ipairs(steps) do
        local ids = type(spec[1]) == "table" and spec[1] or {spec[1]}
        local id, state, reason, name = ids[1], "unknown"
        for _, candidate in ipairs(ids) do
            local candidateName = Q.db.QueryQuestSingle(candidate, "name")
            local candidateState, candidateReason
            if candidateName then candidateState, candidateReason = Q.PlannerStatus(candidate) end
            candidateState = candidateState or "unknown"
            if not name or rank[candidateState] > rank[state] then
                id, state, reason, name = candidate, candidateState, candidateReason, candidateName
            end
            tick()
        end
        local row = {id = id, name = name or spec[2], title = spec[2], status = state, reason = reason,
            pickupText = spec[3], turninText = spec[4], note = spec[5], intro = spec.intro,
            minimum = name and Q.db.QueryQuestSingle(id, "requiredLevel") or nil,
            level = name and Q.db.QueryQuestSingle(id, "questLevel") or nil,
            locations = name and locations(id, "startedBy", "Pickup", tick) or {},
            turnins = name and locations(id, "finishedBy", "Turn in", tick) or {}}
        if name and Q.Rewards then row.xp = Q.Rewards.Read(id).xp end -- Cached/static reads only.
        data.rows[index] = row
        if state == "completed" then data.completed = data.completed + 1
        else
            data.remaining = data.remaining + 1
            if row.xp ~= nil then data.xp = data.xp + row.xp; data.xpKnown = data.xpKnown + 1 end
        end
        tick()
    end
    data.finished = route == "attunement" and data.rows[#data.rows].status == "completed"
    local beyondIntro = false
    for index = 2, #data.rows do
        local status = data.rows[index].status
        if status == "completed" or status == "active" or status == "ready" then beyondIntro = true end
    end
    -- Prefer work already in the log, then an available pickup. Earlier missing
    -- completion flags are not invented just because a later step is underway.
    if not data.finished then
        for _, status in ipairs({"ready", "active", "available", "future", "unknown"}) do
            for index, row in ipairs(data.rows) do
                if row.status == status and not (row.intro and beyondIntro) then data.nextStep = index; break end
            end
            if data.nextStep then break end
        end
    end
    return data
end

function G.PickupRoute(level, tick)
    local main = G.Query(level, "attunement", tick)
    if not main.faction or main.message then return main end
    local data = {kind = "guide", route = "pickup", faction = main.faction, level = level, rows = {},
        completed = 0, xp = 0, xpKnown = 0, remaining = 0, finished = main.finished}
    local groups, byKey = {}, {}
    local early = main.faction == "Horde" and not main.finished
    for index = 3, #main.rows do
        local status = main.rows[index].status
        if status == "active" or status == "ready" or status == "completed" then early = false end
    end
    local command = main.rows[2]
    if command and (command.status == "ready" or command.status == "completed") then early = false end
    local function add(row, optional)
        local status = row.status
        if status ~= "available" and status ~= "active" and status ~= "ready" then return end
        if row.intro and main.nextStep ~= 1 then return end
        if optional and not early and status == "available" then return end
        local text, action, priority
        if status == "ready" then text, action, priority = row.turninText, "Turn in", 0
        elseif status == "available" then
            text, action, priority = row.pickupText, "Pick up", 10
            if early then
                local area = row.locations[1] and row.locations[1].area
                priority = area == 3 and 10 or area == 46 and 20 or 30
            end
        else text, action, priority = "Quests already in your log", "Continue", 40 end
        if optional and not early then priority = priority + 60 end
        local key = text
        local group = byKey[key]
        if not group then
            group = {text = action .. ": " .. text, priority = priority, order = #groups + 1, rows = {}, actions = {}}
            groups[#groups + 1], byKey[key] = group, group
        end
        group.actions[action] = true
        group.priority = math.min(group.priority, priority)
        if group.actions['Turn in'] and group.actions['Pick up'] then group.text = "Turn in / Pick up: " .. text end
        row.optional = optional
        group.rows[#group.rows + 1] = row
    end
    if not main.finished then for _, row in ipairs(main.rows) do add(row, false) end end
    if main.faction == "Horde" then
        for _, row in ipairs(G.Query(level, "lbrs", tick).rows) do add(row, true) end
    end
    table.sort(groups, function(a,b) return a.priority == b.priority and a.order < b.order or a.priority < b.priority end)
    for index, group in ipairs(groups) do
        -- Hand-ins at a shared stop precede pickups there.
        local ordered = {}
        for _, status in ipairs({"ready", "available", "active"}) do
            for _, row in ipairs(group.rows) do if row.status == status then ordered[#ordered + 1] = row end end
        end
        for _, row in ipairs(ordered) do
            row.stop, row.stopText = index, group.text
            data.rows[#data.rows + 1] = row
            data.remaining = data.remaining + 1
            if row.xp ~= nil then data.xp = data.xp + row.xp; data.xpKnown = data.xpKnown + 1 end
        end
    end
    data.nextStep = #data.rows > 0 and 1 or nil
    data.message = "Efficient pickup order for your current attunement stage. Ready hand-ins come first; quests at the same giver are batched. Picked-up quests stay marked and need no repeat pickup."
    if early then data.message = data.message .. "\nBefore LBRS: collect Kargath pickups, then both Kibler quests at Flame Crest, then enter LBRS. Bijou's follow-ups unlock inside." end
    if #data.rows == 0 then
        data.message = main.finished and "Attunement quest complete. Check your bags for the Drakefire Amulet."
            or "No available pickups or active quests are known right now. Open Attunement for the full path and level/prerequisite requirements."
    end
    data.message = data.message .. "\nThis route groups required handoffs and nearby pickups; flight paths, hearthstone cooldown and your current position are not modeled."
    return data
end
