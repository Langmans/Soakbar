local _, ns = ...

-- A bar with what your shields still take together, and under it a row per shield: icon, name and time. In combat
-- the game hides both from addons, but draws them: a bar may be given a hidden number, and an aura container
-- shows the buffs it is told to look for. So nothing here asks whether there is a shield. The gate does: a bar
-- one point long that the game fills whole once your shields take more than its start. All the rest hangs in a
-- frame as large as that fill, which cuts off what is outside it: below that there is nothing to see.

---@type Addon
local Addon = ns

local tracker = {
    ---@type AddonIcon[]
    examples = {},
} --[[@as AddonTracker]]
Addon.tracker = tracker

local LAYOUT_DELAY = 0.3 -- seconds to gather a burst of changes to the settings
local GAP = 4 -- between the bar and the icons, and between two icons
local TIME_HEIGHT = 3 -- of the bar with the time in an icon without a name
local TIME_WIDTH = 3 -- what the seconds get at the end of a row, in letters
local MOST_ICONS = 6
local GROUP = "shields"
local GATE_ROOM = 40 -- what the gate is higher than the tracker, for text that sticks out

-- The example: three shields that run out, over and over.
local EXAMPLES = {
    { spell = 17, amount = 0.6, seconds = 12 },
    { spell = 11426, amount = 0.3, seconds = 20 },
    { spell = 543, amount = 0.1, seconds = 9 },
}

-- Your health when it could last be read, and where the bar is full.
local health, full = 0, 1
local testing, editing = false, false
local waiting = false -- a new layout is on its way
local late = false -- one was asked for in combat
local started = 0 -- when the example began

---Whether a value may be looked at: in combat the game hides some.
---@param value number
---@return boolean
local function Readable(value)
    return not issecretvalue(value)
end

---Puts an amount on the bar.
---@param amount number may be hidden
local function ShowAmount(amount)
    local most = full
    if Readable(amount) and amount > full then most = amount end
    tracker.gate:SetValue(amount)
    for _, bar in ipairs(tracker.levels) do
        bar:SetMinMaxValues(0, most)
        bar:SetValue(amount)
    end
    tracker.amount:SetText(AbbreviateNumbers(amount))
end

---Reads what the game says now, or leaves it to the example.
local function Update()
    local most = UnitHealthMax("player")
    if Readable(most) then health = most end
    full = math.max(1, health * Addon.db.profile.full / 100)
    local example = testing or editing
    local from = example and 0 or math.floor(health * Addon.db.profile.from / 100)
    tracker.gate:SetMinMaxValues(from, from + 1)
    if not example then ShowAmount(UnitGetTotalAbsorbs("player")) end
end

---Makes an icon's parts in a button of the game's, or in one of the example.
---@param button Frame
---@return AddonIcon
local function MakeIcon(button)
    local box = CreateFrame("Frame", nil, button, "BackdropTemplate")
    box:SetAllPoints(button)
    Addon.DrawBox(box)
    local icon = box:CreateTexture(nil, "ARTWORK")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local bar = CreateFrame("StatusBar", nil, box)
    local name = bar:CreateFontString(nil, "OVERLAY")
    name:SetJustifyH("LEFT")
    name:SetWordWrap(false)
    return { button = button, icon = icon, bar = bar, name = name, time = bar:CreateFontString(nil, "OVERLAY") }
end

---How wide a shield is: a whole row with its name, or the icon alone.
---@return number
local function IconWidth()
    local profile = Addon.db.profile
    return profile.names and profile.width or profile.iconSize
end

---Dresses an icon in the settings: with a name its bar is the rest of the row, without one a line over its foot.
---@param icon AddonIcon
local function StyleIcon(icon)
    local profile = Addon.db.profile
    local names, size, button = profile.names, profile.iconSize, icon.button
    button:SetSize(IconWidth(), size)
    icon.icon:ClearAllPoints()
    icon.icon:SetPoint("LEFT", button, 1, 0)
    icon.icon:SetSize(size - 2, size - 2)
    icon.bar:ClearAllPoints()
    icon.bar:SetPoint("BOTTOMRIGHT", button, -1, 1)
    icon.bar:SetPoint("TOPLEFT", button, "BOTTOMLEFT", names and size or 1, names and size - 1 or TIME_HEIGHT + 1)
    icon.time:ClearAllPoints()
    icon.time:SetPoint(names and "RIGHT" or "CENTER", button, names and -4 or 0, 0)
    -- The time's own width is hidden in combat, so the name keeps clear of it by a fixed one.
    icon.name:ClearAllPoints()
    icon.name:SetPoint("LEFT", icon.bar, 4, 0)
    icon.name:SetPoint("RIGHT", icon.bar, -TIME_WIDTH * profile.fontSize, 0)
    icon.name:SetShown(names)
    Addon:SetFont(icon.name, profile.fontSize)
    icon.bar:SetStatusBarTexture(Addon:BarTexture())
    icon.bar:SetStatusBarColor(unpack(profile.color))
    Addon:SetFont(icon.time, profile.fontSize)
    icon.time:SetShown(profile.times)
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

---Where the rows begin: under the bar, or past the lower end of a half circle, away from the character.
---@return "TOPLEFT"|"TOPRIGHT" point of the rows
---@return "BOTTOMLEFT"|"BOTTOMRIGHT" to of the tracker
---@return number x
---@return number y
local function RowsStart()
    local side, inset, radius = Addon:ArcSide(), Addon.ARC_INSET, Addon.db.profile.radius
    if not side then return "TOPLEFT", "BOTTOMLEFT", 0, -GAP end
    local x, y = side * inset.x * radius, inset.y * radius - GAP
    if side < 0 then return "TOPRIGHT", "BOTTOMRIGHT", x, y end
    return "TOPLEFT", "BOTTOMLEFT", x, y
end

---Has the game draw some of the shields. A button cannot be changed once it is made, so another look means a new
---container.
---@param options table the group's
---@return AddonAuraContainer
local function Container(options)
    local container = CreateFrame("AuraContainer", nil, tracker.frame, "CustomAuraContainerTemplate") --[[@as AddonAuraContainer]]
    local point, to, x, y = RowsStart()
    container:SetPoint(point, tracker.frame, to, x, y)
    container:SetEditModePreviewEnabled(false)
    container:SetFlowLayoutAxis(AnchorUtil.FlowLayoutAxis[Addon.db.profile.names and "Vertical" or "Horizontal"])
    container:SetFlowLayoutAnchorPoint(point)
    container:SetFlowLayoutGrowthDirection(
        AnchorUtil.FlowDirection[point == "TOPRIGHT" and "Left" or "Right"],
        AnchorUtil.FlowDirection.Down
    )
    container:SetUnit("player")
    container:SetEnabled(false)
    options.candidateFilters = { includeSpellIDs = Addon.ShownSpells() }
    container:AddAuraGroup(GROUP, "HELPFUL", options)
    container:SetEnabled(true)
    container:UpdateAllAuras()
    return container
end

---@param container AddonAuraContainer?
local function Drop(container)
    if not container then return end
    container:SetEnabled(false)
    container:Hide()
end

---Has the game show the time of the shield that runs out first along the half circle.
local function MakeRim()
    Drop(tracker.rim)
    tracker.rim = nil
    if testing or editing or not Addon:ArcSide() or not Addon.db.profile.times then return end
    tracker.rim = Container({
        maxFrameCount = 1,
        sortMethod = AuraContainerSortMethod.Expiration,
        ---@param button AddonAuraButton
        initializeFrame = function(button)
            button:EnableMouse(false)
            button:SetSize(1, 1)
            local rim = Addon.MakeRim(button)
            Addon:StyleRim(rim)
            button:SetDurationBar(rim.bar, { direction = Enum.StatusBarTimerDirection.RemainingTime })
        end,
    })
end

---Has the game show a row or an icon per shield.
local function MakeIcons()
    local profile = Addon.db.profile
    Drop(tracker.container)
    tracker.container = nil
    if testing or editing or not profile.icons then return end
    tracker.container = Container({
        maxFrameCount = MOST_ICONS,
        layout = { elementWidth = IconWidth(), elementHeight = profile.iconSize, elementSpacing = GAP },
        ---@param button AddonAuraButton
        initializeFrame = function(button)
            button:EnableMouse(false)
            local icon = MakeIcon(button)
            StyleIcon(icon)
            button:SetIcon(icon.icon)
            button:SetDurationBar(icon.bar, { direction = Enum.StatusBarTimerDirection.RemainingTime })
            if profile.names then button:SetSpellName(icon.name) end
            if profile.times then button:SetDurationText(icon.time) end
        end,
    })
end

---A new layout a little later, once for all changes until then.
function Addon:QueueLayout()
    if waiting then return end
    waiting = true
    C_Timer.After(LAYOUT_DELAY, function()
        waiting = false
        self:Layout()
    end)
end

---@param key string a field of the profile
---@param value boolean|number|string|number[]
function Addon:Set(key, value)
    self.db.profile[key] = value
    self:QueueLayout()
end

---@param key string a shield's
---@param shown boolean
function Addon:ShowShield(key, shown)
    self.db.profile.hidden[key] = not shown
    self:QueueLayout()
end

---Moves the example on: every shield goes down with its time, and starts anew.
local function MoveExample()
    local left, soonest, rim = 0, math.huge, 0
    for index, example in ipairs(EXAMPLES) do
        local share = 1 - (GetTime() - started) % example.seconds / example.seconds
        left = left + share * example.amount
        if share * example.seconds < soonest then
            soonest, rim = share * example.seconds, share
        end
        local icon = tracker.examples[index]
        icon.bar:SetValue(share)
        icon.time:SetText(("%d"):format(math.ceil(share * example.seconds)))
    end
    if tracker.arc.example then tracker.arc.example.bar:SetValue(rim) end
    ShowAmount(math.floor(full * left + 0.5))
end

---Shows the example's icons as the settings have them, or hides them.
---@param on boolean
local function LayoutExample(on)
    local profile = Addon.db.profile
    local step = profile.iconSize + GAP
    local point, to, startX, startY = RowsStart()
    for index, example in ipairs(EXAMPLES) do
        local x, y = (index - 1) * step, 0
        if profile.names then
            x, y = 0, -x
        elseif point == "TOPRIGHT" then
            x = -x
        end
        local icon = tracker.examples[index]
        if on and not icon then
            icon = MakeIcon(CreateFrame("Frame", nil, tracker.frame))
            icon.icon:SetTexture(C_Spell.GetSpellTexture(example.spell))
            icon.name:SetText(C_Spell.GetSpellName(example.spell))
            icon.bar:SetMinMaxValues(0, 1)
            tracker.examples[index] = icon
        end
        if icon then
            StyleIcon(icon)
            icon.button:ClearAllPoints()
            icon.button:SetPoint(point, tracker.frame, to, startX + x, startY + y)
            icon.button:SetShown(on and profile.icons)
        end
    end
    local arc = tracker.arc
    if on and not arc.example then
        arc.example = Addon.MakeRim(arc.frame)
        arc.example.bar:SetMinMaxValues(0, 1)
        Addon:StyleRim(arc.example)
    end
    if arc.example then
        arc.example.bar:SetShown(on)
        arc.example.line:SetShown(on and profile.times)
    end
    tracker.frame:SetScript("OnUpdate", on and MoveExample or nil)
end

---Dresses the bar or the half circle in the settings, and puts it in its place.
function Addon:StyleBar()
    local profile, side, amount = self.db.profile, self:ArcSide(), tracker.amount
    local width, height = profile.width, profile.height
    if side then
        width, height = self.ArcSize(profile.radius)
    end
    tracker.frame:SetSize(width, height)
    tracker.gate:SetSize(width, height + GATE_ROOM)
    tracker.box:SetShown(not side)
    self:StyleArc()
    amount:ClearAllPoints()
    if side then
        -- Above the upper end.
        local x, y = side * self.ARC_INSET.x * profile.radius, -self.ARC_INSET.y * profile.radius
        amount:SetPoint(
            side < 0 and "BOTTOMRIGHT" or "BOTTOMLEFT",
            tracker.frame,
            side < 0 and "TOPRIGHT" or "TOPLEFT",
            x,
            y
        )
    else
        amount:SetPoint("CENTER", tracker.frame)
    end
    tracker.bar:SetStatusBarTexture(self:BarTexture())
    tracker.bar:SetStatusBarColor(unpack(profile.color))
    self:SetFont(amount, profile.fontSize)
    amount:SetShown(profile.amount)
end

---Brings everything in line with the settings. In combat the icons cannot be made: its end does it then.
function Addon:Layout()
    late = InCombatLockdown()
    if late then return end
    self:StyleBar()
    self:Place()
    MakeIcons()
    MakeRim()
    self:UpdateAuraBars()
    LayoutExample(testing or editing)
    Update()
end

---Starts or ends the example, as moving the tracker and the command ask for.
local function UpdateExample()
    started = GetTime()
    Addon:Layout()
    if testing or editing then MoveExample() end
end

---Shows the example, or no longer. Not in combat, where the real thing could not come back.
function Addon:ToggleTest()
    if InCombatLockdown() then return end
    testing = not testing
    UpdateExample()
end

---@param on boolean you are moving frames
function Addon:SetEditing(on)
    editing = on
    UpdateExample()
end

---Another profile, or this one anew.
function Addon:OnProfile()
    self:QueueLayout()
end

---Makes the frames, once, and listens.
function Addon:OnEnable()
    local frame = CreateFrame("Frame", self.Global("Frame"), UIParent)
    frame:SetFrameStrata("LOW")
    local gate = CreateFrame("StatusBar", nil, frame)
    gate:SetPoint("CENTER")
    gate:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    gate:SetStatusBarColor(0, 0, 0, 0)
    local clip = CreateFrame("Frame", nil, frame)
    clip:SetAllPoints(gate:GetStatusBarTexture())
    clip:SetClipsChildren(true)
    local box = CreateFrame("Frame", nil, clip, "BackdropTemplate")
    box:SetAllPoints(frame)
    self.DrawBox(box)
    local bar = CreateFrame("StatusBar", nil, box)
    bar:SetPoint("TOPLEFT", box, 1, -1)
    bar:SetPoint("BOTTOMRIGHT", box, -1, 1)
    tracker.frame = frame
    local arc = self.MakeArc(clip)
    -- Above both.
    local over = CreateFrame("Frame", nil, clip)
    over:SetAllPoints(frame)
    over:SetFrameLevel(bar:GetFrameLevel() + 5)
    local amount = over:CreateFontString(nil, "OVERLAY")
    tracker.arc, tracker.levels = arc, { bar, arc.bar }
    tracker.frame, tracker.gate, tracker.clip, tracker.box, tracker.bar, tracker.amount =
        frame, gate, clip, box, bar, amount

    for _, event in ipairs({ "UNIT_ABSORB_AMOUNT_CHANGED", "UNIT_MAXHEALTH" }) do
        ---@param _ string the event
        ---@param unit string
        self:RegisterEvent(event, function(_, unit)
            if unit == "player" then Update() end
        end)
    end
    self:RegisterEvent("PLAYER_ENTERING_WORLD", Update)
    self:RegisterEvent("PLAYER_REGEN_ENABLED", function()
        if late then self:QueueLayout() end
    end)
    -- Comes just before the lockdown.
    self:RegisterEvent("PLAYER_REGEN_DISABLED", function()
        if not (testing or editing) then return end
        testing, editing = false, false
        UpdateExample()
    end)
    self:StyleBar()
    self:SetupPlace()
    self:Layout()
    for _, event in ipairs({ "OnProfileChanged", "OnProfileCopied", "OnProfileReset" }) do
        self.db.RegisterCallback(self, event, "OnProfile")
    end
end
