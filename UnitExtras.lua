-- SPDX-License-Identifier: MIT
-- Extra indicators for the two main unit buttons. Never derive geometry
-- from combat values unless the client exposes ordinary numbers.
local _, private = ...
local host = BazPlates
local X = {}
private.UnitExtras = X

local function Read(fn, ...)
    if not fn then return end
    local ok, v = pcall(fn, ...)
    if ok and not (issecretvalue and issecretvalue(v)) then return v end
end

local reactions = {}
for _, key in ipairs({"friendly", "neutral", "hostile"}) do
    local c = host.Units.COLORS[key]
    reactions[key] = {r=c[1], g=c[2], b=c[3]}
end
local tapped = {r=.49, g=.49, b=.49}
function X.Tapped(unit)
    if Read(UnitIsTapDenied, unit) and not Read(UnitPlayerControlled, unit)
        and not Read(UnitIsPlayer, unit) then return tapped end
end

function X.Reaction(unit)
    local rank = Read(UnitReaction, "player", unit)
    if rank then return reactions[rank < 4 and "hostile" or rank == 4 and "neutral" or "friendly"] end
end

local function Strip(parent, r,g,b,a)
    local t = parent:CreateTexture(nil, "OVERLAY", nil, -6)
    t:SetColorTexture(r,g,b,a)
    t:Hide()
    return t
end

local function Icon(parent)
    local icon = parent:CreateTexture(nil, "OVERLAY")
    icon:SetTexCoord(.07,.93,.07,.93)
    icon:Hide()
    return icon
end

function X.Build(f, unit, get)
    local x = {unit=unit, get=get}
    f.extras = x
    local bar = f.health
    x.heal = Strip(bar, .19,1,.59,.65)
    x.shield = Strip(bar, .47,.88,1,.95)
    x.warning = Strip(bar, 1,.06,.03,.36)
    x.warning:SetAllPoints(bar.row)
    local pulse = x.warning:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local alpha = pulse:CreateAnimation("Alpha")
    alpha:SetFromAlpha(.25)
    alpha:SetToAlpha(1)
    alpha:SetDuration(.55)
    x.pulse = pulse
    x.threat = Strip(f.power, 1,.1,.05,1)
    x.threat:SetPoint("BOTTOMLEFT", f.power.row, "BOTTOMLEFT")
    x.threat:SetPoint("BOTTOMRIGHT", f.power.row, "BOTTOMRIGHT")
    x.threat:SetHeight(2)
    local hud = CreateFrame("Frame", nil, f)
    hud:SetAllPoints(f.portrait)
    hud:SetFrameLevel(f.portrait:GetFrameLevel()+1)
    hud:EnableMouse(false)
    x.feedback = hud:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    x.feedback:SetPoint("CENTER", hud, "CENTER")
    x.feedback:SetJustifyH("CENTER")
    x.feedback:Hide()
    x.combat, x.pvp = Icon(hud), Icon(hud)
    x.combat:SetTexture("Interface\\Icons\\Ability_DualWield")
    x.spell = Icon(f.cast)
    if unit == "player" then
        local reserve = CreateFrame("StatusBar",nil,f.power)
        reserve:SetPoint("TOPLEFT", f.power.row, "TOPLEFT")
        reserve:SetPoint("TOPRIGHT", f.power.row, "TOPRIGHT")
        reserve:SetHeight(3)
        reserve:EnableMouse(false)
        host.BazSkin.ApplyBarTexture(reserve)
        reserve:SetStatusBarColor(.18,.53,1)
        reserve:Hide()
        x.reserve = reserve
        local rail = CreateFrame("Frame", nil, f)
        rail:EnableMouse(false)
        rail:SetPoint("TOPLEFT", f.health.row, "TOPLEFT", 0, 9)
        rail:SetPoint("TOPRIGHT", f.health.row, "TOPRIGHT", 0, 9)
        rail:SetHeight(14)
        rail:Hide()
        x.rail, x.points = rail, {}
        for i=1,5 do
            local socket = rail:CreateTexture(nil, "ARTWORK")
            socket:SetTexture("Interface\\AddOns\\BazPlates\\Media\\ComboSocket.tga")
            socket:SetSize(12,12)
            socket:SetPoint("CENTER", rail, "CENTER", (i-3)*14, 0)
            local gem = rail:CreateTexture(nil, "OVERLAY")
            gem:SetTexture("Interface\\AddOns\\BazPlates\\Media\\ComboGem.tga")
            gem:SetAllPoints(socket)
            gem:Hide()
            x.points[i] = gem
        end
    end
end

function X.Layout(f)
    local x, bar = f.extras, f.cast
    x.feedback:SetFont(f.health.face or STANDARD_TEXT_FONT, math.max(9, math.min(17, f.health.textSize+2)), "OUTLINE")
    if x.get("PortraitHits") == "off" then X.ClearHit(f) end
    local size = math.max(8, math.min(18, bar.rowHeight - 2))
    x.spell:SetSize(size,size)
    x.spell:SetPoint("LEFT", bar.row, "LEFT", 2,0)
    bar.label:ClearAllPoints()
    bar.label:SetPoint("LEFT", bar.row, "LEFT", x.get("SpellIcon") and size+5 or 5,0)
    bar.label:SetPoint("RIGHT", bar.row, "RIGHT", bar.time and x.get("CastTime") and -38 or -5,0)
    local side = f.mirrored and "TOPRIGHT" or "TOPLEFT"
    local inward = f.mirrored and -1 or 1
    for i, icon in ipairs({x.combat,x.pvp}) do
        icon:ClearAllPoints()
        icon:SetSize(14,14)
        icon:SetPoint(side, f.portrait, side, inward * (i == 1 and 8 or 2), -2-(i-1)*15)
    end
end

-- Run a single short fade per portrait. A new hit replaces the prior
-- value and switching targets cancels the previous target's feedback.
function X.ClearHit(f)
    local label = f.extras.feedback
    label:Hide()
    label:GetParent():SetScript("OnUpdate", nil)
end

local function FadeHit(hud, elapsed)
    hud.age = hud.age + elapsed
    if hud.age >= .85 then
        hud.hit:Hide()
        hud:SetScript("OnUpdate", nil)
    else
        hud.hit:SetAlpha(math.min(1, (.85-hud.age)/.4))
    end
end

function X.Hit(f, action, amount)
    local mode = f.extras.get("PortraitHits")
    if mode == "off" or (issecretvalue and (issecretvalue(action) or issecretvalue(amount))) then return end
    if type(amount) ~= "number" or amount <= 0 then return end
    local label = f.extras.feedback
    if action == "HEAL" and mode ~= "damage" then
        label:SetTextColor(.35,1,.46)
        label:SetFormattedText("+%d", amount)
    elseif action == "WOUND" and mode ~= "heal" then
        label:SetTextColor(1,.29,.20)
        label:SetFormattedText("-%d", amount)
    else return end
    local hud = label:GetParent()
    hud.hit, hud.age = label, 0
    label:SetAlpha(1)
    label:Show()
    hud:SetScript("OnUpdate", FadeHit)
end

local function Segment(t, f, start, amount, shield)
    if not amount or amount <= 0 or start >= 1 then t:Hide(); return end
    local w = f.health:GetWidth()
    local mirror = f.mirrored
    local side = mirror and "RIGHT" or "LEFT"
    t:ClearAllPoints()
    t:SetPoint((shield and "BOTTOM" or "TOP")..side, f.health.row,
        (shield and "BOTTOM" or "TOP")..side, (mirror and -1 or 1)*start*w, 0)
    t:SetSize(math.max(.1, math.min(amount,1-start)*w), shield and 3 or f.health.rowHeight)
    t:Show()
end

function X.Health(f)
    local x = f.extras
    local get, unit = x.get, x.unit
    if not (get("Incoming") or get("Absorb") or get("LowHealth")) then
        x.heal:Hide()
        x.shield:Hide()
        if x.warning:IsShown() then x.pulse:Stop(); x.warning:Hide() end
        return
    end
    local hp, cap = Read(UnitHealth,unit), Read(UnitHealthMax,unit)
    local valid = hp and cap and cap > 0 and hp > 0
    local low = valid and get("LowHealth") and hp*100 <= cap*get("LowThreshold")
    if low then
        if not x.warning:IsShown() then x.warning:Show(); x.pulse:Play() end
    elseif x.warning:IsShown() then x.pulse:Stop(); x.warning:Hide() end
    local heal = valid and get("Incoming") and Read(UnitGetIncomingHeals,unit)
    local absorb = valid and get("Absorb") and Read(UnitGetTotalAbsorbs,unit)
    Segment(x.heal, f, valid and hp/cap or 0, heal and heal/cap)
    -- Keep the shield visible even when health is full.
    local shield = absorb and absorb/cap
    Segment(x.shield, f, shield and math.max(0, math.min(hp/cap,1-shield)) or 0, shield, true)
end

local flags = {Alliance="Interface\\Icons\\INV_BannerPVP_02", Horde="Interface\\Icons\\INV_BannerPVP_01"}
function X.Signals(f)
    local x = f.extras
    local get, unit = x.get, x.unit
    x.combat:SetShown(get("CombatIcon") and Read(UnitAffectingCombat,unit) or false)
    local flag = get("PvPFlag") and Read(UnitIsPVP,unit) and flags[Read(UnitFactionGroup,unit)]
    if flag then x.pvp:SetTexture(flag) end
    x.pvp:SetShown(not not flag)
    local threat
    if get("ThreatLine") then
        if unit == "player" then threat = Read(UnitThreatSituation,"player")
        else threat = Read(UnitThreatSituation,"player","target") end
    end
    if threat and threat >= 1 then
        x.threat:SetColorTexture(1,threat==1 and .8 or threat==2 and .42 or .08,.04,1)
        x.threat:Show()
    else x.threat:Hide() end
end

function X.Resources(f)
    local x = f.extras
    if x.points then
        local form = x.get("ReserveMana") and select(2,UnitClass("player")) == "DRUID"
        if form and UnitPowerType("player") ~= 0 then
            x.reserve:SetMinMaxValues(0, UnitPowerMax("player",0))
            x.reserve:SetValue(UnitPower("player",0))
            x.reserve:SetReverseFill(f.mirrored)
            x.reserve:Show()
        else x.reserve:Hide() end
        local enabled = x.get("ComboPoints")
        local count = enabled and Read(GetComboPoints,"player","target") or 0
        local class = select(2,UnitClass("player"))
        x.rail:SetShown(enabled and (count > 0 or class == "ROGUE" or
            (class == "DRUID" and UnitPowerType("player") == 3)))
        for i,p in ipairs(x.points) do p:SetShown(i<=count) end
    end
end

function X.Cast(f, icon, locked)
    local x = f.extras
    if x.get("SpellIcon") and ((issecretvalue and issecretvalue(icon)) or icon) then
        x.spell:SetTexture(icon)
        x.spell:Show()
    else x.spell:Hide() end
    if x.unit == "target" and x.get("InterruptColor") then
        host.Interrupt.PaintFill(f.cast, locked)
    end
end

-- Mini frames are real unit buttons. Only configure their watches and
-- anchors from the existing out-of-combat settings path.
local function Mini(parent, unit)
    local b = CreateFrame("Button",nil,parent,"SecureUnitButtonTemplate")
    b:SetAttribute("unit",unit)
    b:SetAttribute("type1","target")
    b:SetAttribute("type2","togglemenu")
    b:RegisterForClicks("AnyUp")
    b:SetHeight(23)
    local rim = b:CreateTexture(nil,"BACKGROUND")
    rim:SetAllPoints(b)
    rim:SetColorTexture(.55,.38,.16,1)
    local bar = CreateFrame("StatusBar",nil,b)
    bar:SetPoint("TOPLEFT",b,"TOPLEFT",1,-1)
    bar:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-1,1)
    bar:EnableMouse(false)
    host.BazSkin.ApplyBarTexture(bar)
    local track = bar:CreateTexture(nil,"BACKGROUND")
    track:SetAllPoints(bar)
    track:SetColorTexture(.06,.05,.04,1)
    local text = bar:CreateFontString(nil,"OVERLAY")
    text:SetFont(parent.health.face or STANDARD_TEXT_FONT,10,"OUTLINE")
    text:SetPoint("LEFT",bar,"LEFT",3,0)
    text:SetPoint("RIGHT",bar,"RIGHT",-3,0)
    text:SetWordWrap(false)
    local function Refresh()
        if not b:IsVisible() or not UnitExists(unit) then return end
        local c = X.Reaction(unit) or reactions.friendly
        bar:SetStatusBarColor(c.r,c.g,c.b)
        bar:SetMinMaxValues(0,UnitHealthMax(unit))
        bar:SetValue(UnitHealth(unit))
        text:SetText(UnitName(unit))
    end
    b:SetScript("OnShow",Refresh)
    b:SetScript("OnEvent",Refresh)
    for _,event in ipairs({"UNIT_HEALTH","UNIT_MAXHEALTH","UNIT_NAME_UPDATE","UNIT_FACTION"}) do
        b:RegisterUnitEvent(event,unit)
    end
    if unit=="pet" then b:RegisterUnitEvent("UNIT_PET","player")
    elseif unit=="focus" then b:RegisterEvent("PLAYER_FOCUS_CHANGED")
    else
        b:RegisterEvent("PLAYER_TARGET_CHANGED")
        b:RegisterUnitEvent("UNIT_TARGET","target")
    end
    b.bar,b.text,b.refresh = bar,text,Refresh
    b:Hide()
    return b
end

function X.Minis(f)
    local x = f.extras
    local function Set(unit, option, right)
        local b = x[unit]
        if not x.get(option) then
            if b and b.watching then
                UnregisterUnitWatch(b)
                b.watching = nil
                b:Hide()
            end
            return
        end
        if not b then b = Mini(f,unit); x[unit] = b end
        b:ClearAllPoints()
        b:SetWidth(math.max(50, math.floor(f:GetWidth()*.47)))
        b:SetPoint(right and "TOPRIGHT" or "TOPLEFT", f, right and "BOTTOMRIGHT" or "BOTTOMLEFT",0,-12)
        b.text:SetFont(f.health.face or STANDARD_TEXT_FONT,10,"OUTLINE")
        if not b.watching then RegisterUnitWatch(b); b.watching = true end
        b.refresh()
    end
    if x.unit=="player" then
        Set("pet","PetMini",false)
        Set("focus","FocusMini",true)
    else Set("targettarget","TargetMini",not f.mirrored) end
end
