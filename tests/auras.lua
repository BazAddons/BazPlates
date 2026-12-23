-- Target auras, countdowns, layout, and pooled plate reuse.
local function check(value, message) assert(value, message) end
BazPlates.AddToSettings = function() end
TestFire("ADDON_LOADED", "BazPlates")
TestFire("PLAYER_LOGIN")
local host = BazPlates

local harmful, helpful = {}, {}
local blocked = {}
local reads = 0
local extra = {}
C_Secrets = {
    HasSecretRestrictions = function() return true end,
    ShouldAurasBeSecret = function() return true end,
    ShouldUnitAuraIndexBeSecret = function(unit, index, filter)
        return blocked[filter] and blocked[filter][index] or false
    end,
}
C_UnitAuras = {
    GetAuraDataByIndex = function(unit, index, filter)
        check(unit == "target" or host:Get("auraAllEnemies"), "read selected target or opted-in enemies")
        if filter ~= "HARMFUL|PLAYER" and filter ~= "HELPFUL|PLAYER" then
            return (extra[unit] and extra[unit][filter] or {})[index]
        end
        check(not (blocked[filter] and blocked[filter][index]), "guard checked before aura read")
        reads = reads + 1
        if unit ~= "target" then return (extra[unit] and extra[unit][filter] or {})[index] end
        return (filter == "HARMFUL|PLAYER" and harmful or helpful)[index]
    end,
}
local function aura(icon, seconds, count)
    return { icon = icon, expirationTime = seconds > 0 and GetTime() + seconds or 0, applications = count or 1 }
end
local function add(token)
    TestUnits[token] = { name = token, reaction = 2, level = 14, health = 100, max = 100 }
    TestNamePlate(token)
    TestFire("NAME_PLATE_UNIT_ADDED", token)
    return host.Plates:Find(token)
end
local function target(token)
    TestTarget = token
    TestUnits.target = TestUnits[token]
    TestFire("PLAYER_TARGET_CHANGED")
end
local a, b = add("nameplate1"), add("nameplate2")
host:Set("targetArrow", true)
check(reads == 0, "inactive nameplates do not query auras")
harmful[1] = aura(123, 10, 3)
helpful[1] = aura(456, 0)
target("nameplate1")
check(a.auras:IsShown() and not b.auras:IsShown(), "target only")
check(#a.auras.entries == 2 and a.auras.icons[1].art.texture == 123, "both filters")
check(a.auras.icons[1].time.text == "10" and a.auras.icons[1].stack.text == "3", "timer and stack count")
check(a.auras.icons[2].time.text == "", "permanent buff has no timer")
local _, anchor = a.arrow:GetPoint()
check(anchor == a.auras, "arrow above aura row")
TestAdvance(2.1)
check(a.auras.icons[1].time.text == "8", "countdown moves without an aura event")
TestAdvance(8.1)
check(#a.auras.entries == 1 and a.auras.icons[1].art.texture == 456, "expired spell removed")
helpful = {}
TestFire("UNIT_AURA", "target")
check(not a.auras:IsShown() and select(2, a.arrow:GetPoint()) == a.name, "arrow returns to name")
harmful = {}
for i = 1, 8 do harmful[i] = aura(100+i, 65) end
TestFire("UNIT_AURA", "nameplate1")
check(#a.auras.entries == 8 and a.auras:GetHeight() > a.auras.icons[1]:GetHeight(), "wrap to multiple rows")
check(a.auras.icons[1].time.text == "1:05", "minute countdown")
blocked["HARMFUL|PLAYER"] = { [1] = true }
TestFire("UNIT_AURA", "target")
check(#a.auras.entries == 7 and a.auras.icons[1].art.texture == 102, "skip guarded aura, keep readable ones")
blocked = {}
harmful = { aura(999, 4) }
target("nameplate2")
check(not a.auras:IsShown() and b.auras:IsShown() and b.auras.icons[1].art.texture == 999, "target switch clears old plate")
host:Set("targetAuras", false)
check(not b.auras:IsShown() and select(2, b.arrow:GetPoint()) == b.name, "setting hides row and restores arrow")
host:Set("targetAuras", true)
check(b.auras:IsShown(), "setting restores row")
TestFire("NAME_PLATE_UNIT_REMOVED", "nameplate2")
check(not b.auras:IsShown() and not b:IsShown(), "release clears row")
target(nil)
local reused = add("nameplate3")
check(reused == b and not reused.auras:IsShown(), "reused plate has no stale aura")
extra.nameplate3 = {
    ["HARMFUL|PLAYER"] = { aura(2000, 25, 2) },
    ["HELPFUL|!PLAYER"] = { aura(2001, 30) },
    ["HARMFUL|!PLAYER|CROWD_CONTROL"] = { aura(2002, 5) },
}
host:Set("auraAllEnemies", true)
check(reused.auras:IsShown() and #reused.auras.entries == 1, "multi-enemy tracking")
host:Set("auraEnemyBuffs", true)
host:Set("auraCrowdControl", true)
check(#reused.auras.entries == 3, "independent enemy buff and crowd control filters")
host:Set("auraOwnDebuffs", false)
check(#reused.auras.entries == 2, "own debuff filter toggle")
host:Set("auraTimers", false)
check(reused.auras.icons[1].time.text == "", "timer text off")
host:Set("auraLimit", 1)
check(#reused.auras.entries == 1, "aura limit")
host:Set("auraSize", 26)
check(reused.auras.icons[1]:GetWidth() == 26, "aura size")
host:Set("auraAllEnemies", false)
check(not reused.auras:IsShown(), "disable extra targets")
print("target aura, filters, multi-enemy and countdown test passed")
