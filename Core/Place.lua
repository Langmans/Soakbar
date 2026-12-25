local _, ns = ...

-- Where the tracker stands: put there in the game's Edit Mode, for each of its layouts.

---@type Addon
local Addon = ns
local L = Addon.L
---@type LibEditMode
local LEM = LibStub("LibEditMode")

-- Where Edit Mode puts it back to, by the shape in use. The bar: below the character, and below the rings
-- another addon of ours, Lightsworn's Combat Tracker, has there. A half circle: round the character.
local BAR_Y = -235
local DEFAULT = { point = "CENTER", x = 0, y = BAR_Y }

-- The sliders, there and in the options: the profile's field, its text, and from where to where.
---@type table<string, AddonSlider>
Addon.SLIDERS = {
    radius = { name = L.RADIUS, min = 110, max = 300, step = 5 },
    width = { name = L.WIDTH, min = 60, max = 400, step = 2 },
    height = { name = L.HEIGHT, min = 6, max = 40, step = 1 },
    iconSize = { name = L.ICON_SIZE, min = 14, max = 48, step = 1 },
    fontSize = { name = L.FONT_SIZE, min = 8, max = 24, step = 1 },
}

---What the place in an Edit Mode layout is kept under: every shape has its own.
---@param layout string
---@return string
local function Key(layout)
    return Addon:ArcSide() and layout .. "\n" .. Addon.db.profile.shape or layout
end

---Puts the tracker where it stands in Edit Mode's layout of now.
function Addon:Place()
    local side = self:ArcSide()
    DEFAULT.x = side and side * self.ArcOffset(self.db.profile.radius) or 0
    DEFAULT.y = side and 0 or BAR_Y
    local place = self.db.profile.places[Key(LEM:GetActiveLayoutName() or "")] or DEFAULT
    local frame = self.tracker.frame
    frame:ClearAllPoints()
    frame:SetPoint(place.point, place.x, place.y)
end

---@param key string
---@return LibEditModeSetting
local function Setting(key)
    local slider = Addon.SLIDERS[key]
    return {
        kind = LEM.SettingType.Slider,
        name = slider.name,
        default = Addon.DEFAULTS.profile[key] --[[@as number]],
        minValue = slider.min,
        maxValue = slider.max,
        valueStep = slider.step,
        get = function()
            return Addon.db.profile[key] --[[@as number]]
        end,
        ---@param _ string the layout
        ---@param value number
        set = function(_, value)
            Addon:Set(key, value)
        end,
    }
end

function Addon:SetupPlace()
    local frame = self.tracker.frame
    self:Place()
    ---@param _ Frame
    ---@param layout string
    ---@param point string
    ---@param x number
    ---@param y number
    LEM:AddFrame(frame, function(_, layout, point, x, y)
        self.db.profile.places[Key(layout)] = { point = point, x = x, y = y }
    end, DEFAULT, self.NAME)
    LEM:AddFrameSettings(
        frame,
        { Setting("radius"), Setting("width"), Setting("height"), Setting("iconSize"), Setting("fontSize") }
    )
    LEM:RegisterCallback("layout", function()
        self:Place()
    end)
    LEM:RegisterCallback("enter", function()
        self:SetEditing(true)
    end)
    LEM:RegisterCallback("exit", function()
        self:SetEditing(false)
    end)
end
