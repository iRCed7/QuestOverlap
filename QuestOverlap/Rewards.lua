local _, Q = ...
local R = {values = {}}
Q.Rewards = R
local frame = CreateFrame("Frame")
local attempted, watched, queue, cursor, changed = {}, {}, {}, 1, nil
local xpModule

local function number(value)
    if Q.Public(value) and type(value) == "number" and value == value and math.abs(value) < math.huge then return value end
end

local function rewardItem(fn, kind, index, id)
    if type(fn) ~= "function" then return nil end
    -- Forever takes the quest ID explicitly. Never fall back to the selected
    -- quest's rewards, and never select/change the player's quest log.
    local ok, name, _, count, _, _, itemID = pcall(fn, index, id)
    if not ok then return nil end
    itemID, count = number(itemID), number(count)
    if not Q.Public(name) or type(name) ~= "string" then name = nil end
    local link = Q.Call(GetQuestLogItemLink, kind, index, id)
    if type(link) == "string" then
        itemID = itemID or tonumber(link:match("item:(%d+)"))
        name = name or link:match("%[(.-)%]")
    end
    if not name and itemID then name = "Item " .. itemID end
    if not name then return nil end
    return {name = name, count = count, id = itemID}
end

function R.Read(id, refresh)
    if not refresh and R.values[id] then return R.values[id] end
    local result = {items = {}, choices = {}, reputation = {}}
    xpModule = xpModule or (QuestieLoader and Q.Call(QuestieLoader.ImportModule, QuestieLoader, "QuestXP"))
    -- QuestXP returns zero for absent data: check coverage before displaying it.
    local xpEntry = xpModule and xpModule.db and xpModule.db[id]
    if type(xpEntry) == "table" then
        if number(xpEntry[1]) and xpEntry[1] > 0 and number(xpEntry[2]) and xpEntry[2] > 0 then
            result.xp = number(Q.Call(xpModule.GetQuestLogRewardXP, xpModule, id, false))
        elseif xpEntry[2] == 0 then result.xp = 0 end
    end
    for _, pair in ipairs(Q.db.QueryQuestSingle(id, "reputationReward") or {}) do
        local value = number(pair[2])
        if value then
            local name = Q.reputation and Q.Call(Q.reputation.GetFactionName, pair[1])
            result.reputation[#result.reputation + 1] = {name = name or ("Faction " .. pair[1]), value = value}
        end
    end
    -- HaveQuestData may itself prompt client caching on Forever. Keep even
    -- those reads in the finite queue/event path, not the initial list render.
    result.cached = refresh and Q.Call(HaveQuestData, id) == true or false
    if result.cached then
        result.money = number(Q.Call(GetQuestLogRewardMoney, id))
        for _, spec in ipairs({
            {kind = "reward", count = GetNumQuestLogRewards, info = GetQuestLogRewardInfo, target = "items"},
            {kind = "choice", count = GetNumQuestLogChoices, info = GetQuestLogChoiceInfo, target = "choices"},
        }) do
            local count = number(Q.Call(spec.count, id))
            if count and count >= 0 and count == math.floor(count) and count <= 40 then
                result[spec.target .. "Known"] = true
                for index = 1, count do
                    local item = rewardItem(spec.info, spec.kind, index, id)
                    if item then result[spec.target][#result[spec.target] + 1] = item
                    else result[spec.target .. "Known"] = false end
                end
            end
        end
    end
    R.values[id] = result
    return result
end

function R.Stop()
    frame:SetScript("OnUpdate", nil)
    frame:UnregisterEvent("QUEST_DATA_LOAD_RESULT")
    watched, queue, cursor, changed = {}, {}, 1, nil
end

function R.Invalidate()
    R.Stop()
    R.values, attempted = {}, {}
end

local function request(id)
    if Q.Call(InCombatLockdown) then return end
    local before = R.values[id]
    local value = R.Read(id, true)
    if value.cached then
        if before and not before.cached and changed then changed() end
        return
    end
    if attempted[id] then return end
    attempted[id] = true
    if C_QuestLog and type(C_QuestLog.RequestLoadQuestByID) == "function" then
        pcall(C_QuestLog.RequestLoadQuestByID, id)
    end
end

function R.Retry(id)
    if not watched[id] then return end
    attempted[id] = nil
    R.Read(id, true)
    request(id)
    if changed then changed() end
end

function R.Watch(rows, callback)
    R.Stop()
    changed = callback
    for _, row in ipairs(rows) do watched[row.id] = true; queue[#queue + 1] = row.id end
    frame:RegisterEvent("QUEST_DATA_LOAD_RESULT")
    frame:SetScript("OnUpdate", function()
        if Q.Call(InCombatLockdown) then frame:SetScript("OnUpdate", nil); return end
        local started = debugprofilestop()
        -- Only this explicitly opened chain; at most two quest-data requests
        -- per frame, no retries/timers/polling once the finite queue is sent.
        for _ = 1, 2 do
            local id = queue[cursor]
            if not id then frame:SetScript("OnUpdate", nil); return end
            cursor = cursor + 1
            request(id)
            if debugprofilestop() - started >= 1.5 then return end
        end
    end)
end

frame:SetScript("OnEvent", function(_, _, id, success)
    if not Q.Public(id) or not Q.Public(success) then return end
    if watched[id] then
        if success then R.Read(id, true) end
        if changed then changed() end
    end
end)
