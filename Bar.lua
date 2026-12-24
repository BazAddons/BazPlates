-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazPlates: a bar in the BazSkin look
--
-- The health bar and the cast bar. The size set is the fill's; the border
-- is drawn around it. Values go straight to the game's StatusBar
-- (bar.fill), which accepts secret values, so health and cast times are
-- shown without this code ever reading them.
---------------------------------------------------------------------------
local host = BazPlates
local Skin = host.BazSkin

-- A thin plate border: the BazSkin bands with small corner cuts. Plates.lua
-- matches its target and aggro rings to this.
local CHAMFER = 2

function host.CreateBar(parent)
    local bar = CreateFrame("Frame", nil, parent)
    bar.border = Skin.CreateBorder(bar, { fillAlpha = 0.85, chamfer = CHAMFER, bands = Skin.BAR_BORDER })
    bar.inset = Skin.BorderThickness(1, Skin.BAR_BORDER)

    local fill = CreateFrame("StatusBar", nil, bar)
    fill:SetPoint("TOPLEFT", bar.inset, -bar.inset)
    fill:SetPoint("BOTTOMRIGHT", -bar.inset, bar.inset)
    Skin.ApplyBarTexture(fill)
    fill:SetMinMaxValues(0, 1)
    fill:SetValue(1)
    fill:SetFrameLevel(bar:GetFrameLevel() + 1)
    bar.fill = fill

    bar.text = fill:CreateFontString(nil, "OVERLAY")
    -- Smooth scaled, like the game's plate text, so it stays sharp as the
    -- game rescales plates with distance.
    if bar.text.SetSmoothScaling then bar.text:SetSmoothScaling(true) end
    bar.text:SetPoint("LEFT", 2, 0)
    bar.text:SetPoint("RIGHT", -2, 0)
    bar.text:SetWordWrap(false)
    bar.text:SetFont(STANDARD_TEXT_FONT, 8, "OUTLINE")

    function bar:GetInset() return self.inset end

    -- The fill's size; the frame grows by the border on every side.
    function bar:SetBarSize(width, height)
        self:SetSize(width + self.inset * 2, height + self.inset * 2)
    end

    function bar:SetValue(value, max)
        self.fill:SetMinMaxValues(0, max or 1)
        self.fill:SetValue(value or 0)
    end

    function bar:SetFillColor(color)
        if color then self.fill:SetStatusBarColor(color[1], color[2], color[3], color[4] or 1) end
    end

    function bar:SetText(text) self.text:SetText(text or "") end

    -- Takes a secret spell name: SetFormattedText draws text we may not read.
    function bar:SetFormattedText(format, ...) self.text:SetFormattedText(format, ...) end

    function bar:SetTextStyle(font, size)
        self.text:SetFont(font or STANDARD_TEXT_FONT, size or 8, "OUTLINE")
    end

    return bar
end
