local _, ns = ...

-- The look: ElvUI's own box, bar and font when it is there, else a plain dark box with our own bubble and
-- LibSharedMedia's font. A texture or font chosen in the options goes before both.
-- Our textures are light and grey, for a bar's own colour to go over; every addon with LibSharedMedia can use
-- them.

---@type Addon
local Addon = ns
---@type LibSharedMedia-3.0
local LSM = LibStub("LibSharedMedia-3.0")

Addon.OUTLINES = { none = "", thin = "OUTLINE", thick = "THICKOUTLINE" }

-- In Art\, painted by tools\textures.mjs.
local TEXTURES = { "Bubble", "Frost", "Ember", "Void", "Rune", "Stone" }
for _, texture in ipairs(TEXTURES) do
    LSM:Register(
        "statusbar",
        Addon.NAME .. " " .. texture,
        ("Interface\\AddOns\\%s\\Art\\%s"):format(Addon.NAME, texture)
    )
end

local WHITE = "Interface\\Buttons\\WHITE8X8"
local PLAIN = { bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 }

---ElvUI's shared fonts, bars and colours; nil without it.
---@return AddonElvMedia?
local function ElvMedia()
    if type(ElvUI) == "table" then
        return (ElvUI --[[@as AddonElvEngine[] ]])[1].media
    end
end

---@param kind string LibSharedMedia's
---@return string
function Addon.DefaultMedium(kind)
    if kind == "statusbar" then return Addon.NAME .. " " .. TEXTURES[1] end
    return LSM:GetDefault(kind) or ""
end

---@param frame Frame
function Addon.DrawBox(frame)
    if ElvMedia() then
        -- ElvUI leaves it alone after: a box in an aura button is closed to addons once it is made.
        (frame --[[@as AddonElvFrame]]):SetTemplate("Default", nil, true)
        return
    end
    local box = frame --[[@as BackdropTemplate]]
    box:SetBackdrop(PLAIN)
    box:SetBackdropColor(0.08, 0.08, 0.08, 0.85)
    box:SetBackdropBorderColor(0, 0, 0, 1)
end

---@param name string? of LibSharedMedia; nil for the bar's
---@return string file
---@return string? texture which of our own it is
function Addon:BarTexture(name)
    local elv, chosen = ElvMedia(), name or self.db.profile.texture
    if elv and not chosen then return elv.normTex end
    local medium = chosen or Addon.DefaultMedium("statusbar")
    local file = LSM:Fetch("statusbar", medium) --[[@as string]]
    return file, medium:match("^" .. Addon.NAME .. " (%a+)$")
end

---@param text FontString
---@param size number
function Addon:SetFont(text, size)
    local elv, chosen = ElvMedia(), self.db.profile.font
    local file = elv and not chosen and elv.normFont or LSM:Fetch("font", chosen or Addon.DefaultMedium("font")) --[[@as string]]
    text:SetFont(file, size, self.OUTLINES[self.db.profile.outline])
end
