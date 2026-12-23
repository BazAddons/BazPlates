-- Fresh login with a saved override and a nameplate already in range.
local host = BazPlates
host.AddToSettings = function() end
BazPlatesDB = { interruptSpell = 72 }
TestUnits.player = { class = "WARRIOR" }
local known = { [6552] = true, [72] = true }
function C_SpellBook.IsSpellKnown(id) return known[id] or false end
local ready = { startTime = 0, duration = 0 }
local waiting = { startTime = 1, duration = 10 }
local cooldown, reads, lastID = waiting, 0
function C_Spell.GetSpellCooldown(id)
    reads, lastID = reads + 1, id
    if id == 6552 then return ready end
    if id == 72 then return cooldown end
end
local function Mob(name)
    return { name = name, reaction = 2, level = 20, health = 40, max = 80 }
end
local function Spell(name, locked, lo, hi)
    return { name = name, locked = locked, lo = lo or 1000, hi = hi or 5000 }
end
function UnitCastingInfo(unit)
    local c = TestUnits[unit].casting
    if c then return c.name, nil, nil, c.lo, c.hi, nil, 17, c.locked, 42 end
end
function UnitChannelInfo(unit)
    local c = TestUnits[unit].channel
    if c then return c.name, nil, nil, c.lo, c.hi, nil, c.locked, 43 end
end
local function Color(plate, key)
    local actual = plate.cast.fill.barTexture.vertex
    local c = host.Interrupt.COLORS[key]
    assert((actual.r or actual[1]) == c[1] and (actual.g or actual[2]) == c[2]
        and (actual.b or actual[3]) == c[3], "expected " .. key .. " on " .. plate.unit)
end
local function Advancing(plate)
    local fill = plate.cast.fill
    local before = fill.value
    TestAdvance(.3)
    assert(fill.value > before and fill.value == GetTime() * 1000,
        "cast stalled at " .. before .. " ms, now " .. GetTime() * 1000 .. " ms")
end
local function Add(unit, mob)
    TestUnits[unit] = mob
    TestNamePlate(unit)
    TestFire("NAME_PLATE_UNIT_ADDED", unit)
    return assert(host.Plates:Find(unit))
end
local mob = Mob("Invoker")
mob.casting = Spell("Fireball", false)
TestUnits.nameplate1 = mob
local stock = TestNamePlate("nameplate1")
function C_NamePlate.GetNamePlates() return { stock } end
TestAdvance(1.2)
TestFire("ADDON_LOADED", "BazPlates")
TestFire("PLAYER_LOGIN")
local a = assert(host.Plates:Find("nameplate1"))
assert(a.cast:IsShown() and a.cast.text.text == "Fireball")
Advancing(a)
assert(lastID == 72 and host.Interrupt.Spell() == 72, "saved Shield Bash ignored for " .. tostring(lastID))
Color(a, "wait")

-- Identify the shared driver by its effect, without exposing test-only APIs.
local driver
for _, frame in ipairs(TestFrames) do
    if frame:IsVisible() and frame.scripts.OnUpdate then
        a.cast.fill.value = nil
        frame.scripts.OnUpdate(frame, 1/60)
        if a.cast.fill.value then driver = frame; break end
    end
end
assert(driver, "missing cast driver")
mob.casting.hi = 6500
TestFire("UNIT_SPELLCAST_DELAYED", a.unit)
assert(a.cast.fill.max == 6500)
mob.casting.locked = true
TestFire("UNIT_SPELLCAST_NOT_INTERRUPTIBLE", a.unit)
Color(a, "never")
cooldown = ready
TestFire("SPELL_UPDATE_COOLDOWN")
Color(a, "never")
mob.casting.locked = false
TestFire("UNIT_SPELLCAST_INTERRUPTIBLE", a.unit)
Color(a, "now")
mob.casting = nil
TestFire("UNIT_SPELLCAST_STOP", a.unit)
assert(not a.cast:IsShown() and not driver:IsShown(), "last stop left the driver running")

-- Already channeling on arrival; the channel flag is return 7, not 8.
local priest = Mob("Priest")
priest.channel = Spell("Drain", true, 1300, 7200)
local b = Add("nameplate2", priest)
assert(b.cast:IsShown() and b.cast.text.text == "Drain" and b.cast.fill.min == 1300)
Color(b, "never")
Advancing(b)
priest.channel.hi, priest.channel.locked = 8000, false
TestFire("UNIT_SPELLCAST_CHANNEL_UPDATE", b.unit)
assert(b.cast.fill.max == 8000)
Color(b, "now")
mob.casting = Spell("Frostbolt", false)
TestFire("UNIT_SPELLCAST_START", a.unit)
reads, cooldown = 0, waiting
TestFire("SPELL_UPDATE_COOLDOWN")
assert(reads == 1, "duplicate player cooldown reads")
Color(a, "wait"); Color(b, "wait")
priest.channel = nil
TestFire("UNIT_SPELLCAST_CHANNEL_STOP", b.unit)
assert(not b.cast:IsShown() and driver:IsShown(), "lost another unit's cast")
Advancing(a)

-- No false green for unknown data. Restricted flags still go to the
-- client's boolean color method; restricted times only go to the bar.
local secret = {}
function issecretvalue(v) return v == secret end
for _, data in ipairs({ false, {}, { startTime = secret, duration = secret, isActive = secret } }) do
    cooldown = data or nil
    TestFire("SPELL_UPDATE_COOLDOWN")
    Color(a, "none")
end
cooldown = { startTime = secret, duration = secret, isActive = true, isOnGCD = false }
TestFire("SPELL_UPDATE_COOLDOWN")
Color(a, "wait")
cooldown.isOnGCD = true
TestFire("SPELL_UPDATE_COOLDOWN")
Color(a, "now")
local texture = a.cast.fill.barTexture
local native, received = texture.SetVertexColorFromBoolean
function texture:SetVertexColorFromBoolean(flag, yes, no)
    received = flag
    native(self, flag, yes, no)
end
mob.casting = Spell("Protected", secret, secret, secret)
TestFire("UNIT_SPELLCAST_START", a.unit)
assert(received == secret and a.cast.fill.min == secret and a.cast.fill.max == secret)
mob.casting = Spell("Frostbolt", nil)
TestFire("UNIT_SPELLCAST_START", a.unit)
Color(a, "none")
mob.casting.locked = false
host:Set("interruptSpell", 999999)
Color(a, "none")
host:Set("interruptSpell", 0)
Color(a, "now")
known[6552], cooldown = false, waiting
TestFire("SPELLS_CHANGED")
Color(a, "wait")

-- Hiding, disabling, revealing a new target and reusing a pooled plate.
host:Set("castBar", false)
assert(not a.cast:IsShown() and not driver:IsShown())
host:Set("castBar", true)
Advancing(a)
host:Set("enabled", false)
assert(stock.UnitFrame:IsShown() and not a.cast:IsShown() and not driver:IsShown())
host:Set("enabled", true)
host:Set("combatOnly", true)
assert(not a:IsShown() and not a.cast:IsShown() and not driver:IsShown())
local hidden = Mob("New target")
hidden.casting = Spell("Heal", true)
local c = Add("nameplate3", hidden)
assert(not c:IsShown())
TestTarget, TestUnits.target = "nameplate3", hidden
TestFire("PLAYER_TARGET_CHANGED")
assert(c:IsShown() and c.name.text == "New target" and c.health.fill.value == 40, "unpainted target")
assert(c.cast:IsShown() and c.cast.text.text == "Heal")
Color(c, "never")
Advancing(c)
TestTarget, TestUnits.target = nil, nil
TestFire("PLAYER_TARGET_CHANGED")
assert(not driver:IsShown() and not c.cast:IsShown())
mob.casting = nil
host:Set("combatOnly", false)
TestFire("NAME_PLATE_UNIT_REMOVED", "nameplate3")
assert(not c.cast:IsShown() and not driver:IsShown())
local d = Add("nameplate4", Mob("Quiet"))
assert(d == c and not d.cast:IsShown(), "pooled cast leaked")
TestFire("UNIT_SPELLCAST_START", "nameplate3")
assert(not d.cast:IsShown() and not driver:IsShown(), "old token affected new unit")
TestUnits.nameplate4.channel = Spell("Beam", false)
TestFire("UNIT_SPELLCAST_CHANNEL_START", d.unit)
assert(d.cast.text.text == "Beam" and d.cast:IsShown())
Color(d, "wait")
TestFire("UNIT_SPELLCAST_STOP", d.unit)
assert(d.cast:IsShown(), "late stop clobbered the current channel")
TestFire("NAME_PLATE_UNIT_REMOVED", d.unit)
assert(not driver:IsShown(), "removed unit left ticker running")
-- The game can hide a parent without retiring its token. Deliver the
-- visibility scripts its children would receive (the stub has no cascade).
mob.casting = Spell("Arcane", false)
TestFire("UNIT_SPELLCAST_START", a.unit)
stock:Hide()
if a.scripts.OnHide then a.scripts.OnHide(a) end
assert(not driver:IsShown() and not a.cast:IsShown(), "hidden parent kept the ticker running")
mob.casting = Spell("Different spell", true)
TestFire("UNIT_SPELLCAST_START", a.unit)
assert(not driver:IsShown(), "hidden parent rejoined the ticker")
stock:Show()
if a.scripts.OnShow then a.scripts.OnShow(a) end
assert(a.cast:IsShown() and a.cast.text.text == "Different spell", "stale cast after parent was shown")
Color(a, "never")
Advancing(a)
-- A token reassigned to a new native frame without a prior removal.
TestNamePlates.nameplate1 = nil
local fresh = Add("nameplate1", Mob("Fresh"))
assert(not fresh.cast:IsShown() and not driver:IsShown() and not host.Plates:Active()[stock],
    "retained the old frame for a reassigned token")

-- The target arrow is independent of cast bar visibility and checks actual
-- usability as well as the spell's cooldown and interruptible flag.
issecretvalue = function(v) return v == secret end
local usable, inRange, canAttack, dead = true, true, true, false
function C_Spell.IsSpellUsable(id) return usable end
function C_Spell.IsSpellInRange(id, unit)
    assert(unit == "target")
    return inRange
end
function UnitCanAttack() return canAttack end
function UnitIsDeadOrGhost() return dead end

local target = Mob("Arrow target")
local arrowPlate = Add("nameplate5", target)
host:Set("interruptSpell", 72)
host:Set("targetArrow", true)
host:Set("castBar", false)
TestTarget, TestUnits.target = arrowPlate.unit, target
TestFire("PLAYER_TARGET_CHANGED")
local function Arrow(r, g, b)
    local c = arrowPlate.arrow.vertex
    assert((c.r or c[1]) == r and (c.g or c[2]) == g and (c.b or c[3]) == b, "wrong target arrow color")
end
local function Gold() Arrow(1, 1, 1) end
local function Orange() Arrow(1, 0.48, 0.22) end
local function Green() Arrow(0.28, 1, 0.28) end

assert(arrowPlate.arrow:IsShown() and not arrowPlate.cast:IsShown())
Gold()
target.casting = Spell("Heal", false, 1000, 100000)
cooldown = ready
TestFire("UNIT_SPELLCAST_START", "target")
Green()
cooldown = { startTime = GetTime(), duration = 1.5 }
TestFire("SPELL_UPDATE_COOLDOWN")
Orange()
cooldown = ready
TestFire("SPELL_UPDATE_COOLDOWN")
Green()
inRange = false
TestAdvance(.2)
Orange()
inRange = nil
TestAdvance(.2)
Orange()
inRange = true
usable = false
TestFire("SPELL_UPDATE_USABLE")
Orange()
usable = true
canAttack = false
TestAdvance(.2)
Orange()
canAttack = true
dead = true
TestAdvance(.2)
Orange()
dead = false
TestAdvance(.2)
Green()
target.casting.locked = true
TestFire("UNIT_SPELLCAST_NOT_INTERRUPTIBLE", "target")
Gold()
target.casting.locked = nil
TestAdvance(.2)
Gold()
target.casting.locked = false
cooldown = { startTime = secret, duration = secret, isActive = true, isOnGCD = true }
TestFire("SPELL_UPDATE_COOLDOWN")
Orange()
cooldown.isActive = false
TestFire("SPELL_UPDATE_COOLDOWN")
Green()
inRange = secret
TestAdvance(.2)
Orange()
inRange = true
target.casting.locked = secret
local arrowNative = arrowPlate.arrow.SetVertexColorFromBoolean
local nativeFlag
function arrowPlate.arrow:SetVertexColorFromBoolean(flag, yes, no)
    nativeFlag = flag
    -- Model the client resolving a restricted interruptible flag to false.
    arrowNative(self, flag ~= secret and flag, yes, no)
end
TestAdvance(.2)
assert(nativeFlag == secret)
Green()
target.casting = nil
target.channel = Spell("Channel", false, 1000, 100000)
TestFire("UNIT_SPELLCAST_CHANNEL_START", arrowPlate.unit)
Green()
target.channel.hi = GetTime() * 1000
TestAdvance(.2)
Gold()
target.channel.hi = 100000
TestAdvance(.2)
Green()
host:Set("targetInterruptArrow", false)
Gold()
host:Set("targetInterruptArrow", true)
Green()
TestTarget, TestUnits.target = nil, nil
TestFire("PLAYER_TARGET_CHANGED")
Gold()
assert(not arrowPlate.arrow:IsShown())
TestFire("NAME_PLATE_UNIT_REMOVED", arrowPlate.unit)

print("nameplate cast, interrupt and target arrow test passed")
