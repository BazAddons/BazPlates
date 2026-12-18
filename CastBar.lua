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

local function Fill(bar, unit, never, other)
    local name, _, _, startMs, endMs, _, _, notInterruptible = UnitCastingInfo(unit)
    if Missing(name) and UnitChannelInfo then
        name, _, _, startMs, endMs, _, notInterruptible = UnitChannelInfo(unit)
    end
    if Missing(name) or Missing(startMs) or Missing(endMs) then return false end

    bar.fill:SetMinMaxValues(startMs, endMs)
    bar.fill:SetValue(GetTime() * 1000)
    if Setting("castSpellName") ~= false then bar:SetFormattedText("%s", name) else bar:SetText("") end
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
    for plate in pairs(casting) do plate.cast.fill:SetValue(now) end
end)

function CastBar.Stop(plate)
    if not casting[plate] then return end
    casting[plate] = nil
    plate.cast:Hide()
    plate.cast:SetText("")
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
    bar:SetPoint("TOP", plate.health, "BOTTOM", 0, -2)
    bar:SetTextStyle(host:FontPath(Setting("fontFace")) or STANDARD_TEXT_FONT, tonumber(Setting("castTextSize")) or 8)
end
