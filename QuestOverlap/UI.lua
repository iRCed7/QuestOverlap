local _, Q = ...
local P = Q.Planner
local R = Q.Rewards
local U -- The panel and its list rows are created only when first opened.
local WIDTH, HEIGHT, CONTENT_WIDTH = 570, 500, 508
local request, chooseZone, showChoices, showPickup, showChain
local statusTimer, statesPending, scheduleStatusRefresh, forceStatus, logSignature
local rewardUpdateTimer
local function stopRewards()
    if rewardUpdateTimer then rewardUpdateTimer:Cancel(); rewardUpdateTimer = nil end
    R.Stop()
    if U and U.loadGold then U.loadGold:SetEnabled(true); U.loadGold:SetText("Load rewards") end
end
local function plain(value) return (tostring(value or ""):gsub("|", "||")) end
local function singleLine(value) return (plain(value):gsub("[\r\n]+", " ")) end
local statusColors = {active = "ff33ff33", ready = "ff33ff33", available = "ffffff00", future = "ffaaaaaa", completed = "ff888888", unknown = "ffaaaaaa"}
local filterOptions = {{"remaining", "Not completed"}, {"all", "All"},
    {"active", "Active"}, {"available", "Available"}, {"future", "Locked"}}

local function preferences()
    QuestOverlapCharDB = type(QuestOverlapCharDB) == "table" and QuestOverlapCharDB or {}
    return QuestOverlapCharDB
end

local function saveView()
    if not U then return end
    local saved = preferences()
    saved.command = U.command == "chain" and "zone" or U.command
    saved.argument = U.command == "chain" and tostring(U.returnZone) or U.argument
    saved.zoneMode = U.command == "chain" and "pickups" or U.zoneMode
    saved.filter, saved.search = U.filter, U.search:GetText()
    saved.bestSort = U.bestSort
end

local function savePosition()
    if not U then return end
    local x, y = Q.Call(U.frame.GetCenter, U.frame)
    local cx, cy = Q.Call(UIParent.GetCenter, UIParent)
    if type(x) == "number" and type(y) == "number" and type(cx) == "number" and type(cy) == "number" then
        local dx, dy = x - cx, y - cy
        if dx == dx and dy == dy and math.abs(dx) < 100000 and math.abs(dy) < 100000 then
            preferences().position = {x = dx, y = dy}
        end
    end
end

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
                    if self.guide then
                        showPickup({id = self.guide.id, locations = mouseButton == "RightButton" and self.guide.turnins or self.guide.locations}, true)
                    elseif mouseButton == "RightButton" and self.chain then showChain(self.chain)
                    elseif self.rewardID then R.Retry(self.rewardID)
                    elseif self.group then
                        U.expandedGroups[self.group] = not U.expandedGroups[self.group]
                        showChoices()
                    elseif self.zone then chooseZone(self.zone)
                    elseif self.pickup then showPickup(self.pickup) end
                end)
                row:SetScript("OnEnter", function(self)
                    if self.tip then
                        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                        for _, line in ipairs(self.tip) do GameTooltip:AddLine(line, 1, 1, 1, true) end
                        GameTooltip:Show()
                    end
                end)
                row:SetScript("OnLeave", function() GameTooltip:Hide() end)
                U.rows[used] = row
            end
            row.zone = item.zone
            row.group = item.group
            row.pickup = item.pickup
            row.chain, row.rewardID = item.chain, item.rewardID
            row.guide = item.guide
            row.tip = item.tip
            row:EnableMouse(item.tip ~= nil or item.guide ~= nil or item.group ~= nil or item.zone ~= nil or item.pickup ~= nil or item.chain ~= nil or item.rewardID ~= nil)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", U.content, "TOPLEFT", 0, -item.offset)
            row:SetHeight(item.height)
            row.text:SetWordWrap(not item.compact)
            row.text:SetText(item.text)
            row:Show()
        end
    end
    for i = used + 1, #U.rows do
        U.rows[i]:Hide(); U.rows[i].zone = nil; U.rows[i].pickup = nil
        U.rows[i].group = nil
        U.rows[i].chain, U.rows[i].rewardID = nil, nil
        U.rows[i].guide = nil
    end
end

local function showItems(items)
    local offset = 0
    for _, item in ipairs(items) do
        U.measure:SetWordWrap(not item.compact)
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
    U.filterButton:SetShown(shown)
    for _, option in ipairs(filterOptions) do
        if option[1] == U.filter then U.filterButton:SetText("Status: " .. option[2] .. "  v") end
    end
    -- Chain names can need two lines; zone pages keep the shorter header.
    local chain = U.command == "chain"
    U.heading:SetHeight(chain and 36 or 22)
    U.description:ClearAllPoints()
    U.description:SetPoint("TOPLEFT", 18, chain and -142 or -128)
    U.scroll:ClearAllPoints()
    U.scroll:SetPoint("TOPLEFT", 18, chain and -176 or -158)
    U.scroll:SetHeight(HEIGHT - (chain and 222 or 204))
end

local function showResult(data)
    U.data = data
    saveView()
    U.zoneQuests:SetShown(data.kind == "zone")
    U.pickups:SetShown(data.kind == "zone")
    U.clearPin:SetShown(data.kind == "guide" or data.kind == "zone" and U.zoneMode == "pickups")
    U.clearPin:ClearAllPoints()
    U.clearPin:SetPoint("TOPLEFT", data.kind == "guide" and 420 or 310, -70)
    U.guideMenu:SetShown(data.kind == "guide")
    U.nextStep:SetShown(data.kind == "guide")
    U.back:SetShown(data.kind == "chain")
    U.loadGold:SetShown(data.kind == "next")
    for mode, control in pairs(U.sortButtons) do
        control:SetShown(data.kind == "next")
        control:SetEnabled(mode ~= U.bestSort)
    end
    showFilters(data.kind == "zone" and U.zoneMode == "quests")
    local items = {}
    if data.kind == "zones" then showChoices(); return end
    if data.kind == "next" then
        U.heading:SetText("Best zones for level " .. data.level)
        U.description:SetText("Quests reachable at your level. XP includes estimated objective kills.")
        local progress = R.PlayerProgress()
        if progress and progress.level ~= data.level then progress = nil end
        for i, entry in ipairs(R.Rank(data.rows, U.bestSort, data.level)) do
            local row = entry.row
            local plan, total = row.rewardPlan, entry.total
            local range = plan and plan.levelLow and (plan.levelLow .. "~" .. plan.levelHigh) or "?"
            local available, active, count = plan and plan.starts or row.available, plan and plan.active or row.active, plan and #plan.ids or row.total
            local xp = (total.xpKnown > 0 or total.count == 0 or (total.killXP or 0) > 0) and ("~" .. total.xp) or "?"
            local gold = (total.moneyKnown > 0 or total.count == 0) and
                ((total.moneyKnown < total.count and "~" or "") .. string.format("%.2f", total.money / 10000)) or "?"
            local projection = R.Project(total, progress)
            local after = projection and ("~Level " .. projection.level .. (projection.capped and " (cap)" or " (" .. projection.percent .. "%)")) or "Level ?"
            items[#items + 1] = {key = "zone:" .. row.zone, zone = row.zone,
                text = "|cffffcc00" .. (i == 1 and "|TInterface\\GossipFrame\\AvailableQuestIcon:14|t " or "") .. plain(row.name)
                    .. "|r  |cff66bbff[" .. range .. "]|r\nQuests: Available: |cff33ff33" .. available .. "|r  Total: |cffffcc00" .. count
                    .. "|r  In your log: |cff66bbff" .. active .. "|r"
                    .. "\n|TInterface\\Icons\\XP_Icon:16|t |cffbb88ff" .. xp
                    .. "|r    |TInterface\\MoneyFrame\\UI-GoldIcon:16|t |cffffcc00" .. gold
                    .. "|r    |cff66bbff" .. after .. "|r",
                tip = {plain(row.name), "Quest levels: " .. range .. " (included quests; scaling quests use your level)",
                    "Quest XP: " .. (total.questXP or total.xp) .. " (" .. total.xpKnown .. "/" .. total.count .. " known)",
                    "Estimated kills: " .. (total.kills or 0) .. " / XP: " .. (total.killXP or 0),
                    "Gold: " .. total.money .. " copper (" .. total.moneyKnown .. "/" .. total.count .. " known)",
                    "~ = estimate or partial data. ? = unavailable. Load rewards checks missing client data.",
                    "Same-stage objectives share kills; later chain stages need fresh kills. Solo, unrested normal mobs; no kill bonuses.",
                    (total.killUnknown or 0) .. " objectives lack usable counts, mob data or drop rates and add no kill XP.",
                    "Current-level quests and reachable follow-ups only, including your log. Rewards and kill rates stay at your current level."}}
        end
        U.status:SetText("Hover a zone for the breakdown. Click to see its quests.")
        if #items == 0 then items[1] = {text = "No eligible zone quests within three levels of your character."} end
    elseif data.kind == "guide" then
        local routeNames = {pickup = "Pickup route", attunement = "Attunement", lbrs = "LBRS extras", winterfall = "Winterfall"}
        U.guideMenu:SetText("Route: " .. (routeNames[data.route] or "Attunement") .. "  v")
        U.nextStep:SetEnabled(data.nextStep ~= nil)
        U.heading:SetText("Onyxia guide - " .. (data.faction or "loading"))
        U.description:SetText(data.route == "pickup" and "Available pickups and active work, grouped into stops. Status updates automatically."
            or data.completed .. "/" .. #data.rows .. " steps recorded complete. Full pickup and turn-in path below.")
        local summary = data.message or (data.finished and "Attunement quest complete. Check that your Drakefire Amulet is in your bags."
            or data.nextStep and ("Next: step " .. data.nextStep .. " - " .. data.rows[data.nextStep].name)
            or "All steps in this route are recorded complete.")
        summary = summary .. "\nRemaining quest XP estimate: " .. (data.xpKnown > 0 and ("~" .. data.xp) or data.remaining == 0 and "0" or "?")
            .. " (" .. data.xpKnown .. "/" .. data.remaining .. (data.route == "pickup" and " known)." or " known; includes locked steps).")
        if data.route == "lbrs" then
            summary = summary .. "\nOptional Horde quest bundle: Kargath -> Flame Crest -> LBRS -> outside hand-ins. Collect the first four quests before entry; finish Bijou's inside handoff before leaving."
        elseif data.route == "winterfall" then
            summary = summary .. "\nOptional quests to pick up before grinding. Use your actual XP bar and measured kill rate to plan the remaining leveling time."
        elseif data.route ~= "pickup" then
            summary = summary .. (data.faction == "Horde" and "\nPlan for LBRS and three UBRS visits, with hand-ins between them. The first three skull quests can be done together."
                or "\nPlan for BRD hand-ins and a return visit, the Stormwind event, then UBRS. All six True Masters handoffs are listed separately.")
        end
        summary = summary .. "\nXP uses current-level cached estimates, without bonuses or dungeon kill XP. Availability is predicted; confirm at the giver."
        local overview = summary:match("[^\n]+") or "Onyxia guide"
        items[#items + 1] = {compact = true, text = singleLine(overview)
            .. "\n|TInterface\\Icons\\XP_Icon:14|t |cffbb88ff"
            .. (data.xpKnown > 0 and ("~" .. data.xp) or data.remaining == 0 and "0" or "?")
            .. "|r remaining  |  " .. data.xpKnown .. "/" .. data.remaining .. " known  |  Hover for route notes",
            tip = {plain(summary)}}
        local labels = {completed = "[Done] Completed", ready = "[Picked up] Ready to turn in", active = "[Picked up] Active - in your log",
            available = "Available - confirm at giver", future = "Locked", unknown = "Status unavailable - check quest log/giver"}
        local shortLabels = {completed = "Completed", ready = "Ready to turn in", active = "In your log",
            available = "Available", future = "Locked", unknown = "Check status"}
        local lastStop
        for index, row in ipairs(data.rows) do
            if row.stop and row.stop ~= lastStop then
                items[#items + 1] = {text = "|cffffcc00Stop " .. row.stop .. " - " .. plain(row.stopText) .. "|r"}
                lastStop = row.stop
            end
            local tip = {plain(row.name) .. " [" .. row.id .. "]",
                labels[row.status] .. (row.reason and row.reason ~= "" and (" - " .. plain(row.reason)) or ""),
                "Quest level " .. (row.level or "?") .. " | Requires level " .. (row.minimum or "?") .. " | XP: " .. (row.xp ~= nil and ("~" .. row.xp) or "?"),
                "Pick up: " .. plain(row.pickupText), "Turn in: " .. plain(row.turninText), plain(row.note)}
            if row.optional then tip[#tip + 1] = "Optional LBRS extra" end
            for _, pair in ipairs({{"Pickup", row.locations}, {"Turn-in", row.turnins}}) do
                local location = pair[2][1]
                tip[#tip + 1] = location and (pair[1] .. " pin: " .. plain(location.label) .. string.format(" (%.1f, %.1f)", location.x, location.y))
                    or (pair[1] .. " pin: coordinates unavailable")
            end
            tip[#tip + 1] = "Left-click: pickup map. Right-click: turn-in map. The guide stays open."
            tip[#tip + 1] = "Pins show a known location, not a live NPC position."
            local icon = row.status == "completed" and "Interface\\RaidFrame\\ReadyCheck-Ready"
                or row.status == "available" and "Interface\\GossipFrame\\AvailableQuestIcon" or "Interface\\Icons\\INV_Misc_Book_09"
            local handIn = row.status == "ready" or row.status == "active" or row.status == "completed"
            local text = "|T" .. icon .. ":14|t |c" .. statusColors[row.status] .. index .. ". [" .. (row.level or "?") .. "] " .. singleLine(row.name) .. "|r"
                .. "\n|TInterface\\Icons\\XP_Icon:14|t |cffbb88ff" .. (row.xp ~= nil and ("~" .. row.xp) or "?") .. "|r  |  |c" .. statusColors[row.status]
                .. shortLabels[row.status] .. "|r  |  " .. (handIn and "Turn in: " or "Pick up: ") .. singleLine(handIn and row.turninText or row.pickupText)
            items[#items + 1] = {key = "guide:" .. row.id, compact = true, text = text, guide = row, tip = tip}
        end
        U.status:SetText("Hover: directions. Left-click: pickup map. Right-click: turn-in map.")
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
            items[#items + 1] = {key = "quest:" .. row.id, text = table.concat(lines, "\n"), rewardID = row.id}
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
                items[#items + 1] = {key = "quest:" .. row.id, text = table.concat(lines, "\n")}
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
        U.description:SetText("Click a quest for its pickup map. Right-click for chain details.")
        for _, row in ipairs(data.rows) do
            local record = P.records[row.id]
            local level = record.level == -1 and "scales" or type(record.level) == "number" and record.level > 0 and record.level or "?"
            local location = row.locations and row.locations[1]
            local source = location and location.label or row.pickups[1] or "Pickup unknown"
            local coordinates = location and type(location.x) == "number" and type(location.y) == "number"
                and string.format(" (%.1f, %.1f)", location.x, location.y) or ""
            local chain = row.route.hops > 0 or #(P.following and P.following[row.id] or {}) > 0
                or #(P.previous and P.previous[row.id] or {}) > 0
            local reward = R.Read(row.id)
            local xp = reward.xp ~= nil and ("~" .. reward.xp) or "?"
            local lines = {"|cffffff00[" .. level .. "] " .. plain(record.name) .. "|r  "
                    .. (chain and "|cff66bbffChain|r" or "|cffaaaaaaSingle|r"),
                "|cffdddddd" .. plain(source) .. coordinates .. "|r" .. (not location and " |cffaaaaaa(no pin)|r" or ""),
                "|TInterface\\Icons\\XP_Icon:14|t |cffbb88ff" .. xp .. "|r"}
            local tip = {plain(record.name), "XP is for this pickup quest only, estimated at your current level.",
                location and "Click: pickup map. Click again after reopening to cycle known locations." or "Pickup coordinates are unavailable; no map pin can be placed.",
                "Right-click: full chain, requirements and rewards."}
            for index = 1, math.min(5, #row.pickups) do tip[#tip + 1] = plain(row.pickups[index]) end
            if #row.pickups > 5 then tip[#tip + 1] = "+" .. (#row.pickups - 5) .. " more known pickup sources." end
            items[#items + 1] = {key = "quest:" .. row.id, text = table.concat(lines, "\n"),
                pickup = location and row or nil, chain = row.id, tip = tip}
        end
        U.status:SetText(#data.rows .. " pickups. XP is per quest; hover for other sources.")
        if #items == 0 then items[1] = {text = "No known eligible outside pickups.\nLocked, completed, already accepted, and unknown-location quests are omitted."} end
    end
    showItems(items)
end

local function updateResult(data)
    -- Capture at delivery time: the player may have scrolled during the query.
    local scroll, anchor, within = U.scroll:GetVerticalScroll()
    for _, item in ipairs(U.items) do
        if item.offset + item.height > scroll then
            anchor, within = item.key, scroll - item.offset; break
        end
    end
    showResult(data)
    if anchor then
        for _, item in ipairs(U.items) do
            if item.key == anchor then scroll = item.offset + math.min(within, item.height - 1); break end
        end
    end
    U.scroll:SetVerticalScroll(math.max(0, math.min(scroll, math.max(0, U.content:GetHeight() - U.scroll:GetHeight()))))
end

local function watchRewards(data, serial)
    R.Watch(data.rows, function()
        if serial == U.serial and U.frame:IsShown() and U.data.kind == "chain" and U.data.id == data.id then
            updateResult(U.data)
        end
    end)
end

local function loadGold()
    if not U.data or U.data.kind ~= "next" then return end
    if Q.Call(InCombatLockdown) then U.status:SetText("Load rewards after combat."); return end
    stopRewards()
    local data, serial, rows, seen = U.data, U.serial, {}, {}
    for _, zone in ipairs(data.rows) do
        for _, id in ipairs(zone.rewardPlan and zone.rewardPlan.ids or {}) do
            if not seen[id] then seen[id] = true; rows[#rows + 1] = {id = id} end
        end
    end
    if #rows == 0 then return end
    U.loadGold:SetEnabled(false); U.loadGold:SetText("Loading...")
    local sent = false
    R.Watch(rows, function(done)
        if not U.frame:IsShown() or U.serial ~= serial or U.data ~= data then return end
        sent = sent or done
        if rewardUpdateTimer then return end
        rewardUpdateTimer = C_Timer.NewTimer(0.25, function()
            rewardUpdateTimer = nil
            if not U.frame:IsShown() or U.serial ~= serial or U.data ~= data then return end
            updateResult(data)
            if sent then U.loadGold:SetEnabled(true); U.loadGold:SetText("Load rewards") end
            U.status:SetText("Hover a zone for the breakdown. ~ estimated/partial; ? unavailable.")
        end)
    end, true)
end

showChoices = function()
    if not P.names then return end
    local areas = P.FindZones(U.search:GetText())
    local items = {}
    local searching = U.search:GetText():find("%S") ~= nil
    if searching then
        for _, area in ipairs(areas) do
            items[#items + 1] = {zone = area, text = "|cffffcc00" .. plain(P.names[area]) .. "|r"}
        end
    else
        local groups = {}
        for _, area in ipairs(areas) do
            local group = P.zoneGroups and P.zoneGroups[area] or 99
            groups[group] = groups[group] or {}
            groups[group][#groups[group] + 1] = area
        end
        local order = {}; for group in pairs(groups) do order[#order + 1] = group end
        table.sort(order)
        for _, group in ipairs(order) do
            local expanded = U.expandedGroups[group]
            items[#items + 1] = {group = group, text = "|cffffcc00" .. (expanded and "[-] " or "[+] ")
                .. plain(P.groupNames and P.groupNames[group] or "Other zones") .. "|r  |cffaaaaaa(" .. #groups[group] .. ")|r"}
            if expanded then
                for _, area in ipairs(groups[group]) do
                    items[#items + 1] = {zone = area, text = "    " .. plain(P.names[area])}
                end
            end
        end
    end
    U.heading:SetText("Choose a destination")
    U.description:SetText("Expand a continent or search all zones. Click a zone to see its quests.")
    U.status:SetText(#areas .. " zones" .. (searching and " matching search" or " grouped by continent"))
    if #items == 0 then items[1] = {text = "No matching zone. Try a shorter name, such as Riverglades or STV."} end
    showItems(items)
end

local function busy(value)
    U.busy = value
    U.refresh:SetEnabled(not value)
end

request = function(command, argument)
    if statusTimer then statusTimer:Cancel(); statusTimer = nil end
    stopRewards()
    U.autoBusy = nil
    if not statesPending then logSignature = Q.QuestLogSignature() end
    U.levelRefreshPending = nil
    U.serial = U.serial + 1
    local serial = U.serial
    U.command, U.argument = command, argument
    saveView()
    U.search:ClearFocus()
    busy(true)
    U.search:SetShown(command == "zones")
    U.searchLabel:SetShown(command == "zones")
    U.zoneQuests:Hide()
    U.pickups:Hide()
    U.clearPin:Hide()
    U.back:SetShown(command == "chain")
    U.guideMenu:Hide()
    U.nextStep:Hide()
    U.loadGold:Hide()
    for _, control in pairs(U.sortButtons) do control:Hide() end
    showFilters(false)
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
            if Q.Call(InCombatLockdown) and P.Cached(command, argument) ~= data then
                U.levelRefreshPending = true
                U.status:SetText("Showing cached results. Quest status will refresh after combat.")
            end
        end
    end, U, true)
    if statesPending then scheduleStatusRefresh() end
end

showChain = function(id)
    U.returnZone = U.data.zone
    request("chain", tostring(id))
end

showPickup = function(row, keepOpen)
    if not row.locations or #row.locations == 0 then
        U.status:SetText("No known coordinates for this handoff. Hover the quest for directions."); return
    end
    local key = row.locations[1].purpose and (row.id .. ":" .. row.locations[1].purpose) or row.id
    local index = (U.mapSelection[key] or 0) % #row.locations + 1
    local ok, err = P.ShowPickup(row.id, row.locations[index])
    if ok then
        U.mapSelection[key] = index
        U.clearPin:SetEnabled(true)
        GameTooltip:Hide()
        if keepOpen then U.frame:Show()
        else U.frame:Hide() end -- Outside pickups retain their map/reopen behavior.
    else U.status:SetText(plain(err)) end
end

chooseZone = function(area)
    U.zoneMode = "quests"
    request("zone", tostring(area))
end

local function createPanel()
    local saved = preferences()
    local frame = CreateFrame("Frame", "QuestOverlapPanel", UIParent, "BasicFrameTemplateWithInset")
    frame:Hide()
    frame:SetSize(WIDTH, HEIGHT)
    local position = saved.position
    if type(position) == "table" and type(position.x) == "number" and type(position.y) == "number"
        and position.x == position.x and position.y == position.y and math.abs(position.x) < 100000 and math.abs(position.y) < 100000 then
        frame:SetPoint("CENTER", UIParent, "CENTER", position.x, position.y)
    else frame:SetPoint("CENTER") end
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame.TitleText:SetText("QuestOverlap")
    table.insert(UISpecialFrames, "QuestOverlapPanel")
    U = {frame = frame, rows = {}, items = {}, serial = 0, command = "next", zoneMode = "quests",
        filter = "remaining", expandedGroups = {}, mapSelection = {}, sortButtons = {}, bestSort = "quests"}
    if saved.bestSort == "xp" or saved.bestSort == "money" then U.bestSort = saved.bestSort end
    if saved.command == "zone" and type(saved.argument) == "string" and tonumber(saved.argument) then
        U.command, U.argument = "zone", saved.argument
    elseif saved.command == "zones" then U.command = "zones"
    elseif saved.command == "onyxia" then
        U.command = "onyxia"
        U.argument = saved.argument == "lbrs" and "lbrs" or saved.argument == "winterfall" and "winterfall" or saved.argument == "pickup" and "pickup" or "attunement"
    end
    U.zoneMode = saved.zoneMode == "pickups" and "pickups" or "quests"
    for _, option in ipairs(filterOptions) do if option[1] == saved.filter then U.filter = saved.filter end end
    -- Keep dragging off buttons and list entries.
    local drag = CreateFrame("Frame", nil, frame)
    drag:SetPoint("TOPLEFT", 6, -2)
    drag:SetPoint("TOPRIGHT", -30, -2)
    drag:SetHeight(24)
    drag:EnableMouse(true)
    drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart", function() frame:StartMoving() end)
    drag:SetScript("OnDragStop", function() frame:StopMovingOrSizing(); savePosition() end)
    U.best = button(frame, "Best zones", 16, -35, 125, function() request("next") end)
    U.choose = button(frame, "Choose zone", 149, -35, 125, function() request("zones") end)
    U.onyxia = button(frame, "Onyxia guide", 282, -35, 169, function() request("onyxia", "pickup") end)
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
    U.guideMenu = button(frame, "Route: Attunement  v", 16, -70, 255, function(self)
        MenuUtil.CreateContextMenu(self, function(_, root)
            for _, option in ipairs({{"pickup", "Pickup route"}, {"attunement", "Attunement"}, {"lbrs", "LBRS extras"}, {"winterfall", "Winterfall"}}) do
                local route = option[1]
                if route ~= "lbrs" or U.data.faction == "Horde" then
                    root:CreateRadio(option[2], function() return U.data.route == route end, function() request("onyxia", route) end)
                end
            end
        end)
    end)
    U.nextStep = button(frame, "Next step", 282, -70, 130, function()
        local nextRow = U.data.rows[U.data.nextStep]
        for _, item in ipairs(U.items) do
            if nextRow and item.key == "guide:" .. nextRow.id then
                U.scroll:SetVerticalScroll(math.min(item.offset, math.max(0, U.content:GetHeight() - U.scroll:GetHeight())))
                return
            end
        end
    end)
    U.loadGold = button(frame, "Load rewards", 16, -70, 120, loadGold)
    U.loadGold:Hide()
    for _, option in ipairs({{"quests", "Quests", 149, 75}, {"xp", "XP", 230, 55}, {"money", "Gold", 291, 60}}) do
        local mode = option[1]
        U.sortButtons[mode] = button(frame, option[2], option[3], -70, option[4], function()
            U.bestSort = mode
            showResult(U.data) -- Cached totals only; no planner or reward requests.
        end)
        U.sortButtons[mode]:Hide()
    end
    U.filterButton = button(frame, "Status: Not completed  v", 310, -70, 240, function(self)
        MenuUtil.CreateContextMenu(self, function(_, root)
            for _, option in ipairs(filterOptions) do
                local key = option[1]
                root:CreateRadio(option[2], function() return U.filter == key end, function()
                    U.filter = key
                    showResult(U.data) -- Filter the cached page; no planner request.
                end)
            end
        end)
    end)
    U.searchLabel = label(frame, "Search", 18, -76, 55, "GameFontNormal")
    U.search = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    U.search:SetSize(WIDTH - 102, 24)
    U.search:SetPoint("TOPLEFT", 76, -70)
    U.search:SetAutoFocus(false)
    U.search:SetMaxLetters(80)
    U.search:SetText(type(saved.search) == "string" and saved.search:sub(1,80) or "")
    U.search:SetScript("OnTextChanged", function(_, userInput)
        if userInput then saveView(); if U.command == "zones" and not U.busy then showChoices() end end
    end)
    U.search:SetScript("OnEscapePressed", function(self) self:ClearFocus(); frame:Hide() end)
    U.search:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        if U.command == "zones" and not U.busy and P.names then
            local matches = P.FindZones(self:GetText())
            if #matches == 1 then chooseZone(matches[1]) end
        end
    end)
    U.heading = label(frame, "", 18, -102, WIDTH - 36, "GameFontNormalLarge")
    U.heading:SetHeight(22)
    U.heading:SetJustifyV("TOP")
    U.description = label(frame, "", 18, -128, WIDTH - 36, "GameFontHighlightSmall")
    U.description:SetHeight(26)
    U.description:SetJustifyV("TOP")
    -- Forever's ScrollFrameTemplate installs its MinimalScrollBar and wheel
    -- handlers through ScrollUtil. Keep those handlers and hook our renderer.
    U.scroll = CreateFrame("ScrollFrame", nil, frame, "ScrollFrameTemplate")
    U.scroll:SetPoint("TOPLEFT", 18, -158)
    U.scroll:SetSize(CONTENT_WIDTH, HEIGHT - 204)
    U.content = CreateFrame("Frame", nil, U.scroll)
    U.content:SetSize(CONTENT_WIDTH, HEIGHT - 204)
    U.scroll:SetScrollChild(U.content)
    U.scroll:HookScript("OnVerticalScroll", renderVisible)
    U.measure = label(frame, "", 0, 0, CONTENT_WIDTH - 12)
    U.measure:SetSpacing(3)
    U.measure:Hide()
    U.status = label(frame, "", 18, -(HEIGHT - 30), WIDTH - 36, "GameFontHighlightSmall")
    U.status:SetHeight(26)
    U.status:SetJustifyV("TOP")
    frame:SetScript("OnHide", function()
        GameTooltip:Hide()
        if statusTimer then statusTimer:Cancel(); statusTimer = nil end
        U.serial = U.serial + 1
        P.Cancel(U)
        U.autoBusy = nil
        stopRewards()
        busy(false)
        U.search:ClearFocus()
        frame:StopMovingOrSizing()
        saveView(); savePosition()
    end)
end

function Q.ToggleUI()
    if not U then createPanel() end
    if U.frame:IsShown() then U.frame:Hide(); return end
    U.frame:Show()
    if not U.data or P.Cached(U.command, U.argument) ~= U.data then request(U.command, U.argument)
    elseif U.data.kind == "chain" then watchRewards(U.data, U.serial)
    elseif U.data.kind == "next" then updateResult(U.data) end -- Fresh XP bar, same quest snapshot.
    if statesPending then scheduleStatusRefresh() end
end

function Q.OpenOnyxia(route)
    if not U then createPanel() end
    U.frame:Show()
    request("onyxia", route == "lbrs" and route or route == "winterfall" and route or route == "attunement" and route or "pickup")
end

-- Reuse the Forever Questie dependency's round minimap icon implementation.
-- It handles minimap shapes, dragging and tooltips; no extra libraries bundled.
local launcherEvents = CreateFrame("Frame")
launcherEvents:RegisterEvent("ADDON_LOADED")
launcherEvents:RegisterEvent("PLAYER_LEVEL_UP")
launcherEvents:RegisterEvent("PLAYER_REGEN_ENABLED")
launcherEvents:RegisterEvent("PLAYER_LOGOUT")
local questEvents = {QUEST_ACCEPTED = true, QUEST_REMOVED = true, QUEST_TURNED_IN = true,
    QUEST_LOG_UPDATE = true, QUEST_WATCH_UPDATE = true}
for event in pairs(questEvents) do launcherEvents:RegisterEvent(event) end
local function refreshStatuses()
    statusTimer = nil
    if not U or not U.frame:IsShown() or U.command == "zones" then return end
    if Q.Call(InCombatLockdown) then return end -- Pending flag resumes after combat.
    local signature = Q.QuestLogSignature()
    -- Restricted/transient log state must not replace a usable list with an
    -- incomplete one. Retain the hint for the next real event, without polling.
    if signature == nil then return end
    local changed = forceStatus or signature ~= logSignature
    logSignature = signature
    statesPending, forceStatus = nil, nil
    if not changed then return end
    P.MarkStatesDirty()
    if U.busy or U.autoBusy then return end -- Running worker retries only actual changes.
    if not U.data then request(U.command, U.argument); return end
    local serial = U.serial
    U.autoBusy = true
    -- Background status work leaves controls, text and reward requests alone.
    P.Request(U.command, U.argument or "", function(data, err)
        if serial ~= U.serial or not U.frame:IsShown() then return end
        U.autoBusy = nil
        if not data then
            if Q.Call(InCombatLockdown) then statesPending, forceStatus = true, true
            else U.status:SetText("Status update deferred. Use Refresh to retry.") end
            return
        end
        if data == U.data then return end
        local previous = U.data
        if previous.kind == "next" then stopRewards() end
        updateResult(data)
        if data.kind == "chain" then
            local sameIDs = #data.rows == #previous.rows
            if sameIDs then
                for i, row in ipairs(data.rows) do
                    if row.id ~= previous.rows[i].id then sameIDs = false; break end
                end
            end
            if not sameIDs then watchRewards(data, serial) end
        end
    end, U, true)
end
scheduleStatusRefresh = function()
    if U and U.frame:IsShown() and U.command ~= "zones" and not statusTimer then
        if not Q.Call(InCombatLockdown) then statusTimer = C_Timer.NewTimer(1.2, refreshStatuses) end
    end
end
launcherEvents:SetScript("OnEvent", function(self, event, addon)
    if questEvents[event] then
        statesPending = true
        if event == "QUEST_ACCEPTED" or event == "QUEST_REMOVED" or event == "QUEST_TURNED_IN" then
            forceStatus = true
            -- Wait after the last lifecycle event, as Questie's completion
            -- cache does. Routine log notifications cannot keep extending it.
            if statusTimer then statusTimer:Cancel(); statusTimer = nil end
        end
        scheduleStatusRefresh()
        return
    elseif event == "PLAYER_LOGOUT" then saveView(); savePosition(); return
    elseif event == "PLAYER_LEVEL_UP" then
        P.InvalidateCache(addon)
        if U and U.frame:IsShown() then
            if Q.Call(InCombatLockdown) then U.levelRefreshPending = true
            else request(U.command, U.argument) end
        end
        return
    elseif event == "PLAYER_REGEN_ENABLED" then
        if U and U.loadGold and U.loadGold:IsShown() then U.loadGold:SetEnabled(true); U.loadGold:SetText("Load rewards") end
        if U and U.levelRefreshPending then
            U.levelRefreshPending = nil
            if U.frame:IsShown() then request(U.command, U.argument) end
        end
        if statesPending then scheduleStatusRefresh() end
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
