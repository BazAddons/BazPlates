-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazPlates: the cast bar
--
-- Green and amber describe your interrupt cooldown. Red means the spell
-- cannot be interrupted. Blue means no interrupt or unknown data.
--
-- None of it is read. The cast's name, times and interruptible flag can
-- all be secret values: the times go to SetMinMaxValues with an ordinary
-- clock reading as the value, the name to SetFormattedText, and the flag
-- to SetVertexColorFromBoolean. The game works out what to draw.
---------------------------------------------------------------------------
local host = BazPlates

local CastBar = {}
host.CastBar = CastBar

local function Setting(key) return host:Get(key) end

function CastBar.Build(plate)
    if plate.cast then return plate.cast end
    local bar = host.CreateBar(plate)
    bar:SetFrameLevel((plate:GetFrameLevel() or 1) + 2)
    bar:Hide()
    plate.cast = bar
    bar.spellIcon = bar:CreateTexture(nil, "OVERLAY")
    bar.spellIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    bar.spellIcon:Hide()
    bar.remaining = bar.fill:CreateFontString(nil, "OVERLAY")
    bar.remaining:SetFont(STANDARD_TEXT_FONT, 7, "OUTLINE")
    if bar.remaining.SetSmoothScaling then bar.remaining:SetSmoothScaling(true) end
    bar.remaining:SetJustifyH("RIGHT")
    bar.remaining:Hide()
    -- The client can hide the carrier without removing the unit token.
    -- Its children get these scripts even if their own shown flag stays set.
    plate:HookScript("OnHide", CastBar.Stop)
    plate:HookScript("OnShow", function(p)
        if p.unit then CastBar.Update(p) end
    end)
    return bar
end

local function Missing(value)
    return not (issecretvalue and issecretvalue(value)) and value == nil
end

local function Plain(value) return not (issecretvalue and issecretvalue(value)) end

local function Remaining(bar)
    if Setting("castRemaining") == false then bar.remaining:Hide() return end
    local seconds
    if bar.duration then
        local ok, value = pcall(function() return bar.duration:GetRemainingDuration() end)
        if ok then seconds = value end
    end
    if Missing(seconds) and bar.endMs then
        seconds = math.max(0, bar.endMs / 1000 - GetTime())
    end
    local available = not Missing(seconds)
    bar.remaining:SetShown(available)
    if available then
        local ok = pcall(bar.remaining.SetFormattedText, bar.remaining, "%.1fs", seconds)
        if not ok then bar.remaining:Hide() end
    end
end

local function Fill(bar, unit, never, other)
    local name, _, texture, startMs, endMs, _, _, notInterruptible = UnitCastingInfo(unit)
    local durationAPI = UnitCastingDuration
    if Missing(name) and UnitChannelInfo then
        name, _, texture, startMs, endMs, _, notInterruptible = UnitChannelInfo(unit)
        durationAPI = UnitChannelDuration
    end
    if Missing(name) or Missing(startMs) or Missing(endMs) then return false end

    bar.fill:SetMinMaxValues(startMs, endMs)
    bar.fill:SetValue(GetTime() * 1000)
    if Setting("castSpellName") ~= false then bar:SetFormattedText("%s", name) else bar:SetText("") end
    local hasIcon = Setting("castIcon") ~= false and not Missing(texture)
    bar.spellIcon:SetShown(hasIcon)
    if hasIcon then bar.spellIcon:SetTexture(texture) end
    bar.endMs = Plain(endMs) and type(endMs) == "number" and endMs or nil
    bar.duration = nil
    if Setting("castRemaining") ~= false and durationAPI then
        local ok, duration = pcall(durationAPI, unit)
        if ok and Plain(duration) then bar.duration = duration end
    end
    Remaining(bar)
    host.Interrupt.PaintFill(bar.fill, notInterruptible, never, other)
    return true
end

-- A cast can first be seen on login, adoption, target reveal or a spell
-- event. All four paths enroll it here and share one clock.
local casting = {}
local ticker = CreateFrame("Frame")
ticker:Hide()
ticker:SetScript("OnUpdate", function()
    local now = GetTime() * 1000
    for plate in pairs(casting) do
        plate.cast.fill:SetValue(now)
        Remaining(plate.cast)
    end
end)

function CastBar.Stop(plate)
    if not casting[plate] then return end
    casting[plate] = nil
    plate.cast:Hide()
    plate.cast:SetText("")
    plate.cast.remaining:Hide()
    plate.cast.spellIcon:Hide()
    plate.cast.duration, plate.cast.endMs = nil, nil
    if not next(casting) then ticker:Hide() end
end

function CastBar.Update(plate, never, other)
    local bar = plate and plate.cast
    local unit = plate and plate.unit
    if not bar then return end
    if unit and plate:IsVisible() and Setting("castBar") ~= false and Fill(bar, unit, never, other) then
        if not casting[plate] then
            casting[plate] = true
            bar:Show()
            ticker:Show()
        end
    else
        CastBar.Stop(plate)
    end
end

-- Re-read the per-unit flag through the native color path, sharing one
-- player cooldown lookup across the casts currently on screen.
function CastBar.RefreshInterrupts()
    if not next(casting) then return end
    local never, other = host.Interrupt.Pair()
    for plate in pairs(casting) do CastBar.Update(plate, never, other) end
end

function CastBar.Layout(plate)
    local bar = plate and plate.cast
    if not bar then return end
    bar:SetBarSize(tonumber(Setting("width")) or 110, tonumber(Setting("castHeight")) or 6)
    bar:ClearAllPoints()
    local anchor = plate.power and plate.power:IsShown() and plate.power or plate.health
    bar:SetPoint("TOP", anchor, "BOTTOM", 0, -2)
    local font = host:FontPath(Setting("fontFace")) or STANDARD_TEXT_FONT
    local size = tonumber(Setting("castTextSize")) or 8
    bar:SetTextStyle(font, size)
    bar.text:ClearAllPoints()
    bar.text:SetPoint("LEFT", bar.fill, "LEFT", 2, 0)
    bar.text:SetPoint("RIGHT", bar.fill, "RIGHT", Setting("castRemaining") ~= false and -28 or -2, 0)
    bar.remaining:ClearAllPoints()
    bar.remaining:SetPoint("RIGHT", bar.fill, "RIGHT", -2, 0)
    bar.remaining:SetFont(font, math.max(7, size - 1), "OUTLINE")
    local iconSize = tonumber(Setting("castIconSize")) or 14
    bar.spellIcon:SetSize(iconSize, iconSize)
    bar.spellIcon:ClearAllPoints()
    bar.spellIcon:SetPoint("RIGHT", bar, "LEFT", -3, 0)
end
