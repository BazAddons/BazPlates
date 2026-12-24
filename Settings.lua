-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazPlates: every setting, in one spec
--
-- Each entry names its default here, beside the control that changes it.
-- The Unit kinds page is built from Kinds.lua's list. Its
-- answers are saved together under "kinds", which has no default: a kind
-- with nothing saved follows the General page.
---------------------------------------------------------------------------
local host = BazPlates

local Section, Add = host:NewSettingsSpec()
-- How tall the plate preview at the top of each page is (Preview.lua).
host.PREVIEW_HEIGHT = 150
local function Off() return not host:Get("enabled") end
local function NoCastBar() return Off() or not host:Get("castBar") end

---------------------------------------------------------------------------
-- General
---------------------------------------------------------------------------

Section("preview", nil, 0)
Section("general", "Visibility", 1)
-- Pinned, so it stays in view while the settings scroll under it.
Add("preview", "preview", nil, "preview", nil, { pinned = true, height = host.PREVIEW_HEIGHT,
    draw = function(box, width) host.Preview.Draw(box, width) end })
Add("general", "enabled", "Use BazPlates nameplates", "toggle", true, {
    desc = "Replaces the game's nameplates with BazPlates'. Untick to have the game's own back.",
})
Add("general", "showPlate", "Nameplates", "toggle", true, { disabled = Off,
    desc = "Whether units get a plate at all. Each kind of unit on the Unit kinds page can answer this for itself. Which units the game offers a plate for in the first place is its own setting, under Options, Nameplates." })
Add("general", "showBar", "Health bar", "toggle", true, { disabled = Off,
    desc = "With this off a plate is the unit's name and nothing else." })
Add("general", "showName", "Name", "toggle", true, { disabled = Off,
    desc = "The unit's name above the bar." })
Add("general", "classColor", "Class color on players", "toggle", true, { disabled = Off,
    desc = "A player's plate takes their class color. Everything else is colored by whether it will attack you: red for hostile, amber for neutral, green for friendly." })
Add("general", "showFriendly", "Replace friendly plates", "toggle", true, { disabled = Off,
    desc = "Friendly units get a BazPlates plate too. Untick to leave them with the game's own." })
Add("target", "targetMark", "Mark your target", "toggle", true, { disabled = Off,
    desc = "A gold border around your target's plate." })
Add("target", "targetArrow", "Arrow over your target", "toggle", false, { disabled = Off,
    desc = "A gold arrow above your target's plate, pointing down at it." })
Add("target", "targetInterruptArrow", "Interrupt colors on target arrow", "toggle", true, {
    disabled = function() return Off() or not host:Get("targetArrow") end,
    desc = "Gold for normal targeting or an uninterruptible cast. Orange when a cast is interruptible but your interrupt is unavailable or readiness is unknown. Green when your interrupt is usable, in range, and off cooldown." })
Add("target", "targetArrowSize", "Arrow size", "slider", 20, { min = 12, max = 40, step = 2, live = true,
    disabled = function() return Off() or not host:Get("targetArrow") end })
Add("general", "kindsHelp", nil, "note", nil, { style = "info",
    text = "These are the answer for every kind of unit that has not been given its own. The Unit kinds page has a group per kind, so you can have a health bar on other players and only a name on city guards." })

---------------------------------------------------------------------------
-- Friendly pets: the game's own settings, not copies of them. They change
-- the game's plates too, and the game saves them for your whole account.
-- Left out where the client has no such setting, and locked in combat,
-- when the game may refuse the change.
---------------------------------------------------------------------------

local FRIENDLY_PETS = {
    { cvar = "nameplateShowFriendlyPets", label = "Pets", desc = "Hunter pets and the like." },
    { cvar = "nameplateShowFriendlyMinions", label = "Minions", desc = "Warlock demons and the like." },
    { cvar = "nameplateShowFriendlyGuardians", label = "Guardians", desc = "Short-lived summons that fight beside whoever called them." },
    { cvar = "nameplateShowFriendlyTotems", label = "Totems", desc = "A shaman's totems." },
}

local function HasCVar(name)
    if C_CVar and C_CVar.GetCVar then return C_CVar.GetCVar(name) ~= nil end
    return GetCVar and GetCVar(name) ~= nil
end

local CVarBool = (C_CVar and C_CVar.GetCVarBool) or GetCVarBool
local SetCVarValue = (C_CVar and C_CVar.SetCVar) or SetCVar

local present = {}
for _, def in ipairs(FRIENDLY_PETS) do
    local ok, has = pcall(HasCVar, def.cvar)
    if ok and has then present[#present + 1] = def end
end
if #present > 0 then
    Section("pets", "Friendly pets", 2)
    Add("pets", "petsNote", nil, "note", nil, { style = "info",
        text = "Whether a friendly pet has a nameplate at all is the game's own setting, and it starts off. These switches are that setting: they change the game's plates too, and the game remembers them for your whole account." })
    for _, def in ipairs(present) do
        local cvar = def.cvar
        Add("pets", cvar, def.label, "toggle", nil, {
            desc = def.desc,
            disabled = function() return InCombatLockdown() end,
            get = function() return CVarBool(cvar) end,
            set = function(_, value)
                if not InCombatLockdown() then pcall(SetCVarValue, cvar, value and "1" or "0") end
            end,
        })
    end
end

---------------------------------------------------------------------------
-- Size and text
---------------------------------------------------------------------------

Section("size", "Dimensions", 3)
Section("text", "Names and text", 4)
Section("bars", "Health and power", 5)
Section("markers", "Raid and quest markers", 6)
Section("target", "Current target", 1)
Add("size", "width", "Width", "slider", 110, { min = 60, max = 220, step = 2, live = true, disabled = Off })
Add("size", "height", "Height", "slider", 10, { min = 4, max = 24, step = 1, live = true, disabled = Off })
Add("text", "fontFace", "Font", "select", "baz", {
    values = function() return host:FontChoices() end,
    disabled = Off,
    desc = "The font for names, levels and spell names. DorisPP is only offered where it has the letters for your game's language.",
})
Add("text", "nameSize", "Name size", "slider", 9, { min = 6, max = 18, step = 1, live = true, disabled = Off })
Add("bars", "healthText", "Health text", "select", "percent", { disabled = Off,
    values = { off = "Off", percent = "Percentage", current = "Current health", both = "Health and percentage" },
    desc = "Shows health at the left of the bar, leaving the level on the right." })
Add("bars", "healthTextSize", "Health text size", "slider", 8, { min = 6, max = 18, step = 1, live = true,
    disabled = function() return Off() or host:Get("healthText") == "off" end })
Add("bars", "executeMark", "Execute threshold marker", "toggle", false, { disabled = Off,
    desc = "Draws a small line at the chosen health percentage on enemies." })
Add("bars", "executeThreshold", "Execute threshold (%)", "slider", 20, { min = 5, max = 50, step = 1, live = true,
    disabled = function() return Off() or not host:Get("executeMark") end })
Add("bars", "powerBar", "Resource bar", "select", "off", { disabled = Off,
    values = { off = "Off", target = "Current target", all = "All visible plates" },
    desc = "Shows mana, rage, energy or other active power below health." })
Add("bars", "powerHeight", "Resource bar height", "slider", 4, { min = 2, max = 12, step = 1, live = true,
    disabled = function() return Off() or host:Get("powerBar") == "off" end })
Add("markers", "raidMarkers", "Show raid target icons", "toggle", true, { disabled = Off })
Add("markers", "questMarkers", "Show quest objectives", "toggle", true, { disabled = Off })
Add("markers", "markerSize", "Raid and quest icon size", "slider", 14, { min = 10, max = 32, step = 1, live = true,
    disabled = function() return Off() or not (host:Get("raidMarkers") or host:Get("questMarkers")) end })
Add("text", "showLevel", "Show level", "toggle", true, { disabled = Off,
    desc = "The unit's level, at the right of the bar. ?? means it is far above you." })
Add("text", "showRank", "Mark rares and elites", "toggle", true, { disabled = Off,
    desc = "The unit's rank beside its level: an elite reads 62+, a rare elite 62 Rare+, a world boss ?? Boss. With the level off, the rank is spelled out on its own." })
Add("text", "showSurname", "Last names", "toggle", true, { disabled = Off,
    desc = "Players on WoW Forever have a last name. Untick to show first names only." })
Add("text", "showGuild", "Guild name", "toggle", false, { disabled = Off,
    desc = "The guild in angle brackets above the name. An NPC's title, such as <Stable Master>, shows here too. The plate grows by a line to fit it." })
Add("text", "sizeHelp", nil, "note", nil, { style = "info",
    text = "How many plates you see, how far away, and whether friendly units get one at all are the game's own settings, under Options, Nameplates." })

---------------------------------------------------------------------------
-- Focus: what the plates that are not your target do. All of it changes
-- how plates look, not which units have them, except Only show in combat,
-- which still never hides your target.
---------------------------------------------------------------------------

Section("focus", "Focus and threat", 2)
Add("focus", "focusMark", "Mark your focus target", "toggle", true, { disabled = Off,
    desc = "A blue border distinguishes your focus target when it is not your current target." })
Add("target", "nonTargetAlpha", "Fade everything else", "slider", 100, { min = 20, max = 100, step = 5, live = true, disabled = Off,
    desc = "How solid the plates that are not your target look. At 100 nothing fades, and with no target nothing fades either." })
Add("target", "targetScale", "Enlarge your target", "slider", 100, { min = 100, max = 160, step = 5, live = true, disabled = Off,
    desc = "How much bigger your target's plate is, as a percentage. It grows around the unit, so it stays over what it belongs to." })
Add("size", "offsetY", "Height above the unit", "slider", 0, { min = -40, max = 60, step = 2, live = true, disabled = Off,
    desc = "Moves every plate up or down from where the game puts it." })
Add("general", "combatOnly", "Only show in combat", "toggle", false, { disabled = Off,
    desc = "Plates show while you fight and go away when you stop. Your target's plate always shows." })
Add("focus", "aggroMark", "Mark what is attacking you", "toggle", true, { disabled = Off,
    desc = "A red rim around the plate of any hostile unit attacking you, outside the gold target border." })
Add("focus", "threatColor", "Color by threat", "toggle", false, { disabled = Off,
    desc = "A hostile unit's health bar takes the game's threat colors instead of plain red: on you, coming for you, or on somebody else. Friendly units keep their color." })

---------------------------------------------------------------------------
-- Cast bar
---------------------------------------------------------------------------

Section("cast", "Cast bar", 5)
Add("cast", "castBar", "Show what a unit is casting", "toggle", true, { disabled = Off,
    desc = "Shows the cast and your interrupt cooldown. Check range and other requirements before using it."
        .. "\n\n|cff44dd55Green|r means your interrupt is off cooldown."
        .. "\n|cffeebb33Amber|r means your interrupt is on cooldown."
        .. "\n|cffdd3333Red|r means the cast cannot be interrupted."
        .. "\n|cff8ca6ccBlue|r means you have no known interrupt or the game hasn't supplied enough information." })
Add("cast", "castHeight", "Bar height", "slider", 6, { min = 3, max = 20, step = 1, live = true, disabled = NoCastBar })
Add("cast", "castIcon", "Show spell icon", "toggle", true, { disabled = NoCastBar })
Add("cast", "castIconSize", "Spell icon size", "slider", 14, { min = 10, max = 28, step = 1, live = true,
    disabled = function() return NoCastBar() or not host:Get("castIcon") end })
Add("cast", "castRemaining", "Show remaining cast time", "toggle", true, { disabled = NoCastBar })
Add("cast", "castSpellName", "Show the spell name", "toggle", true, { disabled = NoCastBar })
Add("cast", "castTextSize", "Spell name size", "slider", 8, { min = 6, max = 16, step = 1, live = true,
    disabled = function() return NoCastBar() or not (host:Get("castSpellName") or host:Get("castRemaining")) end })
Add("cast", "interruptSpell", "Interrupt spell ID", "input", 0, {
    disabled = function() return Off() or (NoCastBar() and not (host:Get("targetArrow") and host:Get("targetInterruptArrow"))) end,
    desc = "Leave at 0 to find your interrupt in your spellbook: Pummel or Shield Bash, Kick, Counterspell, Earth Shock, or Feral Charge in bear form. Enter a spell ID to name one yourself.",
    get = function() return tostring(host:Get("interruptSpell") or 0) end,
    set = function(_, value) host:Set("interruptSpell", tonumber(value) or 0) end,
})

---------------------------------------------------------------------------
-- Auras
---------------------------------------------------------------------------

Section("auras", "Auras", 6)
Add("auras", "targetAuras", "Show auras", "toggle", true, { disabled = Off,
    desc = "Displays filtered auras on your selected target above the name." })
local function NoAuras() return Off() or not host:Get("targetAuras") end
Add("auras", "auraAllEnemies", "Track auras on other enemies", "toggle", false, { disabled = NoAuras,
    desc = "Track the same aura filters on nearby enemy and neutral nameplates as well." })
Add("auras", "auraOwnDebuffs", "Your harmful auras", "toggle", true, { disabled = NoAuras })
Add("auras", "auraOwnBuffs", "Your helpful auras", "toggle", true, { disabled = NoAuras })
Add("auras", "auraEnemyBuffs", "Buffs on enemies", "toggle", false, { disabled = NoAuras,
    desc = "Show helpful auras applied by others to hostile or neutral units." })
Add("auras", "auraCrowdControl", "Crowd control from others", "toggle", false, { disabled = NoAuras,
    desc = "Show readable stuns, fears, slows and other crowd control applied by other players." })
Add("auras", "auraTimers", "Show remaining time", "toggle", true, { disabled = NoAuras })
Add("auras", "auraStacks", "Show stack counts", "toggle", true, { disabled = NoAuras })
Add("auras", "auraSize", "Aura icon size", "slider", 19, { min = 12, max = 32, step = 1, live = true, disabled = NoAuras })
Add("auras", "auraLimit", "Maximum auras per nameplate", "slider", 12, { min = 1, max = 40, step = 1, live = true, disabled = NoAuras })

---------------------------------------------------------------------------
-- Unit frames have their own controls, independent of overhead plates.
---------------------------------------------------------------------------
local function RegisterFrameOptions(title, prefix)
    local unit = title:lower()
    local party = title == "Party"
    local frames = { sections = {
        unit = { label = "Visibility and controls", order = 1 },
        size = { label = "Size and position", order = 2 },
        proportions = { label = "Bar proportions", order = 5 },
        portrait = { label = "Portrait and level", order = 3 },
        colors = { label = "Health color", order = 4 },
        labels = { label = "Names and values", order = 6 },
        signals = { label = "Status and targeting", order = 7 },
        icons = { label = "Unit icons", order = 8 },
        font = { label = "Font", order = 9 },
    }, entries = {} }
    local function Option(section, key, label, kind, default, opts)
        local entry = opts or {}
        entry.section, entry.key, entry.label, entry.type = section, key, label, kind
        entry.order = #frames.entries + 1
        if default ~= nil then
            host.defaults[key] = default
            entry.get = function() return host:Get(key) end
            entry.set = function(_, value) host:Set(key, value) end
        end
        frames.entries[entry.order] = entry
        return entry
    end
    local function ClassHealth()
        Option("colors", prefix .. "ClassColor", "Class-colored health", "toggle", false, {
            desc = "Use each player's class color for health. NPCs keep the green bar." })
    end
    local group = party or title == "Raid"
    Option("signals", prefix .. "Status", "Show offline, dead and ghost status", "toggle", true)
    Option("signals", prefix .. "Tooltip", "Show unit tooltip on hover", "toggle", false)
    Option("icons", prefix .. "Roles", "Tank and healer icons", "toggle", true, {
        desc = "Right-click a player and choose BazPlates role for a personal mark until reload. Use game role clears the override." })
    Option("icons", prefix .. "Leaders", "Leader and assistant icons", "toggle", true)
    if title ~= "Player" then
        Option("icons", prefix .. "Disconnect", "Disconnected icon", "toggle", true)
    end
    Option("icons", prefix .. "IconSize", "Icon size", "slider", title == "Raid" and 12 or 15, {
        min = 8, max = 22, step = 1, live = true,
        desc = "Icons shrink to fit the health bar. Narrow frames reserve space for the name." })
    Option("icons", prefix .. "Markers", "Raid target icons", "toggle", true, {
        desc = "Right-click a unit to set a raid target icon. Use /tm 8 for skull or /tm 0 to clear the current target's mark." })
    Option("icons", prefix .. "Ready", "Ready checks", "toggle", true)
    Option("icons", prefix .. "Resurrection", "Incoming resurrection", "toggle", true)
    if group then
        Option("signals", prefix .. "Highlight", "Highlight your current target", "toggle", true)
        Option("signals", prefix .. "Range", "Fade out-of-range members", "toggle", false, {
            desc = "Only fades members when the game confirms they are out of range." })
        Option("signals", prefix .. "RangeAlpha", "Out-of-range opacity", "slider", .5, {
            min = .2, max = .9, step = .05, format = "percent", live = true,
            disabled = function() return not host:Get(prefix .. "Range") end })
    end
    if title == "Raid" then
        frames.sections.proportions, frames.sections.portrait = nil, nil
        Option("unit", "raidUnitFrame", "Show raid frames", "toggle", true)
        Option("unit", "raidTest", "Test mode", "toggle", nil, {
            get = function() return host.raidTesting or false end,
            set = function(_, enabled) host:SetRaidTest(enabled) end,
            disabled = function() return InCombatLockdown() or IsInGroup() end,
            desc = "Show 40 sample health bars while solo. Joining a group or entering combat ends the preview." })
        Option("unit", "raidUnitHideDefault", "Hide default raid frames", "toggle", true, {
            disabled = function() return not host:Get("raidUnitFrame") end })
        ClassHealth()
        Option("unit", "raidUnitLocked", "Lock raid frames", "toggle", false, { desc = "Shift-drag any member to move the grid while locked." })
        Option("size", "raidUnitLayout", "Group layout", "select", "balanced", {
            values = { balanced = "Balanced (4 across)", wide = "Wide (8 across)", tall = "Tall (2 across)", rows = "Rows (5 members across)" },
            sorting = { "balanced", "wide", "tall", "rows" } })
        Option("size", "raidUnitHeadings", "Show subgroup labels", "toggle", true)
        Option("labels", "raidUnitReadout", "Health format", "select", "both", {
            values = { both = "Current / maximum", current = "Current", percent = "Percentage" },
            sorting = { "both", "current", "percent" },
            disabled = function() return not host:Get("raidUnitHealthHover") end })
        local sizes = {
            { "Width", "Member width", 108, 64, 180 },
            { "Height", "Member height", 30, 20, 60 },
            { "Scale", "Overall scale", 1, .6, 1.6, .05, "percent" },
            { "Gap", "Gap between members", 3, 0, 16 },
            { "GroupGap", "Gap between groups", 12, 0, 48 },
        }
        for _, item in ipairs(sizes) do
            Option("size", prefix .. item[1], item[2], "slider", item[3], {
                min = item[4], max = item[5], step = item[6] or 1, format = item[7], live = true })
        end
        Option("size", "resetRaidSize", "Reset size", "execute", nil, { func = function()
            for _, item in ipairs(sizes) do host:Set(prefix .. item[1], item[3]) end
        end })
        Option("size", "resetRaidPosition", "Reset position", "execute", nil, {
            func = function() host:Set("raidUnitPosition", nil) end })
        Option("labels", "raidUnitHealthHover", "Show health values on hover", "toggle", true)
        Option("font", "raidUnitFont", "Font", "select", "baz", { values = function() return host:FontChoices() end })
        Option("font", "raidUnitTextSize", "Text size", "slider", 11, { min = 8, max = 16, step = 1, live = true })
        host:RegisterSettingsSpec(host.name .. "-Raid", frames)
        return
    end
    Option("unit", prefix .. "Frame", "Show " .. unit .. " frame", "toggle", true, {
        desc = party and "Show up to four party members outside raids, with portraits, health and power."
            or "Show the portrait, health, power and cast bar. Turning this off restores the game's " .. unit .. " frame." })
    if party then
        Option("unit", "partyTest", "Test mode", "toggle", nil, {
            get = function() return host.partyTesting or false end,
            set = function(_, enabled) host:SetPartyTest(enabled) end,
            disabled = function() return InCombatLockdown() or IsInGroup() end,
            desc = "Preview four members while solo. Joining a group, entering combat or reloading ends the preview." })
    end
    Option("unit", prefix .. "HideDefault", "Hide default " .. unit .. " frame", "toggle", true, {
        disabled = function() return not host:Get(prefix .. "Frame") end,
        desc = "Uncheck to see the game's " .. unit .. " frame alongside BazPlates." })
    ClassHealth()
    if title == "Player" or title == "Target" then
        Option("unit", prefix .. "Flow", "Animate health and power", "toggle", true)
        frames.sections.finish = {label="Bar textures and portrait", order=12}
        local textures = {auto="Automatic", polished="Baz Polished", scuffed="Baz Scuffed", flat="Flat"}
        local order = {"auto","polished","scuffed","flat"}
        for _, bar in ipairs({"Health","Power"}) do
            Option("finish", prefix .. bar .. "Texture", bar .. " texture", "select", "auto", {
                values=textures, sorting=order,
                desc="Automatic keeps the original artwork and uses Baz Polished for tinted fills." })
        end
        Option("finish", prefix .. "FlowBars", "Animate", "select", "both", {
            values={both="Both bars",health="Health only",power="Power only"},
            sorting={"both","health","power"}, disabled=function() return not host:Get(prefix .. "Flow") end })
        Option("finish", prefix .. "PortraitHits", "Portrait combat numbers", "select", "off", {
            values={off="Off",both="Damage and healing",damage="Damage only",heal="Healing only"},
            sorting={"off","both","damage","heal"} })
        if title == "Target" then
            Option("finish", prefix .. "Dragons", "Rare and elite dragons", "toggle", true)
            Option("finish", prefix .. "Tapped", "Gray out enemies tapped by others", "toggle", true)
        end
        frames.sections.combat = {label="Combat and casting", order=10}
        frames.sections.support = {label="Health alerts and mini frames", order=11}
        Option("combat", prefix .. "CombatIcon", "In-combat icon", "toggle", true)
        Option("combat", prefix .. "PvPFlag", "PvP faction flag", "toggle", false)
        Option("combat", prefix .. "ThreatLine", "Threat line below power", "toggle", false, {
            desc="Yellow for rising threat, orange for insecure aggro and red for secure aggro. Player shows overall threat. Target shows your threat against this unit." })
        Option("combat", prefix .. "SpellIcon", "Cast bar spell icon", "toggle", true)
        Option("support", prefix .. "Incoming", "Incoming healing", "toggle", true)
        Option("support", prefix .. "Absorb", "Absorb shield strip", "toggle", true)
        Option("support", prefix .. "LowHealth", "Pulse at low health", "toggle", false)
        Option("support", prefix .. "LowThreshold", "Low health threshold (%)", "slider", 25, {
            min=5, max=75, step=5, disabled=function() return not host:Get(prefix .. "LowHealth") end })
        if title == "Target" then
            Option("combat", prefix .. "Reaction", "Color health by reaction", "toggle", true, {
                desc="Hostile red, neutral yellow and friendly green. Class colors take priority for players." })
            Option("combat", prefix .. "InterruptColor", "Color casts by interrupt readiness", "toggle", true, {
                desc="Green when ready, amber on cooldown, red when protected and gray when unknown." })
            Option("support", prefix .. "TargetMini", "Target-of-target mini frame", "toggle", false)
        else
            Option("combat", prefix .. "ReserveMana", "Druid mana in animal forms", "toggle", false)
            Option("combat", prefix .. "ComboPoints", "Combo points on portrait", "toggle", true)
            Option("support", prefix .. "PetMini", "Pet mini frame", "toggle", false)
            Option("support", prefix .. "FocusMini", "Focus mini frame", "toggle", false)
        end
    end
    Option("portrait", prefix .. "Portrait2D", "Use 2D portraits", "toggle", false, {
        desc = "Use the game's flat unit portrait in place of the animated model." })
    Option("size", prefix .. "Mirrored", "Mirror frame", "toggle", title == "Target", {
        desc = "Put the portrait and level on the right and fill the bars from right to left." })
    local rotation = Option("portrait", prefix .. "Rotation", "Portrait rotation (degrees)", "slider", title == "Target" and -55 or 0, {
        min = -180, max = 180, step = 1, live = true,
        disabled = function() return host:Get(prefix .. "Portrait2D") end,
        desc = "Turn the portrait. Use /bazplates rotate " .. unit .. " to adjust it with the mouse wheel." })
    host.defaults[prefix .. "FlippedRotation"] = title == "Target" and 0 or -55
    local function RotationKey()
        return prefix .. (host:Get(prefix .. "Mirrored") == (title == "Target") and "Rotation" or "FlippedRotation")
    end
    rotation.get = function() return host:Get(RotationKey()) end
    rotation.set = function(_, value) host:Set(RotationKey(), value) end
    host[prefix .. "RotationOption"] = rotation
    if title == "Player" then
        Option("portrait", prefix .. "Resting", "Animated resting indicator", "toggle", true)
    end
    Option("portrait", prefix .. "Badge", "Level badge", "select", "Bevel", {
        values = { Bevel = "Forever leather", Fine = "Fine rim", Copper = "Beveled copper", Rivets = "Riveted", off = "Hidden" },
        sorting = { "Bevel", "Fine", "Copper", "Rivets", "off" } })
    Option("unit", prefix .. "Locked", "Lock " .. unit .. " frame", "toggle", false, {
        desc = party and "Shift-drag any member to move the group while locked. Unlock to resize."
            or "Shift-drag to move while locked. Unlock to show the resize handle." })
    host[prefix .. "Width"] = Option("size", prefix .. "Width", "Width", "slider", 236, {
        min = 210, max = 500, step = 1, live = true })
    host[prefix .. "Height"] = Option("size", prefix .. "Height", "Height", "slider", party and 76 or 104, {
        min = 68, max = 140, step = 1, live = true })
    Option("size", prefix .. "Scale", "Overall scale", "slider", 1, {
        min = .6, max = 1.6, step = .05, format = "percent", live = true })
    if party then
        Option("size", prefix .. "Direction", "Stack direction", "select", "down", {
            values = { down = "Down", up = "Up", left = "Left", right = "Right" },
            sorting = { "down", "up", "left", "right" } })
        Option("size", prefix .. "Gap", "Gap between members", "slider", 14, {
            min = 0, max = 48, step = 1, live = true,
            desc = "Adjust the space between party frames. Small gaps can put the level badge over the next portrait." })
    end
    Option("size", "reset" .. title .. "Size", "Reset size", "execute", nil, { func = function()
        for _, key in ipairs({ prefix .. "Width", prefix .. "Height", prefix .. "Scale" }) do host:Set(key, host.defaults[key]) end
        if party then host:Set(prefix .. "Gap", host.defaults[prefix .. "Gap"]) end
    end })
    Option("size", "reset" .. title .. "Position", "Reset position", "execute", nil, {
        func = function() host:Set(prefix .. "Position", nil) end })
    local weights = {}
    local bars = party and { "Health", "Power" } or { "Health", "Power", "Cast" }
    for i, name in ipairs(bars) do
        weights[i] = prefix .. name .. "Weight"
        Option("proportions", weights[i], name .. " shares", "slider", i == 1 and 2 or 1, {
            min = 1, max = 4, step = 1, live = true,
            desc = party and "With 2 health shares and 1 power share, health gets two thirds of the frame."
                or "Split the available height into shares. With 2 health, 1 power and 1 cast, health gets half the frame." })
    end
    Option("proportions", "reset" .. title .. "Proportions", "Reset proportions", "execute", nil, {
        func = function()
            for _, key in ipairs(weights) do host:Set(key, host.defaults[key]) end
        end })
    Option("portrait", "reset" .. title .. "Angle", "Reset portrait angle", "execute", nil, {
        disabled = function() return host:Get(prefix .. "Portrait2D") end,
        func = function()
            local key = RotationKey()
            host:Set(key, host.defaults[key])
        end })
    local readouts = { both = "Current / maximum", current = "Current", percent = "Percentage", off = "Hidden" }
    Option("labels", prefix .. "HealthText", "Health", "select", "both", { values = readouts, sorting = { "both", "current", "percent", "off" } })
    Option("labels", prefix .. "HealthHover", "Show health text only on hover", "toggle", true, {
        disabled = function() return host:Get(prefix .. "HealthText") == "off" end,
        desc = "Show health values when the pointer is over the " .. unit .. " frame." })
    Option("labels", prefix .. "PowerText", "Power", "select", "both", { values = readouts, sorting = { "both", "current", "percent", "off" } })
    Option("labels", prefix .. "PowerHover", "Show power text only on hover", "toggle", true, {
        disabled = function() return host:Get(prefix .. "PowerText") == "off" end,
        desc = "Show mana, rage or energy values when the pointer is over the " .. unit .. " frame." })
    Option("labels", prefix .. "Names", "Show name when health values are hidden", "toggle", true, {
        desc = "Enable health text only on hover to swap the name for health values under the pointer. Choose Hidden for health to keep the name visible." })
    if title == "Target" then
        Option("labels", prefix .. "TargetOfTarget", "Show target of target between casts", "toggle", false)
    end
    if not party then
        Option("labels", prefix .. "CastTime", "Show remaining cast time", "toggle", false)
        Option("labels", prefix .. "SpellName", "Show spell name", "toggle", true)
    end
    Option("font", prefix .. "Font", "Font", "select", "baz", {
        values = function() return host:FontChoices() end })
    Option("font", prefix .. "TextSize", "Text size", "slider", 12, { min = 8, max = 16, step = 1, live = true })
    host:RegisterSettingsSpec(host.name .. "-" .. title, frames)
end
RegisterFrameOptions("Player", "player")
RegisterFrameOptions("Target", "targetUnit")
RegisterFrameOptions("Party", "partyUnit")
RegisterFrameOptions("Raid", "raidUnit")

---------------------------------------------------------------------------
-- Unit kinds: one group per kind, built from Kinds.lua's list.
---------------------------------------------------------------------------

local KIND_ROWS = {
    { key = "showPlate", label = "Nameplate",
      desc = "Whether this kind of unit gets a plate at all. Off means nothing over their heads, neither BazPlates' nor the game's." },
    { key = "showBar", label = "Health bar", desc = "With this off, the plate is only the unit's name." },
    { key = "showName", label = "Name" },
    { key = "showLevel", label = "Level" },
    { key = "showRank", label = "Rare and elite mark" },
    { key = "classColor", label = "Class color" },
    { key = "questRoom", label = "Room for quest marks",
      desc = "Lifts the plate so a quest giver's ! or ? shows below it instead of behind it. The game has no way to tell an addon who offers a quest, so it lifts every plate of this kind." },
}

host.KINDS_INTRO = "Every plate is sorted into one of these kinds, and each kind can answer for itself. The first that matches wins, so a mob somebody else has tagged is tapped rather than hostile.|n|n"
        .. "A switch you have not touched follows the General page. Class color is grayed out where the unit has no class, the rare and elite mark where it has no rank, and room for quest marks on units that never give quests."
local kinds = { sections = {}, entries = {} }
-- The same preview, at the top of this page too.
kinds.entries[1] = { key = "kindsPreview", type = "preview", pinned = true, height = host.PREVIEW_HEIGHT,
    section = host.KINDS[1].id, order = -1,
    draw = function(box, width) host.Preview.Draw(box, width) end }
for index, kind in ipairs(host.KINDS) do
    local id = kind.id
    kinds.sections[kind.id] = { label = kind.label, order = index }
    kinds.entries[#kinds.entries + 1] = { key = kind.id .. "Note", type = "note", style = "info",
        section = kind.id, order = 0, text = kind.desc }
    kinds.entries[#kinds.entries + 1] = {
        section = id, key = id .. "_inherit", type = "execute", order = #KIND_ROWS + 1,
        label = "Use general settings",
        disabled = function() return not (host:Get("kinds") or {})[id] end,
        func = function()
            local saved = CopyTable(host:Get("kinds") or {})
            saved[id] = nil
            host:Set("kinds", next(saved) and saved or nil)
        end,
    }
    for order, row in ipairs(KIND_ROWS) do
        local kindId, key = kind.id, row.key
        kinds.entries[#kinds.entries + 1] = {
            key = kindId .. "_" .. key, label = row.label, desc = row.desc, type = "toggle",
            section = kindId, order = order,
            disabled = function() return Off() or not host:KindAppliesTo(kindId, key) end,
            get = function() return host:KindValue(kindId, key) end,
            set = function(_, value) host:SetKindValue(kindId, key, value) end,
        }
    end
end
host:RegisterSettingsSpec(host.name .. "-Kinds", kinds)
