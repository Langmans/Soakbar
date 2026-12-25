local _, ns = ...

-- A bar with what your shields still take together, and under it an icon per shield with its time. In combat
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
local TIME_HEIGHT = 3 -- of the bar with the time in an icon
local MOST_ICONS = 6
local GROUP = "shields"
local GATE_HEIGHT = 60 -- more than the highest bar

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
    tracker.bar:SetMinMaxValues(0, most)
    tracker.bar:SetValue(amount)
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
    icon:SetPoint("TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", -1, 1)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local bar = CreateFrame("StatusBar", nil, box)
    bar:SetPoint("BOTTOMLEFT", 1, 1)
    bar:SetPoint("BOTTOMRIGHT", -1, 1)
    bar:SetHeight(TIME_HEIGHT)
    local time = bar:CreateFontString(nil, "OVERLAY")
    time:SetPoint("CENTER", box)
    return { button = button, icon = icon, bar = bar, time = time }
end

---Dresses an icon in the settings.
---@param icon AddonIcon
local function StyleIcon(icon)
    local profile = Addon.db.profile
    icon.button:SetSize(profile.iconSize, profile.iconSize)
    icon.bar:SetStatusBarTexture(Addon:BarTexture())
    icon.bar:SetStatusBarColor(unpack(profile.color))
    Addon:SetFont(icon.time, profile.fontSize)
    icon.time:SetShown(profile.times)
end

---The spells to look for: of every shield you want to see.
---@return table<number, boolean>
local function Spells()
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

---Has the game show the icons. A button cannot be changed once it is made, so another look means a new
---container.
local function MakeIcons()
    local profile = Addon.db.profile
    if tracker.container then
        tracker.container:SetEnabled(false)
        tracker.container:Hide()
        tracker.container = nil
    end
    if testing or editing or not profile.icons then return end
    local container = CreateFrame("AuraContainer", nil, tracker.frame, "CustomAuraContainerTemplate") --[[@as AddonAuraContainer]]
    container:SetPoint("TOPLEFT", tracker.frame, "BOTTOMLEFT", 0, -GAP)
    container:SetEditModePreviewEnabled(false)
    container:SetUnit("player")
    container:SetEnabled(false)
    container:AddAuraGroup(GROUP, "HELPFUL", {
        candidateFilters = { includeSpellIDs = Spells() },
        maxFrameCount = MOST_ICONS,
        layout = { elementWidth = profile.iconSize, elementHeight = profile.iconSize, elementSpacing = GAP },
        ---@param button AddonAuraButton
        initializeFrame = function(button)
            button:EnableMouse(false)
            local icon = MakeIcon(button)
            StyleIcon(icon)
            button:SetIcon(icon.icon)
            button:SetDurationBar(icon.bar, { direction = Enum.StatusBarTimerDirection.RemainingTime })
            if profile.times then button:SetDurationText(icon.time) end
        end,
    })
    container:SetEnabled(true)
    container:UpdateAllAuras()
    tracker.container = container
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
    local left = 0
    for index, example in ipairs(EXAMPLES) do
        local share = 1 - (GetTime() - started) % example.seconds / example.seconds
        left = left + share * example.amount
        local icon = tracker.examples[index]
        icon.bar:SetValue(share)
        icon.time:SetText(("%d"):format(math.ceil(share * example.seconds)))
    end
    ShowAmount(math.floor(full * left + 0.5))
end

---Shows the example's icons as the settings have them, or hides them.
---@param on boolean
local function LayoutExample(on)
    local profile = Addon.db.profile
    for index, example in ipairs(EXAMPLES) do
        local icon = tracker.examples[index]
        if on and not icon then
            icon = MakeIcon(CreateFrame("Frame", nil, tracker.frame))
            icon.icon:SetTexture(C_Spell.GetSpellTexture(example.spell))
            icon.bar:SetMinMaxValues(0, 1)
            tracker.examples[index] = icon
        end
        if icon then
            StyleIcon(icon)
            icon.button:ClearAllPoints()
            icon.button:SetPoint("TOPLEFT", tracker.frame, "BOTTOMLEFT", (index - 1) * (profile.iconSize + GAP), -GAP)
            icon.button:SetShown(on and profile.icons)
        end
    end
    tracker.frame:SetScript("OnUpdate", on and MoveExample or nil)
end

---Dresses the bar in the settings.
function Addon:StyleBar()
    local profile = self.db.profile
    tracker.frame:SetSize(profile.width, profile.height)
    tracker.gate:SetWidth(profile.width)
    tracker.bar:SetStatusBarTexture(self:BarTexture())
    tracker.bar:SetStatusBarColor(unpack(profile.color))
    self:SetFont(tracker.amount, profile.fontSize)
    tracker.amount:SetShown(profile.amount)
end

---Brings everything in line with the settings. In combat the icons cannot be made: its end does it then.
function Addon:Layout()
    late = InCombatLockdown()
    if late then return end
    self:StyleBar()
    MakeIcons()
    LayoutExample(testing or editing)
    Update()
end

---Starts or ends the example, as Edit Mode and the command ask for.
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

---@param on boolean Edit Mode is open
function Addon:SetEditing(on)
    editing = on
    UpdateExample()
end

---Another profile, or this one anew.
function Addon:OnProfile()
    self:Place()
    self:QueueLayout()
end

---Makes the frames, once, and listens.
function Addon:OnEnable()
    local frame = CreateFrame("Frame", self.Global("Frame"), UIParent)
    frame:SetFrameStrata("LOW")
    local gate = CreateFrame("StatusBar", nil, frame)
    gate:SetPoint("CENTER")
    gate:SetHeight(GATE_HEIGHT)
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
    local amount = bar:CreateFontString(nil, "OVERLAY")
    amount:SetPoint("CENTER")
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
    self:Layout()
    self:SetupPlace()
    for _, event in ipairs({ "OnProfileChanged", "OnProfileCopied", "OnProfileReset" }) do
        self.db.RegisterCallback(self, event, "OnProfile")
    end
end
