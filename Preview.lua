-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazPlates: the preview at the top of the settings
--
-- Three made-up plates, drawn by the same code as the real ones, so what
-- a setting does shows the moment it changes: a mob attacking you
-- mid-cast, your target, and a friendly player. Each follows its own
-- kind's settings from the Unit kinds page.
--
-- Built once and handed to each new settings page: a page is built
-- afresh every time it opens, and frames are never thrown away.
---------------------------------------------------------------------------
local host = BazPlates
local Plates = host.Plates
local Units = host.Units

local Preview = {}
host.Preview = Preview

local function Setting(key) return host:Get(key) end

local SAMPLES = {
    { kind = "hostileNpc", name = "Defias Pillager", level = 18, health = 0.72,
      cast = "Fireball", castIcon = "Interface\\Icons\\Spell_Fire_FlameBolt", aggro = true, focus = true,
      quest = true, power = 75, maxPower = 100, powerColor = { 0.22, 0.48, 0.8, 1 },
      auras = { { icon = "Interface\\Icons\\Spell_Frost_FrostBolt02", count = 1, expires = 0, remaining = 8, filter = "auraOwnDebuffs" } } },
    { kind = "hostileNpc", name = "Gnoll Brute", level = 20, rank = "elite", health = 0.18,
      target = true, cast = "Heal", castIcon = "Interface\\Icons\\Spell_Holy_Heal",
      raid = 8, power = 42, maxPower = 100, powerColor = { 1, 0.18, 0.18, 1 },
      auras = {
          { icon = "Interface\\Icons\\Spell_Frost_FrostBolt02", count = 1, expires = 0, remaining = 8, filter = "auraOwnDebuffs" },
          { icon = "Interface\\Icons\\Spell_Fire_FlameBolt", count = 3, expires = 0, remaining = 15, filter = "auraOwnDebuffs" },
          { icon = "Interface\\Icons\\Spell_Holy_PowerWordShield", count = 1, expires = 0, remaining = 25, filter = "auraOwnBuffs" },
          { icon = "Interface\\Icons\\Spell_Shadow_MindShear", count = 1, expires = 0, remaining = 4, filter = "auraCrowdControl" },
          { icon = "Interface\\Icons\\Spell_Holy_HolyProtection", count = 1, expires = 0, remaining = 20, filter = "auraEnemyBuffs" },
      } },
    { kind = "friendlyPlayer", name = "Aldric Stone", firstName = "Aldric", level = 20, class = "PALADIN",
      guild = "<Silver Hand>", health = 1, friendly = true, power = 80, maxPower = 100, powerColor = { 0.22, 0.48, 0.8, 1 } },
}

local GAP = 18       -- between plates
local MARGIN = 10    -- inside the box

local stage, holder, off
local plates = {}
Preview.plates = plates

local function Stage()
    if stage then return stage end
    stage = CreateFrame("Frame")
    holder = CreateFrame("Frame", nil, stage)
    off = stage:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    off:SetPoint("CENTER")
    off:SetText("BazPlates nameplates are off.")
    for i in ipairs(SAMPLES) do plates[i] = Plates.Build(holder) end
    return stage
end

local function Color(sample, wants)
    if sample.class and wants.classColor and RAID_CLASS_COLORS and RAID_CLASS_COLORS[sample.class] then
        local c = RAID_CLASS_COLORS[sample.class]
        return { c.r, c.g, c.b, 1 }
    end
    return sample.friendly and Units.COLORS.friendly or Units.COLORS.hostile
end

-- Threat colors, as a real plate would take them: the mob attacking you
-- is on you, and your target has not been pulled yet.
local function HealthColor(sample, wants)
    if Setting("threatColor") == true and sample.aggro and GetThreatStatusColor then
        local r, g, b = GetThreatStatusColor(3)
        if r then return { r, g, b, 1 } end
    end
    return Color(sample, wants)
end

local function CastColor()
    local key = ({ ready = "now", waiting = "wait" })[host.Interrupt.State()] or "none"
    return host.Interrupt.COLORS[key]
end

local function Paint(ours, sample)
    local wants = Plates.WantsFor(sample.kind)
    local shown = wants.plate and not (sample.friendly and Setting("showFriendly") == false)
    ours:SetShown(shown)
    if not shown then return end

    local name = (Setting("showSurname") == false and sample.firstName) or sample.name
    local level = Units.FormatLevel(sample.level, sample.rank and Units.RANKS[sample.rank],
        { level = wants.level, rank = wants.rank })
    Plates.PaintName(ours, wants, name, Color(sample, wants), level,
        (wants.name and Setting("showGuild") == true) and sample.guild or nil)
    local auras = {}
    if Setting("targetAuras") ~= false and (sample.target or (Setting("auraAllEnemies") == true and not sample.friendly)) then
        for _, aura in ipairs(sample.auras or {}) do
            if Setting(aura.filter) == true and #auras < (tonumber(Setting("auraLimit")) or 12) then
                auras[#auras + 1] = aura
            end
        end
    end
    host.Auras.Set(ours, auras, true)

    ours.health:SetShown(wants.bar)
    ours.health:SetValue(sample.health, 1)
    ours.health:SetFillColor(HealthColor(sample, wants))
    host.Indicators.PaintHealth(ours, sample.health * 100, math.floor(sample.health * 800), 800, not sample.friendly)
    host.Indicators.PaintMarkers(ours, sample.raid, sample.quest)
    host.Indicators.PaintPower(ours, sample.target, sample.power, sample.maxPower, sample.powerColor)
    ours.focus:SetShown(wants.bar and sample.focus and not sample.target and Setting("focusMark") ~= false or false)
    Plates.Layout(ours, wants.bar)
    ours.aggro:SetShown((wants.bar and sample.aggro and Setting("aggroMark") ~= false) and true or false)

    local cast = ours.cast
    if cast then
        local casting = sample.cast and Setting("castBar") ~= false
        cast:SetShown(casting and true or false)
        cast.spellIcon:SetShown(casting and Setting("castIcon") ~= false and true or false)
        cast.remaining:SetShown(casting and Setting("castRemaining") ~= false and true or false)
        if casting then
            cast.spellIcon:SetTexture(sample.castIcon)
            cast.remaining:SetText("1.4s")
            cast.fill:SetMinMaxValues(0, 1)
            cast.fill:SetValue(0.6)
            cast:SetText(Setting("castSpellName") ~= false and sample.cast or "")
            local c = sample.target and host.Interrupt.COLORS.now or CastColor()
            cast.fill:GetStatusBarTexture():SetVertexColor(c[1], c[2], c[3], 1)
        end
    end

    Plates.PaintTarget(ours, sample.target or false, true, wants.bar)
    if sample.target and Setting("targetInterruptArrow") ~= false then
        host.Interrupt.PaintArrow(ours.arrow, false, true)
    else
        host.Interrupt.PaintArrow(ours.arrow)
    end
end

-- How far a painted plate reaches above and below the bottom of its own
-- frame, before its scale.
local function Reach(ours)
    local up = ours:GetHeight()
    if ours.auras:IsShown() then up = up + ours.auras:GetHeight() + 3 end
    if ours.arrow:IsShown() then up = up + ours.arrow:GetHeight() + 5 end
    local down = (ours.cast and ours.cast:IsShown()) and (ours.cast:GetHeight() + 2) or 0
    if ours.cast:IsShown() and ours.cast.spellIcon:IsShown() then
        down = down + math.max(0, (ours.cast.spellIcon:GetHeight() - ours.cast:GetHeight()) / 2)
    end
    if ours.power:IsShown() then down = down + ours.power:GetHeight() + 2 end
    if ours.aggro:IsShown() then down = math.max(down, 4) end
    if ours.focus:IsShown() then down = math.max(down, 6) end
    for _, icon in ipairs({ ours.raidIcon, ours.questIcon }) do
        if icon:IsShown() then
            down = math.max(down, (icon:GetHeight() - ours.health:GetHeight()) / 2)
        end
    end
    return up, down
end

local function Sides(ours)
    local left, right = 0, 0
    if ours.raidIcon:IsShown() then left = ours.raidIcon:GetWidth() + 4 end
    if ours.questIcon:IsShown() then right = ours.questIcon:GetWidth() + 4 end
    if ours.cast:IsShown() and ours.cast.spellIcon:IsShown() then
        left = math.max(left, ours.cast.spellIcon:GetWidth() + 3)
    end
    if ours.focus:IsShown() then left, right = math.max(left, 6), math.max(right, 6) end
    return left, right
end

function Preview.Update()
    if not stage then return end
    local enabled = Setting("enabled") ~= false
    off:SetShown(not enabled)
    holder:SetShown(enabled)
    if not enabled then return end

    local total, up, down, shown = 0, 0, 0, {}
    for i, sample in ipairs(SAMPLES) do
        local ours = plates[i]
        Paint(ours, sample)
        if ours:IsShown() then
            local scale = ours:GetScale()
            local u, d = Reach(ours)
            shown[#shown + 1] = ours
            local left, right = Sides(ours)
            total = total + (ours:GetWidth() + left + right) * scale
            up, down = math.max(up, u * scale), math.max(down, d * scale)
        end
    end
    total = total + GAP * math.max(#shown - 1, 0)

    -- Shrunk to fit when the plates are set wider or taller than the box.
    local width, height = stage:GetWidth(), stage:GetHeight()
    if width <= 0 or height <= 0 then return end
    local fit = math.min(1, (width - MARGIN * 2) / math.max(total, 1), (height - MARGIN * 2) / math.max(up + down, 1))
    holder:SetScale(fit)
    holder:ClearAllPoints()
    holder:SetPoint("CENTER")
    holder:SetSize(width / fit, height / fit)

    -- Side by side, their bars on one line, the whole group centered.
    local x = (width / fit - total) / 2
    local base = (height / fit - (up + down)) / 2 + down
    for _, ours in ipairs(shown) do
        local scale = ours:GetScale()
        local w = ours:GetWidth() * scale
        local left, right = Sides(ours)
        ours:ClearAllPoints()
        ours:SetPoint("BOTTOM", holder, "BOTTOMLEFT", (x + w / 2) / scale + left, base / scale)
        x = x + w + (left + right) * scale + GAP
    end
end

-- Given a fresh box by each settings page as it is built.
-- Sized outright rather than pinned to its edges: the box is drawn into
-- before the page places it, when its edges are not known yet.
function Preview.Draw(box, width)
    Stage()
    stage:SetParent(box)
    stage:ClearAllPoints()
    stage:SetPoint("TOPLEFT")
    stage:SetSize(width or box:GetWidth(), box:GetHeight())
    stage:SetFrameLevel(box:GetFrameLevel() + 1)
    stage:Show()
    Preview.Update()
end

host:OnSettingChanged(function() if stage and stage:IsVisible() then Preview.Update() end end)
