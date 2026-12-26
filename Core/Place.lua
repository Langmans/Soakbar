local _, ns = ...

-- Where the tracker stands, and what you move it with: ElvUI, EllesmereUI, BlizzMove or the game's Edit Mode.

---@type Addon
local Addon = ns
local L = Addon.L
---@type LibEditMode
local LEM = LibStub("LibEditMode")

-- Where it starts, by the shape in use. The bar: below the character, and below the rings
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
    speed = { name = L.SPEED, min = 0.25, max = 3, step = 0.25 },
    partySize = { name = L.ICON_SIZE, min = 14, max = 48, step = 1 },
    partyGap = { name = L.PARTY_GAP, min = -100, max = 200, step = 2 },
}

---Puts the tracker in its place: every shape has its own.
function Addon:Place()
    local side = self:ArcSide()
    DEFAULT.x = side and side * self.ArcOffset(self.db.profile.radius) or 0
    DEFAULT.y = side and 0 or BAR_Y
    self.place:Use(side and self.db.profile.shape or nil, DEFAULT)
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
    self.place = LibStub("LibPutItThere-1.0"):New({
        frame = self.tracker.frame,
        key = self.Global("Mover"),
        addon = self.NAME,
        title = self.NAME,
        default = DEFAULT,
        way = self.db.profile.mover,
        ---@param spot string
        ---@return LibPutItThereSpot?
        get = function(spot)
            return self.db.profile.places[spot]
        end,
        ---@param spot string
        ---@param where LibPutItThereSpot?
        set = function(spot, where)
            self.db.profile.places[spot] = where
        end,
        settings = {
            Setting("radius"),
            Setting("width"),
            Setting("height"),
            Setting("iconSize"),
            Setting("fontSize"),
        },
        ---@param on boolean
        onEdit = function(on)
            self:SetEditing(on)
        end,
    })
    self:Place()
end
