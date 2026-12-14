-- SPDX-License-Identifier: GPL-2.0-or-later
---------------------------------------------------------------------------
-- BazPlates: where its settings open from (BazLib's launcher): a minimap
-- button, the addon compartment menu, or off.
---------------------------------------------------------------------------
local _, private = ...
local host = BazPlates
host.launcher = private.BazLauncher:Create({
    name = "BazPlates", icon = "Interface\\Icons\\Ability_Hunter_SniperShot",
    version = function() return host.version end,
    store = function() return BazPlatesDB end,
    click = function(button)
        if button == "RightButton" then
            host:Set("enabled", not host:Get("enabled"))
            host:Print(host:Get("enabled") and "nameplates on." or "the game's nameplates are back.")
        else
            host:ShowOptions()
        end
    end,
    hints = { "Click for settings", "Right-click to switch BazPlates on or off" },
})
host.launcher:AddToSettings(host.settingsSpec)
host:OnInitialize(function() host.launcher:Initialize() end)
