-- SPDX-License-Identifier: MIT
-- Player, target and party share the same unit button and frame art.
local _, private = ...
local host, AfterCombat = BazPlates, private.BazHost.AfterCombat
local INSET = 4
local BADGE_X, BADGE_Y = 12, 10
local REST_SIZE, REST_Y = 30, 7
local PLAYER_BAR = "UI-HUD-UnitFrame-Player-PortraitOn-Bar-"
local CAST_FILL = "ui-castingbar-filling-standard"
local CHANNEL_FILL = "ui-castingbar-filling-channel"

-- The C60 variants are already colored. Some builds resolve the game
-- variant through the unsuffixed atlas name, like the native player frame.
local function ForeverAtlas(name)
    local specific = name .. "-c60"
    return C_Texture.GetAtlasInfo(specific) and specific or name
end

local function SetFill(bar, name)
    if bar.fillName == name then return end
    bar:SetStatusBarTexture(ForeverAtlas(name))
    bar:SetStatusBarDesaturated(false)
    bar:SetStatusBarColor(1, 1, 1)
    bar.fillName = name
end

-- Anchor dividers to the visible rows. The Forever health atlas has 26
-- colored rows in 40, and the power fills have 16 in 20.
local function NewBar(parent, previous, fill, stretch)
    local row = CreateFrame("Frame", nil, parent)
    row:SetClipsChildren(true)
    if previous then
        row:SetPoint("TOPLEFT", previous.row, "BOTTOMLEFT")
        row:SetPoint("TOPRIGHT", previous.row, "BOTTOMRIGHT")
    end
    local bar = CreateFrame("StatusBar", nil, row)
    bar.row, bar.stretch = row, stretch
    bar:SetPoint("LEFT", row, "LEFT")
    bar:SetPoint("RIGHT", row, "RIGHT")
    SetFill(bar, fill)
    bar:EnableMouse(false)
    local label = bar:CreateFontString(nil, "OVERLAY")
    -- Keep text on the visible row, independent of the atlas padding.
    if label.SetSmoothScaling then label:SetSmoothScaling(false) end
    label:SetPoint("LEFT", row, "LEFT", 5, 0)
    label:SetPoint("RIGHT", row, "RIGHT", -5, 0)
    label:SetJustifyH("CENTER")
    label:SetWordWrap(false)
    bar.label = label
    return bar
end

local function SizeBar(bar, height, font, textSize)
    bar.row:SetHeight(height)
    bar:SetHeight(height * bar.stretch)
    local size = math.min(textSize, math.max(7, math.floor(height - 3)))
    if bar.face ~= font or bar.textSize ~= size then
        bar.label:SetFont(font, size, "OUTLINE")
        bar.face, bar.textSize = font, size
    end
end

function private.NewUnitHealthBar(parent)
    return NewBar(parent, nil, PLAYER_BAR .. "Health", 40/26)
end
private.SizeUnitBar = SizeBar

local sampleClasses = { "WARRIOR", "MAGE", "ROGUE", "PRIEST", "DRUID", "HUNTER", "WARLOCK", "PALADIN", "SHAMAN" }
function private.ColorUnitHealth(bar, enabled, unit, sampleIndex)
    local class
    if enabled then
        if sampleIndex then
            class = sampleClasses[(sampleIndex - 1) % #sampleClasses + 1]
        elseif unit and UnitIsPlayer(unit) then
            class = select(2, UnitClass(unit))
            if issecretvalue and issecretvalue(class) then class = nil end
        end
    end
    local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if bar.classTint == color then return end
    bar.classTint = color
    -- The native Forever fill is green. Only desaturate it for class tints.
    bar:SetStatusBarDesaturated(color ~= nil)
    if color then bar:SetStatusBarColor(color.r, color.g, color.b)
    else bar:SetStatusBarColor(1, 1, 1) end
end

local rotationCommands = {}
local liveParty, testParty, testLayouts = {}, {}, {}
local samples = {
    { "Alden",  940,  38, "Rage" },
    { "Mira",   715,  82, "Mana" },
    { "Rowan",  530,  61, "Energy" },
    { "Elara", 1000, 100, "Mana" },
}

-- Test buttons share the layout and saved dimensions, but never own a secure
-- unit, change visibility drivers, or replace the actual party buttons.
function host:SetPartyTest(enabled)
    if enabled and (InCombatLockdown() or IsInGroup()) then
        self:Print("Party test mode is available while solo and out of combat.")
        return
    end
    if enabled and self.raidTesting then self:SetRaidTest(false) end
    self.partyTesting = enabled
    for _, apply in ipairs(testLayouts) do apply() end
    if self.RefreshVisibleOptions then self:RefreshVisibleOptions() end
end

local function RegisterUnitFrame(unit, prefix, title, index, sample)
    local partyFrames = sample and testParty or liveParty
    local isTarget, isPlayer = unit == "target", unit == "player"
    local follower = index and index > 1
    local function Get(key) return host:Get(prefix .. key) end
    local frame
    local saving
    local hiddenDefault, hiddenParent

    -- Run only outside combat. Leave a frame hidden by the game or another
    -- addon alone. A final secure "show" clears the driver's statehidden flag.
    local function SyncDefaultFrame()
        local hide = Get("Frame") and Get("HideDefault")
        if index then
            -- Only the first slot owns the native party containers. Leave
            -- CompactRaidFrameContainer and its raid visibility alone.
            if follower then return end
            if hide then
                hiddenParent = hiddenParent or CreateFrame("Frame", nil, UIParent)
                hiddenParent:Hide()
                hiddenDefault = hiddenDefault or {}
                for _, container in pairs({ PartyFrame, CompactPartyFrame }) do
                    if not hiddenDefault[container] then
                        hiddenDefault[container] = container:GetParent()
                        container:SetParent(hiddenParent)
                    end
                end
            elseif hiddenDefault then
                for container, parent in pairs(hiddenDefault) do
                    if container:GetParent() == hiddenParent then container:SetParent(parent) end
                end
                hiddenDefault = nil
            end
            return
        end
        if isTarget then
            -- Blizzard shows and hides TargetFrame itself on target changes.
            -- Keep those updates intact while the replacement is enabled.
            if hide and TargetFrame and not hiddenDefault then
                hiddenParent = hiddenParent or CreateFrame("Frame", nil, UIParent)
                hiddenParent:Hide()
                hiddenDefault = TargetFrame:GetParent()
                TargetFrame:SetParent(hiddenParent)
            elseif not hide and hiddenDefault then
                TargetFrame:SetParent(hiddenDefault)
                hiddenDefault = nil
            end
            return
        end
        if hide then
            if not hiddenDefault and PlayerFrame and PlayerFrame:IsShown() then
                RegisterStateDriver(PlayerFrame, "visibility", "hide")
                hiddenDefault = PlayerFrame
            end
        elseif hiddenDefault then
            RegisterStateDriver(hiddenDefault, "visibility", "show")
            UnregisterStateDriver(hiddenDefault, "visibility")
            hiddenDefault = nil
        end
    end

    local function CenterPortrait(model)
        -- Turning around the model origin shifts the head toward the divider.
        -- Offset the view inside the same square viewport as it resizes.
        model:SetViewTranslation(frame.mirrored and model:GetWidth() * .38 or 0, 0)
    end

    local function Layout(self, width, height)
        if index == 1 and self.sizing and not InCombatLockdown() then
            for i = 2, #partyFrames do partyFrames[i]:SetSize(width, height) end
        end
        local side = height - INSET * 2
        self.portrait:SetSize(side, side)
        CenterPortrait(self.portrait)
        local health, power, cast = Get("HealthWeight"), Get("PowerWeight"), index and 0 or Get("CastWeight")
        local share = side / (health + power + cast)
        local font = host:FontPath(Get("Font")) or STANDARD_TEXT_FONT
        local size = Get("TextSize")
        SizeBar(self.health, health * share, font, size)
        SizeBar(self.power, power * share, font, size)
        if self.cast then SizeBar(self.cast, cast * share, font, size) end
        if self.memberName then self.memberName:SetFont(font, self.health.textSize, "OUTLINE") end
        if follower then return end
        -- Fit the visible strokes inside the bottom row while keeping the
        -- draggable area at least 20 units wide and tall.
        local grip = self.grip
        local scale = math.min(.65, ((index and power or cast) * share - 4) / 21)
        grip:SetScale(scale)
        grip:ClearAllPoints()
        local left = self.mirrored
        local corner = left and "BOTTOMLEFT" or "BOTTOMRIGHT"
        grip:SetPoint(corner, self, corner, (left and 5 or -5) / scale, 5 / scale)
        local extra = math.max(0, 20 / scale - 28)
        grip:SetHitRectInsets(left and 0 or -extra, left and -extra or 0, -extra, 0)
    end

    -- The native corners include tall lengths of straight rail. Keep the bevel
    -- at its original scale and leave a positive span for the tiled side edge,
    -- even at the smallest height. The titleless top mirrors the bottom art.
    local function FitCorners(top, bottom)
        local limit = (host[prefix .. "Height"].min - 2 * INSET) / 2
        local height = bottom:GetHeight()
        if height <= limit then return end
        local fraction = limit / height
        local ax, ay, bx, by, cx, cy, dx, dy = bottom:GetTexCoord()
        ax, ay = bx + (ax - bx) * fraction, by + (ay - by) * fraction
        cx, cy = dx + (cx - dx) * fraction, dy + (cy - dy) * fraction
        bottom:SetTexCoord(ax, ay, bx, by, cx, cy, dx, dy)
        -- Preserve the shared frame's shadow crop on the outer edge.
        local tx, ty, _, _, ux, uy = top:GetTexCoord()
        top:SetTexCoord(tx, ty, ax, ay, ux, uy, cx, cy)
        top:SetHeight(limit - (height - top:GetHeight()))
        bottom:SetHeight(limit)
    end

    local function AddTrim(button)
        -- Cut the same two strips as BazUI's Character page before BazDPS's
        -- compact layout mirrors the lower edge over the native title art.
        local game = host:AttachGameFrame(button, 0, true)
        for _, bar in ipairs({button.power, button.cast}) do
            local line = host:CreateWindowDivider(game, game.TopEdge)
            line:SetPoint("LEFT", bar.row, "TOPLEFT")
            line:SetPoint("RIGHT", bar.row, "TOPRIGHT")
        end
        local divider = game:CreateTexture(nil, "ARTWORK", nil, 1)
        divider:SetAtlas("common-framedivider")
        divider:SetWidth(11)
        button.divider = divider
        host:AttachGameFrame(button, 0, false)
        FitCorners(game.TopLeftCorner, game.BottomLeftCorner)
        FitCorners(game.TopRightCorner, game.BottomRightCorner)
        game:SetFrameLevel(button:GetFrameLevel() + 3)
    end

    local function AddIndicators(button)
        local badge = CreateFrame("Frame", nil, button.bazGame)
        badge.ring = badge:CreateTexture(nil, "ARTWORK")
        badge.ring:SetAllPoints(badge)
        badge.number = badge:CreateFontString(nil, "OVERLAY")
        badge.number:SetPoint("CENTER", badge, "CENTER", .5, -.5)
        badge.number:SetJustifyH("CENTER")
        badge.number:SetJustifyV("MIDDLE")
        badge.number:SetTextColor(1, 1, 1)
        button.badge = badge
        if not isPlayer then return end

        local rest = button.bazGame:CreateTexture(nil, "OVERLAY", nil, 1)
        -- Let the small Z meet the portrait while the rest float above the rim.
        rest:SetSize(REST_SIZE, REST_SIZE)
        rest:SetAtlas("UI-HUD-UnitFrame-Player-Rest-Flipbook")
        rest:Hide()
        local loop = button.bazGame:CreateAnimationGroup()
        loop:SetLooping("REPEAT")
        local flip = loop:CreateAnimation("FlipBook")
        flip:SetTarget(rest)
        flip:SetDuration(1.5)
        flip:SetFlipBookRows(7)
        flip:SetFlipBookColumns(6)
        flip:SetFlipBookFrames(42)
        flip:SetFlipBookFrameWidth(0)
        flip:SetFlipBookFrameHeight(0)
        button.rest, button.restLoop = rest, loop
    end

    local function ApplyOrientation()
        local mirror = Get("Mirrored")
        frame.mirrored = mirror
        local outer, inner = mirror and "RIGHT" or "LEFT", mirror and "LEFT" or "RIGHT"
        local sign = mirror and -1 or 1
        local portrait, row = frame.portrait, frame.health.row
        portrait:ClearAllPoints()
        portrait:SetPoint("TOP" .. outer, frame, "TOP" .. outer, sign * INSET, -INSET)
        row:ClearAllPoints()
        row:SetPoint("TOP" .. outer, portrait, "TOP" .. inner)
        row:SetPoint("TOP" .. inner, frame, "TOP" .. inner, -sign * INSET, -INSET)
        frame.divider:ClearAllPoints()
        frame.divider:SetPoint("TOP", portrait, "TOP" .. inner)
        frame.divider:SetPoint("BOTTOM", portrait, "BOTTOM" .. inner)
        frame.badge:ClearAllPoints()
        frame.badge:SetPoint("CENTER", frame, "BOTTOM" .. outer, sign * BADGE_X, BADGE_Y)
        if frame.rest then
            frame.rest:ClearAllPoints()
            frame.rest:SetPoint("CENTER", portrait, "TOP" .. inner, -2 * sign, REST_Y)
        end
        frame.grip:SetResizeFromLeft(mirror)
        for _, bar in ipairs({frame.health, frame.power, frame.cast}) do
            bar:SetReverseFill(mirror)
        end
    end

    local function ApplyBadge(font)
        local style = Get("Badge")
        local badge = frame.badge
        badge:SetShown(style ~= "off")
        -- Keep the original default key so existing players get the new rim too.
        local native = style == "Bevel"
        if native then
            badge.ring:SetAtlas(ForeverAtlas("UI-HUD-UnitFrame-SmallCircle"))
            badge:SetSize(39, 39)
        elseif style ~= "off" then
            local file = style == "Copper" and "Bevel" or style
            badge.ring:SetTexture("Interface\\AddOns\\BazPlates\\Media\\Level" .. file .. ".tga")
            badge:SetSize(28, 28)
        end
        badge.number:SetFont(font, native and 13 or 11, "OUTLINE")
        local radius = style == "off" and 0 or badge:GetWidth() / 2
        local above = isPlayer and Get("Resting") and (REST_Y + REST_SIZE / 2 - INSET) or 0
        local side = math.min(0, BADGE_X - radius)
        local below = math.min(0, BADGE_Y - radius)
        -- Clamp the stack as a unit so followers never pile up at the bottom.
        if index == 1 then below = below - 3 * (frame:GetHeight() + Get("Gap")) end
        frame:SetClampRectInsets(frame.mirrored and 0 or side, frame.mirrored and -side or 0, above, below)
    end

    local function UpdateRest()
        if not isPlayer then return end
        local active = frame:IsShown() and Get("Resting") and not InCombatLockdown() and IsResting()
        frame.rest:SetShown(active)
        if active then
            if not frame.restLoop:IsPlaying() then frame.restLoop:Play() end
        else
            frame.restLoop:Stop()
        end
    end

    local function UpdateLevel(level)
        level = level or UnitLevel(unit)
        if not isPlayer and not (issecretvalue and issecretvalue(level)) and (not level or level < 1) then
            frame.badge.number:SetText("??")
        else
            frame.badge.number:SetFormattedText("%d", level)
        end
    end

    local rotationControl
    local rotation = host[prefix .. "RotationOption"]
    local function RotatePortrait(model)
        local degrees = rotation.get()
        model:SetFacing(math.rad(degrees))
        if rotationControl then rotationControl.label:SetFormattedText("%d°", degrees) end
    end

    local function Pose(model)
        if frame.use2D then return end
        model:SetPortraitZoom(1)
        model:SetPosition(0, 0, 0)
        -- The portrait camera already shows a right-facing three-quarter view.
        RotatePortrait(model)
        CenterPortrait(model)
    end

    rotationCommands[unit] = function()
        if rotationControl and rotationControl:IsShown() then
            rotationControl:Hide()
            return
        end
        if not frame or not frame:IsShown() then
            host:Print("Show the " .. unit .. " frame first.")
            return
        end
        if frame.use2D then
            host:Print("Switch to 3D portraits to adjust rotation.")
            return
        end
        if not rotationControl then
            local control = CreateFrame("Frame", nil, frame)
            control:SetAllPoints(frame.portrait)
            control:SetFrameLevel(frame.bazGame:GetFrameLevel() + 2)
            control:EnableMouseWheel(true)
            control.label = control:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            control.label:SetPoint("TOP", 0, -2)
            control:SetScript("OnMouseWheel", function(_, delta)
                local angle = rotation.get() + (delta > 0 and 1 or -1)
                rotation.set(nil, math.max(-180, math.min(180, angle)))
            end)
            rotationControl = control
        end
        RotatePortrait(frame.portrait)
        rotationControl:Show()
        host:Print("Scroll over the portrait to turn it. Run /bazplates rotate " .. unit .. " again to finish.")
    end

    local function UpdatePortrait()
        if frame.use2D then
            -- Disable the round mask to fill the square portrait well.
            SetPortraitTexture(frame.flatPortrait, sample and "player" or unit, true)
            return
        end
        -- A loaded model keeps its old portrait camera through SetScale.
        -- Bind it again after the viewport and anchors reach the new scale.
        if not isPlayer or frame.modelScale ~= frame:GetScale() then
            frame.portrait:ClearModel()
        end
        frame.modelScale = frame:GetScale()
        frame.portrait:SetUnit(sample and "player" or unit)
        Pose(frame.portrait)
    end

    -- Pass combat values straight to the client. They can be secret numbers.
    local function SetResource(bar, current, maximum, mode)
        bar:SetMinMaxValues(0, maximum)
        bar:SetValue(current)
        if mode == "off" then bar.label:SetText("")
        elseif mode == "current" then bar.label:SetFormattedText("%.0f", current)
        else bar.label:SetFormattedText("%.0f / %.0f", current, maximum) end
    end

    local function UpdateHealth()
        private.ColorUnitHealth(frame.health, Get("ClassColor"), unit)
        SetResource(frame.health, UnitHealth(unit), UnitHealthMax(unit), Get("HealthText"))
    end

    local function UpdatePower()
        local powerType, token = UnitPowerType(unit)
        local color = PowerBarColor and (PowerBarColor[token] or PowerBarColor[powerType])
        if color and color.atlasElementName then
            SetFill(frame.power, PLAYER_BAR .. color.atlasElementName)
        elseif color then
            if frame.power.fillName then
                frame.power.fillName = nil
                host.BazSkin.ApplyBarTexture(frame.power)
            end
            frame.power:SetStatusBarColor(color.r, color.g, color.b)
        else
            SetFill(frame.power, PLAYER_BAR .. "Mana")
        end
        SetResource(frame.power, UnitPower(unit), UnitPowerMax(unit), Get("PowerText"))
    end

    local function UpdateName()
        frame.memberName:SetText(UnitName(unit))
    end

    local function ShowResourceText(self, hovered)
        self.health.label:SetShown(Get("HealthText") ~= "off"
            and (hovered or not Get("HealthHover")))
        if self.memberName then
            self.memberName:SetShown(Get("Names") and not self.health.label:IsShown())
        end
        self.power.label:SetShown(Get("PowerText") ~= "off"
            and (hovered or not Get("PowerHover")))
    end

    local function TickCast(bar)
        bar:SetValue(GetTime() * 1000)
    end

    local function Missing(value)
        return not (issecretvalue and issecretvalue(value)) and value == nil
    end

    local function UpdateCast()
        local bar = frame.cast
        local name, _, _, startMs, endMs = UnitCastingInfo(unit)
        local channel = Missing(name)
        if channel then name, _, _, startMs, endMs = UnitChannelInfo(unit) end
        bar:SetScript("OnUpdate", nil)
        if Missing(name) then
            bar:Hide()
            return
        end
        SetFill(bar, channel and CHANNEL_FILL or CAST_FILL)
        bar.label:SetFormattedText("%s", name)
        if channel then
            local duration = UnitChannelDuration(unit)
            if not duration then bar:Hide(); return end
            bar:SetTimerDuration(duration, Enum.StatusBarInterpolation.Immediate, Enum.StatusBarTimerDirection.RemainingTime)
        else
            -- As on nameplates, the time endpoints need no Lua arithmetic.
            bar:SetMinMaxValues(startMs, endMs)
            TickCast(bar)
            bar:SetScript("OnUpdate", TickCast)
        end
        bar:Show()
    end

    local function Refresh()
        UpdatePortrait()
        UpdateHealth()
        UpdatePower()
        if index then UpdateName() else UpdateCast() end
        UpdateLevel()
        UpdateRest()
        if isPlayer or index == 1 then AfterCombat(SyncDefaultFrame) end
    end

    local events = {
        UNIT_HEALTH = UpdateHealth, UNIT_MAXHEALTH = UpdateHealth,
        UNIT_POWER_UPDATE = UpdatePower, UNIT_MAXPOWER = UpdatePower, UNIT_DISPLAYPOWER = UpdatePower,
        UNIT_MODEL_CHANGED = UpdatePortrait, UNIT_PORTRAIT_UPDATE = UpdatePortrait,
    }
    if index then
        events.UNIT_NAME_UPDATE = function()
            UpdateName()
            UpdateHealth()
        end
    else
        for _, action in ipairs({ "START", "STOP", "DELAYED", "INTERRUPTED", "FAILED",
            "CHANNEL_START", "CHANNEL_UPDATE", "CHANNEL_STOP" }) do
            events["UNIT_SPELLCAST_" .. action] = UpdateCast
        end
    end

    local function SaveLayout()
        local point, _, relative, x, y = frame:GetPoint()
        if index == 1 then ApplyBadge(frame.health.face) end
        saving = true
        host:Set(prefix .. "Position", { point, relative, x, y, frame:GetScale() })
        host:Set(prefix .. "Width", math.floor(frame:GetWidth() + .5))
        host:Set(prefix .. "Height", math.floor(frame:GetHeight() + .5))
        saving = nil
    end

    local function FinishDrag()
        if not frame.moving then return end
        frame:StopMovingOrSizing()
        frame.moving = nil
        SaveLayout()
    end

    local function CanEdit()
        return not follower and not InCombatLockdown() and not Get("Locked") and not frame.moving and not frame.sizing
    end

    local function AddGrip()
        local w, h = host[prefix .. "Width"], host[prefix .. "Height"]
        frame:SetResizeBounds(w.min, h.min, w.max, h.max)
        frame.grip = host:CreateWindowResizeGrip(frame, {
            tooltip = "Drag to change width and height",
            canStart = CanEdit,
            onStart = function() frame.sizing = true end,
            snapSize = function(self, width, height)
                if InCombatLockdown() then return self:GetWidth(), self:GetHeight() end
                return math.floor(width + .5), h.min + h.step * math.floor((height - h.min) / h.step + .5)
            end,
            onFinish = function()
                frame.sizing = nil
                SaveLayout()
            end,
        })
    end

    local function Build()
        local name = "BazPlates" .. title .. "Frame"
        if sample then
            frame = CreateFrame("Button", name, UIParent)
        else
            frame = CreateFrame("Button", name, UIParent, "SecureUnitButtonTemplate")
            frame:SetAttribute("unit", unit)
            frame:SetAttribute("type1", "target")
            frame:SetAttribute("type2", "togglemenu")
            frame:RegisterForClicks("AnyUp")
        end
        frame:SetSize(Get("Width"), Get("Height"))
        frame:SetClampedToScreen(not follower)
        frame:RegisterForDrag("LeftButton")
        frame:SetScript("OnDragStart", function(self)
            if not CanEdit() then return end
            self:StartMoving()
            self.moving = true
        end)
        frame:SetScript("OnDragStop", function() AfterCombat(FinishDrag) end)

        local bg = frame:CreateTexture(nil, "BACKGROUND")
        bg:SetPoint("TOPLEFT", INSET, -INSET)
        bg:SetPoint("BOTTOMRIGHT", -INSET, INSET)
        bg:SetColorTexture(.06, .06, .07, 1)
        frame.portrait = CreateFrame("PlayerModel", nil, frame)
        frame.portrait:EnableMouse(false)
        frame.flatPortrait = frame:CreateTexture(nil, "ARTWORK")
        frame.flatPortrait:SetAllPoints(frame.portrait)
        frame.flatPortrait:Hide()
        -- A fresh login or shapeshift can load the model asynchronously.
        frame.portrait:SetScript("OnModelLoaded", Pose)
        frame.health = private.NewUnitHealthBar(frame)
        frame.power = NewBar(frame, frame.health, PLAYER_BAR .. "Mana", 20/16)
        if index then
            partyFrames[index] = frame
            local name = frame.health:CreateFontString(nil, "OVERLAY")
            name:SetPoint("LEFT", frame.health.row, "LEFT", 5, 0)
            name:SetPoint("RIGHT", frame.health.row, "RIGHT", -5, 0)
            name:SetJustifyH("CENTER")
            name:SetWordWrap(false)
            if name.SetSmoothScaling then name:SetSmoothScaling(false) end
            frame.memberName = name
        else
            frame.cast = NewBar(frame, frame.power, CAST_FILL, 1)
        end
        frame:SetScript("OnEnter", function(self) ShowResourceText(self, true) end)
        frame:SetScript("OnLeave", function(self) ShowResourceText(self, false) end)
        AddTrim(frame)
        AddIndicators(frame)
        frame:SetScript("OnSizeChanged", Layout)
        AddGrip()
        if sample then return end

        frame:RegisterEvent("PLAYER_ENTERING_WORLD")
        if not isPlayer then
            frame:RegisterEvent(index and "GROUP_ROSTER_UPDATE" or "PLAYER_TARGET_CHANGED")
            events.UNIT_LEVEL = function() UpdateLevel() end
            frame:HookScript("OnShow", function(self)
                if not UnitExists(unit) then return end
                ShowResourceText(self, self:IsMouseOver())
                Refresh()
            end)
            frame:HookScript("OnHide", function(self)
                if self.cast then
                    self.cast:SetScript("OnUpdate", nil)
                    self.cast:Hide()
                end
                self.grip:FinishSizing()
                if self.moving then AfterCombat(FinishDrag) end
            end)
        else
            frame:RegisterEvent("PLAYER_UPDATE_RESTING")
            frame:RegisterEvent("PLAYER_LEVEL_CHANGED")
            frame:RegisterEvent("PLAYER_LEVEL_UP")
        end
        frame:RegisterEvent("PLAYER_REGEN_DISABLED")
        frame:RegisterEvent("PLAYER_REGEN_ENABLED")
        for event in pairs(events) do frame:RegisterUnitEvent(event, unit) end
        frame:SetScript("OnEvent", function(self, event, first, second)
            if not Get("Frame") then return end
            if event == "PLAYER_REGEN_DISABLED" then
                self.grip:FinishSizing()
                self.grip:Hide()
                UpdateRest()
                if self.moving then AfterCombat(FinishDrag) end
            elseif event == "PLAYER_REGEN_ENABLED" then
                self.grip:SetShown(not follower and not Get("Locked"))
                UpdateRest()
            elseif not self:IsShown() or (not isPlayer and not UnitExists(unit)) then return
            elseif event == "PLAYER_LEVEL_CHANGED" then UpdateLevel(second)
            elseif event == "PLAYER_LEVEL_UP" then UpdateLevel(first)
            elseif event == "PLAYER_UPDATE_RESTING" then UpdateRest()
            else (events[event] or Refresh)() end
        end)
    end

    local function Apply()
        if frame then
            frame.grip:FinishSizing()
            FinishDrag()
        end
        if sample and not host.partyTesting then
            if frame then
                if rotationControl then rotationControl:Hide() end
                frame:Hide()
            end
            return
        end
        if not sample and not Get("Frame") then
            if frame then
                if frame.watching then
                    if index then UnregisterStateDriver(frame, "visibility")
                    else UnregisterUnitWatch(frame) end
                    frame.watching = nil
                end
                frame:Hide()
                UpdateRest()
                SyncDefaultFrame()
            end
            return
        end
        local scale = Get("Scale")
        local needsModel = not frame or not frame:IsShown()
        if not frame then Build() end
        local unlocked = not follower and not Get("Locked")
        frame:SetMovable(unlocked)
        frame:SetResizable(unlocked)
        frame.grip:SetShown(unlocked)
        frame.grip:EnableMouse(unlocked)
        frame:SetScale(scale)
        local flat = Get("Portrait2D")
        needsModel = needsModel or frame.use2D ~= flat or frame.modelScale ~= frame:GetScale()
        if frame.use2D ~= flat then
            frame.use2D = flat
            frame.flatPortrait:SetShown(flat)
            frame.portrait:SetShown(not flat)
            if flat then
                if rotationControl then rotationControl:Hide() end
                frame.portrait:ClearModel()
                frame.modelScale = nil
            end
        end
        ApplyOrientation()
        frame:SetSize(Get("Width"), Get("Height"))
        Layout(frame, frame:GetWidth(), frame:GetHeight())
        ApplyBadge(frame.health.face)
        if frame.cast then frame.cast.label:SetShown(Get("SpellName")) end
        frame:ClearAllPoints()
        local p = Get("Position")
        if follower then
            frame:SetPoint("TOPLEFT", partyFrames[index - 1], "BOTTOMLEFT", 0, -Get("Gap"))
        elseif p then
            local ratio = (p[5] or scale) / scale
            frame:SetPoint(p[1], UIParent, p[2], p[3] * ratio, p[4] * ratio)
        elseif index then
            frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 24 / scale, -155 / scale)
        else frame:SetPoint("CENTER", UIParent, "CENTER", (isTarget and 270 or -270) / scale, -165 / scale) end
        if sample then
            frame:Show()
            if needsModel then UpdatePortrait() else Pose(frame.portrait) end
            frame.memberName:SetText(sample[1])
            private.ColorUnitHealth(frame.health, Get("ClassColor"), nil, index)
            SetResource(frame.health, sample[2], 1000, Get("HealthText"))
            SetFill(frame.power, PLAYER_BAR .. sample[4])
            SetResource(frame.power, sample[3], 100, Get("PowerText"))
            UpdateLevel(UnitLevel("player"))
            ShowResourceText(frame, frame:IsMouseOver())
            return
        end
        if not isPlayer then
            SyncDefaultFrame()
            if not frame.watching then
                if index then
                    RegisterStateDriver(frame, "visibility", "[group:raid] hide; [@" .. unit .. ",exists] show; hide")
                else
                    RegisterUnitWatch(frame)
                end
                frame.watching = true
            end
            if not frame:IsShown() or not UnitExists(unit) then return end
        else
            frame:Show()
        end
        ShowResourceText(frame, frame:IsMouseOver())
        if needsModel or not isPlayer then UpdatePortrait() else Pose(frame.portrait) end
        UpdateHealth()
        UpdatePower()
        if index then UpdateName() else UpdateCast() end
        UpdateLevel()
        UpdateRest()
        if isPlayer then SyncDefaultFrame() end
    end

    host:OnInitialize(function()
        if not NineSliceUtil then return end
        if sample then testLayouts[index] = Apply else AfterCombat(Apply) end
        host:OnSettingChanged(function(key)
            if sample and not host.partyTesting then return end
            if key == prefix .. "Rotation" or key == prefix .. "FlippedRotation" then
                -- Keep the loaded model in place during slider and wheel input.
                if frame and frame:IsShown() and not frame.use2D then RotatePortrait(frame.portrait) end
                return
            end
            if not saving and (key == "*" or key:sub(1, #prefix) == prefix) then
                AfterCombat(Apply)
            end
        end)
    end)
end

RegisterUnitFrame("player", "player", "Player")
RegisterUnitFrame("target", "targetUnit", "Target")
for i = 1, 4 do
    RegisterUnitFrame("party" .. i, "partyUnit", "Party" .. i, i)
    RegisterUnitFrame("partytest" .. i, "partyUnit", "PartyTest" .. i, i, samples[i])
end

local testEvents = CreateFrame("Frame")
testEvents:RegisterEvent("GROUP_ROSTER_UPDATE")
testEvents:RegisterEvent("PLAYER_REGEN_DISABLED")
testEvents:RegisterEvent("PLAYER_ENTERING_WORLD")
testEvents:SetScript("OnEvent", function(_, event)
    if host.partyTesting and (event == "PLAYER_REGEN_DISABLED" or IsInGroup()) then
        host:SetPartyTest(false)
    end
end)

rotationCommands.party = function()
    rotationCommands[host.partyTesting and "partytest1" or "party1"]()
end
host:AddCommand("rotate", "toggle portrait rotation for player, target or party", function(arg)
    local toggle = rotationCommands[arg == "" and "target" or arg:lower()]
    if toggle then toggle() else host:Print("Use /bazplates rotate player, target or party.") end
end)
