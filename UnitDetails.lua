-- SPDX-License-Identifier: MIT
-- Presentation only. Secure buttons retain ownership of selection and menus.
local _, private = ...
local host = BazPlates
local D = {}
private.UnitDetails = D
local function plain(v) return not (issecretvalue and issecretvalue(v)) end

local function Offline(unit)
    if not UnitIsConnected then return false end
    local connected = UnitIsConnected(unit)
    return plain(connected) and connected == false
end

function D.Status(unit)
    if Offline(unit) then return "Offline" end
    if UnitIsGhost then
        local ghost = UnitIsGhost(unit)
        if plain(ghost) and ghost then return "Ghost" end
    end
    local dead = UnitIsDeadOrGhost(unit)
    if plain(dead) and dead then return "Dead" end
end

function D.Values(label, mode, current, maximum, unit, power)
    if mode == "off" then label:SetText(""); return end
    if mode == "percent" then
        local percent
        if plain(current) and plain(maximum) and type(current) == "number" and type(maximum) == "number" then
            if maximum <= 0 then label:SetText(""); return end
            percent = current * 100 / maximum
        elseif unit and CurveConstants and CurveConstants.ScaleTo100 then
            local curve = CurveConstants.ScaleTo100
            if power and UnitPowerPercent then
                percent = UnitPowerPercent(unit, nil, false, curve)
            elseif not power and UnitHealthPercent then
                percent = UnitHealthPercent(unit, true, curve)
            end
        end
        if not plain(percent) or percent ~= nil then
            label:SetFormattedText("%.0f%%", percent)
            return
        end
        mode = "current"
    end
    if mode == "current" then label:SetFormattedText("%.0f", current)
    else label:SetFormattedText("%.0f / %.0f", current, maximum) end
end

function D.Tooltip(button, unit, enabled)
    if not GameTooltip then return end
    if enabled and unit and UnitExists(unit) and GameTooltip.SetUnit then
        GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
        GameTooltip:SetUnit(unit)
        GameTooltip:Show()
    elseif GameTooltip.IsOwned and GameTooltip:IsOwned(button) then
        GameTooltip:Hide()
    end
end

-- One shared range check for the active group, never one OnUpdate per member.
local tracked, elapsed = {}, 0
local ticker = CreateFrame("Frame")
local function CheckRange(button, unit)
    local inside, checked = UnitInRange(unit)
    local faded = plain(inside) and plain(checked) and checked and inside == false
    local alpha = faded and host:Get(button.detailPrefix .. "RangeAlpha") or 1
    if button.rangeAlpha ~= alpha then
        button.rangeAlpha = alpha
        button:SetAlpha(alpha)
    end
end
local function Tick(_, dt)
    elapsed = elapsed + dt
    if elapsed < .25 then return end
    elapsed = 0
    for button, unit in pairs(tracked) do CheckRange(button, unit) end
end
local function StopRange(button)
    if tracked[button] then
        tracked[button] = nil
        if not next(tracked) then ticker:SetScript("OnUpdate", nil) end
        button:SetAlpha(1)
        button.rangeAlpha = nil
    end
end

-- Local overrides follow the person, never a recyclable party/raid slot.
-- Deliberately session-only. The normal game menu owns shared assignments.
local marks, members = {}, {}
-- First three preview slots match the party preview. The raid shows all eight.
local sampleMarks = { 8, 3, 6, 1, 2, 4, 5, 7 }
local readyIcons = {
    ready = "UI-LFG-ReadyMark-Raid",
    waiting = "UI-LFG-PendingMark-Raid",
    notready = "UI-LFG-DeclineMark-Raid",
}
local checking, finished, checkID = false, false, 0
local function Identity(unit)
    if not plain(unit) or not unit or not UnitGUID or not UnitExists(unit) then return end
    local player = UnitIsPlayer(unit)
    if not plain(player) or not player then return end
    local guid = UnitGUID(unit)
    if plain(guid) then return guid end
end

local function RefreshGroup()
    for button, unit in pairs(members) do
        if button:IsVisible() and UnitExists(unit) then D.Refresh(button, unit) end
    end
end

local function Mark(guid, role)
    if not guid then host:Print("Select a player to mark."); return end
    marks[guid] = role
    RefreshGroup()
    host:Print(role == "TANK" and "Personal tank mark set." or role == "HEALER"
        and "Personal healer mark set." or "Personal mark cleared. Using the game role.")
end
host:AddCommand("tank", "mark the selected player as your tank", function() Mark(Identity("target"), "TANK") end)
host:AddCommand("healer", "mark the selected player as your healer", function() Mark(Identity("target"), "HEALER") end)
host:AddCommand("unmark", "restore the selected player's game role", function() Mark(Identity("target")) end)

local function RoleMenu(_, root, context)
    local guid = Identity(context and context.unit)
    if not guid then return end
    local menu = root:CreateButton("BazPlates role (only me)")
    local function Choose(label, role)
        menu:CreateRadio(label, function() return marks[guid] == role end, function() Mark(guid, role) end)
    end
    Choose("Use game role", nil)
    Choose("Tank", "TANK")
    Choose("Healer", "HEALER")
end

host:OnInitialize(function()
    if Menu and Menu.ModifyMenu then
        for _, key in ipairs({"SELF", "PLAYER", "PARTY", "RAID_PLAYER", "RAID"}) do
            Menu.ModifyMenu("MENU_UNIT_" .. key, RoleMenu)
        end
    end
    local events = CreateFrame("Frame")
    for _, event in ipairs({"PLAYER_ROLES_ASSIGNED", "ROLE_CHANGED_INFORM", "PARTY_LEADER_CHANGED", "GROUP_ROSTER_UPDATE"}) do
        events:RegisterEvent(event)
    end
    events:RegisterEvent("INCOMING_RESURRECT_CHANGED")
    events:RegisterEvent("READY_CHECK")
    events:RegisterEvent("READY_CHECK_CONFIRM")
    events:RegisterEvent("READY_CHECK_FINISHED")
    events:SetScript("OnEvent", function(_, event)
        if event == "READY_CHECK" then
            checking, finished, checkID = true, false, checkID + 1
        elseif event == "READY_CHECK_FINISHED" then
            checking, finished = false, true
            local id = checkID
            C_Timer.After(5, function()
                if checkID ~= id then return end
                finished = false
                RefreshGroup()
            end)
        end
        RefreshGroup()
    end)
end)

local function Role(unit)
    local guid = Identity(unit)
    if guid and marks[guid] then return marks[guid] end
    if UnitGroupRolesAssigned then
        local role = UnitGroupRolesAssigned(unit)
        if plain(role) then return role end
    end
end

local function Flag(api, unit)
    if not api then return false end
    local value = api(unit)
    return plain(value) and value == true
end

local function Icon(button, texture)
    local icon = button.health:CreateTexture(nil, "OVERLAY")
    if texture then icon:SetTexture(texture) end
    icon:Hide()
    return icon
end

function D.Clear(button)
    members[button] = nil
    button.readyState, button.readyID = nil, nil
    button.checkIcon:Hide()
    button.roleIcon:Hide()
    button.leaderIcon:Hide()
    button.disconnectIcon:Hide()
    D.Tooltip(button)
    StopRange(button)
    button.marker:Hide()
    if button.highlight then button.highlight:Hide() end
end

function D.Build(button, prefix, group)
    button.detailPrefix = prefix
    local row = button.health.row
    button.marker = Icon(button, "Interface\\TargetingFrame\\UI-RaidTargetingIcons")
    button.disconnectIcon = Icon(button, "Interface\\CharacterFrame\\Disconnect-Icon")
    button.leaderIcon = Icon(button)
    button.roleIcon = Icon(button)
    button.checkIcon = Icon(button)
    if group then
        local line = button.health:CreateTexture(nil, "OVERLAY")
        line:SetColorTexture(1, .82, .12, 1)
        line:SetPoint("TOPLEFT", row, "TOPLEFT")
        line:SetPoint("TOPRIGHT", row, "TOPRIGHT")
        line:SetHeight(2)
        line:Hide()
        button.highlight = line
    end
end

function D.Refresh(button, unit, sample)
    local prefix, bar = button.detailPrefix, button.health
    if not sample then members[button] = unit end
    local mark
    if host:Get(prefix .. "Markers") then
        if sample then
            mark = sampleMarks[sample]
        elseif GetRaidTargetIndex then mark = GetRaidTargetIndex(unit) end
    end
    if not plain(mark) or type(mark) ~= "number" or mark < 1 or mark > 8 then mark = nil end
    if mark then
        local x, y = (mark - 1) % 4, math.floor((mark - 1) / 4)
        button.marker:SetTexCoord(x/4, (x+1)/4, y/2, (y+1)/2)
    end
    local role, leader, assistant, offline
    if sample then
        if sample == 1 then role, leader = "TANK", true
        elseif sample == 2 then role = "HEALER"
        elseif sample == 4 then offline = true end
    else
        if host:Get(prefix .. "Roles") then role = Role(unit) end
        if host:Get(prefix .. "Leaders") then
            leader = Flag(UnitIsGroupLeader, unit)
            assistant = not leader and Flag(UnitIsGroupAssistant, unit)
        end
        offline = Offline(unit)
    end
    local showRole = host:Get(prefix .. "Roles") and (role == "TANK" or role == "HEALER")
    local showLeader = host:Get(prefix .. "Leaders") and (leader or assistant)
    if showRole then
        button.roleIcon:SetAtlas(role == "TANK" and "roleicon-tiny-tank" or "roleicon-tiny-healer")
    end
    if showLeader then
        button.leaderIcon:SetTexture(leader and "Interface\\GroupFrame\\UI-Group-LeaderIcon"
            or "Interface\\GroupFrame\\UI-Group-AssistantIcon")
    end

    local check
    if sample then
        if sample == 3 and host:Get(prefix .. "Ready") then check = readyIcons.ready end
    elseif host:Get(prefix .. "Resurrection") and Flag(UnitHasIncomingResurrection, unit) then
        check = "RaidFrame-Icon-Rez"
    elseif host:Get(prefix .. "Ready") and GetReadyCheckStatus then
        if checking then
            local state = GetReadyCheckStatus(unit)
            button.readyState = plain(state) and state or nil
            button.readyID = checkID
        elseif not finished or button.readyID ~= checkID then
            button.readyState = nil
        elseif button.readyState == "waiting" then
            button.readyState = "notready"
        end
        check = readyIcons[button.readyState]
    end
    if check then button.checkIcon:SetAtlas(check) end
    -- Reserve space on both sides. On compact raid bars keep the name legible.
    local left, right = 3, 3
    local width = button:GetWidth() - (button.portrait and button.portrait:GetWidth() + 8 or 4)
    local disconnect = offline and host:Get(prefix .. "Disconnect")
    if disconnect then check = nil end
    local count = (mark and 1 or 0) + (showRole and 1 or 0) + (showLeader and 1 or 0)
        + ((disconnect or check) and 1 or 0)
    local available = math.floor((width - 38) / math.max(count, 1)) - 2
    local size = math.min(host:Get(prefix .. "IconSize"), math.max(6, math.floor(bar.row:GetHeight() - 2)),
        math.max(8, available))
    local function Place(icon, visible, atRight)
        if not visible or width - left - right - size < 32 then icon:Hide(); return end
        icon:SetSize(size, size)
        icon:ClearAllPoints()
        if atRight then
            icon:SetPoint("RIGHT", bar.row, "RIGHT", -right, 0)
            right = right + size + 2
        else
            icon:SetPoint("LEFT", bar.row, "LEFT", left, 0)
            left = left + size + 2
        end
        icon:Show()
    end
    Place(button.marker, mark, false)
    Place(button.disconnectIcon, disconnect, true)
    Place(button.checkIcon, check, true)
    Place(button.roleIcon, showRole, false)
    Place(button.leaderIcon, showLeader, true)
    left, right = math.max(5, left), math.max(5, right)
    if button.markerInset ~= left or button.rightInset ~= right then
        button.markerInset, button.rightInset = left, right
        for _, label in ipairs({bar.label, button.memberName}) do
            label:ClearAllPoints()
            label:SetPoint("LEFT", bar.row, "LEFT", left, 0)
            label:SetPoint("RIGHT", bar.row, "RIGHT", -right, 0)
        end
    end
    if not button.highlight then return end
    local selected = sample == 2
    if not sample then selected = UnitIsUnit(unit, "target") end
    button.highlight:SetShown(host:Get(prefix .. "Highlight") and plain(selected) and selected or false)
    if not sample and not offline and UnitInRange and host:Get(prefix .. "Range") then
        if not next(tracked) then ticker:SetScript("OnUpdate", Tick) end
        tracked[button] = unit
        CheckRange(button, unit)
    else StopRange(button) end
end
