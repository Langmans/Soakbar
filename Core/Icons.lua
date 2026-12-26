local _, ns = ...

-- A shield's icon, and the aura containers in which the game draws them.

---@type Addon
local Addon = ns

local TIME_HEIGHT = 3 -- of the bar with the time in an icon without a name
local TIME_WIDTH = 3 -- what the seconds get at the end of a row, in letters
local GROUP = "shields"

---Makes an icon's parts in a button of the game's, or in one of the example.
---@param button Frame
---@return AddonIcon
function Addon.MakeIcon(button)
    local box = CreateFrame("Frame", nil, button, "BackdropTemplate")
    box:SetAllPoints(button)
    Addon.DrawBox(box)
    local icon = box:CreateTexture(nil, "ARTWORK")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local bar = CreateFrame("StatusBar", nil, box)
    local name = bar:CreateFontString(nil, "OVERLAY")
    name:SetJustifyH("LEFT")
    name:SetWordWrap(false)
    return {
        button = button,
        icon = icon,
        bar = bar,
        name = name,
        time = bar:CreateFontString(nil, "OVERLAY"),
        entrances = {},
    }
end

---Dresses an icon in the settings: in a row its bar is the rest of the row, else a line over the icon's foot.
---@param icon AddonIcon
---@param size number
---@param row number? how wide the row with its name is; nil for the icon alone
---@param look AddonLook
function Addon:StyleIcon(icon, size, row, look)
    local profile, button = self.db.profile, icon.button
    button:SetSize(row or size, size)
    icon.icon:ClearAllPoints()
    icon.icon:SetPoint("LEFT", button, 1, 0)
    icon.icon:SetSize(size - 2, size - 2)
    icon.bar:ClearAllPoints()
    icon.bar:SetPoint("BOTTOMRIGHT", button, -1, 1)
    icon.bar:SetPoint("TOPLEFT", button, "BOTTOMLEFT", row and size or 1, row and size - 1 or TIME_HEIGHT + 1)
    icon.time:ClearAllPoints()
    icon.time:SetPoint(row and "RIGHT" or "CENTER", button, row and -4 or 0, 0)
    -- The time's own width is hidden in combat, so the name keeps clear of it by a fixed one.
    icon.name:ClearAllPoints()
    icon.name:SetPoint("LEFT", icon.bar, 4, 0)
    icon.name:SetPoint("RIGHT", icon.bar, -TIME_WIDTH * profile.fontSize, 0)
    icon.name:SetShown(row ~= nil)
    self:SetFont(icon.name, profile.fontSize)
    icon.bar:SetStatusBarTexture(look.file)
    icon.bar:SetStatusBarColor(unpack(look.color))
    self:SetFont(icon.time, profile.fontSize)
    icon.time:SetShown(profile.times)
end

---Gives the game an icon to draw a shield in.
---@param button AddonAuraButton
---@param size number
---@param row number? as StyleIcon's
---@param look AddonLook
function Addon:FillButton(button, size, row, look)
    button:EnableMouse(false)
    local icon = self.MakeIcon(button)
    self:StyleIcon(icon, size, row, look)
    button:SetIcon(icon.icon)
    button:SetDurationBar(icon.bar, { direction = Enum.StatusBarTimerDirection.RemainingTime })
    if row then button:SetSpellName(icon.name) end
    if self.db.profile.times then button:SetDurationText(icon.time) end
end

---The spells to look for: of every shield you want to see.
---@return table<number, boolean>
function Addon.ShownSpells()
    ---@type table<number, boolean>
    local spells = {}
    for _, shield in ipairs(Addon.SHIELDS) do
        if not Addon.db.profile.hidden[shield.key] then
            for _, id in ipairs(shield.spells) do
                spells[id] = true
            end
        end
    end
    return spells
end

---A container in which the game draws somebody's shields, still off. Not in combat.
---@param parent Frame
---@return AddonAuraContainer
function Addon.MakeContainer(parent)
    local container = CreateFrame("AuraContainer", nil, parent, "CustomAuraContainerTemplate") --[[@as AddonAuraContainer]]
    container:SetEditModePreviewEnabled(false)
    container:SetUnit("player") -- it wants somebody before it is switched
    container:SetEnabled(false)
    return container
end

---Points a container at somebody, and has it show their shields.
---@param container AddonAuraContainer
---@param unit string
function Addon.Watch(container, unit)
    container:SetEnabled(false)
    container:SetUnit(unit)
    container:SetEnabled(true)
    container:UpdateAllAuras()
end

---Says what a container shows, once: a button cannot be changed after it is made, so another look means a new
---container.
---@param container AddonAuraContainer
---@param options table the group's
---@param look AddonLook? only the shields that have it, in a group of their own
---@param index number? of that group
function Addon.AddShields(container, options, look, index)
    options.candidateFilters = { includeSpellIDs = look and look.spells or Addon.ShownSpells() }
    container:AddAuraGroup(GROUP .. (index or ""), "HELPFUL", options)
end

---@param container AddonAuraContainer?
function Addon.DropContainer(container)
    if not container then return end
    container:SetEnabled(false)
    container:Hide()
end
