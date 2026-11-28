local _, Q = ...
local frame = CreateFrame("Frame")
local ready, worker, hooked, warned = false, nil, false, false
local decorated = setmetatable({}, {__mode = "k"})
local colors = {active = {0.2, 1, 0.2}, available = {1, 0.82, 0}, future = {0.6, 0.6, 0.6}}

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
    local rows = Q.Rows(npc)
    if #rows == 0 then return end
    decorated[tooltip] = true
    tooltip:AddLine(" ")
    tooltip:AddLine("QuestOverlap", 1, 0.82, 0)
    for _, row in ipairs(rows) do
        local color = colors[row.status]
        local suffix
        if row.status == "active" then suffix = "Active"
        elseif row.status == "available" then suffix = "Available"
        else
            suffix = "Future - " .. (type(row.minimum) == "number" and row.minimum > 0 and "requires Lv " .. row.minimum or "required level unknown")
            if row.reason and row.reason ~= "" then suffix = suffix .. ", " .. row.reason end
        end
        local level = row.level == -1 and "scales" or type(row.level) == "number" and row.level > 0 and row.level or "?"
        tooltip:AddLine("[Lv " .. level .. "] " .. row.name .. " (" .. suffix .. ")", color[1], color[2], color[3], true)
        if row.detail then tooltip:AddLine("  " .. row.detail, color[1], color[2], color[3], true) end
    end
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
        and Enum and Enum.TooltipDataType and GameTooltip.GetPrimaryTooltipData) then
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
frame:SetScript("OnEvent", function(_, event)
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
