-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazPlates: can you stop that cast?
--
-- Three answers about your own interrupt:
--
--   ready    you have one and it is off cooldown
--   waiting  you have one and it is not
--   none     you have no interrupt at all
--
-- "none" is kept apart so a class without an interrupt never sees green,
-- the color that means "stop it now".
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

function Interrupt.Spell()
    local override = tonumber(Interrupt.override)
    if override and override > 0 then return override end
    local _, class = UnitClass("player")
    if cachedFor == class and cached ~= nil then return cached or nil end
    cachedFor, cached = class, false
    -- C_SpellBook on WoW Forever and retail; the global on older clients.
    local IsKnown = (C_SpellBook and C_SpellBook.IsSpellKnown) or IsSpellKnown
    for _, id in ipairs(SPELLS[class or ""] or {}) do
        local ok, known = pcall(IsKnown, id)
        if ok and known then cached = id break end
    end
    return cached or nil
end

local watcher = CreateFrame("Frame")
watcher:SetScript("OnEvent", function() cached, cachedFor = nil, nil end)
for _, event in ipairs({ "LEARNED_SPELL_IN_SKILL_LINE", "SPELLS_CHANGED", "UPDATE_SHAPESHIFT_FORM", "PLAYER_ENTERING_WORLD" }) do
    pcall(watcher.RegisterEvent, watcher, event)
end

function Interrupt.State()
    local id = Interrupt.Spell()
    if not id then return "none" end
    local ok, info = pcall(function() return C_Spell and C_Spell.GetSpellCooldown and C_Spell.GetSpellCooldown(id) end)
    if not (ok and type(info) == "table") then return "ready" end
    -- Retail hides cooldown times in combat ("secret" values); comparing
    -- one taints the addon. Then the plain flags are used, if readable.
    local function secret(v) return issecretvalue and issecretvalue(v) end
    if secret(info.startTime) or secret(info.duration) then
        local active, gcd = info.isActive, info.isOnGCD
        if secret(active) or active == nil then return "ready" end
        if not active or (not secret(gcd) and gcd) then return "ready" end
        return "waiting"
    end
    local start = tonumber(info.startTime) or 0
    local duration = tonumber(info.duration) or 0
    if start <= 0 or duration <= 0 then return "ready" end
    -- The global cooldown does not count, or every cast would flicker amber.
    if duration <= 1.6 then return "ready" end
    return ((start + duration) <= GetTime()) and "ready" or "waiting"
end

Interrupt.COLORS = {
    never = { 0.85, 0.20, 0.20 },  -- nobody can interrupt this
    now   = { 0.25, 0.90, 0.35 },  -- you can, right now
    wait  = { 0.95, 0.70, 0.20 },  -- you could, once your interrupt is ready
    none  = { 0.55, 0.65, 0.80 },  -- you have no interrupt
}

local function Color(key)
    local c = Interrupt.COLORS[key]
    return CreateColor(c[1], c[2], c[3], 1)
end

-- The color for a cast nobody can interrupt, then the one for any other.
function Interrupt.Pair()
    local state = Interrupt.State()
    if state == "ready" then return Color("never"), Color("now") end
    if state == "waiting" then return Color("never"), Color("wait") end
    return Color("never"), Color("none")
end

-- Colors a bar's fill from a cast's interruptible flag without reading it.
-- The flag may also be nil; then the ordinary color is used.
function Interrupt.PaintFill(fill, notInterruptible)
    local texture = fill and fill.GetStatusBarTexture and fill:GetStatusBarTexture()
    if not texture then return end
    local never, other = Interrupt.Pair()
    if notInterruptible == nil or not texture.SetVertexColorFromBoolean then
        texture:SetVertexColor(other:GetRGBA())
        return
    end
    texture:SetVertexColorFromBoolean(notInterruptible, never, other)
end
