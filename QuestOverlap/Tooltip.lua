local _, Q = ...
local frame = CreateFrame("Frame")
local ready, worker, hooked, warned = false, nil, false, false
local decorated = setmetatable({}, {__mode = "k"})
local rebuilding = false
local function plain(value) return tostring(value):gsub("|", "||") end

local function warn(message)
    if warned then return end
    warned = true
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cffffcc00QuestOverlap:|r " .. message) end
end

local function decorate(tooltip, data)
    if tooltip ~= GameTooltip or not ready then return end
    if tooltip.IsForbidden and tooltip:IsForbidden() then return end
    -- Same boundary as Questie's Forever tooltip adapter. Do not infer secret IDs.
    if Q.Call(IsInInstance) ~= false then return end
    if not Q.Public(data) or type(data) ~= "table" or not Q.Public(data.guid) then return end
    local guid = data.guid
    if type(guid) ~= "string" then return end
    local kind, npc = guid:match("^(%a+)%-[^-]+%-[^-]+%-[^-]+%-[^-]+%-(%d+)%-")
    if kind ~= "Creature" and kind ~= "Vehicle" then return end
    npc = tonumber(npc)
    if not npc then return end
    if decorated[tooltip] then return end
    local expanded = Q.Call(IsShiftKeyDown) == true
    local rows = Q.AvailableRows(npc, expanded)
    if #rows == 0 then return end
    decorated[tooltip] = {expanded = expanded, guid = guid}
    local counts = {quest = 0, repeatable = 0, loot = 0}
    for _, row in ipairs(rows) do counts[row.category] = counts[row.category] + 1 end
    tooltip:AddLine("QuestOverlap: " .. counts.quest .. (counts.quest == 1 and " one-time objective" or " one-time objectives")
        .. (expanded and "" or " (Shift)"), 1, 0.82, 0)
    local other = {}
    if counts.repeatable > 0 then other[#other + 1] = counts.repeatable .. " repeatable" end
    if counts.loot > 0 then other[#other + 1] = counts.loot .. " loot/item turn-ins" end
    if #other > 0 then tooltip:AddLine("  Also available: " .. table.concat(other, " / "), 0.65, 0.7, 0.8, true) end
    if not expanded then return end
    local titles = {quest = "One-time objectives", repeatable = "Repeatable quests", loot = "Other loot/item turn-ins"}
    local colors = {quest = {1, 0.82, 0}, repeatable = {0.6, 0.8, 1}, loot = {0.7, 0.7, 0.7}}
    local category
    for _, row in ipairs(rows) do
        local color = colors[row.category]
        if category ~= row.category then
            category = row.category
            tooltip:AddLine(titles[category] .. " (" .. counts[category] .. ")", color[1], color[2], color[3])
        end
        local level = row.level == -1 and "scales" or type(row.level) == "number" and row.level > 0 and row.level or "?"
        local minimum = type(row.minimum) == "number" and row.minimum > 0 and " (requires Lv " .. row.minimum .. ")" or ""
        local repeatLabel = row.repeatKind and " [" .. row.repeatKind .. "]" or ""
        tooltip:AddLine("[Lv " .. level .. "] " .. plain(row.name) .. minimum .. repeatLabel, color[1], color[2], color[3], true)
        if row.items then tooltip:AddLine("  Loot match: " .. plain(row.items), color[1], color[2], color[3], true) end
        if row.detail then tooltip:AddLine("  " .. plain(row.detail), color[1], color[2], color[3], true) end
    end
end

local function updateShift(key)
    if not Q.Public(key) or (key ~= "LSHIFT" and key ~= "RSHIFT") or rebuilding then return end
    local tip, state = GameTooltip, decorated[GameTooltip]
    if not state or Q.Call(tip.IsShown, tip) ~= true then return end
    if (tip.IsForbidden and tip:IsForbidden()) or Q.Call(IsInInstance) ~= false then return end
    if state.expanded == (Q.Call(IsShiftKeyDown) == true) then return end
    local data = Q.Call(tip.GetPrimaryTooltipData, tip)
    if type(data) ~= "table" or not Q.Public(data.guid) or data.guid ~= state.guid then return end
    -- Use Forever's own info-list rebuild so native and other addon lines are
    -- recreated normally. No direct line editing, unit selection or polling.
    rebuilding = true
    local ok, err = pcall(tip.RebuildFromTooltipInfo, tip)
    rebuilding = false
    if not ok then warn("Could not update Shift tooltip details: " .. tostring(err)) end
end

local function step()
    if Q.Call(InCombatLockdown) then frame:SetScript("OnUpdate", nil); return end
    local start = debugprofilestop()
    -- Short, finite startup work. Once built, no OnUpdate, timers or quest-log scans.
    for _ = 1, 1024 do
        local ok, err = coroutine.resume(worker)
        if not ok then
            worker = nil
            frame:SetScript("OnUpdate", nil)
            warn("Could not read Questie's database. Update Questie and QuestieDB, then /reload. " .. tostring(err))
            return
        end
        if coroutine.status(worker) == "dead" then
            worker, ready = nil, true
            Q.ready = true
            frame:SetScript("OnUpdate", nil)
            return
        end
        if debugprofilestop() - start >= 1.5 then return end
    end
end

local function initialize()
    if hooked then return end
    if not (Questie.IsForever and Questie.API and Questie.API.isReady) then return end
    local db = QuestieLoader:ImportModule("QuestieDB")
    local player = QuestieLoader:ImportModule("QuestiePlayer")
    if not (type(db.QuestPointers) == "table" and type(db.QueryQuestSingle) == "function"
        and type(db.QueryItemSingle) == "function" and type(db.GetQuest) == "function"
        and type(db.IsDoableVerbose) == "function" and type(db.DoableStates) == "table"
        and type(player.HasRequiredRace) == "function") then
        warn("This Questie version is unsupported. Install the current Forever builds of Questie and QuestieDB.")
        return
    end
    if not (TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall
        and Enum and Enum.TooltipDataType and GameTooltip.GetPrimaryTooltipData and GameTooltip.RebuildFromTooltipInfo) then
        warn("The Forever tooltip API is unavailable.")
        return
    end
    Q.Bind(db, player, QuestieLoader:ImportModule("QuestieCorrections"),
        QuestieLoader:ImportModule("QuestieQuestBlacklist"), QuestieLoader:ImportModule("TrackerUtils"))
    Q.compat = QuestieLoader:ImportModule("QuestieCompat")
    Q.reputation = QuestieLoader:ImportModule("QuestieReputation")
    Q.zoneDB = QuestieLoader:ImportModule("ZoneDB")
    Q.plannerReady = true -- Planner reads do not depend on the mob tooltip index.
    hooked = true
    GameTooltip:HookScript("OnTooltipCleared", function(tip) decorated[tip] = nil end)
    GameTooltip:HookScript("OnHide", function(tip) decorated[tip] = nil end)
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tooltip, data)
        local ok, err = pcall(decorate, tooltip, data)
        if not ok then warn("Tooltip lookup failed; /reload after updating Questie. " .. tostring(err)) end
    end)
    worker = coroutine.create(function()
        for id in pairs(db.QuestPointers) do
            Q.IndexQuest(id)
            coroutine.yield()
        end
    end)
    frame:SetScript("OnUpdate", step)
end

frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:RegisterEvent("MODIFIER_STATE_CHANGED")
frame:SetScript("OnEvent", function(_, event, key)
    if event == "MODIFIER_STATE_CHANGED" then updateShift(key); return end
    if event == "PLAYER_REGEN_ENABLED" then
        if worker then frame:SetScript("OnUpdate", step) end
        return
    end
    if not (Questie and QuestieLoader and Questie.API and Questie.API.RegisterOnReady) then
        warn("Enable the current Forever builds of Questie and QuestieDB, then /reload.")
        return
    end
    Questie.API.RegisterOnReady(initialize)
end)
