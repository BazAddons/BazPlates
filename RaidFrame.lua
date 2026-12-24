-- SPDX-License-Identifier: MIT
-- One secure header per actual raid subgroup. The game assigns raid tokens
-- to its five buttons, including on roster changes during combat.
local _, private = ...
local host, AfterCombat = BazPlates, private.BazHost.AfterCombat
local D = private.UnitDetails
local GROUPS, MEMBERS = 8, 5
local layouts = { balanced = 4, wide = 8, tall = 2, rows = 1 }
local live, preview
local function Get(key) return host:Get("raidUnit" .. key) end

local function Update(button, event)
    local health = button.health
    local current, maximum
    if button.sample then
        current, maximum = 480 + (button.sample * 173) % 521, 1000
    else
        if not button.token or not UnitExists(button.token) then
            D.Clear(button)
            health.label:SetText("")
            health:SetValue(0)
            return
        end
        current, maximum = UnitHealth(button.token), UnitHealthMax(button.token)
    end
    -- Live health may be secret. Only pass it to the native widgets.
    private.ColorUnitHealth(health, Get("ClassColor"), button.token, button.sample)
    health:SetMinMaxValues(0, maximum)
    health:SetValue(current)
    if event ~= "UNIT_HEALTH" and event ~= "UNIT_MAXHEALTH" then
        D.Refresh(button, button.token, button.sample)
        if button.hovered then D.Tooltip(button, button.token, Get("Tooltip")) end
    end
    local status = not button.sample and Get("Status") and D.Status(button.token)
    if status then
        if button.hovered then health.label:SetText(UnitName(button.token))
        else
            local name = UnitName(button.token)
            if not (issecretvalue and issecretvalue(name)) and not name then name = "" end
            health.label:SetFormattedText("%s - %s", status, name)
        end
    elseif button.hovered and Get("HealthHover") then
        D.Values(health.label, Get("Readout"), current, maximum, button.token)
    elseif button.sample then
        health.label:SetFormattedText("Member %d", button.sample)
    else
        health.label:SetText(UnitName(button.token))
    end
end

local unitEvents = { "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_NAME_UPDATE", "UNIT_CONNECTION" }
local function Bind(button, key, token)
    if key ~= "unit" then return end
    if button.token ~= token then
        D.Clear(button)
        button.token = token
        for _, event in ipairs(unitEvents) do
            button:UnregisterEvent(event)
            if token then button:RegisterUnitEvent(event, token) end
        end
    end
    Update(button)
end

local function StopDrag(grid)
    if not grid.moving then return end
    grid:StopMovingOrSizing()
    grid.moving = nil
    local point, _, relative, x, y = grid:GetPoint()
    host:Set("raidUnitPosition", {point, relative, x, y, grid:GetScale()})
end

local function NewMember(grid, header, group, slot)
    local button
    if grid.sample then
        button = CreateFrame("Button", nil, header)
        button.sample = (group - 1) * MEMBERS + slot
    else
        button = CreateFrame("Button", nil, header, "SecureUnitButtonTemplate")
        button:Hide()
        button:SetAttribute("type1", "target")
        button:SetAttribute("type2", "togglemenu")
        button:RegisterForClicks("AnyUp")
        button:HookScript("OnAttributeChanged", Bind)
        button:SetScript("OnEvent", Update)
        button:HookScript("OnShow", Update)
        button:HookScript("OnHide", function(self) self.hovered = false; D.Clear(self) end)
        header:SetAttribute("child" .. slot, button)
    end
    local inset = host.BazSkin.BorderThickness(1)
    button.border = host.BazSkin.CreateBorder(button, { chamfer = 3, fillAlpha = .92 })
    button.health = private.NewUnitHealthBar(button)
    D.Build(button, "raidUnit", true)
    button.health.row:SetPoint("TOPLEFT", button, "TOPLEFT", inset, -inset)
    button.health.row:SetPoint("TOPRIGHT", button, "TOPRIGHT", -inset, -inset)
    button:SetScript("OnEnter", function(self) self.hovered = true; Update(self) end)
    button:SetScript("OnLeave", function(self) self.hovered = false; D.Tooltip(self); Update(self) end)
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnDragStart", function()
        if InCombatLockdown() or grid.moving or not host.CanMoveWindow(Get("Locked")) then return end
        grid:StartMoving()
        grid.moving = true
    end)
    button:SetScript("OnDragStop", function() AfterCombat(grid.finishDrag) end)
    return button
end

local function Build(sample)
    local grid = CreateFrame("Frame", sample and "BazPlatesRaidTestGrid" or "BazPlatesRaidGrid", UIParent)
    grid:Hide()
    grid:SetClampedToScreen(true)
    grid.sample, grid.groups = sample, {}
    grid.finishDrag = function() StopDrag(grid) end
    for group = 1, GROUPS do
        local header
        if sample then
            header = CreateFrame("Frame", nil, grid)
        else
            header = CreateFrame("Frame", nil, grid, "SecureRaidGroupHeaderTemplate")
            header:Hide()
            header:SetAttribute("groupFilter", tostring(group))
            header:SetAttribute("sortMethod", "INDEX")
            header:SetAttribute("template", "SecureUnitButtonTemplate")
            header:SetAttribute("unitsPerColumn", MEMBERS)
            header:SetAttribute("maxColumns", 1)
        end
        grid.groups[group] = header
        header.members = {}
        for slot = 1, MEMBERS do header.members[slot] = NewMember(grid, header, group, slot) end
        -- Parenting to the first button hides the label for empty groups.
        local label = header.members[1]:CreateFontString(nil, "OVERLAY")
        label:SetPoint("BOTTOMLEFT", header.members[1], "TOPLEFT", 2, 3)
        label:SetTextColor(1, .82, 0)
        header.title = label
    end
    return grid
end

local function Layout(grid)
    grid.finishDrag()
    local layout, gap, between = Get("Layout"), Get("Gap"), Get("GroupGap")
    local horizontal, columns = layout == "rows", layouts[layout] or 4
    local w, h, scale = Get("Width"), Get("Height"), Get("Scale")
    local font, size = host:FontPath(Get("Font")) or STANDARD_TEXT_FONT, Get("TextSize")
    local titleHeight = Get("Headings") and size + 8 or 0
    local blockW = horizontal and MEMBERS * w + (MEMBERS - 1) * gap or w
    local blockH = titleHeight + (horizontal and h or MEMBERS * h + (MEMBERS - 1) * gap)
    local rows = GROUPS / columns
    grid:SetMovable(true)
    grid:SetScale(scale)
    grid:SetSize(columns * (blockW + between) - between, rows * (blockH + between) - between)
    grid:ClearAllPoints()
    local p = Get("Position")
    if p then
        local ratio = (p[5] or scale) / scale
        grid:SetPoint(p[1], UIParent, p[2], p[3] * ratio, p[4] * ratio)
    else
        grid:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 24 / scale, -140 / scale)
    end
    for i, header in ipairs(grid.groups) do
        header:Hide()
        header:ClearAllPoints()
        header:SetPoint("TOPLEFT", grid, "TOPLEFT", ((i-1) % columns) * (blockW + between),
            -titleHeight - math.floor((i-1) / columns) * (blockH + between))
        header:SetSize(blockW, blockH - titleHeight)
        header.title:SetShown(Get("Headings"))
        header.title:SetFont(font, size, "OUTLINE")
        header.title:SetFormattedText("Group %d", i)
        if not grid.sample then
            header:SetAttribute("point", horizontal and "LEFT" or "TOP")
            header:SetAttribute("xOffset", horizontal and gap or 0)
            header:SetAttribute("yOffset", horizontal and 0 or -gap)
        end
        for slot, button in ipairs(header.members) do
            button:ClearAllPoints()
            button:SetSize(w, h)
            private.SizeUnitBar(button.health, h - 2 * host.BazSkin.BorderThickness(1), font, size)
            if grid.sample then
                button:SetPoint("TOPLEFT", header, "TOPLEFT", horizontal and (slot-1) * (w+gap) or 0,
                    horizontal and 0 or -(slot-1) * (h+gap))
                button.hovered = false
            end
            Update(button)
        end
        header:Show()
    end
    grid:Show()
end

local nativeParent, gate
local function SyncNative()
    local native = CompactRaidFrameContainer
    if not native then return end
    if Get("Frame") and Get("HideDefault") then
        if nativeParent then return end
        nativeParent = native:GetParent()
        gate = gate or CreateFrame("Frame", nil, nativeParent, "SecureHandlerStateTemplate")
        gate:SetAllPoints(nativeParent)
        RegisterStateDriver(gate, "visibility", "[group:raid] hide; show")
        native:SetParent(gate)
    elseif nativeParent then
        if native:GetParent() == gate then native:SetParent(nativeParent) end
        UnregisterStateDriver(gate, "visibility")
        nativeParent = nil
    end
end

local function Apply()
    if Get("Frame") then
        live = live or Build(false)
        Layout(live)
    elseif live then
        live.finishDrag()
        live:Hide()
    end
    SyncNative()
    if host.raidTesting then Layout(preview) end
end

function host:SetRaidTest(enabled)
    if enabled and (InCombatLockdown() or IsInGroup()) then
        self:Print("Raid test mode is available while solo and out of combat.")
        return
    end
    self.raidTesting = enabled
    if enabled then
        if self.partyTesting then self:SetPartyTest(false) end
        preview = preview or Build(true)
        Layout(preview)
    elseif preview then
        preview.finishDrag()
        preview:Hide()
    end
    if self.RefreshVisibleOptions then self:RefreshVisibleOptions() end
end

host:OnInitialize(function()
    if not NineSliceUtil then return end
    AfterCombat(Apply)
    host:OnSettingChanged(function(key)
        if key == "*" or key:sub(1, 8) == "raidUnit" then AfterCombat(Apply) end
    end)
    local events = CreateFrame("Frame")
    events:RegisterEvent("PLAYER_TARGET_CHANGED")
    events:RegisterEvent("RAID_TARGET_UPDATE")
    events:RegisterEvent("GROUP_ROSTER_UPDATE")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("PLAYER_REGEN_DISABLED")
    events:SetScript("OnEvent", function(_, event)
        if host.raidTesting and (event == "PLAYER_REGEN_DISABLED" or IsInGroup()) then
            host:SetRaidTest(false)
        end
        if live and live:IsShown() and event ~= "PLAYER_REGEN_DISABLED" then
            for _, header in ipairs(live.groups) do
                for _, button in ipairs(header.members) do
                    if button.token and button:IsShown() then
                        if event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD" then Update(button)
                        else D.Refresh(button, button.token) end
                    end
                end
            end
        end
        if event == "PLAYER_TARGET_CHANGED" or event == "RAID_TARGET_UPDATE" then return end
        if live and live.moving then AfterCombat(live.finishDrag) end
        if event == "PLAYER_ENTERING_WORLD" then AfterCombat(SyncNative) end
    end)
end)
