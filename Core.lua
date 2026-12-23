-- SPDX-License-Identifier: MIT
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
    -- Start the target at the player's saved size and mirror its anchor once.
    migrate = function(db)
        if db.targetUnitFrame ~= nil then return end
        for _, key in ipairs({ "Width", "Height", "Scale", "HealthWeight", "PowerWeight", "CastWeight",
            "Font", "TextSize", "Badge", "Locked" }) do
            db["targetUnit" .. key] = db["player" .. key]
        end
        local p = db.playerPosition
        if p and p[4] and p[3] ~= 0 then
            local function mirror(anchor)
                if anchor:find("LEFT") then return (anchor:gsub("LEFT", "RIGHT")) end
                return (anchor:gsub("RIGHT", "LEFT"))
            end
            db.targetUnitPosition = { mirror(p[1]), mirror(p[2]), -p[3], p[4], p[5] }
        end
    end,
    slash = { "/bazplates", "/bplates" },
})
BazPlates.BazSkin = private.BazSkin
