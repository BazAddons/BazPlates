-- SPDX-License-Identifier: GPL-2.0-or-later
---------------------------------------------------------------------------
-- BazPlates: host
--
-- Saved settings, slash commands and start-up come from BazLib's BazHost.
-- Plates.lua draws the plates, CastBar.lua their cast bars, and Kinds.lua
-- sorts every unit into the kind whose settings it follows.
---------------------------------------------------------------------------
local _, private = ...
BazPlates = private.BazHost:Create({
    title = "BazPlates",
    db = "BazPlatesDB",
    slash = { "/bazplates", "/bplates" },
})
BazPlates.Skin = private.BazSkin
