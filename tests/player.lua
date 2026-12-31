-- Exercise the real shared nine-slice and divider helpers with Camelot art.
local widget = getmetatable(UIParent)
function widget:SetBlendMode(mode) self.blend = mode end
local shiftHeld = false
function IsShiftKeyDown() return shiftHeld end
function widget:SetMovable(value) self.movable = value end
function widget:StartMoving() assert(self.movable) end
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
    if self.unit=="pet" or self.unit=="targettarget" or self.unit=="focus" then
        assert(unit==self.unit or event=="UNIT_PET" or event=="UNIT_TARGET")
        self:RegisterEvent(event)
        return
    end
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
    texture:SetTexCoord(0, 1, 0, 1)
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
function widget:AddMaskTexture(mask) self.attachedMask = mask end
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
            if key=="BottomLeftCorner" then t:SetPoint("BOTTOMLEFT",game,"BOTTOMLEFT",-8,-3) end
            if key=="BottomRightCorner" then t:SetPoint("BOTTOMRIGHT",game,"BOTTOMRIGHT",4,-3) end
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
TestUnits.player = { name = "Baz", health = 400, max = 500, level = 21 }
local token, power = "MANA", 240
PowerBarColor = { MANA = { atlasElementName="Mana" }, RAGE = { atlasElementName="Rage" },
    CUSTOM = { r=.25, g=.5, b=.75 } }
function UnitPowerType() return 0, token end
function UnitPower() return power end
function UnitPowerMax() return 300 end
Enum = { StatusBarInterpolation = { Immediate = 0 }, StatusBarTimerDirection = { RemainingTime = 1 } }
BazPlatesDB = { playerPosition = {"TOPLEFT", "BOTTOMLEFT", 80, 400, 1}, playerTextSize = 11 }
local roleMenus = {}
Menu = { ModifyMenu = function(key, fn) roleMenus[key] = fn end }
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
    assert(near(f.health.h * (f.health.fillName and 26/40 or 1), f.health.row.h))
    assert(near(f.power.h * (f.power.fillName and 16/20 or 1), f.power.row.h))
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
local neutral = "Interface\\AddOns\\BazPlates\\Skin\\Assets\\BazPolished.tga"
local function tinted(bar)
    return bar.fillTexture == neutral and not bar.desaturated
end
assert(tinted(plate.fill))
plate:SetBarSize(110, 10)
assert(plate:GetInset() == 2 and plate:GetWidth() == 114 and plate:GetHeight() == 14)
assert(plate.border:Draw() == 2 and host.BazSkin.BorderThickness() == 4)
local progress = host.BazSkin.CreateProgressBar(UIParent, 110)
progress:SetProgress(.5, "Half", .25, {r=.3, g=.6, b=.9})
assert(progress.earned.texture == neutral and not progress.earned.desaturated)
assert(progress.rested.texture == neutral and not progress.rested.desaturated and progress.earned.w == 53 and progress.rested.w == 26.5)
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
assert(f.memberName:IsShown() and f.memberName.text == "Baz")
f.scripts.OnEnter(f)
assert(f.health.label:IsShown() and not f.memberName:IsShown())
assert(f.power.label:IsShown() and f.power.label.text == "270 / 300")
f.scripts.OnLeave(f)
assert(not f.power.label:IsShown() and not f.health.label:IsShown())
token = "CUSTOM"
TestFire("UNIT_DISPLAYPOWER", "player")
assert(tinted(f.power) and f.power.barColor[1] == .25)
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
assert(f.memberName:IsShown())
options.playerNames.set(nil, false)
assert(not f.memberName:IsShown() and not f.health.label:IsShown())
options.playerNames.set(nil, true)
options.playerHealthHover.set(nil, false)
assert(not f.memberName:IsShown())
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
shiftHeld = true
f.scripts.OnDragStart(f)
assert(f.moving and not grip:IsShown())
grip.scripts.OnMouseDown(grip, "LeftButton")
assert(not f.sizing)
shiftHeld = false
f.scripts.OnDragStop(f)
assert(not f.moving and host:Get("playerLocked"))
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
        local cap=upper.bazBevel
        assert(cap.coords[2] == .75 - 3/192 and lower.coords[4] == .75, "shadow crop")
        assert(cap:GetHeight()==(side=="Left" and 11 or 7))
        assert(cap.coords[4]==upper.coords[2] and cap.coords[8]==upper.coords[6], "corner seam")
        assert(math.abs((cap.coords[2]-cap.coords[4])*192-cap:GetHeight())<.0001, "stretched diagonal")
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
shiftHeld = true
f.scripts.OnDragStart(f)
assert(not f.moving)
shiftHeld = false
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
-- Unit extras use the same options and secure click paths as normal frames.
do
    local originalCast, originalCombat = UnitCastingInfo, UnitAffectingCombat
    local originalRegister, originalUnregister = RegisterUnitWatch, UnregisterUnitWatch
    function RegisterUnitWatch(b)
        if b.unit=="target" then return originalRegister(b) end
        assert(not InCombatLockdown() and b.type1=="target" and b.type2=="togglemenu")
        b:SetShown(UnitExists(b.unit))
    end
    function UnregisterUnitWatch(b)
        if b.unit=="target" then return originalUnregister(b) end
        assert(not InCombatLockdown())
    end
    function UnitIsPVP(u) return u=="target" end
    function UnitFactionGroup() return "Alliance" end
    function UnitAffectingCombat(u) return u=="target" end
    function UnitGetIncomingHeals() return 20 end
    function UnitGetTotalAbsorbs() return 45 end
    local combo = 3
    function GetComboPoints() return combo end
    SelectTarget({name="Bandit",health=20,max=100,level=17,reaction=2})
    local x=t.extras
    options.playerHealthTexture.set(nil,"scuffed")
    options.playerPowerTexture.set(nil,"polished")
    assert(f.health.fillTexture:match("BazFill%.tga$") and f.power.fillTexture:match("BazPolished%.tga$"))
    options.playerFlowBars.set(nil,"health")
    assert(f.health.flowLoop.playing and not f.power.flowLoop.playing)
    options.playerFlowBars.set(nil,"power")
    assert(f.power.flowLoop.playing and not f.health.flowLoop.playing)
    options.playerFlowBars.set(nil,"both")
    options.playerHealthTexture.set(nil,"auto")
    options.playerPowerTexture.set(nil,"auto")
    assert(f.health.fillName and f.power.fillName)
    TestUnits.target.tapped=true
    TestFire("UNIT_HEALTH","target")
    assert(t.health.classTint.r==t.health.classTint.g)
    target.targetUnitTapped.set(nil,false)
    assert(t.health.classTint.r>.7)
    TestUnits.target.tapped=false
    target.targetUnitTapped.set(nil,true)
    target.targetUnitPortraitHits.set(nil,"both")
    TestFire("UNIT_COMBAT","target","WOUND","",42)
    assert(x.feedback.text=="-42" and x.feedback:IsShown())
    TestFire("UNIT_COMBAT","target","HEAL","",18)
    assert(x.feedback.text=="+18")
    TestAdvance(1)
    assert(not x.feedback:IsShown())
    TestFire("UNIT_COMBAT","target","HEAL","",21)
    TestFire("PLAYER_TARGET_CHANGED")
    assert(not x.feedback:IsShown())
    target.targetUnitPortraitHits.set(nil,"off")
    target.targetUnitDragons.set(nil,false)
    TestUnits.target.classification="elite"
    TestFire("UNIT_CLASSIFICATION_CHANGED","target")
    assert(not t.dragon:IsShown())
    target.targetUnitDragons.set(nil,true)
    assert(t.dragon:IsShown())
    TestUnits.target.classification=nil
    assert(x.combat:IsShown() and t.health.classTint.r>.7)
    assert(x.heal:IsShown() and x.heal.points[1][1]=="TOPRIGHT" and x.shield:IsShown())
    assert(f.extras.points[3]:IsShown() and not f.extras.points[4]:IsShown())
    assert(f.extras.combat.points[1][4]==8 and x.combat.points[1][4]==-8)
    assert(f.extras.pvp.points[1][4]==2 and x.pvp.points[1][4]==-2)
    local oldType, oldClass = UnitPowerType, UnitClass
    function UnitClass() return "Rogue","ROGUE" end
    for n=0,5 do
        combo=n
        TestFire("UNIT_POWER_UPDATE","player","COMBO_POINTS")
        assert(f.extras.rail:IsShown())
        for i,gem in ipairs(f.extras.points) do assert(gem:IsShown()==(i<=n)) end
    end
    options.playerComboPoints.set(nil,false)
    assert(not f.extras.rail:IsShown())
    options.playerComboPoints.set(nil,true)
    combo=0
    TestFire("PLAYER_TARGET_CHANGED")
    assert(f.extras.rail:IsShown() and not f.extras.points[1]:IsShown())
    UnitClass=oldClass
    TestFire("COMBO_TARGET_CHANGED")
    assert(not f.extras.rail:IsShown())
    function UnitPowerType() return 3,"ENERGY" end
    function UnitClass() return "Druid","DRUID" end
    options.playerReserveMana.set(nil,true)
    assert(f.extras.reserve:IsShown() and f.extras.reserve.value==power)
    UnitPowerType,UnitClass=oldType,oldClass
    TestFire("UNIT_DISPLAYPOWER","player")
    assert(not f.extras.reserve:IsShown())
    options.playerReserveMana.set(nil,false)
    target.targetUnitLowHealth.set(nil,true)
    target.targetUnitPvPFlag.set(nil,true)
    target.targetUnitThreatLine.set(nil,true)
    assert(x.pulse.playing and x.threat:IsShown() and x.pvp:IsShown())
    TestUnits.target.health=100
    TestUnits.target.reaction=4
    TestFire("UNIT_FACTION","target")
    assert(t.health.classTint.g>.7 and not x.pulse.playing)
    assert(not x.heal:IsShown() and x.shield:IsShown())
    TestUnits.target.reaction=5
    TestFire("UNIT_FACTION","target")
    assert(t.health.classTint.r<.4)
    function UnitCastingInfo(u)
        if u=="target" then return "Fireball",nil,123,10,1010,nil,nil,true end
    end
    TestFire("UNIT_SPELLCAST_START","target")
    assert(x.spell.texture==123 and x.spell:IsShown() and t.cast:GetStatusBarTexture().vertex.r==.85)
    target.targetUnitInterruptColor.set(nil,false)
    assert(t.cast.fillName=="ui-castingbar-filling-standard")
    target.targetUnitSpellIcon.set(nil,false)
    assert(not x.spell:IsShown())
    for _,u in ipairs({"pet","focus","targettarget"}) do
        TestUnits[u]={name=u,health=30,max=50,level=10}
    end
    options.playerPetMini.set(nil,true)
    options.playerFocusMini.set(nil,true)
    target.targetUnitTargetMini.set(nil,true)
    assert(x.targettarget.text.text=="targettarget" and x.targettarget.bar.value==30)
    assert(f.extras.pet.text.text=="pet" and f.extras.focus.text.text=="focus")
    options.playerPetMini.set(nil,false)
    options.playerFocusMini.set(nil,false)
    target.targetUnitTargetMini.set(nil,false)
    assert(not x.targettarget:IsShown() and not f.extras.pet:IsShown() and not f.extras.focus:IsShown())
    TestUnits.pet,TestUnits.focus,TestUnits.targettarget=nil,nil,nil
    UnitCastingInfo,UnitAffectingCombat=originalCast,originalCombat
    RegisterUnitWatch,UnregisterUnitWatch=originalRegister,originalUnregister
    local hidden={}
    local oldSecret=issecretvalue
    function issecretvalue(v) return v==hidden end
    function UnitGetIncomingHeals() return hidden end
    function UnitGetTotalAbsorbs() return hidden end
    TestUnits.target.health=50
    TestFire("UNIT_HEALTH","target")
    assert(not x.heal:IsShown() and not x.shield:IsShown())
    issecretvalue=oldSecret
    UnitGetIncomingHeals,UnitGetTotalAbsorbs,UnitIsPVP,UnitFactionGroup,GetComboPoints=nil,nil,nil,nil,nil
    for _,key in ipairs({"LowHealth","PvPFlag","ThreatLine"}) do target["targetUnit"..key].set(nil,false) end
    target.targetUnitInterruptColor.set(nil,true)
    target.targetUnitSpellIcon.set(nil,true)
    SelectTarget(nil)
    print("Combat, reaction, prediction, combo, cast, low health and secure mini frames passed")
end
assert(options.playerFlow.get() and target.targetUnitFlow.get())
assert(f.health.flowLoop.playing and f.power.flowLoop.playing and not f.cast.flow)
local function checkFlowClip(bar)
    local mask = bar.flowMask
    assert(mask and bar.flow.attachedMask == mask)
    for i, corner in ipairs({"TOPLEFT", "BOTTOMRIGHT"}) do
        local point, anchor = bar.flow:GetPoint(i)
        assert(point == corner and anchor == bar)
        point, anchor = mask:GetPoint(i)
        assert(point == corner and anchor == bar:GetStatusBarTexture())
    end
end
checkFlowClip(f.health)
checkFlowClip(f.power)
assert(not f.dragon and not t.dragon:IsShown())
assert(t.dragon.texture:match("EliteDragon%.blp$"))
host:Command("dragon")
SelectTarget({name="Normal", level=18, health=42, max=80})
assert(t.health.flowLoop.playing and t.power.flowLoop.playing)
checkFlowClip(t.health)
checkFlowClip(t.power)
options.playerFlow.set(nil, false)
assert(not f.health.flowLoop.playing and t.power.flowLoop.playing)
assert(not host:Get("playerFlow") and host:Get("targetUnitFlow"))
host:Command("flow")
assert(f.health.flowLoop.playing and t.power.flowLoop.playing)
host:Command("flow")
assert(not f.health.flowLoop.playing and not t.power.flow:IsShown())
assert(not t.dragon:IsShown())
host:Command("dragon")
assert(t.dragon:IsShown() and t.dragon.points[1][1]=="TOPRIGHT" and t.dragon.coords[1]>t.dragon.coords[2])
host:Command("dragon")
assert(not t.dragon:IsShown())
host:Command("dragon")
SelectTarget({name="Rare", classification="rare", level=18, health=42, max=80})
assert(t.dragon:IsShown() and t.dragon.desaturated and not t.wingedDragon:IsShown())
assert(t.wingedDragon.texture:match("WingedDragon%.blp$"))
host:Command("dragon boss")
assert(t.wingedDragon:IsShown() and not t.wingedDragon.desaturated and not t.dragon:IsShown())
host:Command("dragon rareelite")
assert(t.wingedDragon:IsShown() and t.wingedDragon.desaturated)
host:Command("dragon off")
assert(t.dragon:IsShown() and t.dragon.desaturated and not t.wingedDragon:IsShown())
TestUnits.target.classification="rareelite"
TestFire("UNIT_CLASSIFICATION_CHANGED", "target")
assert(t.wingedDragon:IsShown() and t.wingedDragon.desaturated and not t.dragon:IsShown())
TestUnits.target.classification="worldboss"
TestFire("UNIT_CLASSIFICATION_CHANGED", "target")
assert(t.wingedDragon:IsShown() and not t.wingedDragon.desaturated)
TestUnits.target.classification="elite"
TestFire("UNIT_CLASSIFICATION_CHANGED", "target")
assert(t.dragon:IsShown() and not t.dragon.desaturated and not t.wingedDragon:IsShown())
SelectTarget({name="Elite", classification="elite", level=18, health=42, max=80})
assert(t.dragon:IsShown())
SelectTarget({ name="Healer", health=42, max=80, level=18, casting={name="Heal"} })
assert(not t.dragon:IsShown())
assert(t:IsShown() and t.portrait.unit == "target" and t.badge.number.text == "18")
assert(t.portrait.facing == math.rad(-55) and f.portrait.facing == 0)
host:Command("lock")
t.scripts.OnDragStart(t)
assert(not t.moving)
shiftHeld = true
t.scripts.OnDragStart(t)
assert(t.moving and not t.grip:IsShown())
t:ClearAllPoints()
t:SetPoint("CENTER", UIParent, "CENTER", 73, 19)
shiftHeld = false
t.scripts.OnDragStop(t)
assert(host:Get("targetUnitPosition")[3] == 73 and host:Get("targetUnitLocked"))
host:Command("unlock")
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
assert(t.memberName:IsShown() and t.memberName.text == "Healer")
t.scripts.OnEnter(t)
assert(t.health.label:IsShown() and t.power.label:IsShown() and not t.memberName:IsShown())
t.scripts.OnLeave(t)
assert(t.memberName:IsShown())
target.targetUnitNames.set(nil, false)
assert(not t.memberName:IsShown() and f.memberName:IsShown())
target.targetUnitNames.set(nil, true)
assert(not t.health.label:IsShown() and not t.power.label:IsShown())
local width = f.w
t.grip.scripts.OnMouseDown(t.grip, "LeftButton")
x = x - 20
t.grip.scripts.OnMouseUp(t.grip, "LeftButton")
assert(t.w == 256 and f.w == width and host:Get("targetUnitPosition")[1] == "TOPRIGHT")
target.targetUnitMirrored.set(nil, false)
assert(t.wingedDragon.points[1][1]=="TOPLEFT" and t.wingedDragon.coords[1]<t.wingedDragon.coords[2])
assert(t.dragon.points[1][1]=="TOPLEFT" and t.dragon.coords[1]<t.dragon.coords[2])
assert(t.portrait.facing == 0)
assert(t.portrait.viewX == 0)
assert(not t.health.reverse and t.badge.points[1][3] == "BOTTOMLEFT" and not t.grip.fromLeft)
target.targetUnitMirrored.set(nil, true)
assert(t.portrait.facing == math.rad(-55))
assert(not f.mage:IsShown() and not t.mage)
host:Command("mage")
local mage = f.mage
assert(mage:IsShown() and mage.light.blend=="ADD" and mage.cell==0)
mage.scripts.OnUpdate(mage, 3.95)
assert(mage.cell==63)
mage.scripts.OnUpdate(mage, .06)
assert(mage.cell==0)
options.playerMirrored.set(nil, true)
assert(mage.points[1][1]=="TOPRIGHT" and mage.light.coords[1]>mage.light.coords[2])
host:Command("mage")
assert(not mage:IsShown())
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
assert(f.health.h == f.health.row.h)
assert(tinted(f.health) and f.health.barColor[1] == .25 and not f.power.desaturated)
target.targetUnitPortrait2D.set(nil, true)
target.targetUnitClassColor.set(nil, true)
SelectTarget({ player=true, class="MAGE", health=100, max=160, level=20 })
assert(t.flatPortrait.portraitUnit == "target" and tinted(t.health))
local refreshes = t.flatPortrait.refreshes
assert(t.flatPortrait.coords[1] == 1 and t.flatPortrait.coords[2] == 0 and f.flatPortrait.coords[1] == 0)
SelectTarget({ class="MAGE", health=80, max=90, level=18 })
assert(t.flatPortrait.refreshes > refreshes and t.health.fillTexture == prefix.."Health-c60" and not t.health.desaturated and t.health.barColor[1] == 1)
assert(table.concat(t.flatPortrait.coords, ",") == "1,0,0,1")
options.playerClassColor.set(nil, false)
options.playerPortrait2D.set(nil, false)
target.targetUnitPortrait2D.set(nil, false)
assert(f.health.fillTexture == prefix.."Health-c60" and not f.health.desaturated and f.portrait:IsShown() and not f.flatPortrait:IsShown())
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
host:Command("lock")
shiftHeld = true
local lastMember = BazPlatesPartyTest4Frame
lastMember.scripts.OnDragStart(lastMember)
assert(preview.moving and not lastMember.moving and not preview.grip:IsShown())
lastMember.scripts.OnDragStop(lastMember)
assert(not preview.moving and host:Get("partyUnitLocked"))
shiftHeld = false
host:Command("unlock")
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
assert(tinted(BazPlatesPartyTest2Frame.health) and not preview.health.desaturated)
party.partyUnitPortrait2D.set(nil, false)
assert(preview.portrait:IsShown() and preview.portrait.unit == "player")
assert(preview.roleIcon.atlas == "roleicon-tiny-tank" and preview.leaderIcon:IsShown())
assert(BazPlatesPartyTest2Frame.roleIcon.atlas == "roleicon-tiny-healer")
assert(BazPlatesPartyTest4Frame.disconnectIcon:IsShown())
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
assert(first.flatPortrait.portraitUnit == "party1" and tinted(first.health))
assert(BazPlatesParty4Frame.flatPortrait.portraitUnit == "party4")
assert(first.flatPortrait.coords[1] == 0)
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
host:Command("lock")
local cell = sampleGrid.groups[2].members[3]
cell.scripts.OnDragStart(cell)
assert(not sampleGrid.moving)
shiftHeld = true
cell.scripts.OnDragStart(cell)
assert(sampleGrid.moving)
shiftHeld = false
cell.scripts.OnDragStop(cell)
assert(not sampleGrid.moving and host:Get("raidUnitLocked"))
host:Command("unlock")
raid.raidUnitClassColor.set(nil, true)
assert(tinted(sampleGrid.groups[1].members[2].health))
assert(sampleGrid.groups[1].members[1].leaderIcon:IsShown())
assert(sampleGrid.groups[1].members[2].roleIcon:IsShown())
assert(sampleGrid.groups[1].members[4].disconnectIcon:IsShown())
for i, mark in ipairs({8,3,6,1,2,4,5,7}) do
    local icon = sampleGrid.groups[math.ceil(i/5)].members[(i-1)%5+1].marker
    assert(icon:IsShown() and icon.coords[1] == ((mark-1)%4)/4 and icon.coords[3] == math.floor((mark-1)/4)/2)
end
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
assert(tinted(slot.health) and slot.health.barColor[1] == .25)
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

-- The portrait, cast and status labels should never compete for the same row.
SelectTarget({name="Gnoll", health=40, max=80, level=18})
target.targetUnitHealthText.set(nil, "percent")
target.targetUnitHealthHover.set(nil, true)
assert(t.memberName:IsShown() and t.memberName.text == "Gnoll")
t.scripts.OnEnter(t)
assert(t.health.label:IsShown() and not t.memberName:IsShown() and t.health.label.text == "50%")
t.scripts.OnLeave(t)
TestUnits.targettarget = {name="Friend"}
target.targetUnitTargetOfTarget.set(nil, true)
target.targetUnitCastTime.set(nil, true)
assert(t.idle:IsShown() and t.idle.text == "Target: Friend")
TestUnits.target.casting = {name="Fireball"}
TestFire("UNIT_SPELLCAST_START","target")
assert(t.cast.time:IsShown() and t.cast.time.text:match("s$") and not t.idle:IsShown())
TestUnits.target.casting = nil
TestFire("UNIT_SPELLCAST_STOP","target")
assert(t.idle:IsShown() and not t.cast.time:IsShown())
TestUnits.targettarget = nil
TestFire("UNIT_TARGET","target")
assert(not t.idle:IsShown())
function UnitIsConnected(unit) return not TestUnits[unit].offline end
function UnitIsDeadOrGhost(unit) return TestUnits[unit] and TestUnits[unit].dead end
function UnitIsGhost(unit) return TestUnits[unit].ghost end
TestUnits.target.dead = true
TestFire("UNIT_HEALTH","target")
assert(t.power.label:IsShown() and t.power.label.text == "Dead")
TestUnits.target.dead = false
TestFire("UNIT_HEALTH","target")
assert(not t.power.label:IsShown())
TestUnits.raid1.offline = true
TestFire("UNIT_CONNECTION","raid1")
assert(slot.health.label.text == "Offline - Warrior")
TestUnits.raid1.offline = false
raid.raidUnitReadout.set(nil, "percent")
slot.scripts.OnEnter(slot)
assert(slot.health.label.text == "90%")
slot.scripts.OnLeave(slot)
raid.raidUnitHeadings.set(nil, false)
assert(not grid.groups[1].title:IsShown() and grid.groups[1].points[1][5] == 0)
for direction, offsets in pairs({left={-14,0},right={14,0},up={0,14},down={0,-14}}) do
    party.partyUnitDirection.set(nil, direction)
    local pt = BazPlatesParty2Frame.points[1]
    assert(pt[4] == offsets[1] and pt[5] == offsets[2])
end
function GetRaidTargetIndex(unit) if unit == "party1" then return 8 end end
TestFire("RAID_TARGET_UPDATE")
assert(first.marker:IsShown() and first.markerInset > 5)
party.partyUnitMarkers.set(nil,false)
assert(not first.marker:IsShown() and first.markerInset == 5)
TestTarget = "party1"
TestFire("PLAYER_TARGET_CHANGED")
assert(first.highlight:IsShown())
TestTarget = nil
TestFire("PLAYER_TARGET_CHANGED")
assert(not first.highlight:IsShown())
local inRange, checked = false, true
function UnitInRange(unit) return inRange, checked end
party.partyUnitRange.set(nil,true)
assert(first.alpha == .5)
checked = false
TestAdvance(.3)
assert(first.alpha == 1)
checked = true
TestAdvance(.3)
assert(first.alpha == .5)
party.partyUnitRange.set(nil,false)
assert(first.alpha == 1)
print("unit status, markers, range, percentages, targeting, timers and group layouts passed")

function UnitGUID(unit) return TestUnits[unit].guid end
function UnitGroupRolesAssigned(unit) return TestUnits[unit].role or "NONE" end
function UnitIsGroupLeader(unit) return TestUnits[unit].leader end
function UnitIsGroupAssistant(unit) return TestUnits[unit].assistant end
local friend = TestUnits.party1
friend.player, friend.guid, friend.role, friend.leader = true, "Player-1", "HEALER", true
SelectTarget(friend)
TestFire("PLAYER_ROLES_ASSIGNED")
assert(first.roleIcon:IsShown() and first.roleIcon.atlas == "roleicon-tiny-healer")
assert(first.leaderIcon:IsShown() and t.leaderIcon:IsShown())
local items = {}
local menu = { CreateRadio = function(_, label, checked, choose) items[label]={checked,choose} end }
roleMenus.MENU_UNIT_PARTY(nil, {CreateButton = function() return menu end}, {unit="party1"})
assert(items["Use game role"][1]())
items.Tank[2]()
assert(items.Tank[1]() and first.roleIcon.atlas == "roleicon-tiny-tank" and t.roleIcon.atlas == first.roleIcon.atlas)
assert(friend.role == "HEALER")
TestUnits.party1, TestUnits.party2 = TestUnits.party2, friend
PartyRoster()
assert(not first.roleIcon:IsShown() and BazPlatesParty2Frame.roleIcon.atlas == "roleicon-tiny-tank")
host:Command("unmark")
assert(t.roleIcon.atlas == "roleicon-tiny-healer" and items["Use game role"][1]())
host:Command("tank")
host:Command("healer")
assert(items.Healer[1]())
friend.leader, friend.assistant = false, true
TestFire("PARTY_LEADER_CHANGED")
assert(t.leaderIcon.texture:find("AssistantIcon"))
friend.offline = true
TestFire("UNIT_CONNECTION", "party2")
assert(BazPlatesParty2Frame.disconnectIcon:IsShown() and t.disconnectIcon:IsShown())
party.partyUnitDisconnect.set(nil,false)
assert(not BazPlatesParty2Frame.disconnectIcon:IsShown() and t.disconnectIcon:IsShown())
friend.offline = false
TestFire("UNIT_CONNECTION", "party2")
assert(not t.disconnectIcon:IsShown())
target.targetUnitRoles.set(nil,false)
assert(not t.roleIcon:IsShown() and BazPlatesParty2Frame.roleIcon:IsShown())
TestUnits.raid1 = friend
slot:Show()
TestFire("GROUP_ROSTER_UPDATE")
assert(slot.roleIcon:IsShown() and slot.leaderIcon:IsShown())
slot:SetAttribute("unit", nil)
assert(not slot.roleIcon:IsShown() and not slot.leaderIcon:IsShown() and slot.health.label.text == "")
print("role menu, personal overrides, reassignment, leader, assistant and disconnect icons passed")

local state = "waiting"
function GetReadyCheckStatus() return state end
TestFire("READY_CHECK")
assert(t.checkIcon:IsShown() and t.checkIcon.atlas == "UI-LFG-PendingMark-Raid")
state = "ready"
TestFire("READY_CHECK_CONFIRM")
assert(t.checkIcon.atlas == "UI-LFG-ReadyMark-Raid")
TestFire("READY_CHECK_FINISHED")
state = "waiting"
TestFire("READY_CHECK")
TestAdvance(5.1)
assert(t.checkIcon:IsShown() and t.checkIcon.atlas == "UI-LFG-PendingMark-Raid")
TestFire("READY_CHECK_FINISHED")
assert(t.checkIcon.atlas == "UI-LFG-DeclineMark-Raid")
TestAdvance(5.1)
assert(not t.checkIcon:IsShown())
function UnitHasIncomingResurrection(unit) return unit == "target" end
TestFire("INCOMING_RESURRECT_CHANGED", "target")
assert(t.checkIcon:IsShown() and t.checkIcon.atlas == "RaidFrame-Icon-Rez")
local secret = {}
function issecretvalue(v) return v == secret end
function UnitIsGroupLeader() return secret end
function UnitGroupRolesAssigned() return secret end
function GetRaidTargetIndex() return secret end
function UnitInRange() return secret,true end
function UnitIsConnected() return secret end
function UnitGUID() return secret end
party.partyUnitRange.set(nil,true)
TestFire("RAID_TARGET_UPDATE")
TestAdvance(.3)
assert(not first.marker:IsShown() and not first.roleIcon:IsShown() and not first.disconnectIcon:IsShown())
assert(first.alpha == 1)
print("all eight raid marks, ready checks, resurrection and restricted group information passed")
