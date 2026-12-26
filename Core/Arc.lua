local _, ns = ...

-- The half circle, in place of the bar: left or right of your character, the same shape as the arcs of
-- Lightsworn's Combat Tracker and a size larger. Its fill is what your shields still take, in the bar's own
-- texture; the light line along its outer edge is the time of the shield that runs out first.
-- Bars only run out straight. So the fill and the line are textures seen through a bar of no colour that the game
-- fills to the right height (Fill.lua), and the fill through the half circle too.

---@type Addon
local Addon = ns
local Alive = LibStub("LibComeAlive-1.0") --[[@as LibComeAlive]]

local ART = ("Interface\\AddOns\\%s\\Art\\arc-%%s-%%s"):format(Addon.NAME)
local CLAMP = "CLAMPTOBLACKADDITIVE"

-- All in the radius of the half circle. What its drawing shows: from so far from the middle to so far, and up
-- and down.
local BOX = { left = 0.55, right = 1.15, half = 0.9 }
local FILL_REACH, RIM_REACH = 0.744, 0.752 -- how high the fill and the rim come above the middle
-- Where the text above the half circle and the rows under it begin, from the box's inner corners.
Addon.ARC_INSET = { x = 0.07, y = 0.11 }

---Which side the half circle is on: -1 left, 1 right, nil for a straight bar.
---@return number?
function Addon:ArcSide()
    local shape = self.db.profile.shape
    return shape == "arcLeft" and -1 or shape == "arcRight" and 1 or nil
end

---@param radius number
---@return number width
---@return number height
function Addon.ArcSize(radius)
    return math.floor((BOX.right - BOX.left) * radius + 0.5), math.floor(2 * BOX.half * radius + 0.5)
end

---How far the box's middle is from the character's.
---@param radius number
---@return number
function Addon.ArcOffset(radius)
    return (BOX.left + BOX.right) / 2 * radius
end

---How large the bar behind the fill or the line is.
---@param reach number
---@return number width
---@return number height
local function LevelSize(reach)
    local radius = Addon.db.profile.radius
    return (BOX.right - BOX.left) * radius, 2 * reach * radius
end

---The line along the outer edge, in an aura button of the game's or in the example.
---@param parent Frame
---@return AddonArcRim
function Addon.MakeRim(parent)
    local line = parent:CreateTexture(nil, "OVERLAY")
    line:SetAllPoints(Addon.tracker.frame)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetPoint("CENTER", Addon.tracker.frame)
    return { line = line, bar = bar, mask = Alive:Reveal(bar, line, 1, 1) }
end

---@param rim AddonArcRim
function Addon:StyleRim(rim)
    rim.line:SetTexture(ART:format("rim", self:ArcSide() == -1 and "left" or "right"))
    local width, height = LevelSize(RIM_REACH)
    rim.bar:SetSize(width, height)
    rim.mask:SetSize(width, height)
end

---Makes the half circle, once.
---@param parent Frame
---@return AddonArc
function Addon.MakeArc(parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints(Addon.tracker.frame)
    local back = frame:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(frame)
    back:SetVertexColor(0, 0, 0, 0.6)
    local cut = frame:CreateMaskTexture()
    cut:SetAllPoints(frame)
    return { frame = frame, back = back, cut = cut, fill = Addon.MakeFill(frame, false, cut) }
end

---Dresses the half circle in the settings, or hides it for the straight bar.
function Addon:StyleArc()
    local arc, side = self.tracker.arc, self:ArcSide()
    arc.frame:SetShown(side ~= nil)
    local width, height = LevelSize(FILL_REACH)
    self:StyleFill(arc.fill, width, height, side ~= nil)
    if not side then return end
    local ending = side == -1 and "left" or "right"
    arc.back:SetTexture(ART:format("back", ending))
    arc.cut:SetTexture(ART:format("fill", ending), CLAMP, CLAMP)
    -- The bar's texture on its end: what was left is below, what was on top is on the outer side.
    local outer, inner = side == 1 and 1 or 0, side == 1 and 0 or 1
    arc.fill.paint:SetTexCoord(1, outer, 0, outer, 1, inner, 0, inner)
    -- A light's file stands up already, its top on the right.
    for _, light in ipairs({ arc.fill.light, arc.fill.wild }) do
        light:SetTexCoord(inner, outer, 0, 1)
    end
    if arc.example then self:StyleRim(arc.example) end
end
