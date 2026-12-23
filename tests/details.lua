-- Health text, indicators, resources, cast details and their preview.
local function check(c, m) assert(c, m) end
local host = BazPlates
host.AddToSettings = function() end
TestFire("ADDON_LOADED", "BazPlates")
TestFire("PLAYER_LOGIN")
local focus
local unitIsUnit = UnitIsUnit
function UnitIsUnit(a,b)
    if a == "focus" then return b == focus end
    if b == "focus" then return a == focus end
    return unitIsUnit(a,b)
end
function GetRaidTargetIndex(unit) return TestUnits[unit].raid end
function UnitIsQuestBoss(unit) return TestUnits[unit].boss end
C_QuestLog = { UnitIsRelatedToActiveQuest = function(unit) return TestUnits[unit].quest end }
function UnitPowerType(unit) return 0, "MANA" end
function UnitPower(unit) return TestUnits[unit].power end
function UnitPowerMax(unit) return TestUnits[unit].maxPower end
PowerBarColor = { MANA = {r=0.2,g=0.4,b=1} }
function UnitCastingInfo(unit)
    local cast = TestUnits[unit].casting
    if cast then return "Fireball", nil, 12345, 0, cast.ends * 1000, nil, 1, false end
end
function UnitCastingDuration(unit)
    local c = TestUnits[unit].casting
    return c and { GetRemainingDuration = function() return c.ends - GetTime() end }
end
local function Add(token, data)
    TestUnits[token] = data
    TestNamePlate(token)
    TestFire("NAME_PLATE_UNIT_ADDED", token)
    return assert(host.Plates:Find(token))
end
local a = Add("nameplate1", {name="First", reaction=2, level=14, health=20, max=100, raid=8,
    quest=true, power=40, maxPower=100, casting={ends=GetTime()+5}})
local b = Add("nameplate2", {name="Second", reaction=2, level=15, health=80, max=100, power=0, maxPower=0})
check(a.healthValue.text=="20%" and b.healthValue.text=="80%", "health percent")
check(a.raidIcon:IsShown() and a.questIcon:IsShown() and not b.raidIcon:IsShown(), "markers")
check(a.cast.spellIcon:IsShown() and a.cast.spellIcon.texture==12345 and a.cast.remaining.text=="5.0s", "cast details")
TestAdvance(1)
check(a.cast.remaining.text=="4.0s", "native duration changes")
host:Set("castIcon", false)
host:Set("castRemaining", false)
check(not a.cast.spellIcon:IsShown() and not a.cast.remaining:IsShown(), "independent cast toggles")
host:Set("castIcon", true)
host:Set("castRemaining", true)
host:Set("healthText", "both")
check(a.healthValue.text=="20 (20%)", "health and percent")
host:Set("healthText", "current")
check(a.healthValue.text=="20", "current health")
host:Set("healthText", "off")
check(not a.healthValue:IsShown(), "health text off")
host:Set("healthText", "percent")
host:Set("healthTextSize", 13)
check(a.healthValue.font[2]==13,"health font size")
host:Set("executeMark", true)
host:Set("executeThreshold", 30)
check(a.execute:IsShown() and b.execute:IsShown(), "execute lines")
local _, _, _, x = a.execute:GetPoint()
check(math.abs(x-(host:Get("width")*0.3-1))<0.01, "execute threshold position")
TestUnits.nameplate1.health=60
TestFire("UNIT_HEALTH","nameplate1")
check(a.healthValue.text=="60%", "health refreshes")
host:Set("executeMark", false)
check(not a.execute:IsShown(), "execute toggle")
TestUnits.nameplate1.raid=nil; TestUnits.nameplate1.quest=false
TestFire("RAID_TARGET_UPDATE")
TestFire("QUEST_LOG_UPDATE")
check(not a.raidIcon:IsShown() and not a.questIcon:IsShown(), "markers clear")
TestUnits.nameplate1.boss=true
TestFire("QUEST_LOG_UPDATE")
check(a.questIcon:IsShown(), "quest fallback")
host:Set("questMarkers",false)
check(not a.questIcon:IsShown(), "quest toggle")
host:Set("raidMarkers",false)
TestUnits.nameplate1.raid=1; TestFire("RAID_TARGET_UPDATE")
check(not a.raidIcon:IsShown(), "raid toggle")
focus="nameplate2"
TestFire("PLAYER_FOCUS_CHANGED")
check(b.focus:IsShown() and not a.focus:IsShown(),"focus indicator")
host:Set("focusMark",false)
check(not b.focus:IsShown(),"focus toggle")
host:Set("focusMark",true)
TestTarget="nameplate1"; TestUnits.target=TestUnits.nameplate1
TestFire("PLAYER_TARGET_CHANGED")
host:Set("powerBar","target")
check(a.power:IsShown() and not b.power:IsShown() and a.power.fill.value==40,"target resource display")
check(select(2,a.cast:GetPoint())==a.power,"cast bar below power")
TestUnits.nameplate1.power=33
TestFire("UNIT_POWER_UPDATE","target")
check(a.power.fill.value==33,"power refresh")
host:Set("powerBar","all")
check(a.power:IsShown() and not b.power:IsShown(),"units with no power bar")
TestUnits.nameplate2.power=20;TestUnits.nameplate2.maxPower=100
TestFire("UNIT_MAXPOWER","nameplate2")
check(b.power:IsShown(),"all resource bars")
host:Set("powerHeight",8)
check(a.power:GetHeight()==8+a.power:GetInset()*2,"power height")
host:Set("powerBar","off")
check(not a.power:IsShown() and select(2,a.cast:GetPoint())==a.health,"cast returns below health")
-- Preview uses the same painters and reacts to settings.
host:Set("powerBar","all")
host:Set("raidMarkers",true)
host:Set("questMarkers",true)
host:Set("executeMark",true)
host:Set("auraAllEnemies",true)
host:Set("auraEnemyBuffs",true)
host:Set("auraCrowdControl",true)
local box=CreateFrame("Frame",nil,UIParent); box:SetSize(600,150)
host.Preview.Draw(box,600)
local p=host.Preview.plates
check(p[1].focus:IsShown() and p[1].questIcon:IsShown() and p[2].raidIcon:IsShown(),"marker preview")
check(p[1].power:IsShown() and p[1].cast.spellIcon:IsShown() and p[1].cast.remaining:IsShown(),"resource and cast preview")
check(p[1].auras:IsShown() and #p[2].auras.entries==5,"aura filters preview")
host:Set("auraLimit",2)
check(#p[2].auras.entries==2,"aura limit preview")
-- Native percent and duration formatters receive protected values unchanged.
local secret = {}
local wasSecret = issecretvalue
function issecretvalue(v) return v == secret or wasSecret(v) end
CurveConstants = { ScaleTo100 = {} }
function UnitHealthPercent(unit, predicted, curve)
    check(predicted and curve == CurveConstants.ScaleTo100, "native percent curve")
    return secret
end
local receivedHealth
local format = a.healthValue.SetFormattedText
function a.healthValue:SetFormattedText(fmt, value, ...)
    if value == secret then receivedHealth = value else format(self,fmt,value,...) end
end
TestFire("UNIT_HEALTH","nameplate1")
check(receivedHealth == secret, "native protected percent")
function UnitCastingDuration(unit)
    return { GetRemainingDuration = function() return secret end }
end
local receivedCast
local formatTime = a.cast.remaining.SetFormattedText
function a.cast.remaining:SetFormattedText(fmt, value, ...)
    if value == secret then receivedCast = value else formatTime(self,fmt,value,...) end
end
TestFire("UNIT_SPELLCAST_START","nameplate1")
check(receivedCast == secret, "native protected cast time")
print("nameplate details and preview test passed")
