-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazPlates: settings pages
---------------------------------------------------------------------------
local host = BazPlates

local INTRO = "Nameplates with a slim copper border. Choose what each plate shows, how big it is, and how the plates you are not looking at step back. "
    .. "The Unit kinds page lets friendly NPCs, hostile players and the rest each have their own."

function host:RegisterBlizzardSettings()
    if self.settingsRegistered then return end
    self.settingsRegistered = true
    self:RegisterOptionsTable(self.name, { name = "BazPlates", type = "group", args = {} })
    self:AddToSettings(self.name, "BazPlates")

    local general = self.name .. "-General"
    self:RegisterOptionsTable(general, function()
        return self:BuildOptionsTableFromSpec(self.name, { name = "General", headers = true, intro = INTRO })
    end)
    self:AddToSettings(general, "General", self.name, 1)

    local kinds = self.name .. "-Kinds"
    self:RegisterOptionsTable(kinds, function()
        return self:BuildOptionsTableFromSpec(kinds, { name = "Unit kinds", headers = true, intro = self.KINDS_INTRO })
    end)
    self:AddToSettings(kinds, "Unit kinds", self.name, 2)

    local frames = self.name .. "-Frames"
    self:RegisterOptionsTable(frames, { name = "Unit Frames", type = "group", args = {} })
    self:AddToSettings(frames, "Unit Frames")
    local player = self.name .. "-Player"
    self:RegisterOptionsTable(player, function()
        return self:BuildOptionsTableFromSpec(player, { name = "Player", headers = true,
            intro = "Unlock the player frame to move it. Drag the handle below the bars to change width and height. Changes during combat apply afterward." })
    end)
    self:AddToSettings(player, "Player", frames, 1)
    local target = self.name .. "-Target"
    self:RegisterOptionsTable(target, function()
        return self:BuildOptionsTableFromSpec(target, { name = "Target", headers = true,
            intro = "Select a target to see the frame. Drag the unlocked frame to move it or use the handle below the bars to resize it. Changes during combat apply afterward." })
    end)
    self:AddToSettings(target, "Target", frames, 2)
    local party = self.name .. "-Party"
    self:RegisterOptionsTable(party, function()
        return self:BuildOptionsTableFromSpec(party, { name = "Party", headers = true,
            intro = "Use Test mode while solo to preview four party members. Unlock and drag the first member to move the group. Its handle resizes all four frames. Changes during combat apply afterward." })
    end)
    self:AddToSettings(party, "Party", frames, 3)
    local raid = self.name .. "-Raid"
    self:RegisterOptionsTable(raid, function()
        return self:BuildOptionsTableFromSpec(raid, { name = "Raid", headers = true,
            intro = "Use Test mode while solo to see the full grid. Drag any unlocked health bar to move the grid. Changes during combat apply afterward." })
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
