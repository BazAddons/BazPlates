# BazPlates

[![Forever 1.60.1](https://img.shields.io/badge/Forever-1.60.1-c69b3a)](https://www.curseforge.com/wow/addons/bazplates) [![Latest Release](https://img.shields.io/github/release-date/BazAddons/BazPlates?label=Latest%20Release&color=2ea44f)](https://github.com/BazAddons/BazPlates/releases/latest) [![website bazaddons.com](https://img.shields.io/badge/website-bazaddons.com-e8590c)](https://bazaddons.com)

Nameplates with a slim copper border, a cast bar that says whether you can interrupt, and a say over every kind of unit.

- **BazSkin look:** health bars with a slim copper border, names in the Baz font, levels with rare and elite marks, and guild names if you want them.
- **Cast bar:** green when you can interrupt right now, amber when your interrupt is on cooldown, red when nobody can. Your interrupt is found in your spellbook. Optional spell icons and remaining-time text help identify the cast.
- **Unit kinds:** friendly players, hostile players, friendly, neutral and hostile NPCs, and mobs tapped by someone else each choose their own plate, bar, name, level, rank mark and class color. Have only names on city guards and full bars on everything else.
- **Health and markers:** health readouts, adjustable execute thresholds, raid and quest icons, focus highlighting and optional power bars.
- **Auras:** configurable player effects, enemy buffs and crowd control, countdowns, stacks and optional tracking across nearby enemies.
- **Unit frame styles** let you enable class-colored health independently on each tab. Player, Target, and Party can switch between 3D models and 2D unit portraits.
- **Raid frames** show one health bar per member, grouped by raid subgroup. Open `/bazplates raid` for four layouts and separate member and group spacing. Use `/bazplates raid test` while solo to preview all 40 bars.
- **Party frames** show up to four other party members outside raids. Each has a 3D portrait, level, health and power. Hover for values. Use `/bazplates party` for settings or `/bazplates party test` to toggle four sample members while solo and out of combat. Drag the first unlocked frame or its grip to move or resize the stack.
- **Target frame** mirrors the player frame by default. Select a target to show it and clear the target to hide it. Use `/bazplates target` to change the orientation, size, text and native frame visibility independently. The lock and unlock commands affect all unit frames.
- **Player frame** shows a 3D portrait, the Forever level badge and resting animation, and colored health, power and cast bars. Health takes half the height by default. Power and casting each take a quarter. Hover over the frame to see health and power values. Use `/bazplates player` to adjust proportions, text visibility, the badge or the original frame. Drag the unlocked frame to move it or use its bottom-right grip to resize it. Use `/bazplates lock` and `/bazplates unlock` outside combat.
- **Live preview:** sample plates at the top of the settings change as you move each setting.
- **Focus:** mark your target with a border or a gold arrow, enlarge it, fade everything else, mark whatever is attacking you, color bars by threat, or show plates only in combat.

Open the settings with `/bazplates`, the minimap button or the addon compartment. Right-click the minimap button to switch back to the game's own nameplates.

Shared code comes from [BazLib](https://github.com/BazAddons/BazLib), copied in. Nothing else to download.

Licensed under the MIT License.
