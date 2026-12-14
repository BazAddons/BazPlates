-- SPDX-License-Identifier: GPL-2.0-or-later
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
end

function host:ShowOptions()
    self:OpenOptionsPanel(self.name)
end

host:OnInitialize(function() host:RegisterBlizzardSettings() end)

-- Keep an open settings page in step with changes made elsewhere.
host:OnSettingChanged(function()
    if host.RefreshVisibleOptions then host:RefreshVisibleOptions() end
end)
