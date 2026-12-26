local _, ns = ...

-- Each shield its own texture and colour: on its row, and on the bar while it is on you. In combat only the game
-- knows which shields those are. So a row's look is that of its aura group, and the bar gets a cover: a slot per
-- look with a texture as large as the bar, which the game shows with the shield. The bar's own level says how much
-- of it is seen (Fill.lua). Shields that look the same share a group, as the game makes ten buttons for each.

---@type Addon
local Addon = ns

-- At first: the kind of magic, in the textures of Style.lua.
local HOLY, GOLD, ICE = { 1, 0.9, 0.6 }, { 1, 0.75, 0.25 }, { 0.5, 0.8, 1 }
local SHADOW, FEL = { 0.6, 0.35, 0.9 }, { 0.5, 0.9, 0.3 }
---@type table<string, { texture: string, color: number[] }>
local LOOKS = {
    powerWordShield = { texture = "Bubble", color = HOLY },
    divineAegis = { texture = "Bubble", color = HOLY },
    contingencyPlan = { texture = "Bubble", color = HOLY },
    sealOfFury = { texture = "Stone", color = GOLD },
    templarsBulwark = { texture = "Stone", color = GOLD },
    iceBarrier = { texture = "Frost", color = ICE },
    manaShield = { texture = "Rune", color = { 0.65, 0.5, 1 } },
    fireWard = { texture = "Ember", color = { 1, 0.45, 0.15 } },
    frostWard = { texture = "Frost", color = ICE },
    sacrifice = { texture = "Void", color = SHADOW },
    shadowWard = { texture = "Void", color = SHADOW },
    spellstone = { texture = "Rune", color = FEL },
    potions = { texture = "Bubble", color = FEL },
    other = { texture = "Stone", color = { 0.75, 0.75, 0.8 } },
}

---The texture's name in LibSharedMedia and the colour a shield has, chosen or at first.
---@param key string the shield's
---@return string texture
---@return number[] color
function Addon:ShieldLook(key)
    local chosen, first = self.db.profile.looks[key], LOOKS[key]
    return chosen.texture or Addon.NAME .. " " .. first.texture, chosen.color or first.color
end

---@param key string the shield's
---@param field "texture"|"color"
---@param value string|number[]
function Addon:SetShieldLook(key, field, value)
    self.db.profile.looks[key][field] = value
    self:QueueLayout()
end

function Addon:ResetLooks()
    wipe(self.db.profile.looks)
    self:QueueLayout()
end

---What a shield is drawn with: its own look, or the bar's.
---@param key string? the shield's; nil for the bar's
---@return AddonLook
function Addon:LookOf(key)
    local profile = self.db.profile
    local name, color = nil, profile.color
    if key and profile.ownLooks then
        name, color = self:ShieldLook(key)
    end
    local file, texture = self:BarTexture(name)
    return { file = file, texture = texture, color = color, spells = {} }
end

---The looks of the shields, in the order of the list, each with the spells of all that have it.
---@param all boolean also of the shields without a row
---@return AddonLook[]
---@return string signature changes when one of them does
function Addon:Looks(all)
    ---@type AddonLook[]
    local looks = {}
    ---@type table<string, AddonLook>
    local same = {}
    ---@type string[]
    local parts = {}
    for _, shield in ipairs(self.SHIELDS) do
        if all or not self.db.profile.hidden[shield.key] then
            local look = self:LookOf(shield.key)
            local id = look.file .. " " .. table.concat(look.color, " ")
            parts[#parts + 1] = shield.key .. " " .. id
            if not same[id] then
                same[id], looks[#looks + 1] = look, look
            end
            for _, spell in ipairs(shield.spells) do
                same[id].spells[spell] = true
            end
        end
    end
    return looks, table.concat(parts, "\n")
end

---Lays the looks over a fill, each while the game sees a shield that has it. The first in the list is on top.
---@param container AddonAuraContainer as large as the fill, still off
---@param fill AddonFill
---@param side number? as ArcSide's
function Addon:Cover(container, fill, side)
    local looks = self:Looks(true)
    local level = container:GetFrameLevel()
    for index, look in ipairs(looks) do
        container:AddAuraSlot("look" .. index, "HELPFUL", {
            candidateFilters = { includeSpellIDs = look.spells },
            ---@param button AddonAuraButton
            initializeFrame = function(button)
                button:SetAllPoints(container)
                button:SetFrameLevel(level + #looks - index + 1)
                button:EnableMouse(false)
                self:DrawLook(button, fill, look, side)
            end,
        })
    end
end
