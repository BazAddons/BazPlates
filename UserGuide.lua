-- SPDX-License-Identifier: MIT
local host = BazPlates

host:RegisterUserGuide(host.name, {
    title = "BazPlates",
    intro = "Nameplates with a slim copper border, a cast bar that tells you whether you can interrupt, and a say over what every kind of unit shows.",
    pages = {
        { title = "Getting started", blocks = {
            { type = "lead", text = "BazPlates changes how nameplates look. The game still decides which units get a plate, where it sits, and how far away you can see it." },
            { type = "paragraph", text = "Each plate has a health bar with the unit's name above it and its level at the right. Under the bar, a cast bar shows what the unit is casting." },
            { type = "list", items = {
                "Type **/bazplates** or **/bplates** to open settings.",
                "Click the minimap button to open settings too.",
                "Right-click the minimap button to switch between BazPlates and the game's own nameplates.",
            } },
            { type = "paragraph", text = "Settings live on two pages. **General** holds the look, size, focus and cast bar settings. **Unit kinds** lets each kind of unit choose its own." },
            { type = "note", style = "info", text = "How many plates you see, how far away, and whether friendly units get one at all are the game's own settings, under Options, Nameplates." },
        } },

        { title = "What a plate shows", blocks = {
            { type = "paragraph", text = "The first group on the General page sets what every plate shows, unless a unit kind has its own answer." },
            { type = "table", columns = { "Setting", "What it does" }, rows = {
                { "{setting:enabled}", "Untick to have the game's own nameplates back." },
                { "{setting:showPlate}", "Off means no plate at all: neither BazPlates' nor the game's." },
                { "{setting:showBar}", "Off leaves just the name. The plate shrinks to fit." },
                { "{setting:showName}", "The unit's name above the bar." },
                { "{setting:classColor}", "Players take their class color. Others are red, amber or green by whether they will attack you." },
                { "{setting:showFriendly}", "Untick to leave friendly units with the game's own plates." },
                { "{setting:targetMark}", "A gold border around your target's plate." },
                { "{setting:targetArrow}", "A gold arrow above your target's plate, pointing down at it. {setting:targetArrowSize} sets how big it is." },
            } },
            { type = "h3", text = "Size and text" },
            { type = "list", items = {
                "{setting:width} and {setting:height} size the health bar. The cast bar is as wide as the health bar.",
                "{setting:fontFace} is used for names, levels and spell names. DorisPP is only offered where it has the letters for your game's language.",
                "{setting:nameSize} sets the name. The level is drawn a little smaller to match.",
                "{setting:showLevel} puts the level at the right of the bar. ?? means the unit is far above you.",
                "{setting:showRank} adds the rank: 62+ for an elite, 62 Rare+ for a rare elite, ?? Boss for a world boss.",
                "{setting:showSurname} shows a player's last name. Untick for first names only.",
                "{setting:showGuild} adds the guild in angle brackets above the name, and the plate grows a line to fit it.",
            } },
            { type = "note", style = "tip", text = "Turn {setting:showLevel} off and keep {setting:showRank} on to see only the rank, spelled out: Elite, Rare, Rare Elite or Boss." },
        } },

        { title = "Unit kinds", blocks = {
            { type = "paragraph", text = "Every plate belongs to one kind of unit. The **Unit kinds** page has a group for each, so you can have full bars on enemies and only names on city guards." },
            { type = "table", columns = { "Kind", "Who it covers" }, rows = {
                { "**Tapped by someone else**", "A mob somebody else got to first. You can hit it but not loot it or get credit." },
                { "**Friendly players**", "Other players on your side." },
                { "**Hostile players**", "Players you can attack." },
                { "**Friendly NPCs**", "Guards, vendors, quest givers: anything that will not fight you." },
                { "**Neutral NPCs**", "Mobs that leave you alone until you start something." },
                { "**Hostile NPCs**", "Anything that will attack you on sight." },
            } },
            { type = "paragraph", text = "Kinds are checked in that order, and the first that fits wins. So a mob somebody else has tagged counts as tapped, not hostile. Pets, guardians and totems count as NPCs on their owner's side." },
            { type = "paragraph", text = "Each kind has the same switches: {setting:friendlyNpc_showPlate}, {setting:friendlyNpc_showBar}, {setting:friendlyNpc_showName}, {setting:friendlyNpc_showLevel}, {setting:friendlyNpc_showRank} and {setting:friendlyNpc_classColor}. Class color is grayed out for NPCs, and the rare and elite mark for players." },
            { type = "note", style = "warning", text = "A switch you have never touched follows the General page. Once you change it, that kind keeps its own answer, even if you change the General page later." },
            { type = "paragraph", text = "Turning a kind's {setting:friendlyNpc_showPlate} off hides the game's plate for it too. It can only take plates away: a unit the game gives no plate never gets one." },
        } },

        { title = "Focus", blocks = {
            { type = "paragraph", text = "The Focus group helps your target stand out and shows what is coming for you." },
            { type = "list", items = {
                "{setting:nonTargetAlpha} sets how solid the plates that are not your target look. At 100 nothing fades.",
                "{setting:targetScale} makes your target's plate bigger, up to 160%. It grows around the unit, so it stays in place.",
                "{setting:offsetY} moves every plate up or down from where the game puts it.",
                "{setting:combatOnly} hides plates until you start fighting.",
                "{setting:aggroMark} puts a red rim around any enemy attacking you, outside the gold target border.",
                "{setting:threatColor} gives enemy health bars the game's threat colors instead of plain red. Friendly units keep their color.",
            } },
            { type = "note", style = "info", text = "With no target, nothing fades. With {setting:combatOnly} on, your target's plate still always shows." },
            { type = "paragraph", text = "The gold target border only shows on a plate with a health bar. The same goes for the red rim." },
        } },

        { title = "Cast bar", blocks = {
            { type = "lead", text = "The color shows whether the cast can be interrupted and whether your interrupt is off cooldown. Check range, stance and resources separately." },
            { type = "table", columns = { "Color", "Meaning" }, rows = {
                { "|cff44dd55Green|r", "Your interrupt is off cooldown." },
                { "|cffeebb33Amber|r", "Your interrupt is on cooldown." },
                { "|cffdd3333Red|r", "Nobody can interrupt it." },
                { "|cff8ca6ccBlue|r", "You have no known interrupt or the game hasn't supplied enough information." },
            } },
            { type = "paragraph", text = "BazPlates finds your interrupt in your spellbook: Pummel or Shield Bash, Kick, Counterspell, Earth Shock, or Feral Charge in bear form. The global cooldown never turns a cast amber." },
            { type = "h3", text = "Settings" },
            { type = "list", items = {
                "{setting:castBar} turns the cast bar on or off.",
                "{setting:castHeight} sets how tall it is.",
                "{setting:castSpellName} and {setting:castTextSize} control the text on it.",
                "{setting:interruptSpell} names your interrupt yourself. Leave it at 0 to find it in your spellbook.",
            } },
            { type = "note", style = "tip", text = "If your class has an interrupt BazPlates does not know, type its spell ID into {setting:interruptSpell} and the green and amber colors work for it too." },
        } },

        { title = "Friendly pets", blocks = {
            { type = "paragraph", text = "The **Friendly pets** group decides whether friendly pets get a plate at all. It only appears if your game has these settings." },
            { type = "list", items = {
                "{setting:nameplateShowFriendlyPets|Pets}: hunter pets and the like.",
                "{setting:nameplateShowFriendlyMinions|Minions}: warlock demons and the like.",
                "{setting:nameplateShowFriendlyGuardians|Guardians}: short-lived summons that fight beside whoever called them.",
                "{setting:nameplateShowFriendlyTotems|Totems}: a shaman's totems.",
            } },
            { type = "note", style = "warning", text = "These switches are the game's own settings, not copies. They change the game's plates too, they are saved for your whole account, and they are locked during combat." },
        } },

        { title = "Commands and launcher", blocks = {
            { type = "table", columns = { "Command", "What it does" }, rows = {
                { "**/bazplates** or **/bplates**", "Open settings." },
                { "**/bazplates errors**", "Show error reports to copy and send in." },
                { "**/bazplates errors clear**", "Clear the error reports." },
            } },
            { type = "paragraph", text = "Any other word after **/bazplates** lists the commands." },
            { type = "h3", text = "Settings launcher" },
            { type = "paragraph", text = "{setting:launcherMode} on the General page picks where settings open from: **Minimap button**, **Addon compartment menu**, or **Off**. If your game has no compartment menu, that choice uses the minimap button." },
            { type = "list", items = {
                "Click the button to open settings.",
                "Right-click it to switch BazPlates on or off.",
                "Drag it to move it around the minimap.",
            } },
            { type = "note", style = "tip", text = "With the launcher off, **/bazplates** still opens settings." },
        } },
    },
})
