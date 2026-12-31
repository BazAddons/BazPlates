-- SPDX-License-Identifier: MIT
-- Player, target and party share the same unit button and frame art.
local _, private = ...
local host, AfterCombat = BazPlates, private.BazHost.AfterCombat
local D = private.UnitDetails
local X = private.UnitExtras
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

-- Only the native atlases need extra height to compensate for transparent margins.
local function FitFill(bar)
    if bar.rowHeight then bar:SetHeight(bar.rowHeight * (bar.fillName and bar.stretch or 1)) end
end

local function SetTintedFill(bar)
    local texture = bar.chosenTexture or host.BazSkin.STATUSBAR
    if bar.tintTexture == texture then return end
    bar.tintTexture = texture
    bar:SetStatusBarTexture(texture)
    bar:SetStatusBarDesaturated(false)
    bar.fillName = nil
    FitFill(bar)
end

local function SetFill(bar, name)
    if bar.fillName == name then return end
    bar.tintTexture = nil
    bar:SetStatusBarTexture(ForeverAtlas(name))
    bar:SetStatusBarDesaturated(false)
    bar:SetStatusBarColor(1, 1, 1)
    bar.fillName = name
    FitFill(bar)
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
    bar.rowHeight = height
    FitFill(bar)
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
function private.ColorUnitHealth(bar, enabled, unit, sampleIndex, fallback)
    local class
    if enabled then
        if sampleIndex then
            class = sampleClasses[(sampleIndex - 1) % #sampleClasses + 1]
        elseif unit and UnitIsPlayer(unit) then
            class = select(2, UnitClass(unit))
            if issecretvalue and issecretvalue(class) then class = nil end
        end
    end
    local color = (class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]) or fallback
    if bar.classTint == color and bar.lastChoice == bar.chosenTexture then return end
    bar.lastChoice = bar.chosenTexture
    bar.classTint = color
    if color then
        SetTintedFill(bar)
        bar:SetStatusBarColor(color.r, color.g, color.b)
    else
        SetFill(bar, PLAYER_BAR .. "Health")
    end
end

-- Follow the native fill region so reverse fill, clipping
-- and restricted health/power values stay under the status bar's control.
local green = {r=.22, g=.88, b=.26}
local mana = {r=.12, g=.41, b=1}
local rage = {r=1, g=.16, b=.12}
local function Flow(bar, tint, power, enabled)
    if not enabled then
        if bar.flow and bar.flow:IsShown() then
            bar.flowLoop:Stop()
            bar.flow:Hide()
            bar.flowTint = nil
        end
        return
    end
    local fill = bar:GetStatusBarTexture()
    if not fill then return end
    if not bar.flow then
        local tex = bar:CreateTexture(nil, "ARTWORK", nil, 5)
        tex:SetTexture("Interface\\AddOns\\BazPlates\\Media\\Flow.tga", "CLAMP", "CLAMP", "LINEAR")
        local loop = bar:CreateAnimationGroup()
        loop:SetLooping("REPEAT")
        local flip = loop:CreateAnimation("FlipBook")
        flip:SetTarget(tex)
        flip:SetDuration(power and 10 or 8)
        flip:SetFlipBookRows(16)
        flip:SetFlipBookColumns(8)
        flip:SetFlipBookFrames(128)
        flip:SetFlipBookFrameWidth(0)
        flip:SetFlipBookFrameHeight(0)
        -- Keep the flipbook at full scale. Only the mask follows the
        -- native fill, including reverse fill and restricted unit values.
        tex:SetPoint("TOPLEFT", bar, "TOPLEFT")
        tex:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT")
        local mask = bar:CreateMaskTexture()
        mask:SetTexture("Interface\\Buttons\\WHITE8X8", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        tex:AddMaskTexture(mask)
        bar.flowMask = mask
        bar.flow, bar.flowLoop = tex, loop
    end
    -- Let a chosen surface show through the moving highlights.
    local strength = bar.chosenTexture and .38 or (power and .64 or .88)
    if bar.flowStrength ~= strength then
        bar.flow:SetAlpha(strength)
        bar.flowStrength = strength
    end
    if bar.flowAnchor ~= fill then
        bar.flowAnchor = fill
        bar.flowMask:ClearAllPoints()
        bar.flowMask:SetPoint("TOPLEFT", fill, "TOPLEFT")
        bar.flowMask:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
    end
    if bar.flowTint ~= tint then
        bar.flow:SetVertexColor(tint.r, tint.g, tint.b)
        bar.flowTint = tint
        bar.flow:Show()
        bar.flowLoop:Play()
    end
end

host:AddCommand("flow", "toggle animated player and target fills", function()
    local enabled = not (host:Get("playerFlow") and host:Get("targetUnitFlow"))
    host:Set("playerFlow", enabled)
    host:Set("targetUnitFlow", enabled)
    host:Print(enabled and "Animated fills on." or "Animated fills off.")
end)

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

    -- A fixed metal setting and a 64-frame additive Blender pass.
    local function MageTick(self, elapsed)
        self.time = (self.time + elapsed) % 4
        local cell = math.floor(self.time * 16)
        if self.cell == cell then return end
        self.cell = cell
        local u, v = cell % 8 / 8, math.floor(cell / 8) / 8
        self.light:SetTexCoord(self.reverse and u + .125 or u, self.reverse and u or u + .125, v, v + .125)
    end

    local function PlaceMage(self, width, height)
        local m = self.mage
        local scale = .8 * math.min(height, width * .38) / 830
        local reverse = self.mirrored
        local corner = reverse and "TOPRIGHT" or "TOPLEFT"
        m.reverse = reverse
        m:ClearAllPoints()
        m:SetSize(1774 * scale, 887 * scale)
        m:SetPoint(corner, self, corner, (reverse and 306 or -306) * scale, 365 * scale)
        local u = 1774/2048
        m.base:SetTexCoord(reverse and u or 0, reverse and 0 or u, 0, 887/1024)
        m.light:ClearAllPoints()
        m.light:SetPoint(corner, m, corner, 0, 160 * scale)
        m.light:SetSize(1024 * scale, 1024 * scale)
        m.cell = -1
        MageTick(m, 0)
    end

    if isPlayer then
        host:AddCommand("mage", "toggle animated Mage flair on the player frame", function()
            if not frame or not frame:IsShown() or not Get("Frame") then
                host:Print("Enable the BazPlates player frame first.")
                return
            end
            local m = frame.mage
            if m:IsShown() then
                m:Hide()
                host:Print("Mage flair off.")
                return
            end
            if not m.loaded then
                m.base:SetTexture("Interface\\AddOns\\BazPlates\\Media\\MageBase.blp", "CLAMP", "CLAMP", "TRILINEAR")
                m.light:SetTexture("Interface\\AddOns\\BazPlates\\Media\\MageRunes.tga", "CLAMP", "CLAMP", "LINEAR")
                m.loaded = true
            end
            m:Show()
            host:Print("Mage flair on for this session.")
        end)
    end

    local function Layout(self, width, height)
        if index == 1 and self.sizing and not InCombatLockdown() then
            for i = 2, #partyFrames do partyFrames[i]:SetSize(width, height) end
        end
        local side = height - INSET * 2
        self.portrait:SetSize(side, side)
        CenterPortrait(self.portrait)
        if self.mage then PlaceMage(self, width, height) end
        if self.dragon then
            -- Anchor the claws, leaving extra space outside the rim for the wing.
            local h = math.min(height, width * .38)
            local outer = self.mirrored and "TOPRIGHT" or "TOPLEFT"
            local function place(texture, x, y, span)
                local scale = h / span
                texture:ClearAllPoints()
                texture:SetSize(1774 * scale, 887 * scale)
                texture:SetPoint(outer, self, outer, (self.mirrored and 1 or -1) * x * scale, y * scale)
            end
            place(self.dragon, 420, 400, 887)
            place(self.wingedDragon, 720, 510, 690)
        end
        local health, power, cast = Get("HealthWeight"), Get("PowerWeight"), index and 0 or Get("CastWeight")
        local share = side / (health + power + cast)
        local font = host:FontPath(Get("Font")) or STANDARD_TEXT_FONT
        local size = Get("TextSize")
        SizeBar(self.health, health * share, font, size)
        SizeBar(self.power, power * share, font, size)
        if self.cast then SizeBar(self.cast, cast * share, font, size) end
        if self.memberName then self.memberName:SetFont(font, self.health.textSize, "OUTLINE") end
        if self.idle then self.idle:SetFont(font, self.cast.textSize, "OUTLINE") end
        if self.cast then
            self.cast.time:SetFont(font, self.cast.textSize, "OUTLINE")
            X.Layout(self)
        end
        if self.sizing or (index and partyFrames[1] and partyFrames[1].sizing) then
            if sample then D.Refresh(self, nil, index)
            elseif UnitExists(unit) then D.Refresh(self, unit) end
        end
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

    local previewDragon
    local function UpdateDragon()
        if not isTarget then return end
        local rank = previewDragon or (Get("Dragons") and UnitClassification(unit))
        if issecretvalue and issecretvalue(rank) then rank = nil end
        frame.dragon:SetDesaturated(rank == "rare")
        frame.dragon:SetShown(rank == "rare" or rank == "elite")
        frame.wingedDragon:SetDesaturated(rank == "rareelite")
        frame.wingedDragon:SetShown(rank == "rareelite" or rank == "worldboss")
    end

    if isTarget then
        host:AddCommand("dragon", "preview elite, rare, rareelite, boss or off", function(arg)
            local rank = arg:lower():gsub("[%s%-]", "")
            if rank == "" then rank = previewDragon and "off" or "elite" end
            if rank == "boss" then rank = "worldboss" end
            if rank == "off" then
                previewDragon = nil
                if frame and UnitExists(unit) then UpdateDragon() end
                host:Print("Dragon preview off. Using target classification.")
                return
            end
            if rank ~= "elite" and rank ~= "rare" and rank ~= "rareelite" and rank ~= "worldboss" then
                host:Print("Use /bazplates dragon elite, rare, rareelite, boss or off.")
                return
            end
            if not frame or not Get("Frame") or not frame:IsShown() or not UnitExists(unit) then
                host:Print("Select a target with the BazPlates target frame enabled.")
                return
            end
            previewDragon = rank
            UpdateDragon()
            host:Print("Previewing " .. rank .. " until you change targets.")
        end)
    end

    local function AddIndicators(button)
        if isTarget then
            local function dragon(name)
                local texture = button.bazGame:CreateTexture(nil, "OVERLAY", nil, 6)
                texture:SetTexture("Interface\\AddOns\\BazPlates\\Media\\" .. name .. ".blp", "CLAMP", "CLAMP", "TRILINEAR")
                texture:Hide()
                return texture
            end
            button.dragon = dragon("EliteDragon")
            button.wingedDragon = dragon("WingedDragon")
        end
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

        local mage = CreateFrame("Frame", nil, button.bazGame)
        mage:Hide()
        mage.time = 0
        mage.base = mage:CreateTexture(nil, "ARTWORK")
        mage.base:SetAllPoints(mage)
        mage.light = mage:CreateTexture(nil, "OVERLAY")
        mage.light:SetBlendMode("ADD")
        mage:SetScript("OnUpdate", MageTick)
        button.mage = mage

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
        if frame.dragon then
            -- Exclude transparent padding on the power-of-two texture.
            local u = 1774/2048
            frame.dragon:SetTexCoord(mirror and u or 0, mirror and 0 or u, 0, 887/1024)
            frame.wingedDragon:SetTexCoord(mirror and u or 0, mirror and 0 or u, 0, 887/1024)
        end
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
        if isPlayer and Get("ComboPoints") then
            local class = select(2, UnitClass("player"))
            if class == "ROGUE" or class == "DRUID" then above = math.max(above, 4) end
        end
        local side = math.min(0, BADGE_X - radius)
        local below = math.min(0, BADGE_Y - radius)
        -- Clamp the stack as a unit so followers never pile up at the bottom.
        local left, right = frame.mirrored and 0 or side, frame.mirrored and -side or 0
        if index == 1 then
            local gap, direction = Get("Gap"), Get("Direction")
            local vertical = 3 * (frame:GetHeight() + gap)
            local horizontal = 3 * (frame:GetWidth() + gap)
            if direction == "up" then above = above + vertical
            elseif direction == "left" then left = left - horizontal
            elseif direction == "right" then right = right + horizontal
            else below = below - vertical end
        end
        frame:SetClampRectInsets(left, right, above, below)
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
            if isTarget then frame.flatPortrait:SetTexCoord(1, 0, 0, 1) end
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
        D.Values(bar.label, mode, current, maximum, unit, bar == frame.power)
    end

    local function UpdateStatus()
        local status
        if not sample and Get("Status") then status = D.Status(unit) end
        if status then frame.power.label:SetText(status) end
        frame.power.label:SetShown(status ~= nil or
            (Get("PowerText") ~= "off" and (frame.hovered or not Get("PowerHover"))))
        if frame.status and not status and not sample then
            D.Values(frame.power.label, Get("PowerText"), UnitPower(unit), UnitPowerMax(unit), unit, true)
        end
        frame.status = status
    end

    local function ChooseTexture(bar, key)
        local choice = Get(key)
        if choice == "polished" then bar.chosenTexture = host.BazSkin.STATUSBAR_POLISHED
        elseif choice == "scuffed" then bar.chosenTexture = host.BazSkin.STATUSBAR_SCUFFED
        elseif choice == "flat" then bar.chosenTexture = "Interface\\Buttons\\WHITE8X8"
        else bar.chosenTexture = nil end
    end

    local function UpdateHealth()
        local reaction
        if isTarget then
            if Get("Tapped") then reaction = X.Tapped(unit) end
            if not reaction and Get("Reaction") then reaction = X.Reaction(unit) end
        end
        if frame.health.chosenTexture and not reaction then reaction = green end
        private.ColorUnitHealth(frame.health, Get("ClassColor"), unit, nil, reaction)
        if isTarget or isPlayer then Flow(frame.health, frame.health.classTint or green, false, Get("Flow") and Get("FlowBars") ~= "power") end
        SetResource(frame.health, UnitHealth(unit), UnitHealthMax(unit), Get("HealthText"))
        if frame.extras then X.Health(frame) end
        UpdateStatus()
    end

    local function UpdatePower()
        local powerType, token = UnitPowerType(unit)
        local color = PowerBarColor and (PowerBarColor[token] or PowerBarColor[powerType])
        local tint = token == "MANA" and mana or (color and color.r and color.g and color.b and color)
            or (token == "RAGE" and rage or mana)
        if frame.power.chosenTexture then
            SetTintedFill(frame.power)
            frame.power:SetStatusBarColor(tint.r, tint.g, tint.b)
        elseif color and color.atlasElementName then
            SetFill(frame.power, PLAYER_BAR .. color.atlasElementName)
        elseif color then
            SetTintedFill(frame.power)
            frame.power:SetStatusBarColor(tint.r, tint.g, tint.b)
        else
            SetFill(frame.power, PLAYER_BAR .. "Mana")
        end
        if isTarget or isPlayer then
            Flow(frame.power, tint, true, Get("Flow") and Get("FlowBars") ~= "health")
        end
        SetResource(frame.power, UnitPower(unit), UnitPowerMax(unit), Get("PowerText"))
        if isPlayer then X.Resources(frame) end
        UpdateStatus()
    end

    local function UpdateName()
        frame.memberName:SetText(UnitName(unit))
        D.Refresh(frame, unit)
        if frame.hovered then D.Tooltip(frame, unit, Get("Tooltip")) end
    end

    local function ShowResourceText(self, hovered)
        self.hovered = hovered
        self.health.label:SetShown(Get("HealthText") ~= "off"
            and (hovered or not Get("HealthHover")))
        if self.memberName then
            self.memberName:SetShown(Get("Names") and not self.health.label:IsShown())
        end
        UpdateStatus()
    end

    local function UpdateIdle()
        if not frame.idle then return end
        if Get("TargetOfTarget") and not Get("TargetMini") and not frame.cast:IsShown() and UnitExists("targettarget") then
            local name = UnitName("targettarget")
            if not (issecretvalue and issecretvalue(name)) and not name then frame.idle:Hide(); return end
            frame.idle:SetFormattedText("Target: %s", name)
            frame.idle:Show()
        else frame.idle:Hide() end
    end

    local function TickCast(bar)
        if not bar.channel then bar:SetValue(GetTime() * 1000) end
        if not bar.showTime then return end
        local seconds
        if bar.clock and bar.clock.GetRemainingDuration then
            seconds = bar.clock:GetRemainingDuration()
        elseif bar.finish then
            seconds = math.max(0, bar.finish / 1000 - GetTime())
        end
        if (issecretvalue and issecretvalue(seconds)) or seconds ~= nil then
            bar.time:SetFormattedText("%.1fs", seconds)
            bar.time:Show()
        else bar.time:Hide() end
    end

    local function Missing(value)
        return not (issecretvalue and issecretvalue(value)) and value == nil
    end

    local function UpdateCast()
        local bar = frame.cast
        local name, _, icon, startMs, endMs, _, _, locked = UnitCastingInfo(unit)
        local channel = Missing(name)
        if channel then name, _, icon, startMs, endMs, _, locked = UnitChannelInfo(unit) end
        bar:SetScript("OnUpdate", nil)
        bar.time:Hide()
        bar.clock, bar.finish = nil, nil
        bar.channel, bar.showTime = channel, Get("CastTime")
        if Missing(name) then
            bar:Hide()
            UpdateIdle()
            return
        end
        if bar.showTime then
            if not (issecretvalue and issecretvalue(endMs)) and type(endMs) == "number" then bar.finish = endMs end
            if not channel and UnitCastingDuration then bar.clock = UnitCastingDuration(unit) end
        end
        if isTarget and Get("InterruptColor") then
            if bar.fillName then SetTintedFill(bar) end
        else
            SetFill(bar, channel and CHANNEL_FILL or CAST_FILL)
        end
        X.Cast(frame, icon, locked)
        bar.label:SetFormattedText("%s", name)
        if channel then
            local duration = UnitChannelDuration and UnitChannelDuration(unit)
            if not duration then bar:Hide(); UpdateIdle(); return end
            bar.clock = duration
            bar:SetTimerDuration(duration, Enum.StatusBarInterpolation.Immediate, Enum.StatusBarTimerDirection.RemainingTime)
        else
            -- As on nameplates, the time endpoints need no Lua arithmetic.
            bar:SetMinMaxValues(startMs, endMs)
        end
        TickCast(bar)
        if not channel or bar.showTime then bar:SetScript("OnUpdate", TickCast) end
        bar:Show()
        UpdateIdle()
    end

    local function Refresh()
        UpdatePortrait()
        UpdateHealth()
        UpdatePower()
        UpdateName()
        if not index then X.Signals(frame); UpdateCast() end
        UpdateLevel()
        UpdateDragon()
        UpdateRest()
        if isPlayer or index == 1 then AfterCombat(SyncDefaultFrame) end
    end

    local events = {
        UNIT_HEALTH = UpdateHealth, UNIT_MAXHEALTH = UpdateHealth,
        UNIT_POWER_UPDATE = UpdatePower, UNIT_MAXPOWER = UpdatePower, UNIT_DISPLAYPOWER = UpdatePower,
        UNIT_MODEL_CHANGED = UpdatePortrait, UNIT_PORTRAIT_UPDATE = UpdatePortrait,
    }
    events.UNIT_NAME_UPDATE = function()
        UpdateName()
        UpdateHealth()
    end
    events.UNIT_CONNECTION = function()
        UpdateHealth()
        UpdateName()
        UpdatePortrait()
    end
    if isTarget then events.UNIT_TARGET = UpdateIdle end
    if not index then
        events.UNIT_FACTION = function() UpdateHealth(); X.Signals(frame) end
        events.UNIT_FLAGS = events.UNIT_FACTION
        events.UNIT_THREAT_SITUATION_UPDATE = function() X.Signals(frame) end
        events.UNIT_THREAT_LIST_UPDATE = events.UNIT_THREAT_SITUATION_UPDATE
        if UnitGetTotalAbsorbs then events.UNIT_ABSORB_AMOUNT_CHANGED = function() X.Health(frame) end end
        if UnitGetIncomingHeals then events.UNIT_HEAL_PREDICTION = function() X.Health(frame) end end
        if isTarget then
            events.UNIT_SPELLCAST_INTERRUPTIBLE = UpdateCast
            events.UNIT_SPELLCAST_NOT_INTERRUPTIBLE = UpdateCast
        end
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
        -- Followers stay anchored. Move the first member, even in preview.
        local anchor = follower and partyFrames[1] or frame
        if not follower then frame.finishMove = FinishDrag end
        frame:SetScript("OnDragStart", function()
            if InCombatLockdown() or anchor.moving or anchor.sizing then return end
            if not host.CanMoveWindow(Get("Locked")) then return end
            anchor:StartMoving()
            anchor.moving = true
        end)
        frame:SetScript("OnDragStop", function()
            if anchor.moving then AfterCombat(anchor.finishMove) end
        end)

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
        if index then partyFrames[index] = frame end
        do
            local name = frame.health:CreateFontString(nil, "OVERLAY")
            name:SetPoint("LEFT", frame.health.row, "LEFT", 5, 0)
            name:SetPoint("RIGHT", frame.health.row, "RIGHT", -5, 0)
            name:SetJustifyH("CENTER")
            name:SetWordWrap(false)
            if name.SetSmoothScaling then name:SetSmoothScaling(false) end
            frame.memberName = name
        end
        D.Build(frame, prefix, index ~= nil)
        if not index then
            frame.cast = NewBar(frame, frame.power, CAST_FILL, 1)
            X.Build(frame, unit, Get)
            frame.cast.time = frame.cast:CreateFontString(nil, "OVERLAY")
            frame.cast.time:SetPoint("RIGHT", frame.cast.row, "RIGHT", -4, 0)
            frame.cast.time:Hide()
            if isTarget then
                frame.idle = frame.cast.row:CreateFontString(nil, "OVERLAY")
                frame.idle:SetPoint("LEFT", frame.cast.row, "LEFT", 5, 0)
                frame.idle:SetPoint("RIGHT", frame.cast.row, "RIGHT", -5, 0)
                frame.idle:SetJustifyH("CENTER")
                frame.idle:SetWordWrap(false)
                frame.idle:Hide()
            end
        end
        frame:SetScript("OnEnter", function(self)
            ShowResourceText(self, true)
            if not sample then D.Tooltip(self, unit, Get("Tooltip")) end
        end)
        frame:SetScript("OnLeave", function(self)
            ShowResourceText(self, false)
            D.Tooltip(self)
        end)
        AddTrim(frame)
        if isPlayer then frame.extras.rail:SetFrameLevel(frame.bazGame:GetFrameLevel()+1) end
        AddIndicators(frame)
        frame:SetScript("OnSizeChanged", Layout)
        AddGrip()
        if sample then return end

        frame:HookScript("OnHide", function(self)
            self.hovered = false
            D.Clear(self)
        end)
        frame:RegisterEvent("RAID_TARGET_UPDATE")
        if index then frame:RegisterEvent("PLAYER_TARGET_CHANGED") end
        frame:RegisterEvent("PLAYER_ENTERING_WORLD")
        if isTarget then
            frame:RegisterEvent("SPELL_UPDATE_COOLDOWN")
        elseif isPlayer then
            frame:RegisterEvent("COMBO_TARGET_CHANGED")
            frame:RegisterEvent("PLAYER_TARGET_CHANGED")
        end
        if not isPlayer then
            frame:RegisterEvent(index and "GROUP_ROSTER_UPDATE" or "PLAYER_TARGET_CHANGED")
            events.UNIT_LEVEL = function() UpdateLevel() end
            if isTarget then events.UNIT_CLASSIFICATION_CHANGED = UpdateDragon end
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
        if frame.extras then
            frame:RegisterUnitEvent("UNIT_COMBAT", unit)
            frame:HookScript("OnHide", X.ClearHit)
        end
        frame:SetScript("OnEvent", function(self, event, first, second, _, amount)
            if isTarget and event == "PLAYER_TARGET_CHANGED" then
                previewDragon = nil
                X.ClearHit(self)
            end
            if not Get("Frame") then return end
            if self.extras and (event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED") then
                X.Signals(self)
            end
            if event == "PLAYER_REGEN_DISABLED" then
                self.grip:FinishSizing()
                self.grip:Hide()
                UpdateRest()
                if self.moving then AfterCombat(FinishDrag) end
            elseif event == "PLAYER_REGEN_ENABLED" then
                self.grip:SetShown(not follower and not Get("Locked"))
                UpdateRest()
            elseif not self:IsShown() or (not isPlayer and not UnitExists(unit)) then return
            elseif event == "RAID_TARGET_UPDATE" or (index and event == "PLAYER_TARGET_CHANGED") then
                D.Refresh(self, unit)
            elseif event == "UNIT_COMBAT" then X.Hit(self, second, amount)
            elseif event == "SPELL_UPDATE_COOLDOWN" then
                if self.cast:IsShown() and Get("InterruptColor") then UpdateCast() end
            elseif isPlayer and (event == "PLAYER_TARGET_CHANGED" or event == "COMBO_TARGET_CHANGED") then X.Resources(self)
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
        frame:SetMovable(not follower)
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
        if frame.extras then
            ChooseTexture(frame.health, "HealthTexture")
            ChooseTexture(frame.power, "PowerTexture")
            X.Minis(frame)
        end
        if frame.cast then frame.cast.label:SetShown(Get("SpellName")) end
        frame:ClearAllPoints()
        local p = Get("Position")
        if follower then
            local prev, gap, direction = partyFrames[index - 1], Get("Gap"), Get("Direction")
            if direction == "up" then frame:SetPoint("BOTTOMLEFT", prev, "TOPLEFT", 0, gap)
            elseif direction == "left" then frame:SetPoint("TOPRIGHT", prev, "TOPLEFT", -gap, 0)
            elseif direction == "right" then frame:SetPoint("TOPLEFT", prev, "TOPRIGHT", gap, 0)
            else frame:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -gap) end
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
            D.Refresh(frame, nil, index)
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
        UpdateName()
        if not index then X.Signals(frame); UpdateCast() end
        UpdateLevel()
        UpdateDragon()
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
