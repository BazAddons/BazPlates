-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazPlates: every setting, in one spec
--
-- Each entry names its default here, beside the control that changes it.
-- The Unit kinds page is a second spec, built from Kinds.lua's list. Its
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

Section("general", "General", 1)
-- Pinned, so it stays in view while the settings scroll under it.
Add("general", "preview", nil, "preview", nil, { pinned = true, height = host.PREVIEW_HEIGHT,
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
Add("general", "targetMark", "Mark your target", "toggle", true, { disabled = Off,
    desc = "A gold border around your target's plate." })
Add("general", "targetArrow", "Arrow over your target", "toggle", false, { disabled = Off,
    desc = "A gold arrow above your target's plate, pointing down at it." })
Add("general", "targetArrowSize", "Arrow size", "slider", 20, { min = 12, max = 40, step = 2, live = true,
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

Section("size", "Size and text", 3)
Add("size", "width", "Width", "slider", 110, { min = 60, max = 220, step = 2, live = true, disabled = Off })
Add("size", "height", "Height", "slider", 10, { min = 4, max = 24, step = 1, live = true, disabled = Off })
Add("size", "fontFace", "Font", "select", "baz", {
    values = function() return host:FontChoices() end,
    disabled = Off,
    desc = "The font for names, levels and spell names. DorisPP is only offered where it has the letters for your game's language.",
})
Add("size", "nameSize", "Name size", "slider", 9, { min = 6, max = 18, step = 1, live = true, disabled = Off })
Add("size", "showLevel", "Show level", "toggle", true, { disabled = Off,
    desc = "The unit's level, at the right of the bar. ?? means it is far above you." })
Add("size", "showRank", "Mark rares and elites", "toggle", true, { disabled = Off,
    desc = "The unit's rank beside its level: an elite reads 62+, a rare elite 62 Rare+, a world boss ?? Boss. With the level off, the rank is spelled out on its own." })
Add("size", "showSurname", "Last names", "toggle", true, { disabled = Off,
    desc = "Players on WoW Forever have a last name. Untick to show first names only." })
Add("size", "showGuild", "Guild name", "toggle", false, { disabled = Off,
    desc = "The guild in angle brackets above the name. An NPC's title, such as <Stable Master>, shows here too. The plate grows by a line to fit it." })
Add("size", "sizeHelp", nil, "note", nil, { style = "info",
    text = "How many plates you see, how far away, and whether friendly units get one at all are the game's own settings, under Options, Nameplates." })

---------------------------------------------------------------------------
-- Focus: what the plates that are not your target do. All of it changes
-- how plates look, not which units have them, except Only show in combat,
-- which still never hides your target.
---------------------------------------------------------------------------

Section("focus", "Focus", 4)
Add("focus", "nonTargetAlpha", "Fade everything else", "slider", 100, { min = 20, max = 100, step = 5, live = true, disabled = Off,
    desc = "How solid the plates that are not your target look. At 100 nothing fades, and with no target nothing fades either." })
Add("focus", "targetScale", "Enlarge your target", "slider", 100, { min = 100, max = 160, step = 5, live = true, disabled = Off,
    desc = "How much bigger your target's plate is, as a percentage. It grows around the unit, so it stays over what it belongs to." })
Add("focus", "offsetY", "Height above the unit", "slider", 0, { min = -40, max = 60, step = 2, live = true, disabled = Off,
    desc = "Moves every plate up or down from where the game puts it." })
Add("focus", "combatOnly", "Only show in combat", "toggle", false, { disabled = Off,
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
    desc = "A bar under the plate while the unit casts, colored by whether you can do anything about it."
        .. "\n\n|cff44dd55Green|r: you can interrupt it, right now."
        .. "\n|cffeebb33Amber|r: you could, but your interrupt is on cooldown."
        .. "\n|cffdd3333Red|r: nobody can interrupt it."
        .. "\n\nOn a class with no interrupt, green never shows: casts are plain blue, and the ones nobody can stop are red." })
Add("cast", "castHeight", "Bar height", "slider", 6, { min = 3, max = 20, step = 1, live = true, disabled = NoCastBar })
Add("cast", "castSpellName", "Show the spell name", "toggle", true, { disabled = NoCastBar })
Add("cast", "castTextSize", "Spell name size", "slider", 8, { min = 6, max = 16, step = 1, live = true,
    disabled = function() return NoCastBar() or not host:Get("castSpellName") end })
Add("cast", "interruptSpell", "Interrupt spell ID", "input", 0, { disabled = NoCastBar,
    desc = "Leave at 0 to find your interrupt in your spellbook: Pummel or Shield Bash, Kick, Counterspell, Earth Shock, or Feral Charge in bear form. Enter a spell ID to name one yourself.",
    get = function() return tostring(host:Get("interruptSpell") or 0) end,
    set = function(_, value) host:Set("interruptSpell", tonumber(value) or 0) end,
})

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
    kinds.sections[kind.id] = { label = kind.label, order = index }
    kinds.entries[#kinds.entries + 1] = { key = kind.id .. "Note", type = "note", style = "info",
        section = kind.id, order = 0, text = kind.desc }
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
