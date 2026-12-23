-- Exercise the real shared nine-slice and divider helpers with Camelot art.
local widget = getmetatable(UIParent)
local setSize = widget.SetSize
function widget:SetSize(w, h)
    setSize(self, w, h)
    if self.scripts.OnSizeChanged then self.scripts.OnSizeChanged(self, w, h) end
end
function widget:SetResizeBounds(...) self.bounds = {...} end
function widget:GetResizeBounds() return unpack(self.bounds) end
function widget:SetClampRectInsets(...) self.clampInsets = {...} end
function widget:SetAtlas(name) self.atlas = name end
function widget:SetStatusBarTexture(name) self.fillTexture = name end
function widget:SetStatusBarDesaturated(value) self.desaturated = value end
function widget:SetTextColor(...) self.textColor = {...} end
function widget:SetSmoothScaling(enabled) self.smooth = enabled end
function widget:SetDesaturated(value) self.desaturated = value end
function widget:SetVertexColor(...) self.tint = {...} end
function widget:GetAtlas() return self.atlas end
function widget:SetTexCoord(...) self.coords = {...} end
function widget:GetTexCoord() return unpack(self.coords) end
function widget:RegisterUnitEvent(event, unit)
    assert(unit == self.unit and (unit == "player" or unit == "target" or unit:match("^party[1-4]$") or unit:match("^raid%d+$")))
    self:RegisterEvent(event)
end
function widget:ClearModel()
    self.unit, self.boundScale = nil, nil
end
function widget:SetUnit(unit)
    if self.unit ~= unit then
        self.boundScale = self.parent:GetScale()
        self.boundHeight = self.h
    end
    self.unit = unit
end
function SetPortraitTexture(texture, unit, unmasked)
    assert(unmasked)
    texture.portraitUnit = unit
    texture.refreshes = (texture.refreshes or 0) + 1
end
function widget:SetPortraitZoom(zoom) self.zoom = zoom end
function widget:SetFacing(angle) self.facing = angle end
function widget:SetViewTranslation(x,y) self.viewX, self.viewY = x,y end
function widget:SetAttribute(key, value)
    self[key] = value
    if self.scripts.OnAttributeChanged then self.scripts.OnAttributeChanged(self, key, value) end
end
function widget:GetAttribute(key) return self[key] end
function widget:SetTimerDuration(duration, _, direction)
    self.duration, self.direction = duration, direction
end
local lines = {}
local create = widget.CreateTexture
function widget:CreateTexture(name, layer, ...)
    local texture = create(self, name, layer, ...)
    if layer == "ARTWORK" and self.layout then table.insert(lines, texture) end
    return texture
end
NineSliceUtil = {}
function NineSliceUtil.ApplyLayoutByName(game, name)
    assert(name == "ButtonFrameTemplateNoPortrait")
    game.layout = name
    for _, key in ipairs({"TopEdge","BottomEdge","TopLeftCorner","TopRightCorner","BottomLeftCorner","BottomRightCorner"}) do
        local t = rawget(game, key) or game:CreateTexture()
        game[key] = t
        t:SetAtlas(key)
        local top, bottom = 0, 1
        if key == "TopEdge" then top, bottom = 203/512, 393/512 end
        if key:find("Corner") then
            if key:find("Bottom") then t:SetPoint("BOTTOMLEFT", game, "BOTTOMLEFT", -8, -3) end
            -- The game's window corners include a long section of vertical trim.
            t:SetHeight(96)
            top, bottom = .25, .75
        end
        t:SetTexCoord(0, top, 0, bottom, 1, top, 1, bottom)
    end
end

local host = BazPlates
local sidebar = {}
function Mixin(object, ...)
    for _, mixin in ipairs({...}) do
        for key, value in pairs(mixin) do object[key] = value end
    end
    return object
end
function Settings.RegisterCanvasLayoutCategory()
    return { SetName = function() end, SetShouldSortAlphabetically = function() end,
        GetSubcategories = function() return sidebar end }
end
function Settings.RegisterCanvasLayoutSubcategory(_, canvas, name)
    local category = { canvas = canvas, GetName = function() return name end,
        GetID = function() return name end, SetName = function() end }
    table.insert(sidebar, category)
    return category
end
PlayerFrame = CreateFrame("Button", "PlayerFrame", UIParent)
TargetFrame = CreateFrame("Button", "TargetFrame", UIParent)
function widget:SetReverseFill(mirror) self.reverse = mirror end
local watched
local function UpdateWatch()
    if not watched then return end
    local visible = UnitExists(watched.unit)
    if visible ~= watched:IsShown() then
        watched:SetShown(visible)
        watched.scripts[visible and "OnShow" or "OnHide"](watched)
    end
end
function RegisterUnitWatch(button)
    assert(not InCombatLockdown() and button.unit == "target")
    watched = button
    UpdateWatch()
end
function UnregisterUnitWatch(button)
    assert(not InCombatLockdown() and button == watched)
    watched = nil
end
PartyFrame = CreateFrame("Frame", "PartyFrame", UIParent)
CompactPartyFrame = CreateFrame("Frame", "CompactPartyFrame", UIParent)
CompactRaidFrameContainer = CreateFrame("Frame", "CompactRaidFrameContainer", UIParent)
local raidGate
local drivers = {}
local function PartyRoster(raid)
    for button in pairs(drivers) do
        local show = not raid and UnitExists(button.unit)
        if show ~= button:IsShown() then
            button:SetShown(show)
            button.scripts[show and "OnShow" or "OnHide"](button)
        end
    end
    TestFire("GROUP_ROSTER_UPDATE")
end
local resting, visibility = true, nil
function IsResting() return resting end
function RegisterStateDriver(button, state, value)
    if value == "[group:raid] hide; show" then
        assert(not TestCombat and state == "visibility")
        raidGate = button
        return
    end
    if button ~= PlayerFrame then
        assert(not TestCombat and state == "visibility")
        assert(value == "[group:raid] hide; [@" .. button.unit .. ",exists] show; hide")
        drivers[button] = true
        button:SetShown(UnitExists(button.unit))
        return
    end
    assert(not InCombatLockdown() and button == PlayerFrame and state == "visibility")
    visibility = value
    button:SetShown(value == "show")
end
function UnregisterStateDriver(button, state)
    if button == raidGate then raidGate = nil; return end
    if drivers[button] then
        assert(not TestCombat and state == "visibility")
        drivers[button] = nil
        return
    end
    assert(not InCombatLockdown() and button == PlayerFrame and state == "visibility")
    visibility = nil
end
TestUnits.player = { health = 400, max = 500, level = 21 }
local token, power = "MANA", 240
PowerBarColor = { MANA = { atlasElementName="Mana" }, RAGE = { atlasElementName="Rage" },
    CUSTOM = { r=.25, g=.5, b=.75 } }
function UnitPowerType() return 0, token end
function UnitPower() return power end
function UnitPowerMax() return 300 end
Enum = { StatusBarInterpolation = { Immediate = 0 }, StatusBarTimerDirection = { RemainingTime = 1 } }
BazPlatesDB = { playerPosition = {"TOPLEFT", "BOTTOMLEFT", 80, 400, 1}, playerTextSize = 11 }
TestFire("PLAYER_LOGIN")
assert(host:Get("targetUnitTextSize") == 11)
local start = host:Get("targetUnitPosition")
assert(start[1] == "TOPRIGHT" and start[2] == "BOTTOMRIGHT" and start[3] == -80 and start[4] == 400)
local f = BazPlatesPlayerFrame
assert(not PlayerFrame:IsShown() and visibility == "hide")
assert(f.rest:IsShown() and f.restLoop:IsPlaying())
local function CheckRestPosition()
    local point, relative, corner, x, y = f.rest:GetPoint()
    assert(point == "CENTER" and relative == f.portrait and corner == "TOPRIGHT")
    assert(x == -2 and y == 7 and f.rest.w == 30 and f.rest.h == 30)
    assert(f.clampInsets[3] == 18)
end
CheckRestPosition()
resting = false
TestFire("PLAYER_UPDATE_RESTING")
assert(not f.rest:IsShown() and not f.restLoop:IsPlaying())
assert(f.badge.number.text == "21" and f.badge.ring.atlas == "UI-HUD-UnitFrame-SmallCircle-c60")
assert(f.badge.w == 39 and f.badge.h == 39 and table.concat(f.badge.number.textColor) == "111")
local _, _, center, xOffset, yOffset = f.badge.number:GetPoint()
assert(center == "CENTER" and xOffset == .5 and yOffset == -.5)
local anchor, owner, corner, dx, dy = f.badge:GetPoint()
assert(anchor == "CENTER" and owner == f and corner == "BOTTOMLEFT" and dx == 12 and dy == 10)
assert(f.clampInsets[1] == -7.5 and f.clampInsets[4] == -9.5)
TestFire("PLAYER_LEVEL_UP", 22)
assert(f.badge.number.text == "22")
TestFire("PLAYER_LEVEL_CHANGED", 22, 23, true)
assert(f.badge.number.text == "23")
assert(f:IsShown() and f.unit == "player" and f.type1 == "target" and f.type2 == "togglemenu")
assert(f.bazGame.bazTitleBar == false and f.bazGame.TopEdge.atlas == "BottomEdge")
assert(f.portrait.kind == "PlayerModel" and f.portrait.unit == "player" and f.portrait.zoom == 1)
f.portrait.zoom = 0
f.portrait.scripts.OnModelLoaded(f.portrait)
assert(f.portrait.zoom == 1)
local function CheckRows()
    local function near(a,b) return math.abs(a-b) < .001 end
    assert(near(f.health.h * 26/40, f.health.row.h))
    assert(near(f.power.h * 16/20, f.power.row.h))
    assert(near(f.health.row.h + f.power.row.h + f.cast.h, f.portrait.h))
    local scale = f.grip:GetScale()
    assert(scale > 0 and 21 * scale <= f.cast.h - 4 + .001)
    assert(near(f.grip.points[1][5] * scale, 5))
end
CheckRows()
assert(f.portrait.w == f.portrait.h and f.portrait.h == 2 * f.health.row.h)
assert(f.health.row.h == 2 * f.power.row.h and f.cast.h == f.power.row.h)
local prefix = "UI-HUD-UnitFrame-Player-PortraitOn-Bar-"
assert(f.health.fillTexture == prefix.."Health-c60" and not f.health.desaturated)
assert(f.power.fillTexture == prefix.."Mana-c60" and not f.power.desaturated)
local plate = host.CreateBar(UIParent)
assert(plate.fill.fillTexture == f.health.fillTexture and plate.fill.desaturated)
local progress = host.BazSkin.CreateProgressBar(UIParent, 110)
progress:SetProgress(.5, "Half", .25, {r=.3, g=.6, b=.9})
assert(progress.earned.atlas == f.health.fillTexture and progress.earned.desaturated)
assert(progress.rested.desaturated and progress.earned.w == 50 and progress.rested.w == 25)
assert(progress.earned.tint[1] == .3 and progress.earned.tint[3] == .9)
assert(#lines == 14 and lines[3].atlas == "common-framedivider")
for i, bar in ipairs({f.power, f.cast}) do
    local rail = lines[i]
    assert(rail.atlas == "TopEdge" and rail.h == 8)
    assert(rail.coords[3] == 274/512 and rail.coords[4] == 290/512)
    assert(rail.points[1][2] == bar.row and rail.points[1][3] == "TOPLEFT")
    assert(rail.points[2][2] == bar.row and rail.points[2][3] == "TOPRIGHT")
end
assert(lines[3].points[1][2] == f.portrait and lines[3].points[1][3] == "TOPRIGHT")
assert(f.health.label.text == "400 / 500" and f.power.label.text == "240 / 300")
assert(not f.health.label:IsShown() and not f.power.label:IsShown())
for _, bar in ipairs({f.health, f.power, f.cast}) do
    assert(bar.label.smooth == false and bar.label.points[1][2] == bar.row)
end
power = 270
TestFire("UNIT_POWER_UPDATE", "player")
assert(not f.power.label:IsShown())
f.scripts.OnEnter(f)
assert(f.health.label:IsShown())
assert(f.power.label:IsShown() and f.power.label.text == "270 / 300")
f.scripts.OnLeave(f)
assert(not f.power.label:IsShown() and not f.health.label:IsShown())
token = "CUSTOM"
TestFire("UNIT_DISPLAYPOWER", "player")
assert(f.power.desaturated and f.power.barColor[1] == .25)
TestUnits.player.health, token, power = 150, "RAGE", 23
TestFire("UNIT_HEALTH", "player")
TestFire("UNIT_DISPLAYPOWER", "player")
assert(f.health.value == 150 and f.power.value == 23 and f.power.barColor[1] == 1)
assert(f.power.fillTexture == prefix.."Rage-c60" and not f.power.desaturated)
assert(table.concat(f.power.barColor) == "111")
assert(not f.cast:IsShown())
TestUnits.player.casting = { name = "Fireball" }
TestFire("UNIT_SPELLCAST_START", "player")
TestAdvance(.2)
assert(f.cast:IsShown() and f.cast.label.text == "Fireball" and f.cast.value > 0)
assert(f.cast.fillTexture == "ui-castingbar-filling-standard-c60")
TestUnits.player.casting = nil
TestFire("UNIT_SPELLCAST_INTERRUPTED", "player")
assert(not f.cast:IsShown() and not f.cast.scripts.OnUpdate)
local channel = {}
function UnitChannelInfo() if channel then return "Blizzard", nil, nil, 0, 5000 end end
function UnitChannelDuration() return channel end
TestFire("UNIT_SPELLCAST_CHANNEL_START", "player")
assert(f.cast:IsShown() and f.cast.duration == channel and f.cast.direction == 1)
assert(f.cast.fillTexture == "ui-castingbar-filling-channel-c60")
channel = nil
TestFire("UNIT_SPELLCAST_CHANNEL_STOP", "player")
assert(not f.cast:IsShown())

local pages = host._optionsTables
assert(sidebar[1]:GetName() == "Unit Frames" and sidebar[2]:GetName() == "User Manual")
local opened
function Settings.OpenToCategory(id) opened = id end
host:Command("player")
assert(opened == "Unit Frames" and sidebar[1].canvas.pendingKey == "BazPlates-Player")
assert(pages["BazPlates-Frames"].displayName == "Unit Frames" and not pages["BazPlates-Frames"].parent)
assert(pages["BazPlates-Player"].parent == "BazPlates-Frames" and pages["BazPlates-Player"].order == 1)
assert(pages["BazPlates-Target"].parent == "BazPlates-Frames" and pages["BazPlates-Target"].order == 2)
local options = pages["BazPlates-Player"].func().args
options.playerHealthHover.set(nil, false)
assert(f.health.label:IsShown() and not f.power.label:IsShown())
options.playerHealthHover.set(nil, true)
assert(not f.health.label:IsShown())
options.playerHealthText.set(nil, "off")
f.scripts.OnEnter(f)
assert(not f.health.label:IsShown() and f.power.label:IsShown())
options.playerHealthText.set(nil, "both")
options.playerPowerHover.set(nil, false)
f.scripts.OnLeave(f)
assert(f.power.label:IsShown())
options.playerPowerHover.set(nil, true)
assert(not f.power.label:IsShown())
options.playerHealthWeight.set(nil, 1)
options.playerPowerWeight.set(nil, 2)
options.playerCastWeight.set(nil, 3)
assert(f.health.row.h == 16 and f.power.row.h == 32 and f.cast.h == 48)
CheckRows()
options.resetPlayerProportions.func()
assert(f.health.row.h == 48 and f.power.row.h == 24 and f.cast.h == 24)
options.playerHideDefault.set(nil, false)
assert(PlayerFrame:IsShown() and not visibility)
PlayerFrame:Hide()
options.playerHideDefault.set(nil, true)
options.playerHideDefault.set(nil, false)
assert(not PlayerFrame:IsShown() and not visibility)
PlayerFrame:Show()
options.playerHideDefault.set(nil, true)
assert(not PlayerFrame:IsShown() and visibility == "hide")
options.playerBadge.set(nil, "Fine")
assert(f.badge.ring.texture:match("LevelFine.tga$"))
options.playerBadge.set(nil, "off")
assert(not f.badge:IsShown())
assert(f.clampInsets[1] == 0 and f.clampInsets[4] == 0)
options.playerBadge.set(nil, "Rivets")
assert(f.badge:IsShown() and f.badge.ring.texture:match("LevelRivets.tga$"))
resting = true
TestFire("PLAYER_UPDATE_RESTING")
assert(f.restLoop:IsPlaying())
options.playerResting.set(nil, false)
assert(not f.restLoop:IsPlaying() and f.clampInsets[3] == 0)
options.playerResting.set(nil, true)
assert(options.playerWidth and options.playerHeight and options.playerLocked)
assert(options.playerFont.get() == "baz")
local face = assert(host:FontPath("baz"))
for _, bar in ipairs({f.health, f.power, f.cast}) do assert(bar.label:GetFont() == face) end
options.playerFont.set(nil, "game")
assert(f.health.label:GetFont() == STANDARD_TEXT_FONT)
options.playerFont.set(nil, "baz")
assert(f.cast.label:GetFont() == face)
assert(not host._optionsTables["BazPlates-General"].func().args.playerFrame)
options.playerHealthText.set(nil, "current")
options.playerPowerText.set(nil, "off")
f.scripts.OnEnter(f)
assert(not f.power.label:IsShown())
assert(f.health.label.text == "150" and f.power.label.text == "")
options.playerSpellName.set(nil, false)
assert(not f.cast.label:IsShown())
local grip = f.grip
assert(grip:IsShown() and grip.points[1][1] == "BOTTOMRIGHT")
assert(grip:GetScale() == .65)
local x, y = 0, 0
function GetCursorPosition() return x, y end
grip.scripts.OnMouseDown(grip, "LeftButton")
x = 55
grip.scripts.OnUpdate(grip)
assert(f.w == 291 and f.h == 104 and f.portrait.w == 96)
y = -15
grip.scripts.OnUpdate(grip)
assert(f.w == 291 and f.h == 119 and f.portrait.w == 111 and f.health.row.h == 55.5)
grip.scripts.OnMouseUp(grip, "LeftButton")
assert(options.playerWidth.get() == 291 and options.playerHeight.get() == 119)
assert(host:Get("playerPosition")[1] == "TOPLEFT")
host:Command("lock")
assert(not grip:IsShown() and not f.sizing)
f.scripts.OnDragStart(f)
grip.scripts.OnMouseDown(grip, "LeftButton")
assert(not f.moving and not f.sizing and f.w == 291 and f.h == 119)
host:Command("unlock")
assert(grip:IsShown())
grip.scripts.OnMouseDown(grip, "LeftButton")
x, y = 1500, 900
grip.scripts.OnMouseUp(grip, "LeftButton")
assert(f.w == options.playerWidth.max and f.h == options.playerHeight.min)
local function CheckCorners()
    for _, side in ipairs({"Left", "Right"}) do
        local upper = f.bazGame["Top" .. side .. "Corner"]
        local lower = f.bazGame["Bottom" .. side .. "Corner"]
        assert(upper:GetHeight() + lower:GetHeight() < f.h, "vertical trim overlaps at height " .. f.h)
        assert(upper.coords[2] == .75 - 3/192 and lower.coords[4] == .75, "shadow crop")
        assert(upper:GetHeight() == lower:GetHeight() - 3, "stretched top bevel")
        assert(upper.coords[4] == lower.coords[2], "corners should mirror")
        assert((.75 - lower.coords[2]) * 192 == lower:GetHeight(), "stretched corner")
    end
end
CheckCorners()
options.playerHealthWeight.set(nil, 4)
options.playerPowerWeight.set(nil, 4)
CheckRows()
options.resetPlayerProportions.func()
for height = options.playerHeight.min, options.playerHeight.max, options.playerHeight.step do
    options.playerHeight.set(nil, height)
    CheckRows()
    CheckCorners()
    CheckRestPosition()
end
options.resetPlayerSize.func()
options.resetPlayerPosition.func()
assert(f.w == 236 and f.h == 104 and not host:Get("playerPosition"))
f.scripts.OnDragStart(f)
assert(f.moving)
f:ClearAllPoints()
f:SetPoint("CENTER", UIParent, "CENTER", 16, 50)
f.scripts.OnDragStop(f)
assert(host:Get("playerPosition")[3] == 16)
TestCombat = true
TestFire("PLAYER_REGEN_DISABLED")
assert(not f.restLoop:IsPlaying())
assert(not grip:IsShown())
f.scripts.OnDragStart(f)
assert(not f.moving)
host:Set("playerFrame", false)
assert(f:IsShown() and not PlayerFrame:IsShown())
TestCombat = false
TestFire("PLAYER_REGEN_ENABLED")
assert(not f:IsShown() and PlayerFrame:IsShown() and not visibility and not f.restLoop:IsPlaying())
TestUnits.player.health = 475
host:Set("playerFrame", true)
assert(not PlayerFrame:IsShown() and f.restLoop:IsPlaying())
assert(f:IsShown() and f.health.value == 475 and f.points[1][5] == 50)
print("player frame, native visibility, rest, level, tabs, dividers, resources, casts, movement and resize passed")

local t = BazPlatesTargetFrame
local target = pages["BazPlates-Target"].func().args
assert(watched == t and not t:IsShown() and not TargetFrame:IsVisible())
assert(t.unit == "target" and t.type2 == "togglemenu" and not t.rest)
assert(t.mirrored and not f.mirrored and t.portrait.points[1][1] == "TOPRIGHT")
assert(t.badge.points[1][3] == "BOTTOMRIGHT" and t.badge.points[1][4] == -12)
assert(t.health.reverse and t.power.reverse and t.cast.reverse and t.grip.fromLeft)
assert(t.grip.points[1][1] == "BOTTOMLEFT" and t.divider.points[1][3] == "TOPLEFT")
assert(t.health.row.h == 48 and t.power.row.h == 24 and t.cast.row.h == 24)
local function SelectTarget(data)
    TestUnits.target = data
    UpdateWatch()
    TestFire("PLAYER_TARGET_CHANGED")
end
SelectTarget({ health=42, max=80, level=18, casting={name="Heal"} })
assert(t:IsShown() and t.portrait.unit == "target" and t.badge.number.text == "18")
assert(t.portrait.facing == math.rad(-55) and f.portrait.facing == 0)
local wheel
local enableWheel = widget.EnableMouseWheel
function widget:EnableMouseWheel(enabled)
    if enabled then wheel = self end
end
host:Command("rotate player")
assert(wheel.parent == f and wheel.label.text == "0°")
wheel.scripts.OnMouseWheel(wheel, -1)
assert(wheel.label.text == "-1°" and f.portrait.facing == math.rad(-1))
host:Command("rotate player")
assert(not wheel:IsShown() and options.playerRotation.get() == -1)
options.playerRotation.set(nil, 0)
host:Command("rotate")
widget.EnableMouseWheel = enableWheel
assert(wheel:IsShown() and wheel.label.text == "-55°")
wheel.scripts.OnMouseWheel(wheel, 1)
assert(wheel.label.text == "-54°" and t.portrait.facing == math.rad(-54))
assert(target.targetUnitRotation.get() == -54 and target.targetUnitRotation.live)
target.targetUnitRotation.set(nil, -180)
wheel.scripts.OnMouseWheel(wheel, -1)
assert(wheel.label.text == "-180°" and f.portrait.facing == 0)
host:Command("rotate")
assert(not wheel:IsShown() and target.targetUnitRotation.get() == -180)
target.targetUnitRotation.set(nil, -55)
assert(t.portrait.viewX == t.portrait.w * .38 and f.portrait.viewX == 0)
t.portrait.viewX = 0
t.portrait.facing = 0
t.portrait.scripts.OnModelLoaded(t.portrait)
assert(t.portrait.facing == math.rad(-55))
assert(t.portrait.viewX == t.portrait.w * .38 and t.portrait.viewY == 0)
target.targetUnitHeight.set(nil, 68)
assert(t.portrait.viewX == 60 * .38)
target.targetUnitHeight.set(nil, 104)
assert(t.health.value == 42 and f.health.value == 475 and t.cast.label.text == "Heal")
assert(not t.health.label:IsShown() and not t.power.label:IsShown())
t.scripts.OnEnter(t)
assert(t.health.label:IsShown() and t.power.label:IsShown())
t.scripts.OnLeave(t)
assert(not t.health.label:IsShown() and not t.power.label:IsShown())
local width = f.w
t.grip.scripts.OnMouseDown(t.grip, "LeftButton")
x = x - 20
t.grip.scripts.OnMouseUp(t.grip, "LeftButton")
assert(t.w == 256 and f.w == width and host:Get("targetUnitPosition")[1] == "TOPRIGHT")
target.targetUnitMirrored.set(nil, false)
assert(t.portrait.facing == 0)
assert(t.portrait.viewX == 0)
assert(not t.health.reverse and t.badge.points[1][3] == "BOTTOMLEFT" and not t.grip.fromLeft)
target.targetUnitMirrored.set(nil, true)
assert(t.portrait.facing == math.rad(-55))
options.playerMirrored.set(nil, true)
assert(f.portrait.facing == t.portrait.facing)
options.playerMirrored.set(nil, false)
assert(f.portrait.facing == 0)
TestCombat = true
TestFire("PLAYER_REGEN_DISABLED")
SelectTarget({ health=500, max=600, level=-1 })
assert(t.health.value == 500 and not t.cast:IsShown() and t.badge.number.text == "??")
SelectTarget(nil)
assert(not t:IsShown() and not t.cast.scripts.OnUpdate)
SelectTarget({ health=100, max=200, level=20 })
assert(t:IsShown() and not t.grip:IsShown() and t.health.value == 100)
target.targetUnitFrame.set(nil, false)
assert(t:IsShown())
TestCombat = false
TestFire("PLAYER_REGEN_ENABLED")
assert(not watched and not t:IsShown() and TargetFrame:GetParent() == UIParent)
target.targetUnitFrame.set(nil, true)
assert(t:IsShown() and t.grip:IsShown() and not TargetFrame:IsVisible())
target.targetUnitHideDefault.set(nil, false)
assert(TargetFrame:IsVisible() and not PlayerFrame:IsShown())
print("target swap, combat visibility, native restoration, mirrored layout, hover and resize passed")

TestUnits.player.player, TestUnits.player.class = true, "MAGE"
options.playerPortrait2D.set(nil, true)
assert(f.flatPortrait:IsShown() and not f.portrait:IsShown() and f.flatPortrait.portraitUnit == "player")
assert(options.playerRotation.disabled() and not t.flatPortrait:IsShown())
options.playerClassColor.set(nil, true)
assert(f.health.desaturated and f.health.barColor[1] == .25 and not f.power.desaturated)
target.targetUnitPortrait2D.set(nil, true)
target.targetUnitClassColor.set(nil, true)
SelectTarget({ player=true, class="MAGE", health=100, max=160, level=20 })
assert(t.flatPortrait.portraitUnit == "target" and t.health.desaturated)
local refreshes = t.flatPortrait.refreshes
SelectTarget({ class="MAGE", health=80, max=90, level=18 })
assert(t.flatPortrait.refreshes > refreshes and not t.health.desaturated and t.health.barColor[1] == 1)
options.playerClassColor.set(nil, false)
options.playerPortrait2D.set(nil, false)
target.targetUnitPortrait2D.set(nil, false)
assert(not f.health.desaturated and f.portrait:IsShown() and not f.flatPortrait:IsShown())
assert(f.portrait.unit == "player" and t.portrait.unit == "target" and t.portrait.facing == math.rad(-55))
local party = pages["BazPlates-Party"].func().args
host:Command("party")
assert(sidebar[1].canvas.pendingKey == "BazPlates-Party")
assert(not party.partyUnitCastWeight and not party.partyUnitSpellName and not party.partyUnitResting)
assert(not PartyFrame:IsVisible() and not CompactPartyFrame:IsVisible())
local grouped = false
function IsInGroup() return grouped end
local first = BazPlatesParty1Frame
assert(not party.partyTest.get() and not BazPlatesPartyTest1Frame)
host:Command("party test")
local preview = BazPlatesPartyTest1Frame
assert(party.partyTest.get() and not BazPlatesDB.partyTest)
for i = 1, 4 do
    local button = _G["BazPlatesPartyTest" .. i .. "Frame"]
    assert(button:IsShown() and not drivers[button] and not button.type1 and not button.unit)
    assert(button.portrait.unit == "player" and button.memberName:IsShown() and not button.cast)
    assert(button.grip:IsShown() == (i == 1))
end
-- The camera must be rebound after a live scale change, without a reload.
local function CheckViewport(button, scale)
    local model = button.portrait
    local function near(a, b) assert(math.abs(a - b) < .001) end
    near(button:GetScale(), scale)
    if button:IsShown() then
        near(model.boundScale, scale)
        near(model.boundHeight, button.h - 8)
    end
    near(model.w, button.h - 8)
    near(model.h, model.w)
    local _, _, _, x, y = model:GetPoint()
    near(x, button.mirrored and -4 or 4)
    near(y, -4)
    near(model.viewX, button.mirrored and model.w * .38 or 0)
    near(model.viewY, 0)
end
for _, scale in ipairs({1, .95, .90, .85, .6, 1.6, 1}) do
    party.partyUnitScale.set(nil, scale)
    for i = 1, 4 do
        CheckViewport(_G["BazPlatesPartyTest" .. i .. "Frame"], scale)
        CheckViewport(_G["BazPlatesParty" .. i .. "Frame"], scale)
    end
    target.targetUnitScale.set(nil, scale)
    options.playerScale.set(nil, scale)
    CheckViewport(t, scale)
    CheckViewport(f, scale)
end
print("portrait scale, inset and mirrored camera geometry passed")
party.partyUnitPortrait2D.set(nil, true)
party.partyUnitClassColor.set(nil, true)
assert(preview.flatPortrait.portraitUnit == "player" and not preview.portrait:IsShown())
assert(BazPlatesPartyTest2Frame.health.desaturated and not preview.health.desaturated)
party.partyUnitPortrait2D.set(nil, false)
assert(preview.portrait:IsShown() and preview.portrait.unit == "player")
assert(preview.health.value == 940 and preview.power.value == 38)
preview.scripts.OnEnter(preview)
assert(preview.health.label:IsShown() and not preview.memberName:IsShown())
preview.scripts.OnLeave(preview)
preview.grip.scripts.OnMouseDown(preview.grip, "LeftButton")
x, y = x + 12, y - 6
preview.grip.scripts.OnMouseUp(preview.grip, "LeftButton")
assert(preview.w == 248 and first.w == preview.w and first.h == preview.h and not first:IsShown())
assert(party.partyUnitGap.get() == 14)
for _, gap in ipairs({0, 48, 8}) do
    party.partyUnitGap.set(nil, gap)
    for _, prefix in ipairs({"BazPlatesPartyTest", "BazPlatesParty"}) do
        local top = _G[prefix .. "1Frame"]
        assert(top.clampInsets[4] == -9.5 - 3 * (top.h + gap))
        for i = 2, 4 do
            local _, previous, corner, _, offset = _G[prefix .. i .. "Frame"]:GetPoint()
            assert(previous == _G[prefix .. (i-1) .. "Frame"] and corner == "BOTTOMLEFT" and offset == -gap)
        end
    end
end
party.resetPartySize.func()
assert(party.partyUnitGap.get() == 14 and BazPlatesPartyTest2Frame.points[1][5] == -14)
assert(preview.w == 236 and first.w == 236)
party.partyTest.set(nil, false)
assert(not preview:IsShown() and not party.partyTest.get() and drivers[first])
party.partyTest.set(nil, true)
TestCombat = true
TestFire("PLAYER_REGEN_DISABLED")
assert(not preview:IsShown() and not party.partyTest.get())
TestCombat = false
TestFire("PLAYER_REGEN_ENABLED")
host:Command("party test")
assert(preview:IsShown())
grouped = true
TestFire("GROUP_ROSTER_UPDATE")
assert(not preview:IsShown() and not party.partyTest.get() and party.partyTest.disabled())
print("solo party test, shared resize, settings, combat and group transitions passed")
for i = 1, 4 do
    local member = _G["BazPlatesParty" .. i .. "Frame"]
    assert(member.unit == "party" .. i and not member:IsShown() and drivers[member])
    assert(not member.cast and not member.rest and not member.events.UNIT_SPELLCAST_START)
    assert(member.type1 == "target" and member.type2 == "togglemenu")
    assert(member.health.row.h == member.power.row.h * 2)
    assert(member.health.row.h + member.power.row.h == member.portrait.h)
    if i > 1 then
        assert(member.points[1][2] == _G["BazPlatesParty" .. (i-1) .. "Frame"])
        assert(not member.grip:IsShown())
    end
    TestUnits[member.unit] = {name="Friend"..i, level=20+i, health=80+i, max=100}
end
PartyRoster()
party.partyUnitScale.set(nil, .85)
for i = 1, 4 do CheckViewport(_G["BazPlatesParty" .. i .. "Frame"], .85) end
party.partyUnitScale.set(nil, 1)
TestUnits.party1.player, TestUnits.party1.class = true, "MAGE"
party.partyUnitPortrait2D.set(nil, true)
assert(first.flatPortrait.portraitUnit == "party1" and first.health.desaturated)
assert(BazPlatesParty4Frame.flatPortrait.portraitUnit == "party4")
party.partyUnitPortrait2D.set(nil, false)
assert(first.portrait.unit == "party1")
assert(first.memberName.text == "Friend1" and first.memberName:IsShown())
assert(BazPlatesParty4Frame.health.value == 84 and BazPlatesParty4Frame.badge.number.text == "24")
first.scripts.OnEnter(first)
assert(not first.memberName:IsShown() and first.health.label:IsShown() and first.power.label:IsShown())
first.scripts.OnLeave(first)
assert(first.memberName:IsShown() and not first.power.label:IsShown())
first.grip.scripts.OnMouseDown(first.grip, "LeftButton")
x, y = x + 18, y - 7
first.grip.scripts.OnUpdate(first.grip)
assert(first.w == 254 and first.h == 83 and BazPlatesParty4Frame.w == 254 and BazPlatesParty4Frame.h == 83)
first.grip.scripts.OnMouseUp(first.grip, "LeftButton")
assert(host:Get("partyUnitWidth") == 254 and host:Get("partyUnitHeight") == 83)
assert(first.clampInsets[4] == -9.5 - 3 * (83 + 14))
party.partyUnitHeight.set(nil, 80)
party.partyUnitMirrored.set(nil, true)
assert(first.health.row.h == 48 and BazPlatesParty3Frame.power.row.h == 24)
assert(first.health.reverse and BazPlatesParty4Frame.grip.fromLeft)
host:Command("lock")
assert(not first.grip:IsShown())
host:Command("unlock")
assert(first.grip:IsShown() and not BazPlatesParty2Frame.grip:IsShown())
TestCombat = true
TestFire("PLAYER_REGEN_DISABLED")
TestUnits.party4 = nil
TestUnits.party1 = {name="New", level=41, health=90, max=100}
PartyRoster()
assert(not BazPlatesParty4Frame:IsShown() and first.memberName.text == "New" and first.health.value == 90)
PartyRoster(true)
assert(not first:IsShown())
PartyRoster()
assert(first:IsShown() and not first.grip:IsShown())
party.partyUnitFrame.set(nil, false)
assert(first:IsShown())
TestCombat = false
TestFire("PLAYER_REGEN_ENABLED")
assert(not first:IsShown() and not next(drivers) and PartyFrame:IsVisible() and CompactPartyFrame:IsVisible())
party.partyUnitFrame.set(nil, true)
assert(first:IsShown() and not BazPlatesParty4Frame:IsShown() and not PartyFrame:IsVisible())
print("party roster, raid visibility, two-bar layout, names, hover, locking and native restoration passed")

-- Raid headers own unit assignments. Sample frames use the same sizes but
-- ordinary buttons, so test mode never changes a secure click target.
grouped = false
local raid = pages["BazPlates-Raid"].func().args
host:Command("raid")
assert(sidebar[1].canvas.pendingKey == "BazPlates-Raid")
local grid = BazPlatesRaidGrid
assert(grid and #grid.groups == 8 and raidGate and CompactRaidFrameContainer.parent == raidGate)
for i, header in ipairs(grid.groups) do
    assert(header.groupFilter == tostring(i) and header.title.text == "Group " .. i)
    assert(#header.members == 5 and header.child1 == header.members[1])
    for _, member in ipairs(header.members) do
        assert(member.type1 == "target" and member.type2 == "togglemenu")
        assert(member.health and not member.portrait and not member.power and not member.cast)
    end
end
host:Command("raid test")
local sampleGrid = BazPlatesRaidTestGrid
assert(raid.raidTest.get() and sampleGrid:IsShown() and not host.partyTesting)
assert(not raid.raidUnitPortrait2D)
raid.raidUnitClassColor.set(nil, true)
assert(sampleGrid.groups[1].members[2].health.desaturated)
assert(sampleGrid.groups[8].members[5].health.label.text == "Member 40")
raid.raidUnitGap.set(nil, 6)
raid.raidUnitGroupGap.set(nil, 17)
for mode, columns in pairs({balanced=4, tall=2, wide=8, rows=1}) do
    raid.raidUnitLayout.set(nil, mode)
    local heading = 19
    local blockW = mode == "rows" and 5*108 + 4*6 or 108
    local blockH = heading + (mode == "rows" and 30 or 5*30 + 4*6)
    for i, group in ipairs(sampleGrid.groups) do
        local _, _, _, gx, gy = group:GetPoint()
        assert(gx == ((i-1) % columns) * (blockW + 17))
        assert(gy == -heading - math.floor((i-1)/columns)*(blockH+17))
        local _, _, _, mx, my = group.members[2]:GetPoint()
        assert(mx == (mode == "rows" and 114 or 0) and my == (mode == "rows" and 0 or -36))
        assert(grid.groups[i].xOffset == (mode == "rows" and 6 or 0))
        assert(grid.groups[i].yOffset == (mode == "rows" and 0 or -6))
    end
end
grouped = true
TestFire("GROUP_ROSTER_UPDATE")
assert(not raid.raidTest.get() and not sampleGrid:IsShown())
local slot = grid.groups[3].members[1]
TestUnits.raid2 = {name="Priest",health=599,max=700,player=true,class="MAGE"}
TestUnits.raid1 = {name="Warrior",health=900,max=1000}
slot:SetAttribute("unit", "raid2")
assert(slot.health.desaturated and slot.health.barColor[1] == .25)
assert(slot.health.value == 599 and slot.health.label.text == "Priest")
slot.scripts.OnEnter(slot)
assert(slot.health.label.text == "599 / 700")
slot.scripts.OnLeave(slot)
TestCombat = true
slot:SetAttribute("unit", "raid1")
assert(not slot.health.desaturated)
assert(slot.health.label.text == "Warrior" and slot.health.value == 900)
raid.raidUnitFrame.set(nil, false)
assert(grid:IsShown() and raidGate)
TestCombat = false
TestFire("PLAYER_REGEN_ENABLED")
assert(not grid:IsShown() and not raidGate and CompactRaidFrameContainer.parent == UIParent)
raid.raidUnitFrame.set(nil, true)
assert(grid:IsShown() and raidGate)
print("raid health, subgroup headers, four presets, gaps, test mode, combat and native restoration passed")
