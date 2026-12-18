-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazPlates: can you stop that cast?
--
-- Readiness describes the cooldown, not range, stance or resources.
--
--   ready    you have one and it is off cooldown
--   waiting  you have one and it is not
--   none     no known interrupt
--   unknown  cooldown data is unavailable or restricted
--
-- Whether the cast itself can be interrupted is never read: on any unit
-- but you and your pet it is a secret value. A bar hands its own pair of
-- colors to SetVertexColorFromBoolean and the game picks within it.
---------------------------------------------------------------------------
local host = BazPlates
local Interrupt = {}
host.Interrupt = Interrupt

-- From the spellbook rather than the class alone: a warrior has Pummel or
-- Shield Bash, and a druid has Feral Charge only in bear form. The setting
-- names a spell when this list misses one.
local SPELLS = {
    WARRIOR = { 6552, 72 },      -- Pummel, Shield Bash
    ROGUE   = { 1766 },          -- Kick
    MAGE    = { 2139 },          -- Counterspell
    SHAMAN  = { 8042 },          -- Earth Shock
    DRUID   = { 16979 },         -- Feral Charge
}

local cached, cachedFor

function Interrupt.SetOverride(spellID)
    Interrupt.override = tonumber(spellID)
    cached, cachedFor = nil, nil
end

local function Secret(value)
    return issecretvalue and issecretvalue(value)
end

function Interrupt.Spell()
    local _, class = UnitClass("player")
    if cachedFor == class and cached ~= nil then return cached or nil end
    cachedFor, cached = class, false
    -- C_SpellBook on WoW Forever; the global on older clients.
    local IsKnown = (C_SpellBook and C_SpellBook.IsSpellKnown) or IsSpellKnown
    local function Known(id)
        local ok, known = pcall(IsKnown, id)
        return ok and not Secret(known) and known
    end
    local override = Interrupt.override
    if override and override > 0 then
        -- An unknown explicit choice must not silently use a different spell.
        if not IsKnown or Known(override) then cached = override end
    else
        for _, id in ipairs(SPELLS[class or ""] or {}) do
            if Known(id) then cached = id break end
        end
    end
    return cached or nil
end

local watcher = CreateFrame("Frame")
watcher:SetScript("OnEvent", function()
    cached, cachedFor = nil, nil
    if host.CastBar then host.CastBar.RefreshInterrupts() end
end)
for _, event in ipairs({ "LEARNED_SPELL_IN_SKILL_LINE", "SPELLS_CHANGED", "UPDATE_SHAPESHIFT_FORM", "PLAYER_ENTERING_WORLD" }) do
    pcall(watcher.RegisterEvent, watcher, event)
end

function Interrupt.State()
    local id = Interrupt.Spell()
    if not id then return "none" end
    local getCooldown = C_Spell and C_Spell.GetSpellCooldown
    if not getCooldown then return "unknown" end
    local ok, info = pcall(getCooldown, id)
    if not ok or Secret(info) or type(info) ~= "table" then return "unknown" end
    if not Secret(info.isEnabled) and info.isEnabled == false then return "unknown" end

    local start, duration = info.startTime, info.duration
    if not Secret(start) and not Secret(duration) and type(start) == "number" and type(duration) == "number" then
        -- A global cooldown alone shouldn't make every cast flicker amber.
        if start <= 0 or duration <= 1.6 then return "ready" end
        return start + duration <= GetTime() and "ready" or "waiting"
    end
    -- In combat the times may be secret but plain flags can still be useful.
    local active, gcd = info.isActive, info.isOnGCD
    if not Secret(gcd) and gcd == true then return "ready" end
    if not Secret(active) then
        if active == false then return "ready" end
        if active == true and not Secret(gcd) and gcd == false then return "waiting" end
    end
    return "unknown"
end

Interrupt.COLORS = {
    never = { 0.85, 0.20, 0.20 },  -- nobody can interrupt this
    now   = { 0.25, 0.90, 0.35 },  -- interrupt off cooldown
    wait  = { 0.95, 0.70, 0.20 },  -- you could, once your interrupt is ready
    none  = { 0.55, 0.65, 0.80 },  -- no interrupt or missing information
}

local colors = {}
for key, c in pairs(Interrupt.COLORS) do
    colors[key] = CreateColor(c[1], c[2], c[3], 1)
end

-- The color for a cast nobody can interrupt, then the one for any other.
function Interrupt.Pair()
    local state = Interrupt.State()
    if state == "ready" then return colors.never, colors.now end
    if state == "waiting" then return colors.never, colors.wait end
    return colors.never, colors.none
end

-- Colors a bar's fill from a cast's interruptible flag without reading it.
-- A missing flag is unknown even when the player's spell is ready.
function Interrupt.PaintFill(fill, notInterruptible, never, other)
    local texture = fill and fill.GetStatusBarTexture and fill:GetStatusBarTexture()
    if not texture then return end
    local secret = Secret(notInterruptible)
    if not secret and notInterruptible == nil then
        texture:SetVertexColor(colors.none:GetRGBA())
        return
    end
    if not never then never, other = Interrupt.Pair() end
    if texture.SetVertexColorFromBoolean then
        texture:SetVertexColorFromBoolean(notInterruptible, never, other)
    elseif secret then
        texture:SetVertexColor(colors.none:GetRGBA())
    else
        texture:SetVertexColor((notInterruptible and never or other):GetRGBA())
    end
end
