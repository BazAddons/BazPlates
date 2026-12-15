-- SPDX-License-Identifier: MIT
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
    settings = function() host:ShowOptions() end,
    rightClick = { "switch BazPlates on or off", function()
        host:Set("enabled", not host:Get("enabled"))
        host:Print(host:Get("enabled") and "nameplates on." or "the game's nameplates are back.")
    end },
})
host.launcher:AddToSettings(host.settingsSpec)
host:OnInitialize(function() host.launcher:Initialize() end)
