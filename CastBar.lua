-- SPDX-License-Identifier: GPL-2.0-or-later
---------------------------------------------------------------------------
-- BazPlates: the cast bar
--
-- What the unit is casting and whether you can stop it: green when you can
-- interrupt it now, amber when your interrupt is on cooldown, red when
-- nobody can. See Interrupt.lua.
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
    return bar
end

local function Fill(bar, unit)
    local name, _, _, startMs, endMs, _, _, notInterruptible = UnitCastingInfo(unit)
    if name == nil and UnitChannelInfo then
        name, _, _, startMs, endMs, _, notInterruptible = UnitChannelInfo(unit)
    end
    if name == nil then return false end

    bar.fill:SetMinMaxValues(startMs, endMs)
    bar.fill:SetValue(GetTime() * 1000)
    if Setting("castSpellName") ~= false then bar:SetFormattedText("%s", name) else bar:SetText("") end
    host.Interrupt.PaintFill(bar.fill, notInterruptible)
    return true
end

function CastBar.Update(plate)
    local bar = plate and plate.cast
    local unit = plate and plate.unit
    if not bar then return end
    if unit and plate:IsShown() and Setting("castBar") ~= false and host:UnitWants(unit, "showPlate") and Fill(bar, unit) then
        bar:Show()
    else
        bar:Hide()
    end
end

-- One driver for every cast bar, stopping itself when nothing is casting.
local ticker
local function Tick()
    local any = false
    for _, plate in pairs(host.Plates:Active()) do
        local bar = plate.cast
        if bar and bar:IsShown() then
            any = true
            bar.fill:SetValue(GetTime() * 1000)
        end
    end
    if not any then ticker:Hide() end
end

function CastBar.Driving()
    if not ticker then
        ticker = CreateFrame("Frame")
        ticker:SetScript("OnUpdate", Tick)
    end
    ticker:Show()
end

function CastBar.Layout(plate)
    local bar = plate and plate.cast
    if not bar then return end
    bar:SetBarSize(tonumber(Setting("width")) or 110, tonumber(Setting("castHeight")) or 6)
    bar:ClearAllPoints()
    bar:SetPoint("TOP", plate.health, "BOTTOM", 0, -2)
    bar:SetTextStyle(host:FontPath(Setting("fontFace")) or STANDARD_TEXT_FONT, tonumber(Setting("castTextSize")) or 8)
end
