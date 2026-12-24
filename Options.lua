-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazPlates: settings pages
---------------------------------------------------------------------------
local host = BazPlates

local INTRO = "Choose which nameplates to replace. Use Unit kinds for exceptions and Unit Frames for your character, target and group."
local tabs = {
    { "General", "General", { target=true, focus=true, markers=true, cast=true, auras=true, text=true, bars=true }, INTRO },
    { "Display", "Text and bars", { text=true, bars=true }, "Set name, level, health and power details for nameplates." },
    { "Targeting", "Targeting", { target=true, focus=true, markers=true }, "Highlight your target, track threat and position markers." },
    { "Casts", "Casts", { cast=true }, "Customize spell names, cast timers and interrupt cues." },
    { "Auras", "Auras", { auras=true }, "Choose which effects appear above nameplates and how many to show." },
}

function host:RegisterBlizzardSettings()
    if self.settingsRegistered then return end
    self.settingsRegistered = true
    self:RegisterOptionsTable(self.name, { name = "BazPlates", type = "group", args = {} })
    self:AddToSettings(self.name, "BazPlates")

    for i, tab in ipairs(tabs) do
        local id, label, sections, intro = self.name .. "-" .. tab[1], tab[2], tab[3], tab[4]
        local opts = { name = label, headers = true, intro = intro }
        if i == 1 then
            opts.skip = sections
        else
            sections.preview = true
            opts.only = sections
        end
        self:RegisterOptionsTable(id, function()
            return self:BuildOptionsTableFromSpec(self.name, opts)
        end)
        self:AddToSettings(id, label, self.name, i)
    end

    local kinds = self.name .. "-Kinds"
    self:RegisterOptionsTable(kinds, function()
        return self:BuildOptionsTableFromSpec(kinds, { name = "Unit kinds", headers = true, intro = self.KINDS_INTRO })
    end)
    self:AddToSettings(kinds, "Unit kinds", self.name, #tabs + 1)

    local frames = self.name .. "-Frames"
    self:RegisterOptionsTable(frames, { name = "Unit Frames", type = "group", args = {} })
    self:AddToSettings(frames, "Unit Frames")
    local player = self.name .. "-Player"
    self:RegisterOptionsTable(player, function()
        return self:BuildOptionsTableFromSpec(player, { name = "Player", headers = true,
            intro = "Shift-drag to move even when locked. Unlock to resize with the handle below the bars. Changes during combat apply afterward." })
    end)
    self:AddToSettings(player, "Player", frames, 1)
    local target = self.name .. "-Target"
    self:RegisterOptionsTable(target, function()
        return self:BuildOptionsTableFromSpec(target, { name = "Target", headers = true,
            intro = "Select a target to see the frame. Shift-drag to move even when locked. Unlock to resize. Changes during combat apply afterward." })
    end)
    self:AddToSettings(target, "Target", frames, 2)
    local party = self.name .. "-Party"
    self:RegisterOptionsTable(party, function()
        return self:BuildOptionsTableFromSpec(party, { name = "Party", headers = true,
            intro = "Use Test mode while solo to preview four party members. Shift-drag any member to move the group even when locked. Unlock to resize using the first handle. Changes during combat apply afterward." })
    end)
    self:AddToSettings(party, "Party", frames, 3)
    local raid = self.name .. "-Raid"
    self:RegisterOptionsTable(raid, function()
        return self:BuildOptionsTableFromSpec(raid, { name = "Raid", headers = true,
            intro = "Use Test mode while solo to see the full grid. Shift-drag any health bar to move the grid even when locked. Changes during combat apply afterward." })
    end)
    self:AddToSettings(raid, "Raid", frames, 4)
end

host:AddCommand("player", "open player frame settings", function() host:OpenOptionsPanel(host.name .. "-Player") end)
host:AddCommand("target", "open target frame settings", function() host:OpenOptionsPanel(host.name .. "-Target") end)
host:AddCommand("party", "open party settings or toggle /bazplates party test", function(arg)
    if arg:lower() == "test" then
        host:SetPartyTest(not host.partyTesting)
    else
        host:OpenOptionsPanel(host.name .. "-Party")
    end
end)
host:AddCommand("raid", "open raid settings or toggle /bazplates raid test", function(arg)
    if arg:lower() == "test" then
        host:SetRaidTest(not host.raidTesting)
    else
        host:OpenOptionsPanel(host.name .. "-Raid")
    end
end)
local function LockFrames(locked)
    host:Set("playerLocked", locked)
    host:Set("targetUnitLocked", locked)
    host:Set("partyUnitLocked", locked)
    host:Set("raidUnitLocked", locked)
end
host:AddCommand("unlock", "unlock all unit frames", function() LockFrames(false) end)
host:AddCommand("lock", "lock all unit frames", function() LockFrames(true) end)

function host:ShowOptions()
    self:OpenOptionsPanel(self.name)
end

host:OnInitialize(function() host:RegisterBlizzardSettings() end)

-- Keep an open settings page in step with changes made elsewhere.
host:OnSettingChanged(function()
    if host.RefreshVisibleOptions then host:RefreshVisibleOptions() end
end)
