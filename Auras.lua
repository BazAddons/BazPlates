-- SPDX-License-Identifier: MIT
-- Player-applied auras on the selected target, with local countdowns.
local host = BazPlates
local Auras = {}
host.Auras = Auras

local ICON, GAP = 19, 3
local MAX_PER_FILTER = 40
local function Setting(key) return host:Get(key) end
local function IconSize() return tonumber(Setting("auraSize")) or ICON end

local function Plain(value)
    return not (issecretvalue and issecretvalue(value))
end

local function Number(value)
    if Plain(value) and type(value) == "number" then return value end
end

-- Some client aura queries are refused outright in combat. Ask about the
-- individual aura before calling the guarded API.
local function Readable(unit, index, filter)
    if not C_Secrets then return true end
    if C_Secrets.HasSecretRestrictions and not C_Secrets.HasSecretRestrictions() then return true end
    if C_Secrets.ShouldUnitAuraIndexBeSecret then
        local ok, secret = pcall(C_Secrets.ShouldUnitAuraIndexBeSecret, unit, index, filter)
        if ok and Plain(secret) and type(secret) == "boolean" then return not secret end
    end
    return not (C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret())
end

local function Read(unit, index, filter)
    if not Readable(unit, index, filter) then return nil, true end
    local ok, aura, blocked = pcall(function()
        if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
            local data = C_UnitAuras.GetAuraDataByIndex(unit, index, filter)
            if not Plain(data) then return nil, true end
            if not data then return nil end
            return { icon = data.icon, count = data.applications, expires = data.expirationTime }
        elseif UnitAura then
            local name, icon, count, _, _, expires = UnitAura(unit, index, filter)
            if not Plain(name) then return nil, true end
            if not name then return nil end
            return { icon = icon, count = count, expires = expires }
        end
    end)
    if not ok then return nil, true end
    if not aura then return nil, blocked end
    if not Plain(aura.icon) then return nil, true end
    if not aura.icon then return nil, true end
    aura.count = Number(aura.count) or 0
    aura.expires = Number(aura.expires) or 0
    return aura
end

function Auras.ShouldShow(unit, isTarget)
    if Setting("targetAuras") == false then return false end
    if isTarget then return true end
    if Setting("auraAllEnemies") ~= true then return false end
    local reaction = host.Units.Read(function() return UnitReaction("player", unit) end)
    return Plain(reaction) and type(reaction) == "number" and reaction <= 4
end

local function Filters(unit)
    local filters = {}
    if Setting("auraOwnDebuffs") ~= false then filters[#filters + 1] = "HARMFUL|PLAYER" end
    if Setting("auraOwnBuffs") ~= false then filters[#filters + 1] = "HELPFUL|PLAYER" end
    if Setting("auraCrowdControl") == true then filters[#filters + 1] = "HARMFUL|!PLAYER|CROWD_CONTROL" end
    if Setting("auraEnemyBuffs") == true then
        -- A nil unit prepares the group before the first target exists.
        local reaction = unit and host.Units.Read(function() return UnitReaction("player", unit) end)
        if not unit or (Plain(reaction) and type(reaction) == "number" and reaction <= 4) then
            filters[#filters + 1] = "HELPFUL|!PLAYER"
        end
    end
    return filters
end

function Auras.Read(unit, isTarget)
    if isTarget then unit = "target" end
    local filters = Filters(unit)
    local list = {}
    local now = GetTime()
    local limit = tonumber(Setting("auraLimit")) or 12
    for _, filter in ipairs(filters) do
        for index = 1, MAX_PER_FILTER do
            local aura, blocked = Read(unit, index, filter)
            if not aura and not blocked then break end
            if aura and (aura.expires <= 0 or aura.expires > now) then
                list[#list + 1] = aura
                if #list >= limit then return list end
            end
        end
    end
    return list
end

local function Label(parent, size)
    local text = parent:CreateFontString(nil, "OVERLAY")
    text:SetFont(STANDARD_TEXT_FONT, size, "OUTLINE")
    if text.SetSmoothScaling then text:SetSmoothScaling(true) end
    return text
end

local function StyleIcon(icon, size)
    icon:SetSize(size, size)
    local border = icon:CreateTexture(nil, "BACKGROUND")
    border:SetAllPoints()
    border:SetColorTexture(0.18, 0.12, 0.07, 1)
    icon.art = icon:CreateTexture(nil, "ARTWORK")
    icon.art:SetPoint("TOPLEFT", 1, -1)
    icon.art:SetPoint("BOTTOMRIGHT", -1, 1)
    icon.art:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon.time = Label(icon, math.max(8, math.floor(size * 0.48)))
    icon.time:SetPoint("CENTER", 0, -1)
    icon.stack = Label(icon, math.max(7, math.floor(size * 0.36)))
    icon.stack:SetPoint("TOPRIGHT", 0, 0)
    icon.stack:SetTextColor(1, 0.82, 0)
end

local function MakeIcon(row)
    local icon = CreateFrame("Frame", nil, row)
    StyleIcon(icon, IconSize())
    icon:Hide()
    return icon
end

-- During combat the client can withhold every aura index from Lua. The
-- built-in container can still draw them, including their timers and stacks.
-- Keep one target container, and move it with the target rather than
-- creating another batch of protected aura buttons on every plate.
local targetRow, owner
function Auras.SupportsTargetRow()
    return C_AuraContainerUtil ~= nil or AuraContainerInbound ~= nil
end

local function NewTargetRow(size, timers, stacks)
    local c = CreateFrame("AuraContainer", nil, UIParent, "CustomAuraContainerTemplate")
    c:Hide()
    c:SetUnit("target")
    local function Initialize(button)
        button:EnableMouse(false)
        StyleIcon(button, size)
        button:SetIcon(button.art)
        if timers then button:SetDurationText(button.time) end
        if stacks then button:SetApplicationCount(button.stack) end
    end
    local groups = {}
    return { frame = c, size = size, timers = timers, stacks = stacks, groups = groups, initialize = Initialize }
end

local function Detach()
    if owner then
        local c = targetRow.frame
        owner.arrowAnchor:ClearAllPoints()
        c:Hide()
        c:ClearAllPoints()
        c:SetParent(UIParent)
        owner = nil
    end
end

function Auras.PrepareTarget()
    if not Auras.SupportsTargetRow() then return end
    local size, timers, stacks = IconSize(), Setting("auraTimers") ~= false, Setting("auraStacks") ~= false
    if targetRow and (targetRow.timers ~= timers or targetRow.stacks ~= stacks) then
        Detach()
        targetRow.frame:SetEnabled(false)
        targetRow = nil
    end
    if Setting("targetAuras") == false then return end
    if not targetRow then
        local ok, row = pcall(NewTargetRow, size, timers, stacks)
        if not ok then return end
        targetRow = row
    end
    local c = targetRow.frame
    targetRow.scale = size / targetRow.size
    c:SetScale(targetRow.scale)
    local limit = tonumber(Setting("auraLimit")) or 12
    for i, filter in ipairs(Filters()) do
        if not targetRow.groups[filter] then
            c:AddAuraGroup(filter, filter, {
                initializeFrame = targetRow.initialize,
                maxFrameCount = limit,
                layout = { elementWidth = targetRow.size, elementHeight = targetRow.size, elementSpacing = GAP,
                    groupSpacing = GAP, lineSpacing = GAP, layoutIndex = i },
            })
            targetRow.groups[filter] = true
        end
        c:SetAuraGroupMaxFrameCount(filter, limit)
    end
    c:SetEnabled(true)
end

function Auras.UseTarget(plate)
    if not targetRow then return false end
    local c = targetRow.frame
    if owner ~= plate then
        Detach()
        Auras.Set(plate, {})
        owner = plate
        c:SetParent(plate)
    end
    local enabled = {}
    for _, filter in ipairs(Filters("target")) do enabled[filter] = true end
    for filter in pairs(targetRow.groups) do
        local show = enabled[filter] == true
        if c:IsAuraGroupEnabled(filter) ~= show then c:SetAuraGroupEnabled(filter, show) end
    end
    c:Show()
    return true
end

function Auras.IsManaged(plate)
    return owner ~= nil and owner == plate
end

local function Countdown(seconds)
    local rounded = math.ceil(seconds)
    if rounded < 60 then return tostring(rounded) end
    local minutes = math.floor(rounded / 60)
    if minutes >= 60 then return math.ceil(minutes / 60) .. "h" end
    return string.format("%d:%02d", minutes, rounded % 60)
end

local function PaintTime(icon, aura, now, preview)
    local seconds = preview and aura.remaining or (aura.expires > 0 and aura.expires - now)
    icon.time:SetText(Setting("auraTimers") ~= false and seconds and Countdown(math.max(0, seconds)) or "")
    icon.time:SetTextColor(1, seconds and seconds <= 3 and 0.35 or 0.96, seconds and seconds <= 3 and 0.2 or 0.9)
end

local function Paint(plate)
    local row = plate.auras
    local now = GetTime()
    for i, aura in ipairs(row.entries) do
        local icon = row.icons[i] or MakeIcon(row)
        row.icons[i] = icon
        local size = IconSize()
        icon:SetSize(size, size)
        icon.stack:SetFont(STANDARD_TEXT_FONT, math.max(7, math.floor(size * 0.36)), "OUTLINE")
        icon.time:SetFont(STANDARD_TEXT_FONT, math.max(8, math.floor(size * 0.48)), "OUTLINE")
        icon.art:SetTexture(aura.icon)
        icon.stack:SetText(Setting("auraStacks") ~= false and aura.count > 1 and tostring(aura.count) or "")
        PaintTime(icon, aura, now, row.preview)
        icon:Show()
    end
    for i = #row.entries + 1, #row.icons do row.icons[i]:Hide() end
    row:SetShown(#row.entries > 0)
end

function Auras.Build(plate)
    local row = CreateFrame("Frame", nil, plate)
    row.icons, row.entries = {}, {}
    row:Hide()
    plate.auras = row
    row:SetScript("OnUpdate", function(self, elapsed)
        if self.preview then return end
        self.elapsed = (self.elapsed or 0) + elapsed
        if self.elapsed < 0.1 then return end
        self.elapsed = 0
        local now, removed = GetTime(), false
        for i = #self.entries, 1, -1 do
            local expires = self.entries[i].expires
            if expires > 0 and expires <= now then
                table.remove(self.entries, i)
                removed = true
            end
        end
        if removed then
            Paint(plate)
            host.Plates.LayoutTop(plate, plate.health:IsShown())
        else
            for i, aura in ipairs(self.entries) do PaintTime(self.icons[i], aura, now, false) end
        end
    end)
end

function Auras.Set(plate, entries, preview)
    if owner == plate then Detach() end
    local row = plate.auras
    row.entries = entries or {}
    row.preview = preview
    row.elapsed = 0
    Paint(plate)
end

-- Rows fit the current bar width and grow upward. Each row is centered.
function Auras.Layout(plate, top)
    if owner == plate then
        local c = targetRow.frame
        c:SetFlowLayoutMaximumLineSize(plate:GetWidth() / targetRow.scale)
        c:ClearAllPoints()
        c:SetPoint("BOTTOM", top, "TOP", 0, GAP)
        return c
    end
    local row = plate.auras
    if not row:IsShown() then return top end
    local count = #row.entries
    local size = IconSize()
    local columns = math.max(1, math.floor((plate:GetWidth() + GAP) / (size + GAP)))
    columns = math.min(columns, count)
    local rows = math.ceil(count / columns)
    local width = columns * (size + GAP) - GAP
    row:SetSize(width, rows * (size + GAP) - GAP)
    row:ClearAllPoints()
    row:SetPoint("BOTTOM", top, "TOP", 0, GAP)
    for i = 1, count do
        local line = math.floor((i - 1) / columns)
        local column = (i - 1) % columns
        local inLine = math.min(columns, count - line * columns)
        local icon = row.icons[i]
        icon:ClearAllPoints()
        icon:SetPoint("TOP", row, "TOP", (column - (inLine - 1) / 2) * (size + GAP), -line * (size + GAP))
    end
    return row
end

function Auras.Clear(plate)
    Auras.Set(plate, {})
end
