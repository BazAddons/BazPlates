-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazPlates: what sort of unit this is
--
-- Every plate is sorted into one kind, and each kind can have its own
-- settings: names only on city guards, full bars on everything else.
--
-- This splits finer than the game can. Its own nameplate settings have one
-- switch for all enemies, players and NPCs together, and none for mobs
-- somebody else has tapped. Turning a kind off here only ever takes plates
-- away: a unit the game gives no plate has nothing here to hide.
--
-- Pets, guardians and totems follow whose side they are on, so a hostile
-- warlock's felhunter is a hostile NPC.
--
-- ORDER MATTERS. The first kind that matches wins, so they run from most
-- specific to least: tapped before hostile, players before NPCs.
---------------------------------------------------------------------------
local host = BazPlates

local function Reaction(unit)
    return (UnitReaction and UnitReaction("player", unit)) or 0
end

local function IsPlayer(unit)
    return UnitIsPlayer and UnitIsPlayer(unit) and true or false
end

host.KINDS = {
    {
        id = "tapped", label = "Tapped by someone else",
        desc = "A mob somebody else got to first, which you can hit but cannot loot or get credit for. It keeps its usual color.",
        match = function(unit) return not IsPlayer(unit) and UnitIsTapDenied and UnitIsTapDenied(unit) and true or false end,
    },
    {
        id = "friendlyPlayer", label = "Friendly players", desc = "Other players on your side.",
        match = function(unit) return IsPlayer(unit) and Reaction(unit) > 4 end,
    },
    {
        id = "hostilePlayer", label = "Hostile players", desc = "Players you can attack.",
        match = function(unit) return IsPlayer(unit) and Reaction(unit) <= 4 end,
    },
    {
        id = "friendlyNpc", label = "Friendly NPCs", desc = "Guards, vendors, quest givers: anything that will not fight you.",
        match = function(unit) return Reaction(unit) > 4 end,
    },
    {
        id = "neutralNpc", label = "Neutral NPCs", desc = "Mobs that leave you alone until you start something.",
        match = function(unit) return Reaction(unit) == 4 end,
    },
    {
        -- Last, and matches everything left: a unit nothing else placed is
        -- treated as one that might attack you.
        id = "hostileNpc", label = "Hostile NPCs", desc = "Anything that will attack you on sight.",
        match = function() return true end,
    },
}

-- Worked out fresh each time: a plate is reused for whoever stands there
-- next, and a mob changes kind the moment somebody else tags it.
function host:KindFor(unit)
    if not (unit and UnitExists and UnitExists(unit)) then return self.KINDS[#self.KINDS] end
    for _, kind in ipairs(self.KINDS) do
        local ok, matched = pcall(kind.match, unit)
        if ok and matched then return kind end
    end
    return self.KINDS[#self.KINDS]
end

-- Class color means nothing on an NPC and rank nothing on a player; the
-- settings page grays those out where they cannot apply.
local PLAYER_ONLY = { friendlyPlayer = true, hostilePlayer = true }
local NPC_ONLY = { friendlyNpc = true, neutralNpc = true, hostileNpc = true, tapped = true }
-- Quest givers are friendly or neutral; the game draws their ! or ? just
-- above the head, where the plate sits.
local QUEST_GIVERS = { friendlyNpc = true, neutralNpc = true }

function host:KindAppliesTo(kindId, key)
    if key == "classColor" then return PLAYER_ONLY[kindId] and true or false end
    if key == "showRank" then return NPC_ONLY[kindId] and true or false end
    if key == "questRoom" then return QUEST_GIVERS[kindId] and true or false end
    return true
end

-- A kind's own answer once it has one; until then, the General setting.
function host:KindValue(kindId, key)
    local kinds = self:Get("kinds")
    local saved = kinds and kinds[kindId] and kinds[kindId][key]
    if saved ~= nil then return saved and true or false end
    return self:Get(key) ~= false
end

function host:SetKindValue(kindId, key, value)
    local kinds = {}
    for id, values in pairs(self:Get("kinds") or {}) do kinds[id] = CopyTable(values) end
    kinds[kindId] = kinds[kindId] or {}
    kinds[kindId][key] = value and true or false
    self:Set("kinds", kinds)
end

-- The answer for one kind of unit.
function host:KindWants(kindId, key)
    if not self:KindAppliesTo(kindId, key) then return false end
    return self:KindValue(kindId, key)
end

-- The answer for the unit standing there.
function host:UnitWants(unit, key)
    return self:KindWants(self:KindFor(unit).id, key)
end
