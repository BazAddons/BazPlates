-- Model only the public container interface. No aura values are readable.
local create = CreateFrame
local row, reads, created = nil, 0, 0
C_AuraContainerUtil = {}
C_Secrets = {
    HasSecretRestrictions = function() return true end,
    ShouldAurasBeSecret = function() return true end,
    ShouldUnitAuraIndexBeSecret = function() reads = reads + 1; return true end,
}
C_UnitAuras = { GetAuraDataByIndex = function() reads = reads + 1; error("restricted") end }
function CreateFrame(kind, name, parent, template)
    local f = create(kind, name, parent)
    f.template = template
    if kind ~= "AuraContainer" then return f end
    assert(template == "CustomAuraContainerTemplate")
    row, created = f, created + 1
    f.groups = {}
    function f:SetUnit(unit) self.unit = unit end
    function f:SetEnabled(v) self.enabled = v end
    function f:AddAuraGroup(key, filter, opts)
        assert(not self.groups[key] and opts.layout.elementWidth == opts.layout.elementHeight)
        local button = create("Button", nil, self)
        function button:SetIcon(t) self.iconTexture = t end
        function button:SetDurationText(t) self.timerLabel = t end
        function button:SetApplicationCount(t) self.countLabel = t end
        opts.initializeFrame(button)
        self.groups[key] = { enabled = true, filter = filter, button = button }
    end
    function f:SetAuraGroupMaxFrameCount(key, n) self.groups[key].max = n end
    function f:SetAuraGroupEnabled(key, v) self.groups[key].enabled = v end
    function f:IsAuraGroupEnabled(key) return self.groups[key].enabled end
    return f
end
local host = BazPlates
host.AddToSettings = function() end
TestFire("ADDON_LOADED", "BazPlates")
TestFire("PLAYER_LOGIN")
assert(row and row.unit == "target" and row.enabled and not row:IsShown())
local group = row.groups["HARMFUL|PLAYER"]
assert(group.button.iconTexture and group.button.timerLabel and group.button.countLabel)
local function add(token)
    TestUnits[token] = {name = "Gnoll", reaction = 2, health = 63, max = 100, level = 21}
    TestNamePlate(token)
    TestFire("NAME_PLATE_UNIT_ADDED", token)
    return host.Plates:Find(token)
end
local function target(token)
    TestTarget, TestUnits.target = token, TestUnits[token]
    TestFire("PLAYER_TARGET_CHANGED")
end
local a, b = add("nameplate1"), add("nameplate2")
TestCombat = true
TestFire("PLAYER_REGEN_DISABLED")
target("nameplate1")
TestFire("UNIT_AURA", "target")
TestFire("UNIT_AURA", "nameplate1")
assert(row:IsVisible() and row:GetParent() == a and not a.auras:IsShown())
assert(a.arrowAnchor.template == "DisableUntrustedLayoutScriptsTemplate")
assert(select(2,a.arrowAnchor:GetPoint()) == row and select(2,row:GetPoint()) == a.name)
target("nameplate2")
assert(row:GetParent() == b and created == 1 and reads == 0)
assert(select(2,a.arrowAnchor:GetPoint()) == a.name)
TestCombat = false
host:Set("auraOwnDebuffs", false)
assert(not group.enabled)
host:Set("auraOwnDebuffs", true)
host:Set("auraSize", 26)
host:Set("auraLimit", 4)
assert(group.enabled and group.max == 4 and row.scale == 26/19 and created == 1)
host:Set("auraTimers", false)
assert(not row.groups["HARMFUL|PLAYER"].button.timerLabel and row:GetParent() == b)
host:Set("targetAuras", false)
assert(not row:IsShown() and row:GetParent() == UIParent)
host:Set("targetAuras", true)
assert(row:IsVisible() and row:GetParent() == b)
TestFire("NAME_PLATE_UNIT_REMOVED", "nameplate2")
assert(not row:IsShown() and row:GetParent() == UIParent and reads == 0)
print("native target auras, combat, filters, arrow layout and plate reuse passed")
