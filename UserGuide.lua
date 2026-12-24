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
            { type = "paragraph", text = "**General** controls visibility and dimensions. Use **Text and bars** for readouts, **Targeting** for markers and threat, **Casts** for interrupts, and **Auras** for effects. **Unit kinds** sets exceptions. Select **Unit Frames** in the sidebar for the **Player**, **Target**, **Party** and **Raid** tabs." },
            { type = "paragraph", text = "Each unit frame tab has its own **Class-colored health** option. Player, Target and Party also offer **Use 2D portraits**. Switch back to 3D to use your saved rotation." },
            { type = "note", style = "info", text = "How many plates you see, how far away, and whether friendly units get one at all are the game's own settings, under Options, Nameplates." },
        } },

        { title = "Reading unit frames", blocks = {
            { type = "paragraph", text = "Choose current values, current and maximum, or percentages. By default the target and party show names until you hover. The status text replaces power when someone is dead, a ghost or offline. Hover a raid status to see the member name." },
            { type = "paragraph", text = "A gold line marks your target in a party or raid. Under **Status and targeting** you can enable tooltips or dim group members who are out of range. Unknown distances keep full brightness." },
            { type = "paragraph", text = "On Target, enable {setting:targetUnitTargetOfTarget} to see who your target is attacking. Casts always take priority. Enable {setting:targetUnitCastTime} to see the time left." },
            { type = "paragraph", text = "Set {setting:partyUnitDirection} to arrange members above, below or beside the first frame. For a tighter raid grid turn off {setting:raidUnitHeadings}." },
        } },

        { title = "Roles and raid marks", blocks = {
            { type = "lead", text = "Under **Unit icons** choose which symbols to show on each frame. Use Party or Raid test mode to see them while solo." },
            { type = "paragraph", text = "Right-click a player and choose **BazPlates role (only me)** to mark a tank or healer until reload. Choose **Use game role** to clear it. With a player targeted you can also type **/bazplates tank**, **/bazplates healer** or **/bazplates unmark**." },
            { type = "paragraph", text = "Use the standard role menu for shared assignments when the game allows it. Leader and assistant icons follow the group roster. A disconnected member has a separate icon." },
            { type = "paragraph", text = "Use the normal right-click raid target menu, or target a unit and type **/tm** followed by a number. 1 star, 2 circle, 3 diamond, 4 triangle, 5 moon, 6 square, 7 cross, 8 skull. **/tm 0** clears the mark. Group permissions apply." },
            { type = "paragraph", text = "Ready check results stay visible for five seconds. A resurrection icon appears while someone is being revived." },
        } },

        { title = "Player frame", blocks = {
            { type = "paragraph", text = "Your 3D portrait sits beside your health, power and current spell. The bottom row stays empty between casts. Channels drain as the spell runs." },
            { type = "paragraph", text = "Open **Unit Frames** → **Player** with **/bazplates player**. Uncheck {setting:playerHideDefault} to keep the game's frame visible too. Turning off {setting:playerFrame} restores the original frame." },
            { type = "paragraph", text = "Your level appears on the Forever leather badge. Choose a copper rim under {setting:playerBadge} or hide the level. The {setting:playerResting} option shows moving Zs above your portrait when you are resting outside combat." },
            { type = "paragraph", text = "Shift-drag to move even when locked. Unlock to resize. Drag the gold handle at the bottom right to adjust width and height. Left-click to target yourself or right-click for your character menu." },
            { type = "paragraph", text = "Use {setting:playerLocked} or **/bazplates lock** to hide the handle and prevent dragging. Use **/bazplates unlock** to move it again. Changes during combat take effect afterward." },
            { type = "paragraph", text = "{setting:playerScale} changes the whole frame, including its text. Use {setting:resetPlayerSize} to restore the original dimensions or {setting:resetPlayerPosition} to bring it back to its starting spot." },
            { type = "paragraph", text = "Under **Bar proportions**, health starts with two shares of the height, power and casting with one each. Adjust the shares or use {setting:resetPlayerProportions} to restore them." },
            { type = "paragraph", text = "The player frame shows your name until you hover to see health and power. Turn off {setting:playerNames} to hide your name. Uncheck {setting:playerHealthHover} or {setting:playerPowerHover} to keep either visible. Under **Names and values**, choose the values to show and change the {setting:playerFont} and {setting:playerTextSize} for all three bars." },
        } },

        { title = "Target frame", blocks = {
            { type = "paragraph", text = "Select a target to show its portrait, level, health, power and current spell. Clear your target to hide the frame. The target's name switches to health values on hover. Use {setting:targetUnitNames} and {setting:targetUnitHealthHover} to change this independently of the player frame." },
            { type = "paragraph", text = "Open **Unit Frames** → **Target** with **/bazplates target**. The portrait starts on the right. Uncheck **Mirror frame** to move it to the left. Shift-drag to move while locked. Unlock to resize using the handle below the bars. **/bazplates lock** and **/bazplates unlock** affect all unit frames." },
        } },

        { title = "Party frames", blocks = {
            { type = "paragraph", text = "Open **Unit Frames** > **Party** with **/bazplates party**. Up to four other members appear in a stack outside raids. Each portrait has a level badge, health and power. Hover to see values in place of the name." },
            { type = "paragraph", text = "While solo, toggle **Test mode** or type **/bazplates party test** to preview four members using your portrait. Layout changes carry over to your real party. Joining a group, entering combat or reloading ends the preview." },
            { type = "paragraph", text = "Shift-drag any member to move the group while locked. Use **/bazplates unlock** to resize everyone with the first handle. Use **/bazplates lock** to finish. Left-click a member to target them or right-click for their menu." },
            { type = "paragraph", text = "Adjust {setting:partyUnitGap} under **Size and position** to space the frames in the selected direction. Use {setting:partyUnitMirrored} to swap sides. To keep the original party frames too, uncheck {setting:partyUnitHideDefault}. Turning off {setting:partyUnitFrame} restores the original frames." },
        } },

        { title = "Raid frames", blocks = {
            { type = "paragraph", text = "Open **Unit Frames** > **Raid** with **/bazplates raid**. Each labeled group holds up to five health bars. Hover to see health values, left-click to target a member, or right-click for their menu." },
            { type = "paragraph", text = "Use **/bazplates raid test** while solo to preview all eight groups. Shift-drag any health bar to move the grid even when locked. Test mode ends when you join a group or enter combat." },
            { type = "paragraph", text = "Choose **Balanced**, **Wide**, **Tall**, or **Rows** under {setting:raidUnitLayout}. Adjust {setting:raidUnitGap} and {setting:raidUnitGroupGap} separately. Each subgroup keeps its place when members leave." },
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
                { "{setting:targetInterruptArrow}", "Gold during normal targeting or a cast that cannot be interrupted. Orange during an interruptible cast if your interrupt is unavailable or readiness is unknown. Green when your interrupt is usable, in range and off cooldown. The game may still require line of sight and facing." },
            } },
            { type = "h3", text = "Size and text" },
            { type = "list", items = {
                "{setting:width} and {setting:height} size the health bar. The cast bar is as wide as the health bar.",
                "{setting:fontFace} is used for names, levels and spell names. DorisPP is only offered where it has the letters for your game's language.",
                "{setting:nameSize} sets the name. The level is drawn a little smaller to match.",
                "{setting:showLevel} puts the level at the right of the bar. ?? means the unit is far above you.",
                "{setting:healthText} shows percentage, current health, both, or neither. {setting:healthTextSize} adjusts its size. {setting:executeMark} and {setting:executeThreshold} mark the chosen percentage on enemy health bars.",
                "{setting:powerBar} can show the current target's resource bar, resource bars on all visible plates, or none. {setting:powerHeight} adjusts its height.",
                "{setting:raidMarkers} shows raid icons on the left. {setting:questMarkers} shows active quest objectives on the right. {setting:markerSize} controls both icon sizes.",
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
            { type = "note", style = "warning", text = "A switch you have never touched follows the General page. Choose **Use general settings** to clear just that group of overrides." },
            { type = "paragraph", text = "Turning a kind's {setting:friendlyNpc_showPlate} off hides the game's plate for it too. It can only take plates away: a unit the game gives no plate never gets one." },
        } },

        { title = "Focus", blocks = {
            { type = "paragraph", text = "The Focus group helps your target stand out and shows what is coming for you." },
            { type = "list", items = {
                "{setting:focusMark} adds a blue border around your focus target when it differs from your current target.",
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
                "{setting:castIcon} shows the spell icon and {setting:castIconSize} adjusts it. {setting:castRemaining} displays the remaining cast time when the client provides it.",
                "{setting:interruptSpell} names your interrupt yourself. Leave it at 0 to find it in your spellbook.",
            } },
            { type = "note", style = "tip", text = "If your class has an interrupt BazPlates does not know, type its spell ID into {setting:interruptSpell} and the green and amber colors work for it too." },
        } },

        { title = "Auras", blocks = {
            { type = "lead", text = "Choose the effects you want to see in the Auras tab. Icons sit above the unit's name, and the target arrow rises to make room." },
            { type = "list", items = {
                "{setting:targetAuras} turns the aura display on or off. {setting:auraAllEnemies} also tracks effects on nearby enemy and neutral units.",
                "{setting:auraOwnDebuffs} and {setting:auraOwnBuffs} track harmful and helpful effects you or your pet apply.",
                "{setting:auraEnemyBuffs} adds buffs applied to enemies by other units. {setting:auraCrowdControl} adds other players' crowd control.",
                "{setting:auraTimers} and {setting:auraStacks} control text over the icons. {setting:auraSize} and {setting:auraLimit} control their size and number.",
            } },
            { type = "note", style = "info", text = "WoW Forever restricts some information during combat and in instances. BazPlates shows the values the client makes available." },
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
