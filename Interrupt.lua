-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazPlates: can you stop that cast?
--
-- Cast bar readiness describes the cooldown. The target arrow also checks
-- the actual spell's usability, range and any active global cooldown.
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

-- C_SpellBook on WoW Forever; the global on older clients.
local function Known(id)
    local isKnown = (C_SpellBook and C_SpellBook.IsSpellKnown) or IsSpellKnown
    local ok, known = pcall(isKnown, id)
    return ok and not Secret(known) and known == true
end

function Interrupt.Spell()
    local _, class = UnitClass("player")
    if cachedFor == class and cached ~= nil then return cached or nil end
    cachedFor, cached = class, false
    local IsKnown = (C_SpellBook and C_SpellBook.IsSpellKnown) or IsSpellKnown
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
    Interrupt.RefreshArrow()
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


-- The target arrow uses a stricter check than the cast bar. Every check
-- must succeed before claiming that the player's interrupt is ready.
local function PlainResult(fn, ...)
    if not fn then return nil end
    local ok, result = pcall(fn, ...)
    if ok and not Secret(result) then return result end
end

local function OffCooldown(id)
    local info = PlainResult(C_Spell.GetSpellCooldown, id)
    if type(info) ~= "table" then return false end
    if Secret(info.isEnabled) or info.isEnabled == false then return false end
    local active = info.isActive
    if not Secret(active) and active == true then return false end
    local start, duration = info.startTime, info.duration
    if not Secret(start) and not Secret(duration) and type(start) == "number" and type(duration) == "number" then
        return start <= 0 or duration <= 0 or start + duration <= GetTime()
    end
    return not Secret(active) and active == false
end

local function CanUse(id, unit)
    if PlainResult(C_Spell.IsSpellUsable, id) ~= true then return false end
    local inRange = PlainResult(C_Spell.IsSpellInRange, id, unit)
    return (inRange == true or inRange == 1) and OffCooldown(id)
end

function Interrupt.ReadySpell(unit)
    if not C_Spell or PlainResult(UnitIsDeadOrGhost, "player") ~= false then return nil end
    if UnitCanAttack and PlainResult(UnitCanAttack, "player", unit) ~= true then return nil end
    local id = Interrupt.Spell()
    if not id then return nil end
    if CanUse(id, unit) then return id end
    if Interrupt.override and Interrupt.override > 0 then return nil end

    -- A warrior may know both interrupts, but only one is usable in the
    -- current stance or with the equipped weapon.
    local _, class = UnitClass("player")
    for _, alternative in ipairs(SPELLS[class or ""] or {}) do
        if alternative ~= id and Known(alternative) and CanUse(alternative, unit) then return alternative end
    end
end

-- The arrow texture is already gold, so white preserves its normal color.
local arrowGold = CreateColor(1, 1, 1, 1)
local arrowReady = CreateColor(0.28, 1, 0.28, 1)
local arrowWaiting = CreateColor(1, 0.48, 0.22, 1)

function Interrupt.PaintArrow(arrow, notInterruptible, ready)
    local secret = Secret(notInterruptible)
    if secret and arrow.SetVertexColorFromBoolean then
        arrow:SetVertexColorFromBoolean(notInterruptible, arrowGold, ready and arrowReady or arrowWaiting)
    elseif not secret and notInterruptible == false then
        arrow:SetVertexColor((ready and arrowReady or arrowWaiting):GetRGBA())
    else
        arrow:SetVertexColor(arrowGold:GetRGBA())
    end
end

local tracked
local arrowTicker = CreateFrame("Frame")
arrowTicker:Hide()

function Interrupt.RefreshArrow()
    local plate = tracked
    if not plate then return end
    local flag
    if plate:IsVisible() and plate.arrow:IsShown() and host.Units.IsUnit(plate.unit, "target") then
        local name, _, _, _, endMs, _, _, notInterruptible = UnitCastingInfo("target")
        if not Secret(name) and name == nil and UnitChannelInfo then
            name, _, _, _, endMs, _, notInterruptible = UnitChannelInfo("target")
        end
        if (Secret(name) or name ~= nil)
            and (Secret(endMs) or type(endMs) == "number" and endMs > GetTime() * 1000) then
            flag = notInterruptible
        end
    end
    local ready = false
    if Secret(flag) or flag == false then
        ready = Interrupt.ReadySpell("target") ~= nil
    end
    Interrupt.PaintArrow(plate.arrow, flag, ready)
end

function Interrupt.TrackArrow(plate, wanted)
    if wanted then
        if tracked and tracked ~= plate then Interrupt.PaintArrow(tracked.arrow) end
        tracked = plate
        arrowTicker:Show()
        Interrupt.RefreshArrow()
    else
        if tracked == plate then
            tracked = nil
            arrowTicker:Hide()
        end
        Interrupt.PaintArrow(plate.arrow)
    end
end

-- Range and ability usability can change without a spellcast event.
local elapsed = 0
arrowTicker:SetScript("OnUpdate", function(_, delta)
    elapsed = elapsed + delta
    if elapsed < 0.1 then return end
    elapsed = 0
    Interrupt.RefreshArrow()
end)
