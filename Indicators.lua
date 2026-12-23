-- SPDX-License-Identifier: MIT
-- Health readouts, marker icons, and resource bars.
local host = BazPlates
local Indicators = {}
host.Indicators = Indicators

local function Setting(key) return host:Get(key) end
local function Plain(value) return not (issecretvalue and issecretvalue(value)) end
local function Number(value)
    if Plain(value) and type(value) == "number" then return value end
end

local function Read(fn, ...)
    if not fn then return nil end
    local ok, value = pcall(fn, ...)
    if ok then return value end
end

local function Exists(value) return not Plain(value) or value ~= nil end

function Indicators.Build(plate)
    plate.healthValue = plate.health.fill:CreateFontString(nil, "OVERLAY")
    plate.healthValue:SetFont(STANDARD_TEXT_FONT, 8, "OUTLINE")
    if plate.healthValue.SetSmoothScaling then plate.healthValue:SetSmoothScaling(true) end
    plate.healthValue:SetJustifyH("LEFT")
    plate.healthValue:SetWordWrap(false)
    plate.healthValue:Hide()

    plate.execute = plate.health.fill:CreateTexture(nil, "OVERLAY")
    plate.execute:SetColorTexture(1, 0.72, 0.2, 0.95)
    plate.execute:Hide()

    plate.raidIcon = plate:CreateTexture(nil, "OVERLAY")
    plate.raidIcon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
    plate.raidIcon:Hide()

    plate.questIcon = plate:CreateTexture(nil, "OVERLAY")
    plate.questIcon:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
    plate.questIcon:Hide()

    plate.power = host.CreateBar(plate)
    plate.power:Hide()
end

local function Percent(unit, health, maximum)
    if UnitHealthPercent and CurveConstants and CurveConstants.ScaleTo100 then
        local value = Read(UnitHealthPercent, unit, true, CurveConstants.ScaleTo100)
        if Exists(value) then return value end
    end
    local current, total = Number(health), Number(maximum)
    if current and total and total > 0 then return 100 * current / total end
end

-- Secret numbers go directly to the native formatter. Arithmetic and
-- comparisons are reserved for ordinary Lua values.
function Indicators.PaintHealth(plate, percent, health, maximum, hostile)
    local mode = Setting("healthText") or "off"
    local text = plate.healthValue
    local shown = plate.health:IsShown() and mode ~= "off"
    text:SetShown(shown)
    if shown then
        text:SetText("")
        local ok
        if mode == "percent" and Exists(percent) then
            ok = pcall(text.SetFormattedText, text, "%.0f%%", percent)
        elseif (mode == "current" or mode == "both") and Exists(health) then
            local compact = Read(AbbreviateNumbers, health)
            if Exists(compact) then
                if mode == "both" and Exists(percent) then
                    ok = pcall(text.SetFormattedText, text, "%s (%.0f%%)", compact, percent)
                else
                    ok = pcall(text.SetFormattedText, text, "%s", compact)
                end
            elseif mode == "both" and Exists(percent) then
                ok = pcall(text.SetFormattedText, text, "%.0f (%.0f%%)", health, percent)
            else
                ok = pcall(text.SetFormattedText, text, "%.0f", health)
            end
        end
        if not ok then text:SetText("") end
    end
    local marker = plate.health:IsShown() and hostile and Setting("executeMark") == true
    plate.execute:SetShown(marker)
    if marker then
        local value = Number(percent)
        local threshold = tonumber(Setting("executeThreshold")) or 20
        if value and value <= threshold then
            plate.execute:SetColorTexture(1, 0.25, 0.15, 1)
        else
            plate.execute:SetColorTexture(1, 0.72, 0.2, 0.95)
        end
    end
end

function Indicators.UpdateHealth(plate, health, maximum)
    local unit = plate.unit
    local reaction = Read(UnitReaction, "player", unit)
    local hostile = Plain(reaction) and type(reaction) == "number" and reaction <= 4
    Indicators.PaintHealth(plate, Percent(unit, health, maximum), health, maximum, hostile)
end

function Indicators.PaintMarkers(plate, raid, quest)
    raid = Number(raid)
    local showRaid = Setting("raidMarkers") ~= false and raid and raid >= 1 and raid <= 8
    plate.raidIcon:SetShown(showRaid and true or false)
    if showRaid then
        local x, y = (raid - 1) % 4, math.floor((raid - 1) / 4)
        plate.raidIcon:SetTexCoord(x / 4, (x + 1) / 4, y / 2, (y + 1) / 2)
    end
    plate.questIcon:SetShown(Setting("questMarkers") ~= false and Plain(quest) and quest == true)
end

function Indicators.UpdateMarkers(plate)
    local unit = plate.unit
    local raid = Setting("raidMarkers") ~= false and Read(GetRaidTargetIndex, unit)
    local quest
    if Setting("questMarkers") ~= false then
        if C_QuestLog then quest = Read(C_QuestLog.UnitIsRelatedToActiveQuest, unit) end
        if not Plain(quest) or quest ~= true then quest = Read(UnitIsQuestBoss, unit) end
    end
    Indicators.PaintMarkers(plate, raid, quest)
end

local function PowerAllowed(isTarget)
    local scope = Setting("powerBar") or "off"
    return scope == "all" or (scope == "target" and isTarget)
end

function Indicators.PaintPower(plate, isTarget, value, maximum, color)
    local max = Number(maximum)
    local shown = plate.health:IsShown() and PowerAllowed(isTarget) and color
        and Exists(value) and Exists(maximum) and (max == nil or max > 0)
    plate.power:SetShown(shown and true or false)
    if shown then
        plate.power.fill:SetMinMaxValues(0, maximum)
        plate.power.fill:SetValue(value)
        plate.power:SetFillColor(color)
    end
end

function Indicators.UpdatePower(plate, isTarget)
    local before = plate.power:IsShown()
    if not PowerAllowed(isTarget) or not plate.health:IsShown() then
        plate.power:Hide()
    elseif UnitPowerType and UnitPower and UnitPowerMax then
        local ok, index, token = pcall(UnitPowerType, plate.unit)
        if ok and Plain(index) and Plain(token) and index ~= nil then
            local colors = PowerBarColor or {}
            local c = colors[token] or colors[index]
            local color = c and { c.r, c.g, c.b, 1 } or { 0.22, 0.48, 0.8, 1 }
            Indicators.PaintPower(plate, isTarget, Read(UnitPower, plate.unit, index), Read(UnitPowerMax, plate.unit, index), color)
        else
            plate.power:Hide()
        end
    else
        plate.power:Hide()
    end
    if before ~= plate.power:IsShown() and host.CastBar then host.CastBar.Layout(plate) end
end

function Indicators.Layout(plate, hasBar)
    local fill = plate.health.fill
    local size = tonumber(Setting("nameSize")) or 9
    local value = plate.healthValue
    local textSize = tonumber(Setting("healthTextSize")) or math.max(7, size - 1)
    value:SetFont(host:FontPath(Setting("fontFace")) or STANDARD_TEXT_FONT, textSize, "OUTLINE")
    local width = tonumber(Setting("width")) or 110
    value:SetWidth(math.max(1, width * (plate.level:IsShown() and 0.62 or 0.96)))
    value:ClearAllPoints()
    value:SetPoint("LEFT", fill, "LEFT", 3, 0)

    local marker = plate.execute
    marker:SetSize(2, tonumber(Setting("height")) or 10)
    marker:ClearAllPoints()
    local threshold = tonumber(Setting("executeThreshold")) or 20
    marker:SetPoint("LEFT", fill, "LEFT", math.max(0, width * threshold / 100 - 1), 0)

    local iconSize = tonumber(Setting("markerSize")) or 14
    local anchor = hasBar and plate.health or plate
    for _, icon in ipairs({ plate.raidIcon, plate.questIcon }) do
        icon:SetSize(iconSize, iconSize)
        icon:ClearAllPoints()
    end
    plate.raidIcon:SetPoint("RIGHT", anchor, "LEFT", -4, 0)
    plate.questIcon:SetPoint("LEFT", anchor, "RIGHT", 4, 0)

    plate.power:SetBarSize(tonumber(Setting("width")) or 110, tonumber(Setting("powerHeight")) or 4)
    plate.power:ClearAllPoints()
    plate.power:SetPoint("TOP", plate.health, "BOTTOM", 0, -2)
end

function Indicators.Clear(plate)
    plate.healthValue:Hide()
    plate.execute:Hide()
    plate.raidIcon:Hide()
    plate.questIcon:Hide()
    plate.power:Hide()
end
