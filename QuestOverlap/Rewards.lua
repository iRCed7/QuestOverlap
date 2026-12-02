local _, Q = ...
local R = {values = {}}
Q.Rewards = R
local frame = CreateFrame("Frame")
local attempted, watched, queue, cursor, changed = {}, {}, {}, 1, nil
local xpModule
local moneyOnly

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

function R.Read(id, refresh, totalsOnly)
    if not refresh and R.values[id] then return R.values[id] end
    local result = {items = {}, choices = {}, reputation = {}}
    if totalsOnly and R.values[id] then
        local old = R.values[id]
        result.items, result.choices = old.items, old.choices
        result.itemsKnown, result.choicesKnown = old.itemsKnown, old.choicesKnown
    end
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
        for _, spec in ipairs(totalsOnly and {} or {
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

-- Cached-only aggregation is safe to use while rendering Best zones. Coverage
-- is explicit: missing values never masquerade as zero XP or zero gold.
function R.Total(ids)
    local total = {count = 0, xp = 0, xpKnown = 0, money = 0, moneyKnown = 0}
    local seen = {}
    for _, id in ipairs(ids or {}) do
        if not seen[id] then
            seen[id], total.count = true, total.count + 1
            local reward = R.values[id]
            if reward then
                if reward.xp ~= nil then total.xp = total.xp + reward.xp; total.xpKnown = total.xpKnown + 1 end
                if reward.money ~= nil then total.money = total.money + reward.money; total.moneyKnown = total.moneyKnown + 1 end
            end
        end
    end
    return total
end

-- Forever 1.60.1.71139 LevelExperience, independently extracted by Zephras:
-- https://zephras.com/forever/enUS/experience/ (checked 2026-12-02).
-- Validate against the live current-level requirement; never silently scale
-- an unknown server curve using a Classic assumption.
local levelXP = {
    400,900,1400,2100,2800,3600,4500,5400,6500,7600,8800,10100,11400,12900,
    14400,16000,17700,19400,21300,23200,25200,27300,29400,31700,34000,36400,
    38900,41400,44300,47400,50800,54500,58600,62800,67100,71600,76100,80800,
    85700,90700,95800,101000,106300,111800,117500,123200,129100,135100,141200,
    147500,153900,160400,167100,173900,180800,187900,195000,202300,209800,
}

function R.PlayerProgress()
    local level = number(Q.Call(UnitLevel, "player"))
    local cap = number(Q.Call(GetMaxPlayerLevel))
    if not level or level < 1 or level ~= math.floor(level) or not cap or cap < level
        or cap > 60 or cap ~= math.floor(cap) then return nil end
    if level == cap then return {level = level, cap = cap, xp = 0, xpMax = 0} end
    local xp, maximum = number(Q.Call(UnitXP, "player")), number(Q.Call(UnitXPMax, "player"))
    if not xp or not maximum or xp < 0 or maximum <= 0 or xp >= maximum then return nil end
    return {level = level, cap = cap, xp = xp, xpMax = maximum}
end

-- Use the displayed quest XP subtotal at today's rates. This is deliberately
-- not a quest-order simulation or a promise that level-locked steps unlock.
function R.Project(total, progress)
    if not progress then return nil end
    if progress.level == progress.cap then return {level = progress.cap, capped = true} end
    if total.count > 0 and total.xpKnown == 0 then return nil end
    local level, xp, maximum = progress.level, progress.xp + total.xp, progress.xpMax
    local matchesCurve = maximum == levelXP[level]
    while xp >= maximum do
        xp, level = xp - maximum, level + 1
        if level == progress.cap then return {level = level, capped = true, partial = total.xpKnown < total.count} end
        if not matchesCurve then return nil end
        maximum = levelXP[level]
        if not maximum then return nil end
    end
    return {level = level, percent = math.floor(100 * xp / maximum), partial = total.xpKnown < total.count}
end

-- Sort a separate display view; never mutate the cached session ranking.
function R.Rank(rows, mode)
    local ranked = {}
    for index, row in ipairs(rows) do
        ranked[#ranked + 1] = {row = row, index = index, total = R.Total(row.rewardPlan and row.rewardPlan.ids)}
    end
    if mode == "xp" or mode == "money" then
        table.sort(ranked, function(a, b)
            local ak = a.total[mode .. "Known"] > 0 or a.total.count == 0
            local bk = b.total[mode .. "Known"] > 0 or b.total.count == 0
            if ak ~= bk then return ak end -- Unknown is not zero, including for net losses.
            if ak and a.total[mode] ~= b.total[mode] then return a.total[mode] > b.total[mode] end
            return a.index < b.index
        end)
    end
    return ranked
end

function R.Stop()
    frame:SetScript("OnUpdate", nil)
    frame:UnregisterEvent("QUEST_DATA_LOAD_RESULT")
    watched, queue, cursor, changed = {}, {}, 1, nil
    moneyOnly = nil
end

function R.Invalidate()
    R.Stop()
    R.values, attempted = {}, {}
end

local function request(id)
    if Q.Call(InCombatLockdown) then return end
    local before = R.values[id]
    local value = R.Read(id, true, moneyOnly)
    if value.cached then
        if changed and (not before or not before.cached or before.money ~= value.money
            or before.itemsKnown ~= value.itemsKnown or before.choicesKnown ~= value.choicesKnown) then changed() end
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

function R.Watch(rows, callback, totalsOnly)
    R.Stop()
    moneyOnly = totalsOnly
    changed = callback
    for _, row in ipairs(rows) do
        if not watched[row.id] then
            watched[row.id] = true; queue[#queue + 1] = row.id
            if totalsOnly then attempted[row.id] = nil end -- Explicit Load gold may retry.
        end
    end
    frame:RegisterEvent("QUEST_DATA_LOAD_RESULT")
    frame:SetScript("OnUpdate", function()
        if Q.Call(InCombatLockdown) then frame:SetScript("OnUpdate", nil); return end
        local started = debugprofilestop()
        -- Only the explicit chain/Load gold action; at most two quest-data requests
        -- per frame, no retries/timers/polling once the finite queue is sent.
        for _ = 1, 2 do
            local id = queue[cursor]
            if not id then
                frame:SetScript("OnUpdate", nil)
                if moneyOnly and changed then changed(true) end
                return
            end
            cursor = cursor + 1
            request(id)
            if debugprofilestop() - started >= 1.5 then return end
        end
    end)
end

frame:SetScript("OnEvent", function(_, _, id, success)
    if not Q.Public(id) or not Q.Public(success) then return end
    if watched[id] then
        if success then R.Read(id, true, moneyOnly) end
        if changed then changed() end
    end
end)
