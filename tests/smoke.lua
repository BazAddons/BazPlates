-- Loads BazPlates the way the client would and drives it through its paths.
-- Run with: python tests/run.py
local function check(cond, message) if not cond then error(message, 2) end end

BazPlates.AddToSettings = function() end
TestFire("ADDON_LOADED", "BazPlates")
TestFire("PLAYER_LOGIN")
local host = BazPlates
check(host:IsReady(), "initialized")
check(SlashCmdList.BAZPLATES, "slash command registered")
check(host._userGuides and host._userGuides.BazPlates and #host._userGuides.BazPlates.pages >= 5, "user manual written")
check(#host:UserGuideProblems(host.name) == 0, "every setting the manual names exists")

-- Every nameplate control must belong to exactly one tab (except the shared preview).
local general = host._optionsTables["BazPlates-General"].func()
check(general.args.width and general.args.width.live and general.args.launcherMode, "general page")
local covered = {}
for _, tab in ipairs({"General", "Display", "Targeting", "Casts", "Auras"}) do
    local view = host._optionsTables["BazPlates-"..tab].func()
    check(view.pinned and view.pinned.preview, tab .. " live preview")
    for key in pairs(view.args) do
        if key:sub(1,1) ~= "_" then
            check(not covered[key], "duplicate setting " .. key)
            covered[key] = tab
        end
    end
end
for _, entry in ipairs(host.settingsSpec.entries) do
    if not entry.pinned and entry.type ~= "note" then check(covered[entry.key], "missing " .. entry.key) end
end
check(covered.targetArrow == "Targeting" and covered.castBar == "Casts"
    and covered.targetAuras == "Auras" and covered.healthText == "Display", "nameplate tab routing")
local kinds = host._optionsTables["BazPlates-Kinds"].func()
check(kinds.args.friendlyNpc_showBar and kinds.args.hostilePlayer_classColor, "unit kinds page")

-- A hostile mob arrives: ours replaces the game's.
TestUnits.nameplate1 = { name = "Defias Thug", reaction = 2, level = 18, health = 40, max = 80, classification = "elite" }
local stock = TestNamePlate("nameplate1")
TestFire("NAME_PLATE_UNIT_ADDED", "nameplate1")
local ours = host.Plates:Find("nameplate1")
check(ours and ours:IsShown() and ours:GetParent() == stock, "plate on the game's frame")
check(not stock.UnitFrame:IsShown(), "game's plate hidden")
stock.UnitFrame:Show()
check(not stock.UnitFrame:IsShown(), "game's plate stays hidden when the game shows it")
check(ours.name.smooth and ours.level.smooth and ours.cast.text.smooth, "plate text smooth scaled")
check(ours.name.text == "Defias Thug" and ours.level.text == "18+", "name and elite level")
check(ours.health.fill.value == 40 and ours.health.fill.max == 80, "health passed to the bar")
check(ours.health.fill.barColor[1] > 0.7, "hostile is red")

-- A friendly player with a surname, class colored; last names can go.
TestUnits.nameplate2 = { name = "Baz", surname = "Rockbottom", player = true, class = "MAGE", reaction = 5, level = 20, health = 1, max = 1 }
NameUtil = { FormatUnitNameForDisplay = function(u) local n, s = UnitName(u) return s and (n .. " " .. s) or n end,
    GetUnitFirstName = function(u) return (UnitName(u)) end }
TestNamePlate("nameplate2")
TestFire("NAME_PLATE_UNIT_ADDED", "nameplate2")
local friend = host.Plates:Find("nameplate2")
check(friend.name.text == "Baz Rockbottom", "surname shown")
check(math.abs(friend.health.fill.barColor[1] - 0.25) < 0.01, "class color")
host:Set("showSurname", false)
check(friend.name.text == "Baz", "first name only")
host:Set("showSurname", true)

-- Per kind: friendly players lose their bar; hostile NPCs keep theirs.
host:SetKindValue("friendlyPlayer", "showBar", false)
check(not friend.health:IsShown() and ours.health:IsShown(), "kind setting applies to its kind only")
check(host:KindValue("friendlyNpc", "showBar") == true, "untouched kind follows General")
check(host.defaults.kinds == nil, "kinds kept out of the defaults")
host:SetKindValue("friendlyPlayer", "showPlate", false)
check(not friend:IsShown() and not TestNamePlates.nameplate2.UnitFrame:IsShown(), "kind switched off shows nothing")
host:SetKindValue("friendlyNpc", "showBar", false)
kinds.args.friendlyPlayer_inherit.func()
check(friend:IsShown() and friend.health:IsShown() and not host:KindValue("friendlyNpc","showBar"), "reset one kind")
host:ResetSettings()
check(friend:IsShown() and friend.health:IsShown(), "reset brings kinds back")

-- Friendly plates handed back to the game.
host:Set("showFriendly", false)
check(not friend:IsShown() and TestNamePlates.nameplate2.UnitFrame:IsShown(), "game's friendly plate back")
host:Set("showFriendly", true)

-- Target: marked, enlarged; everything else fades.
host:Set("nonTargetAlpha", 50); host:Set("targetScale", 120)
TestUnits.target = TestUnits.nameplate1; TestTarget = "nameplate1"
TestFire("PLAYER_TARGET_CHANGED")
check(ours.mark:IsShown() and ours:GetScale() == 1.2 and ours:GetAlpha() == 1, "target marked and enlarged")
check(not ours.arrow:IsShown(), "no arrow until asked for")
host:Set("targetArrow", true)
check(ours.arrow:IsShown() and not friend.arrow:IsShown(), "arrow over the target only")
host:Set("targetArrow", false)
check(not ours.arrow:IsShown(), "arrow off again")
check(friend:GetAlpha() == 0.5 and not friend.mark:IsShown(), "others fade")
TestUnits.target = nil; TestTarget = nil
TestFire("PLAYER_TARGET_CHANGED")
check(friend:GetAlpha() == 1, "no target, no fading")

-- Attacking you: a red rim.
TestUnits.nameplate1.onMe = true
TestFire("UNIT_THREAT_SITUATION_UPDATE", "nameplate1")
check(ours.aggro:IsShown(), "aggro mark")

-- Only in combat.
host:Set("combatOnly", true)
check(not ours:IsShown(), "hidden out of combat")
TestCombat = true; TestFire("PLAYER_REGEN_DISABLED")
check(ours:IsShown(), "shown in combat")
TestCombat = false; TestFire("PLAYER_REGEN_ENABLED")
host:Set("combatOnly", false)

-- Casting: green with your interrupt ready, red when nobody can stop it,
-- blue on a class with no interrupt.
local _, class = UnitClass("player")
TestUnits.player = { class = "ROGUE" }
TestKnownSpell = 1766
host.Interrupt.SetOverride(0)
TestUnits.nameplate1.casting = { name = "Fireball", locked = false }
TestFire("UNIT_SPELLCAST_START", "nameplate1")
local cast = ours.cast
check(cast:IsShown() and cast.text.text == "Fireball", "cast bar shown with name")
check(cast.fill.barTexture.vertex.g > 0.8, "green: interrupt ready")
TestUnits.nameplate1.casting.locked = true
TestFire("UNIT_SPELLCAST_NOT_INTERRUPTIBLE", "nameplate1")
check(cast.fill.barTexture.vertex.r > 0.8 and cast.fill.barTexture.vertex.g < 0.3, "red: cannot be interrupted")
TestUnits.player.class = "HUNTER"; TestKnownSpell = nil; host.Interrupt.SetOverride(0)
TestUnits.nameplate1.casting.locked = false
TestFire("UNIT_SPELLCAST_START", "nameplate1")
check(cast.fill.barTexture.vertex.b > 0.7, "blue: no interrupt")
TestUnits.nameplate1.casting = nil
TestFire("UNIT_SPELLCAST_STOP", "nameplate1")
check(not cast:IsShown(), "cast bar hides")

-- Switched off: the game's plates come back.
host:Set("enabled", false)
check(not ours:IsShown() and stock.UnitFrame:IsShown(), "game's plates back when off")
host:Set("enabled", true)
check(ours:IsShown() and not stock.UnitFrame:IsShown(), "ours again when on")

-- A plate leaving goes back to the pool and is reused.
TestFire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
check(host.Plates:Find("nameplate1") == nil and not ours:IsShown(), "released")
TestUnits.nameplate3 = { name = "Kobold", reaction = 4, level = 5, health = 5, max = 5 }
TestNamePlate("nameplate3")
TestFire("NAME_PLATE_UNIT_ADDED", "nameplate3")
check(host.Plates:Find("nameplate3") == ours and ours.name.text == "Kobold", "pooled plate reused")
check(ours.health.fill.barColor[1] > 0.8 and ours.health.fill.barColor[2] > 0.6, "neutral is amber")
-- Neutral and friendly NPCs may give quests, so their plates sit higher
-- than a hostile mob's, clear of the ! or ? over the head; the switch
-- turns that off.
do
    local _, _, _, _, lifted = ours:GetPoint(1)
    check(lifted and lifted > 0, "quest givers get room for their mark")
    host:SetKindValue("neutralNpc", "questRoom", false)
    host.Plates:Apply(ours)
    local _, _, _, _, flat = ours:GetPoint(1)
    check(flat == 0, "room for quest marks can be turned off")
    host:SetKindValue("neutralNpc", "questRoom", true)
    check(not host:KindAppliesTo("hostileNpc", "questRoom"), "hostile mobs never get room for a quest mark")
end

-- Friendly pets are the game's own setting.
local pets = host._optionsTables["BazPlates-General"].func().args.nameplateShowFriendlyPets
check(pets and pets.get() == false, "pets setting reads the game's")
pets.set(nil, true)
check(TestCVars.nameplateShowFriendlyPets == "1", "pets setting writes the game's")

-- A corpse or a world object gets no plate: the game makes one only so it
-- can be looted or used (BazLoot's sparkles ask for these).
function UnitIsDead(u) return TestUnits[u] and TestUnits[u].dead or false end
function UnitIsGameObject(u) return TestUnits[u] and TestUnits[u].object or false end
TestUnits.nameplate4 = { name = "Goretusk", reaction = 2, level = 15, health = 0, max = 80, dead = true }
local corpse = TestNamePlate("nameplate4")
TestFire("NAME_PLATE_UNIT_ADDED", "nameplate4")
local corpsePlate = host.Plates:Find("nameplate4")
check(not (corpsePlate and corpsePlate:IsShown()), "no plate on a corpse")
check(not corpse.UnitFrame:IsShown(), "no game plate on a corpse either")
TestUnits.nameplate5 = { name = "Peacebloom", object = true, level = 1, health = 1, max = 1 }
TestNamePlate("nameplate5")
TestFire("NAME_PLATE_UNIT_ADDED", "nameplate5")
local herb = host.Plates:Find("nameplate5")
check(not (herb and herb:IsShown()), "no plate on a herb")
TestUnits.nameplate6 = { name = "Goretusk", reaction = 2, level = 15, health = 30, max = 80 }
TestNamePlate("nameplate6")
TestFire("NAME_PLATE_UNIT_ADDED", "nameplate6")
local dying = host.Plates:Find("nameplate6")
check(dying and dying:IsShown(), "live boar has a plate")
TestUnits.nameplate6.dead, TestUnits.nameplate6.health = true, 0
TestFire("UNIT_HEALTH", "nameplate6")
check(not dying:IsShown(), "plate goes when the boar dies")
UnitIsDead, UnitIsGameObject = nil, nil

-- Launcher.
host.launcher:SetMode("minimap")
check(_G.BazPlatesMinimapButton and _G.BazPlatesMinimapButton:IsShown(), "minimap button")

-- The settings preview: three made-up plates, drawn by the plate code.
local box = CreateFrame("Frame")
box:SetSize(600, host.PREVIEW_HEIGHT)
host.Preview.Draw(box, 600)
local shown = host.Preview.plates
check(#shown == 3 and shown[1]:IsShown() and shown[2]:IsShown() and shown[3]:IsShown(), "preview shows three plates")
check(shown[2]:GetScale() == 1.2 and shown[1]:GetAlpha() == 0.5, "preview follows the focus settings")
check(shown[1].cast:IsShown() and shown[1].aggro:IsShown(), "preview mob is casting and attacking you")
for _, entry in ipairs(BazPlates.settingsSpec.entries) do
    if entry.key == "preview" then check(entry.pinned and entry.type == "preview", "preview pinned on the page") end
end
host:Set("targetArrow", true)
host.Preview.Update()
check(shown[2].arrow:IsShown() and not shown[1].arrow:IsShown(), "preview arrow over its target")
host:Set("showFriendly", false)
host.Preview.Update()
check(not shown[3]:IsShown(), "preview drops the friendly plate")
host:Set("showFriendly", true)
host:Set("castBar", false)
host.Preview.Update()
check(not shown[1].cast:IsShown(), "preview cast bar off")
host:Set("castBar", true)
host:Set("targetArrow", false)

check(BazPlates.Skin and BazPlates.Skin.Theme and BazPlates.Skin.Theme.AutoFadeScrollBar, "settings pages keep their skin")
print("smoke test passed")
