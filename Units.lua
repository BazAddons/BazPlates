-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazPlates: what to call a unit, and what color it is
--
-- Some of what the game says about a unit can be a secret value on this
-- client: one an addon may pass along but not read or compare. Every
-- question here is asked inside pcall, and a question that cannot be
-- answered gives the plain answer rather than an error.
---------------------------------------------------------------------------
local host = BazPlates
local Units = {}
host.Units = Units

-- The answer, or the fallback when the question touched a secret.
function Units.Read(fn, fallback)
    local ok, value = pcall(fn)
    if not ok then return fallback end
    return value
end

-- Whether two unit tokens are the same unit. One we may not compare counts
-- as not the same, which leaves a plate plain instead of marking the
-- wrong one.
function Units.IsUnit(a, b)
    if not (a and b and UnitIsUnit) then return false end
    return Units.Read(function() return UnitIsUnit(a, b) and true or false end, false)
end

Units.COLORS = {
    offline  = { 0.35, 0.35, 0.40, 1 },
    dead     = { 0.45, 0.45, 0.45, 1 },
    alive    = { 0.10, 0.80, 0.15, 1 },
    hostile  = { 0.78, 0.25, 0.25, 1 },
    neutral  = { 0.85, 0.72, 0.25, 1 },
    friendly = { 0.30, 0.65, 0.35, 1 },
}

-- A unit's color: its class color when asked for and it has one, else
-- whether it will fight you.
function Units.Color(unit, opts)
    local C = Units.COLORS
    if not unit then return C.alive end
    opts = opts or {}
    if UnitIsConnected and not UnitIsConnected(unit) then return C.offline end
    if UnitIsDeadOrGhost and UnitIsDeadOrGhost(unit) then return C.dead end
    if opts.classColor and UnitIsPlayer(unit) then
        local class = select(2, UnitClass(unit))
        local color = Units.Read(function()
            local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
            if c then return { c.r + 0, c.g + 0, c.b + 0, 1 } end
        end, nil)
        if color then return color end
    end
    if opts.reaction then
        local reaction = UnitReaction and UnitReaction("player", unit)
        if not reaction or reaction <= 3 then return C.hostile end
        if reaction == 4 then return C.neutral end
        return C.friendly
    end
    return C.alive
end

-- Rank, said after the level: 62+ for an elite, 62 Rare+ for a rare elite.
Units.RANKS = {
    worldboss = { label = "Boss",       suffix = " Boss" },
    rareelite = { label = "Rare Elite", suffix = " Rare+" },
    elite     = { label = "Elite",      suffix = "+" },
    rare      = { label = "Rare",       suffix = " Rare" },
}

function Units.Rank(unit)
    if not (unit and UnitClassification and UnitExists(unit)) then return nil end
    if UnitIsPlayer and UnitIsPlayer(unit) then return nil end
    return Units.RANKS[UnitClassification(unit)]
end

-- The level and rank as one piece of text, or nil for nothing to show.
-- ?? is a unit far enough above you that the number stops mattering.
function Units.LevelText(unit, opts)
    opts = opts or {}
    local rank = (opts.rank ~= false) and Units.Rank(unit) or nil
    return Units.FormatLevel(UnitLevel and UnitLevel(unit), rank, opts)
end

-- The same, from a level and rank already in hand (the settings preview
-- has no unit to ask).
function Units.FormatLevel(level, rank, opts)
    opts = opts or {}
    if opts.rank == false then rank = nil end
    if opts.level == false then return rank and rank.label or nil end
    if not level or level == 0 then return rank and rank.label or nil end
    local text = (level < 0) and "??" or tostring(level)
    return rank and (text .. rank.suffix) or text
end

-- A unit's name. On WoW Forever a player's name has a surname, which
-- UnitName gives as its second value (where retail gives the realm); the
-- game's NameUtil joins and splits it, so that is used rather than a
-- pattern of ours.
function Units.DisplayName(unit, surname)
    if not unit then return "" end
    local NameUtil = _G.NameUtil
    if NameUtil then
        local fn = surname and NameUtil.FormatUnitNameForDisplay or NameUtil.GetUnitFirstName
        if fn then
            local ok, text = pcall(fn, unit)
            if ok and text and text ~= "" then return text end
        end
    end
    return UnitName(unit) or ""
end

-- Keeps one of the game's frames hidden while wanted() says so: hidden
-- now, and again each time the game shows it. Shown again when wanted()
-- says no.
local wantedBy = setmetatable({}, { __mode = "k" })
function Units.Suppress(frame, wanted)
    if not (frame and frame.HookScript) then return end
    if wantedBy[frame] == nil then
        frame:HookScript("OnShow", function(self)
            local test = wantedBy[self]
            if test and test() and not (InCombatLockdown() and self:IsProtected()) then self:Hide() end
        end)
    end
    wantedBy[frame] = wanted
    if InCombatLockdown() and frame:IsProtected() then return end
    if wanted() then frame:Hide() elseif not frame:IsShown() then frame:Show() end
end
