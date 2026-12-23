-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazPlates: the plates
--
-- The game makes the plates and moves them: it hands one to a unit as it
-- comes into view, takes it back when it goes, and places every one in
-- the world each frame. BazPlates changes only how a plate looks. The
-- game's own art is hidden and ours hangs on the same frame, so it moves,
-- fades, stacks and clicks with it.
--
-- Two rules:
--
-- Never keep a plate by its unit token. "nameplate3" is a slot, handed to
-- somebody else the moment the first unit goes. Ours are kept against the
-- game's plate, and the token is read fresh each time.
--
-- Never destroy one. The game reuses plates constantly, so ours are reused
-- too: hidden, pooled, and handed out again with a new unit.
---------------------------------------------------------------------------
local host = BazPlates
local Units = host.Units
local Skin = host.BazSkin

local Plates = {}
host.Plates = Plates

-- [the game's plate] = ours, for every plate on screen.
local active = {}
local pool = {}
-- [unit token] = ours. Unit events also fire for tokens such as
-- "targettarget", which the game's plate lookup refuses; asking our own
-- map lets anything we were never given simply miss.
local byUnit = {}

-- Room above the bar for the name.
local NAME_ROOM = 14

local function Setting(key) return host:Get(key) end
-- How far "Room for quest marks" lifts a plate: about the height of the
-- game's ! and ? at normal camera distance.
local QUEST_MARK_ROOM = 26

local function Font(text)
    return host:FontPath(Setting("fontFace"), text) or STANDARD_TEXT_FONT
end

local function SetFont(fontString, text, size)
    local ok = pcall(fontString.SetFont, fontString, Font(text), size, "OUTLINE")
    if not ok then fontString:SetFont(STANDARD_TEXT_FONT, size, "OUTLINE") end
end

---------------------------------------------------------------------------
-- The game's plate: hidden, not faded. This client refuses an addon
-- setting the alpha of a frame it does not own, and the plate is not a
-- protected frame, so hiding it works even in combat.
---------------------------------------------------------------------------

local suppressed = setmetatable({}, { __mode = "k" })

local function SuppressStock(nameplate)
    local frame = nameplate and nameplate.UnitFrame
    if not frame then return end
    suppressed[frame] = true
    Units.Suppress(frame, function() return suppressed[frame] == true end)
end

local function RestoreStock(nameplate)
    local frame = nameplate and nameplate.UnitFrame
    if not frame then return end
    suppressed[frame] = nil
    Units.Suppress(frame, function() return false end)
end

---------------------------------------------------------------------------
-- What a plate says
---------------------------------------------------------------------------

local function PlateGuild(unit)
    if Setting("showGuild") ~= true or not (unit and GetGuildInfo) then return nil end
    local ok, guild = pcall(GetGuildInfo, unit)
    if not (ok and guild and guild ~= "") then return nil end
    return "<" .. guild .. ">"
end

-- Threat goes from one game function to the next without being read: the
-- status can be a secret value, which may be passed along but not compared.
local function ThreatColor(unit)
    if Setting("threatColor") ~= true or not (unit and UnitThreatSituation and GetThreatStatusColor) then return nil end
    if UnitReaction and (UnitReaction("player", unit) or 0) > 4 then return nil end
    local ok, status = pcall(UnitThreatSituation, "player", unit)
    if not ok or status == nil then return nil end
    local fine, r, g, b = pcall(GetThreatStatusColor, status)
    if not fine or r == nil then return nil end
    return { r, g, b, 1 }
end

-- Whether this hostile unit is attacking you: true, false, or nil when the
-- game will not say (a secret value), which shows no mark.
local function HasAggro(unit)
    if Setting("aggroMark") == false or not (unit and UnitDetailedThreatSituation) then return nil end
    if UnitReaction and (UnitReaction("player", unit) or 0) > 4 then return nil end
    local ok, tanking = pcall(function() return UnitDetailedThreatSituation("player", unit) and true or false end)
    if not ok then return nil end
    return tanking
end

---------------------------------------------------------------------------
-- One of ours
---------------------------------------------------------------------------

-- The corner cut of the plate bars (see Bar.lua), and how much a cut
-- grows per pixel further out to keep a ring's edges parallel to it.
local BAR_CHAMFER = 2
local SLANT = 2 - math.sqrt(2)

local function Ring(plate, out, color)
    local holder = CreateFrame("Frame", nil, plate)
    holder:SetPoint("TOPLEFT", plate.health, -out, out)
    holder:SetPoint("BOTTOMRIGHT", plate.health, out, -out)
    holder:SetFrameLevel(plate:GetFrameLevel())
    Skin.CreateBorder(holder, { bands = { { thickness = 2, color = color } }, fillAlpha = 0,
        chamfer = BAR_CHAMFER + out * SLANT })
    holder:Hide()
    return holder
end

-- The game rescales every plate with distance. Text that is not smooth
-- scaled is drawn at the nearest whole font size and stretched to fit,
-- which blurs it; the game's own plate text turns this on for that reason.
local function Text(parent)
    local text = parent:CreateFontString(nil, "OVERLAY")
    if text.SetSmoothScaling then text:SetSmoothScaling(true) end
    return text
end

-- The arrow over your target: the gold one from BazPlates' icon.
local ARROW_FILE = "Interface\\AddOns\\BazPlates\\Media\\TargetArrow"
local ARROW_GAP = 2
local ARROW_BOB = 3

local function Arrow(plate)
    local arrow = plate:CreateTexture(nil, "OVERLAY")
    arrow:SetTexture(ARROW_FILE)
    arrow:Hide()
    -- A slow bob, enough to catch the eye and no more.
    local bob = arrow:CreateAnimationGroup()
    bob:SetLooping("BOUNCE")
    local move = bob:CreateAnimation("Translation")
    move:SetOffset(0, -ARROW_BOB)
    move:SetDuration(0.6)
    move:SetSmoothing("IN_OUT")
    arrow.bob = bob
    return arrow
end

-- One plate, for the game's plate to carry or, given a parent, for the
-- settings preview to show.
local function Build(parent)
    local plate = CreateFrame("Frame", nil, parent or UIParent)
    if not parent then plate:SetFrameStrata("BACKGROUND") end

    plate.health = host.CreateBar(plate)
    plate.health:SetPoint("BOTTOMLEFT")
    plate.health:SetPoint("BOTTOMRIGHT")

    plate.name = Text(plate)
    plate.name:SetJustifyH("CENTER")
    plate.name:SetWordWrap(false)

    -- Above the name: the guild is the least urgent line, so it sits
    -- furthest from the bar.
    plate.guild = Text(plate)
    plate.guild:SetPoint("BOTTOM", plate.name, "TOP", 0, 1)
    plate.guild:SetJustifyH("CENTER")
    plate.guild:SetWordWrap(false)
    plate.guild:Hide()

    plate.level = Text(plate.health.fill)

    if host.CastBar then host.CastBar.Build(plate) end

    -- Gold around your target; red, further out, around what is attacking
    -- you. Both can be true at once, so neither replaces the other. Each is
    -- a ring cut at the corners like the bar's border, its cut grown by
    -- how far out it sits so the edges stay parallel.
    plate.mark = Ring(plate, 2, Skin.colors.gold)
    plate.aggro = Ring(plate, 4, { 0.85, 0.12, 0.10, 1 })
    plate.focus = Ring(plate, 6, { 0.3, 0.72, 1, 1 })
    host.Indicators.Build(plate)
    plate.health:SetFrameLevel(plate:GetFrameLevel() + 2)
    host.Auras.Build(plate)
    -- Blizzard requires this template on frames anchored to an aura group.
    -- Let the engine place the arrow without reading the group's dimensions.
    if host.Auras.SupportsTargetRow() then
        plate.arrowAnchor = CreateFrame("Frame", nil, plate, "DisableUntrustedLayoutScriptsTemplate")
        plate.arrow = Arrow(plate.arrowAnchor)
        plate.arrow:SetAllPoints(plate.arrowAnchor)
    else
        plate.arrow = Arrow(plate)
    end

    return plate
end
Plates.Build = Build

local function Acquire(nameplate)
    local ours = table.remove(pool) or Build()
    ours:SetParent(nameplate)
    ours:ClearAllPoints()
    ours:SetPoint("CENTER", nameplate, "CENTER", 0, 0)
    ours:Show()
    return ours
end

local function HidePlate(ours)
    host.Interrupt.TrackArrow(ours, false)
    if host.CastBar then host.CastBar.Stop(ours) end
    host.Auras.Clear(ours)
    host.Indicators.Clear(ours)
    ours.focus:Hide()
    ours:Hide()
end

local function Release(ours)
    HidePlate(ours)
    ours:SetParent(UIParent)
    ours.unit = nil
    pool[#pool + 1] = ours
end

-- Everything a plate may show, answered once for a kind of unit.
function Plates.WantsFor(kindId)
    return {
        plate = host:KindWants(kindId, "showPlate"),
        bar = host:KindWants(kindId, "showBar"),
        name = host:KindWants(kindId, "showName"),
        level = host:KindWants(kindId, "showLevel"),
        rank = host:KindWants(kindId, "showRank"),
        classColor = host:KindWants(kindId, "classColor"),
    }
end

-- The same, for the unit standing there.
local function Wants(unit)
    return Plates.WantsFor(host:KindFor(unit).id)
end

function Plates:UpdateHealth(ours)
    local unit = ours and ours.unit
    if not (unit and UnitExists(unit)) then return end
    local wants = Wants(unit)
    ours.health:SetShown(wants.bar)
    if not wants.bar then
        ours.aggro:Hide()
        ours.healthValue:Hide()
        ours.execute:Hide()
        return
    end

    -- Value and maximum straight to the bar: health can be secret.
    local value, maximum = UnitHealth(unit), UnitHealthMax(unit)
    ours.health:SetValue(value, maximum)
    host.Indicators.UpdateHealth(ours, value, maximum)
    ours.aggro:SetShown(HasAggro(unit) == true)
    ours.health:SetFillColor(ThreatColor(unit) or Units.Color(unit, { classColor = wants.classColor, reaction = true }))
end

function Plates:UpdateName(ours)
    local unit = ours and ours.unit
    if not (unit and UnitExists(unit)) then return end
    local wants = Wants(unit)
    local name = Units.DisplayName(unit, Setting("showSurname") ~= false)
    local color = Units.Color(unit, { classColor = wants.classColor, reaction = true })
    local level = Units.LevelText(unit, { level = wants.level, rank = wants.rank })
    Plates.PaintName(ours, wants, name, color, level, wants.name and PlateGuild(unit) or nil)
end

-- The name, level and guild lines, from what was read: by UpdateName for
-- a unit, or made up by the settings preview.
function Plates.PaintName(ours, wants, name, color, level, guild)
    local size = tonumber(Setting("nameSize")) or 9

    ours.name:SetShown(wants.name)
    SetFont(ours.name, name, size)
    ours.name:SetText(name)
    ours.name:SetTextColor(unpack(color))

    ours.level:SetShown(level and true or false)
    if level then
        SetFont(ours.level, level, math.max(7, size - 1))
        ours.level:SetText(level)
        ours.level:SetTextColor(unpack(Skin.colors.text))
    end

    ours.guild:SetShown(guild ~= nil)
    if guild then
        SetFont(ours.guild, guild, math.max(6, size - 2))
        ours.guild:SetText(guild)
        ours.guild:SetTextColor(unpack(Skin.colors.textMuted))
    end
end

function Plates:UpdateTarget(ours)
    local unit = ours and ours.unit
    local isTarget = unit and Units.IsUnit(unit, "target") or false
    Plates.PaintTarget(ours, isTarget, UnitExists("target") and true or false, unit and host:UnitWants(unit, "showBar"))
    host.Interrupt.TrackArrow(ours, isTarget and ours.arrow:IsShown() and Setting("targetInterruptArrow") ~= false)
    self:UpdateAuras(ours, isTarget)
    self:UpdateFocus(ours)
    host.Indicators.UpdatePower(ours, isTarget)
end

function Plates:UpdateFocus(ours)
    ours.focus:SetShown(Setting("focusMark") ~= false and ours.health:IsShown()
        and ours.unit and Units.IsUnit(ours.unit, "focus") and not Units.IsUnit(ours.unit, "target") or false)
end

function Plates:UpdateAuras(ours, isTarget)
    if ours:IsShown() and host.Auras.ShouldShow(ours.unit, isTarget) then
        if not (isTarget and host.Auras.UseTarget(ours)) then
            host.Auras.Set(ours, host.Auras.Read(ours.unit, isTarget))
        end
    else
        host.Auras.Clear(ours)
    end
    Plates.LayoutTop(ours, ours.health:IsShown())
end

-- The border, the arrow, and how the plate stands against the rest.
function Plates.PaintTarget(ours, isTarget, anyTarget, hasBar)
    ours.mark:SetShown((Setting("targetMark") ~= false and isTarget and hasBar) and true or false)

    local arrow = isTarget and Setting("targetArrow") == true
    ours.arrow:SetShown(arrow)
    if arrow and not ours.arrow.bob:IsPlaying() then ours.arrow.bob:Play()
    elseif not arrow then ours.arrow.bob:Stop() end

    -- With no target, nothing fades: there is nothing to stand out.
    local fade = tonumber(Setting("nonTargetAlpha")) or 100
    local grow = tonumber(Setting("targetScale")) or 100
    ours:SetAlpha((isTarget or not anyTarget) and 1 or (fade / 100))
    ours:SetScale((isTarget and grow or 100) / 100)
end

-- A plate the game makes only so you can interact with something: a
-- corpse to loot or skin, or a herb, vein or chest (another addon, or the
-- game's soft targeting, can ask for these). It isn't a creature to fight,
-- so it gets no health bar.
local function InteractOnly(unit)
    local function Is(fn)
        if not fn then return false end
        local ok, value = pcall(fn, unit)
        return ok and not (issecretvalue and issecretvalue(value)) and value == true
    end
    if Is(UnitIsGameObject) then return true end
    return Is(UnitIsDead) and not Is(UnitIsPlayer)
end

-- Whose plate shows: ours, the game's, or neither.
function Plates:Decide(ours)
    local unit = ours and ours.unit
    local nameplate = ours and ours:GetParent()
    if not (unit and nameplate) then return end

    if not Setting("enabled") then
        RestoreStock(nameplate)
        HidePlate(ours)
        return
    end
    -- A kind switched off, or a corpse or object, gets nothing at all.
    if InteractOnly(unit) or not host:UnitWants(unit, "showPlate") then
        SuppressStock(nameplate)
        HidePlate(ours)
        return
    end
    -- Out of combat, hidden if asked, except your own target.
    if Setting("combatOnly") == true and not InCombatLockdown() and not Units.IsUnit(unit, "target") then
        SuppressStock(nameplate)
        HidePlate(ours)
        return
    end
    local friendly = UnitReaction and (UnitReaction("player", unit) or 0) > 4
    if friendly and Setting("showFriendly") == false then
        RestoreStock(nameplate)
        HidePlate(ours)
        return
    end
    SuppressStock(nameplate)
    ours:Show()
end

-- Size, and where everything sits, once the name lines are painted.
function Plates.Layout(ours, hasBar)
    local width = tonumber(Setting("width")) or 110
    local height = tonumber(Setting("height")) or 10
    local nameRoom = NAME_ROOM + (ours.guild:IsShown() and (tonumber(Setting("nameSize")) or 9) or 0)
    local chrome = ours.health:GetInset() * 2

    -- A kind without a bar is a name and nothing else, and the plate
    -- shrinks to fit it.
    ours.name:ClearAllPoints()
    ours.level:ClearAllPoints()
    if hasBar then
        ours:SetSize(width + chrome, height + chrome + nameRoom)
        ours.health:SetBarSize(width, height)
        ours.name:SetPoint("BOTTOM", ours.health, "TOP", 0, 2)
        ours.level:SetPoint("RIGHT", ours.health.fill, "RIGHT", -3, 0)
    else
        ours:SetSize(width + chrome, nameRoom)
        ours.name:SetPoint("CENTER", 0, ours.guild:IsShown() and -4 or 0)
        ours.level:SetPoint("LEFT", ours.name, "RIGHT", 3, 0)
    end

    host.Indicators.Layout(ours, hasBar)
    if host.CastBar then host.CastBar.Layout(ours) end
    Plates.LayoutTop(ours, hasBar)
end

function Plates.LayoutTop(ours, hasBar)
    -- Place the arrow above the highest visible part of the plate.
    local size = tonumber(Setting("targetArrowSize")) or 20
    local top = (ours.guild:IsShown() and ours.guild) or (ours.name:IsShown() and ours.name) or (hasBar and ours.health) or ours
    top = host.Auras.Layout(ours, top)
    local anchor = ours.arrowAnchor or ours.arrow
    anchor:SetSize(size, size)
    anchor:ClearAllPoints()
    anchor:SetPoint("BOTTOM", top, "TOP", 0, ARROW_GAP + ARROW_BOB)
end

-- Size and every reading, for one plate.
function Plates:Apply(ours, targetChanged)
    local wasShown = ours:IsShown()
    self:Decide(ours)
    if not ours:IsShown() then return end
    -- A target can reveal a previously hidden plate in combat-only mode.
    if targetChanged and wasShown then self:UpdateTarget(ours); return end

    self:UpdateName(ours)
    Plates.Layout(ours, host:UnitWants(ours.unit, "showBar"))
    -- Newly shown plates already read their cast in OnShow.
    if host.CastBar and wasShown then host.CastBar.Update(ours) end

    ours:ClearAllPoints()
    -- Clear of the ! or ? the game draws over a quest giver's head.
    local lift = host:UnitWants(ours.unit, "questRoom") and QUEST_MARK_ROOM or 0
    ours:SetPoint("CENTER", ours:GetParent(), "CENTER", 0, (tonumber(Setting("offsetY")) or 0) + lift)

    self:UpdateHealth(ours)
    host.Indicators.UpdateMarkers(ours)
    self:UpdateTarget(ours)
end

function Plates:ApplyAll()
    for _, ours in pairs(active) do self:Apply(ours) end
end

function Plates:Active() return active end

function Plates:Find(unit) return unit and byUnit[unit] or nil end

---------------------------------------------------------------------------
-- Coming and going
---------------------------------------------------------------------------

function Plates:Added(unit)
    local nameplate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(unit)
    if not nameplate then return end
    if byUnit[unit] and byUnit[unit] ~= active[nameplate] then self:Removed(unit) end
    local ours = active[nameplate] or Acquire(nameplate)
    active[nameplate] = ours
    if ours.unit and ours.unit ~= unit and byUnit[ours.unit] == ours then byUnit[ours.unit] = nil end
    ours.unit = unit
    byUnit[unit] = ours
    self:Apply(ours)
end

function Plates:Removed(unit)
    local ours = byUnit[unit]
    if not ours then return end
    byUnit[unit] = nil
    for nameplate, plate in pairs(active) do
        if plate == ours then active[nameplate] = nil end
    end
    Release(ours)
end

local events = CreateFrame("Frame")
local handlers = {}
local function On(list, fn)
    for _, event in ipairs(type(list) == "table" and list or { list }) do
        handlers[event] = fn
        pcall(events.RegisterEvent, events, event)
    end
end
events:SetScript("OnEvent", function(_, event, ...)
    local fn = handlers[event]
    if fn then fn(event, ...) end
end)

-- For one unit's plate, when there is one.
local function ForUnit(fn)
    return function(_, unit)
        local ours = Plates:Find(unit)
        if ours and ours:IsShown() then fn(ours) end
    end
end

function Plates:Initialize()
    host.Auras.PrepareTarget()
    On("NAME_PLATE_UNIT_ADDED", function(_, unit) self:Added(unit) end)
    On("NAME_PLATE_UNIT_REMOVED", function(_, unit) self:Removed(unit) end)

    On({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP",
         "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_UPDATE",
         "UNIT_SPELLCAST_INTERRUPTIBLE", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE" }, function(_, unit)
        local ours = self:Find(unit)
        if ours and ours:IsShown() and host.CastBar then host.CastBar.Update(ours) end
        if host.Units.IsUnit(unit, "target") then host.Interrupt.RefreshArrow() end
    end)
    -- Your interrupt coming off cooldown recolors every cast on screen.
    On("SPELL_UPDATE_COOLDOWN", function()
        if host.CastBar then host.CastBar.RefreshInterrupts() end
        host.Interrupt.RefreshArrow()
    end)
    On("SPELL_UPDATE_USABLE", host.Interrupt.RefreshArrow)

    -- A creature that dies while its plate is up (the game may keep the
    -- plate for looting) loses it.
    On({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_THREAT_SITUATION_UPDATE", "UNIT_FLAGS" }, ForUnit(function(ours)
        if InteractOnly(ours.unit) then self:Decide(ours) return end
        self:UpdateHealth(ours)
    end))
    On("UNIT_THREAT_LIST_UPDATE", function(_, unit)
        local ours = self:Find(unit)
        if ours then
            self:UpdateHealth(ours)
        elseif Setting("threatColor") == true then
            for _, plate in pairs(active) do self:UpdateHealth(plate) end
        end
    end)
    On("UNIT_NAME_UPDATE", ForUnit(function(ours)
        self:UpdateName(ours)
        Plates.LayoutTop(ours, ours.health:IsShown())
    end))
    On("UNIT_AURA", function(_, unit)
        local ours = self:Find(unit)
        if ours and ours:IsShown() then
            if host.Auras.IsManaged(ours) then return end
            self:UpdateAuras(ours, Units.IsUnit(ours.unit, "target"))
        elseif unit == "target" or Units.IsUnit(unit, "target") then
            for _, plate in pairs(active) do
                if plate:IsShown() and Units.IsUnit(plate.unit, "target") and not host.Auras.IsManaged(plate) then
                    self:UpdateAuras(plate, true)
                end
            end
        end
    end)
    -- Either can move a unit to another kind, which may mean no plate.
    On({ "UNIT_FACTION", "UNIT_FLAGS" }, function(_, unit)
        local ours = self:Find(unit)
        if ours then self:Apply(ours) end
    end)

    On("PLAYER_FOCUS_CHANGED", function()
        for _, ours in pairs(active) do if ours:IsShown() then self:UpdateFocus(ours) end end
    end)
    On({ "RAID_TARGET_UPDATE", "QUEST_LOG_UPDATE" }, function()
        for _, ours in pairs(active) do if ours:IsShown() then host.Indicators.UpdateMarkers(ours) end end
    end)
    On({ "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER" }, function(_, unit)
        local ours = self:Find(unit)
        if ours and ours:IsShown() then
            host.Indicators.UpdatePower(ours, Units.IsUnit(ours.unit, "target"))
        elseif unit == "target" then
            for _, plate in pairs(active) do
                if plate:IsShown() and Units.IsUnit(plate.unit, "target") then host.Indicators.UpdatePower(plate, true) end
            end
        end
    end)
    On("PLAYER_TARGET_CHANGED", function()
        for _, ours in pairs(active) do self:Apply(ours, true) end
    end)
    On({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }, function()
        for _, ours in pairs(active) do
            if Setting("combatOnly") == true then
                self:Apply(ours)
            else
                self:UpdateHealth(ours)
                if ours:IsShown() then self:UpdateAuras(ours, Units.IsUnit(ours.unit, "target")) end
            end
        end
    end)
end

host:OnInitialize(function()
    host.Interrupt.SetOverride(Setting("interruptSpell"))
    Plates:Initialize()
    -- Plates already out when the addon loaded (a /reload).
    if C_NamePlate and C_NamePlate.GetNamePlates then
        for _, nameplate in ipairs(C_NamePlate.GetNamePlates() or {}) do
            local unit = nameplate.namePlateUnitToken or (nameplate.UnitFrame and nameplate.UnitFrame.unit)
            if unit then Plates:Added(unit) end
        end
    end
end)

host:OnSettingChanged(function(key)
    if key == "interruptSpell" or key == "*" then host.Interrupt.SetOverride(Setting("interruptSpell")) end
    if key == "*" or key == "targetAuras" or (key and key:match("^aura")) then host.Auras.PrepareTarget() end
    Plates:ApplyAll()
end)
