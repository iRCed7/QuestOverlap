local _, Q = ...
local P = Q.Planner
local R = Q.Rewards
local U -- The panel and its list rows are created only when first opened.
local WIDTH, HEIGHT, CONTENT_WIDTH = 570, 500, 508
local request, chooseZone, showChoices, showPickup, showChain
local function plain(value) return tostring(value or ""):gsub("|", "||") end
local statusColors = {active = "ff33ff33", ready = "ff33ff33", available = "ffffff00", future = "ffaaaaaa", completed = "ff888888"}
local filterOptions = {{"remaining", "Not completed", 130}, {"all", "All", 55},
    {"active", "Active", 80}, {"available", "Available", 90}, {"future", "Locked", 75}}

local function label(parent, text, x, y, width, font)
    local widget = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
    widget:SetPoint("TOPLEFT", x, y)
    widget:SetWidth(width)
    widget:SetJustifyH("LEFT")
    widget:SetText(text)
    return widget
end

local function button(parent, text, x, y, width, callback)
    local widget = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    widget:SetSize(width, 25)
    widget:SetPoint("TOPLEFT", x, y)
    widget:SetText(text)
    widget:SetScript("OnClick", callback)
    return widget
end

local function questName(id)
    return plain(P.records[id] and P.records[id].name or ("Quest " .. id))
end

local function rewardLines(id, lines)
    local rewards = R.Read(id)
    lines[#lines + 1] = rewards.xp ~= nil and ("XP estimate at your level: " .. rewards.xp) or "XP: unknown"
    if rewards.money ~= nil then
        local amount = math.floor(math.abs(rewards.money))
        lines[#lines + 1] = (rewards.money < 0 and "Required payment: " or "Money: ")
            .. math.floor(amount / 10000) .. "g " .. math.floor(amount / 100) % 100 .. "s " .. amount % 100 .. "c"
    else lines[#lines + 1] = "Money: client data unavailable" end
    local rep = {}
    for _, entry in ipairs(rewards.reputation) do
        rep[#rep + 1] = (entry.value > 0 and "+" or "") .. entry.value .. " " .. plain(entry.name)
    end
    lines[#lines + 1] = #rep > 0 and "Base reputation: " .. table.concat(rep, "; ") or "Reputation: not listed in Questie"
    for _, spec in ipairs({{"items", "Guaranteed items"}, {"choices", "Choose one"}}) do
        local names = {}
        for _, item in ipairs(rewards[spec[1]]) do
            names[#names + 1] = plain(item.name) .. (item.count and item.count > 1 and " x" .. item.count or "")
        end
        local known = rewards[spec[1] .. "Known"]
        lines[#lines + 1] = spec[2] .. ": " .. (#names > 0 and table.concat(names, "; ")
            .. (not known and "; more details unavailable" or "") or known and "none listed by client" or "client data unavailable")
    end
end

-- A bounded pool renders only the visible portion of the list. There are no
-- OnUpdate handlers here, even while the window is open.
local function renderVisible()
    if not U or not U.items then return end
    local top = U.scroll:GetVerticalScroll()
    local bottom = top + U.scroll:GetHeight()
    local used = 0
    for _, item in ipairs(U.items) do
        if item.offset > bottom then break end
        if item.offset + item.height >= top then
            used = used + 1
            local row = U.rows[used]
            if not row then
                row = CreateFrame("Button", nil, U.content)
                row:SetWidth(CONTENT_WIDTH)
                row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
                row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
                row.text = label(row, "", 6, -6, CONTENT_WIDTH - 12)
                row.text:SetSpacing(3)
                row:SetScript("OnClick", function(self, mouseButton)
                    if mouseButton == "RightButton" and self.chain then showChain(self.chain)
                    elseif self.rewardID then R.Retry(self.rewardID)
                    elseif self.zone then chooseZone(self.zone)
                    elseif self.pickup then showPickup(self.pickup) end
                end)
                U.rows[used] = row
            end
            row.zone = item.zone
            row.pickup = item.pickup
            row.chain, row.rewardID = item.chain, item.rewardID
            row:EnableMouse(item.zone ~= nil or item.pickup ~= nil or item.chain ~= nil or item.rewardID ~= nil)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", U.content, "TOPLEFT", 0, -item.offset)
            row:SetHeight(item.height)
            row.text:SetText(item.text)
            row:Show()
        end
    end
    for i = used + 1, #U.rows do
        U.rows[i]:Hide(); U.rows[i].zone = nil; U.rows[i].pickup = nil
        U.rows[i].chain, U.rows[i].rewardID = nil, nil
    end
end

local function showItems(items)
    local offset = 0
    for _, item in ipairs(items) do
        U.measure:SetText(item.text)
        item.height = math.max(38, math.ceil(U.measure:GetStringHeight()) + 18)
        item.offset = offset
        offset = offset + item.height
    end
    U.items = items
    U.content:SetHeight(math.max(U.scroll:GetHeight(), offset))
    U.scroll:UpdateScrollChildRect()
    U.scroll:SetVerticalScroll(0)
    renderVisible()
end

local function showFilters(shown)
    for key, widget in pairs(U.filters) do
        widget:SetShown(shown)
        widget:SetEnabled(key ~= U.filter)
    end
    U.scroll:ClearAllPoints()
    U.scroll:SetPoint("TOPLEFT", 18, shown and -216 or -183)
    U.scroll:SetHeight(HEIGHT - (shown and 262 or 229))
end

local function showResult(data)
    U.data = data
    U.zoneQuests:SetShown(data.kind == "zone")
    U.pickups:SetShown(data.kind == "zone")
    U.clearPin:SetShown(data.kind == "zone" and U.zoneMode == "pickups")
    U.back:SetShown(data.kind == "chain")
    showFilters(data.kind == "zone" and U.zoneMode == "quests")
    local items = {}
    if data.kind == "zones" then showChoices(); return end
    if data.kind == "next" then
        U.heading:SetText("Best zones for level " .. data.level)
        U.description:SetText("Quest levels " .. math.max(1, data.level - 3) .. "-" .. (data.level + 3) .. ". Click a zone to check quests and acceptance requirements.")
        for i, row in ipairs(data.rows) do
            items[#items + 1] = {zone = row.zone, text = "|cffffcc00" .. (i == 1 and "Recommended: " or "") .. plain(row.name)
                .. "|r\n" .. row.total .. " quests  -  " .. row.available .. " available, " .. row.active .. " in your log"}
        end
        U.status:SetText(#items .. " zones. Saved at level " .. data.level .. "; updates on level-up or manual Refresh.")
        if #items == 0 then items[1] = {text = "No eligible zone quests within three levels of your character."} end
    elseif data.kind == "chain" then
        U.heading:SetText("Chain & rewards: " .. questName(data.id))
        U.description:SetText("Potential follow-ups, including branches. Extra prerequisites may apply. Click a step to retry missing client rewards.")
        for _, row in ipairs(data.rows) do
            local lines = {"|c" .. statusColors[row.status] .. questName(row.id) .. "|r  [" .. row.id .. "]",
                row.from and "Follows: " .. questName(row.from) or "Selected outside pickup",
                plain(P.LevelText(row.id)), plain(P.Acceptance(row.id, row.status, row.reason, data.level))}
            if row.zoneName then lines[#lines + 1] = "Zone: " .. plain(row.zoneName) end
            if row.optional then lines[#lines + 1] = "Optional breadcrumb / lead-in" end
            if row.exclusive then lines[#lines + 1] = "Has mutually exclusive alternatives; rewards cannot all be combined." end
            if row.raid then lines[#lines + 1] = "Raid quest" elseif row.dungeon then lines[#lines + 1] = "Dungeon quest" end
            local prerequisites = {}
            for _, pre in ipairs(row.prerequisites) do
                prerequisites[#prerequisites + 1] = questName(pre.id) .. (pre.exact and " (exact quest required)" or "")
            end
            if #prerequisites > 0 then lines[#lines + 1] = (row.requiresAny and "Requires one completed: " or "Requires all completed: ") .. table.concat(prerequisites, "; ") end
            if row.parentQuest and row.parentQuest > 0 then lines[#lines + 1] = "Requires active: " .. questName(row.parentQuest) end
            if row.enablingQuest and row.enablingQuest > 0 then lines[#lines + 1] = "Requires active or completed: " .. questName(row.enablingQuest) end
            rewardLines(row.id, lines)
            items[#items + 1] = {text = table.concat(lines, "\n"), rewardID = row.id}
        end
        U.status:SetText(#data.rows .. " known steps. Rewards are per quest, not a combined total across alternative branches.")
        if #items == 0 then items[1] = {text = "No eligible chain steps remain in the known database. Return to Outside pickups or Refresh."} end
    elseif U.zoneMode == "quests" then
        U.heading:SetText(plain(data.name) .. " - zone quests")
        local c = data.counts
        U.description:SetText(c.active .. " active / " .. c.available .. " available / " .. c.future .. " locked / " .. c.ready .. " ready / " .. c.completed .. " completed")
        for _, row in ipairs(data.quests) do
            if U.filter == "all" or U.filter == row.status
                or (U.filter == "remaining" and row.status ~= "completed")
                or (U.filter == "active" and row.status == "ready") then
                local color = statusColors[row.status]
                local lines = {"|c" .. color .. plain(P.records[row.id].name) .. "|r  |cffaaaaaa[" .. row.id .. "]|r",
                    plain(P.LevelText(row.id)),
                    "|c" .. color .. plain(P.Acceptance(row.id, row.status, row.reason, data.level)) .. "|r"}
                if row.status == "available" or row.status == "future" then
                    local giver = Q.Giver(row.id)
                    if giver then lines[#lines + 1] = plain(giver) end
                end
                lines[#lines + 1] = "|cffaaaaaaZone relevance: " .. plain(row.destination) .. "|r"
                items[#items + 1] = {text = table.concat(lines, "\n")}
            end
        end
        U.status:SetText("Saved at level " .. (data.level or "?") .. ". Showing " .. #items .. " of " .. #data.quests .. " quests. "
            .. (U.filter == "active" and "Active includes quests ready to turn in." or "Totals above include all statuses. All quest levels shown."))
        if #items == 0 then
            items[1] = {text = #data.quests == 0 and "No known relevant quests for your character in this zone."
                or "No quests match this filter. Select All to see every known quest in this zone."}
        end
    else
        U.heading:SetText("Before you go to " .. plain(data.name))
        U.description:SetText("Left-click: pickup map (click again to cycle). Right-click: Chain & rewards.")
        for _, row in ipairs(data.rows) do
            local route = row.route
            local lines = {"|cffffff00" .. plain(P.records[row.id].name) .. "|r  |cffaaaaaa[" .. row.id .. "]|r"}
            lines[#lines + 1] = plain(P.LevelText(row.id)) .. "\nAvailable at last refresh"
            for _, pickup in ipairs(row.pickups) do lines[#lines + 1] = "Pick up: " .. plain(pickup) end
            lines[#lines + 1] = "|cffaaaaaaLeads to: " .. plain(P.records[route.destination].name)
                .. " (" .. plain(route.reason) .. (route.hops > 0 and "; " .. route.hops .. " follow-up steps" or "; direct") .. ")|r"
            lines[#lines + 1] = plain(P.LevelText(route.destination))
            local mapped = row.locations and #row.locations > 0
            lines[#lines + 1] = mapped and "|cffffcc00Click to show pickup on map (" .. #row.locations .. " locations)|r"
                or "|cffaaaaaaPickup coordinates unknown|r"
            lines[#lines + 1] = "|cffffcc00Right-click: Chain & rewards|r"
            items[#items + 1] = {text = table.concat(lines, "\n"), pickup = mapped and row or nil, chain = row.id}
        end
        U.status:SetText(#items .. " outside pickups. Saved this session; updates on level-up or manual Refresh.")
        if #items == 0 then items[1] = {text = "No known eligible outside pickups.\nLocked, completed, already accepted, and unknown-location quests are omitted."} end
    end
    showItems(items)
end

local function watchRewards(data, serial)
    R.Watch(data.rows, function()
        if serial == U.serial and U.frame:IsShown() and U.data == data then
            local scroll = U.scroll:GetVerticalScroll()
            showResult(data)
            U.scroll:SetVerticalScroll(math.min(scroll, math.max(0, U.content:GetHeight() - U.scroll:GetHeight())))
        end
    end)
end

showChoices = function()
    if not P.names then return end
    local areas = P.FindZones(U.search:GetText())
    local items = {}
    for _, area in ipairs(areas) do
        items[#items + 1] = {zone = area, text = "|cffffcc00" .. plain(P.names[area]) .. "|r"}
    end
    U.heading:SetText("Choose a destination")
    U.description:SetText("Search for a zone, then click its name to see what to pick up before traveling.")
    U.status:SetText(#items .. " matching zones")
    if #items == 0 then items[1] = {text = "No matching zone. Try a shorter name, such as Riverglades or STV."} end
    showItems(items)
end

local function busy(value)
    U.busy = value
    U.refresh:SetEnabled(not value)
end

request = function(command, argument)
    R.Stop()
    U.levelRefreshPending = nil
    U.serial = U.serial + 1
    local serial = U.serial
    U.command, U.argument = command, argument
    U.search:ClearFocus()
    U.search:SetShown(command == "zones")
    U.searchLabel:SetShown(command == "zones")
    U.zoneQuests:Hide()
    U.pickups:Hide()
    U.clearPin:Hide()
    U.back:SetShown(command == "chain")
    showFilters(false)
    busy(true)
    U.heading:SetText(command == "next" and "Best zones" or command == "zones" and "Choose a destination" or "Outside pickups")
    U.description:SetText("Checking quests...")
    U.status:SetText("Working in short batches. Closing this window cancels the request.")
    showItems({})
    P.Request(command, argument or "", function(data, err)
        if serial ~= U.serial or not U.frame:IsShown() then return end
        busy(false)
        if not data then
            U.description:SetText("Unable to refresh right now.")
            U.status:SetText("Press Refresh to try again.")
            showItems({{text = plain(err)}})
        else
            showResult(data)
            if data.kind == "chain" then watchRewards(data, serial) end
        end
    end, U, true)
end

showChain = function(id)
    U.returnZone = U.data.zone
    request("chain", tostring(id))
end

showPickup = function(row)
    local index = (U.mapSelection[row.id] or 0) % #row.locations + 1
    local ok, err = P.ShowPickup(row.id, row.locations[index])
    if ok then
        U.mapSelection[row.id] = index
        U.clearPin:SetEnabled(true)
        U.frame:Hide() -- Reopening preserves this page and its scroll position.
    else U.status:SetText(plain(err)) end
end

chooseZone = function(area)
    U.zoneMode = "quests"
    request("zone", tostring(area))
end

local function createPanel()
    local frame = CreateFrame("Frame", "QuestOverlapPanel", UIParent, "BasicFrameTemplateWithInset")
    frame:Hide()
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame.TitleText:SetText("QuestOverlap")
    table.insert(UISpecialFrames, "QuestOverlapPanel")
    U = {frame = frame, rows = {}, items = {}, serial = 0, command = "next", zoneMode = "quests",
        filter = "remaining", filters = {}, mapSelection = {}}
    -- Keep dragging off buttons and list entries.
    local drag = CreateFrame("Frame", nil, frame)
    drag:SetPoint("TOPLEFT", 6, -2)
    drag:SetPoint("TOPRIGHT", -30, -2)
    drag:SetHeight(24)
    drag:EnableMouse(true)
    drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart", function() frame:StartMoving() end)
    drag:SetScript("OnDragStop", function() frame:StopMovingOrSizing() end)
    U.best = button(frame, "Best zones", 16, -35, 125, function() request("next") end)
    U.choose = button(frame, "Choose zone", 149, -35, 125, function() request("zones") end)
    U.refresh = button(frame, "Refresh", WIDTH - 111, -35, 95, function()
        P.InvalidateCache(); request(U.command, U.argument)
    end)
    U.zoneQuests = button(frame, "Zone quests", 16, -70, 125, function()
        U.zoneMode = "quests"; showResult(U.data)
    end)
    U.pickups = button(frame, "Outside pickups", 149, -70, 145, function()
        U.zoneMode = "pickups"; showResult(U.data)
    end)
    U.clearPin = button(frame, "Clear map pin", 310, -70, 130, function()
        local ok, err = P.ClearMapPin()
        if ok then U.clearPin:SetEnabled(false) else U.status:SetText(plain(err)) end
    end)
    U.clearPin:SetEnabled(false)
    U.back = button(frame, "Back to pickups", 16, -70, 150, function()
        U.zoneMode = "pickups"
        request("zone", tostring(U.returnZone))
    end)
    local filterX = 18
    for _, option in ipairs(filterOptions) do
        local key = option[1]
        U.filters[key] = button(frame, option[2], filterX, -183, option[3], function()
            U.filter = key
            showResult(U.data)
        end)
        filterX = filterX + option[3] + 6
    end
    U.searchLabel = label(frame, "Search", 18, -76, 55, "GameFontNormal")
    U.search = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    U.search:SetSize(WIDTH - 102, 24)
    U.search:SetPoint("TOPLEFT", 76, -70)
    U.search:SetAutoFocus(false)
    U.search:SetMaxLetters(80)
    U.search:SetScript("OnTextChanged", function(_, userInput)
        if userInput and U.command == "zones" and not U.busy then showChoices() end
    end)
    U.search:SetScript("OnEscapePressed", function(self) self:ClearFocus(); frame:Hide() end)
    U.search:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        if U.command == "zones" and not U.busy and P.names then
            local matches = P.FindZones(self:GetText())
            if #matches == 1 then chooseZone(matches[1]) end
        end
    end)
    U.heading = label(frame, "", 18, -103, WIDTH - 36, "GameFontNormalLarge")
    U.heading:SetHeight(36)
    U.heading:SetJustifyV("TOP")
    U.description = label(frame, "", 18, -143, WIDTH - 36, "GameFontHighlightSmall")
    U.description:SetHeight(32)
    U.description:SetJustifyV("TOP")
    -- Forever's ScrollFrameTemplate installs its MinimalScrollBar and wheel
    -- handlers through ScrollUtil. Keep those handlers and hook our renderer.
    U.scroll = CreateFrame("ScrollFrame", nil, frame, "ScrollFrameTemplate")
    U.scroll:SetPoint("TOPLEFT", 18, -183)
    U.scroll:SetSize(CONTENT_WIDTH, HEIGHT - 229)
    U.content = CreateFrame("Frame", nil, U.scroll)
    U.content:SetSize(CONTENT_WIDTH, HEIGHT - 229)
    U.scroll:SetScrollChild(U.content)
    U.scroll:HookScript("OnVerticalScroll", renderVisible)
    U.measure = label(frame, "", 0, 0, CONTENT_WIDTH - 12)
    U.measure:SetSpacing(3)
    U.measure:Hide()
    U.status = label(frame, "", 18, -(HEIGHT - 30), WIDTH - 36, "GameFontHighlightSmall")
    U.status:SetHeight(26)
    U.status:SetJustifyV("TOP")
    frame:SetScript("OnHide", function()
        U.serial = U.serial + 1
        P.Cancel(U)
        R.Stop()
        busy(false)
        U.search:ClearFocus()
        frame:StopMovingOrSizing()
    end)
end

function Q.ToggleUI()
    if not U then createPanel() end
    if U.frame:IsShown() then U.frame:Hide(); return end
    U.frame:Show()
    if not U.data or P.Cached(U.command, U.argument) ~= U.data then request(U.command, U.argument)
    elseif U.data.kind == "chain" then watchRewards(U.data, U.serial) end
end

-- Reuse the Forever Questie dependency's round minimap icon implementation.
-- It handles minimap shapes, dragging and tooltips; no extra libraries bundled.
local launcherEvents = CreateFrame("Frame")
launcherEvents:RegisterEvent("ADDON_LOADED")
launcherEvents:RegisterEvent("PLAYER_LEVEL_UP")
launcherEvents:RegisterEvent("PLAYER_REGEN_ENABLED")
launcherEvents:SetScript("OnEvent", function(self, event, addon)
    if event == "PLAYER_LEVEL_UP" then
        P.InvalidateCache(addon)
        if U and U.frame:IsShown() then
            if Q.Call(InCombatLockdown) then U.levelRefreshPending = true
            else request(U.command, U.argument) end
        end
        return
    elseif event == "PLAYER_REGEN_ENABLED" then
        if U and U.levelRefreshPending then
            U.levelRefreshPending = nil
            if U.frame:IsShown() then request(U.command, U.argument) end
        end
        return
    end
    if addon ~= "QuestOverlap" then return end
    self:UnregisterEvent("ADDON_LOADED")
    QuestOverlapDB = type(QuestOverlapDB) == "table" and QuestOverlapDB or {}
    QuestOverlapDB.minimap = type(QuestOverlapDB.minimap) == "table" and QuestOverlapDB.minimap or {minimapPos = 225}
    QuestOverlapDB.minimap.hide = false
    local broker = LibStub and LibStub("LibDataBroker-1.1", true)
    local icons = LibStub and LibStub("LibDBIcon-1.0", true)
    if not broker or not icons then
        DEFAULT_CHAT_FRAME:AddMessage("|cffffcc00QuestOverlap:|r Questie's minimap libraries are unavailable. Use /qo to open the panel.")
        return
    end
    local object = broker:NewDataObject("QuestOverlap", {
        type = "launcher", label = "QuestOverlap", icon = "Interface\\Icons\\INV_Misc_Book_09",
        OnClick = function() Q.ToggleUI() end,
        OnTooltipShow = function(tooltip)
            tooltip:AddLine("QuestOverlap", 1, 0.82, 0)
            tooltip:AddLine("Click to check zone quests and outside pickups.", 1, 1, 1)
            tooltip:AddLine("Drag to move around the minimap.", 1, 1, 1)
        end,
    })
    icons:Register("QuestOverlap", object, QuestOverlapDB.minimap)
end)
