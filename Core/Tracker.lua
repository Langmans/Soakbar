local _, ns = ...

-- A bar with what your shields still take together, and under it a row per shield: icon, name and time. In combat
-- the game hides both from addons, but draws them: a bar may be given a hidden number, and an aura container
-- shows the buffs it is told to look for. So nothing here asks whether there is a shield. The gate does: a bar
-- one point long that the game fills whole once your shields take more than its start. All the rest hangs in a
-- frame as large as that fill, which cuts off what is outside it: below that there is nothing to see.

---@type Addon
local Addon = ns

local Alive = LibStub("LibComeAlive-1.0") --[[@as LibComeAlive]]

Addon.NO_ANIMATION = "none"

local tracker = {
    ---@type AddonIcon[]
    examples = {},
} --[[@as AddonTracker]]
Addon.tracker = tracker

local LAYOUT_DELAY = 0.3 -- seconds to gather a burst of changes to the settings
local GAP = 4 -- between the bar and the icons, and between two icons
local MOST_ICONS = 6
local APPEAR = 0.4 -- seconds in which a row comes in
local BEAT = 1.2 -- seconds between two hits in the example
local GATE_ROOM = 40 -- what the gate is higher than the tracker, for text that sticks out

-- The example: three shields that run out, over and over.
local EXAMPLES = {
    { shield = "powerWordShield", spell = 17, amount = 0.6, seconds = 12 },
    { shield = "iceBarrier", spell = 11426, amount = 0.3, seconds = 20 },
    { shield = "fireWard", spell = 543, amount = 0.1, seconds = 9 },
}

-- Your health when it could last be read, and where the bar is full.
local health, full = 0, 1
local testing, editing = false, false
local waiting = false -- a new layout is on its way
local asked = 0 -- how often one was asked for
local late = false -- one was asked for in combat
local started = 0 -- when the example began
local hitAt = 0 -- when it was last hit
-- What the containers were made for: a slot or a button is closed once it is made, so another look means a new one.
---@type table<string, string>
local madeFor = {}
---@type string?
local shownWith -- how the example's rows came in; nil while there is none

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
    -- The example moves by itself.
    local glides = Addon.db.profile.smooth and not (testing or editing)
    for _, bar in ipairs(tracker.levels) do
        bar:SetMinMaxValues(0, most)
        bar:SetValue(amount, Enum.StatusBarInterpolation[glides and "ExponentialEaseOut" or "Immediate"])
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

---How wide a shield's row is; nil for the icons alone.
---@return number?
local function RowWidth()
    local profile = Addon.db.profile
    return profile.names and profile.width or nil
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

---Makes a container anew when what it was made for changed.
---@param key "container"|"rim"|"cover" the tracker's
---@param signature string? nil for none
---@param make fun(): AddonAuraContainer
local function Keep(key, signature, make)
    if madeFor[key] == signature then return end
    Addon.DropContainer(tracker[key])
    madeFor[key], tracker[key] = signature, signature and make() or nil
end

---The settings that say how something looks, in one string.
---@param ... boolean|number|string|nil
---@return string
local function Signature(...)
    ---@type string[]
    local parts = {}
    for index = 1, select("#", ...) do
        parts[index] = tostring((select(index, ...)))
    end
    return table.concat(parts, "\n")
end

---Has the game draw your shields.
---@param add fun(container: AddonAuraContainer)
---@return AddonAuraContainer
local function Container(add)
    local container = Addon.MakeContainer(tracker.frame)
    local point, to, x, y = RowsStart()
    container:SetPoint(point, tracker.frame, to, x, y)
    container:SetFlowLayoutAxis(AnchorUtil.FlowLayoutAxis[Addon.db.profile.names and "Vertical" or "Horizontal"])
    container:SetFlowLayoutAnchorPoint(point)
    container:SetFlowLayoutGrowthDirection(
        AnchorUtil.FlowDirection[point == "TOPRIGHT" and "Left" or "Right"],
        AnchorUtil.FlowDirection.Down
    )
    add(container)
    Addon.Watch(container, "player")
    return container
end

---Has the game show the time of the shield that runs out first along the half circle.
local function MakeRim()
    local profile, side = Addon.db.profile, Addon:ArcSide()
    local on = not (testing or editing) and side and profile.times
    local _, shields = Addon:Looks(false)
    Keep("rim", on and Signature(side, profile.radius, shields) or nil, function()
        return Container(function(container)
            Addon.AddShields(container, {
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
        end)
    end)
end

---Has the game show a row or an icon per shield.
local function MakeIcons()
    local profile = Addon.db.profile
    local looks, shields = Addon:Looks(false)
    local font, fontSize, outline = tracker.amount:GetFont()
    local signature = Signature(
        profile.shape,
        profile.radius,
        profile.names,
        profile.width,
        profile.iconSize,
        profile.times,
        profile.appear,
        font,
        fontSize,
        outline,
        shields
    )
    local on = not (testing or editing) and profile.icons
    Keep("container", on and signature or nil, function()
        return Container(function(container)
            for index, look in ipairs(looks) do
                Addon.AddShields(container, {
                    maxFrameCount = MOST_ICONS,
                    layout = {
                        elementWidth = RowWidth() or profile.iconSize,
                        elementHeight = profile.iconSize,
                        elementSpacing = GAP,
                    },
                    ---@param button AddonAuraButton
                    initializeFrame = function(button)
                        Addon:FillButton(button, profile.iconSize, RowWidth(), look)
                        local entrance = Alive:Entrance(button, profile.appear, APPEAR)
                        if entrance then button:AddAuraAssignedAnimation(entrance) end
                    end,
                }, look, index)
            end
        end)
    end)
end

---Has the game lay each shield's own look over the bar or the half circle.
local function MakeCover()
    local profile, side = Addon.db.profile, Addon:ArcSide()
    local _, shields = Addon:Looks(true)
    local on = not (testing or editing) and profile.ownLooks
    Keep("cover", on and Signature(side, profile.motion, profile.speed, shields) or nil, function()
        local fill = side and tracker.arc.fill or tracker.fill
        local cover = Addon.MakeContainer(fill.frame)
        cover:SetAllPoints(fill.frame)
        Addon:Cover(cover, fill, side)
        Addon.Watch(cover, "player")
        return cover
    end)
end

---A new layout a little later. The example follows a slider while you drag it. The real thing waits until you are
---done, as it means new containers, and the game never gives a frame back.
function Addon:QueueLayout()
    if waiting and (testing or editing) then return end
    waiting, asked = true, asked + 1
    local mine = asked
    C_Timer.After(LAYOUT_DELAY, function()
        if mine ~= asked then return end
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
    if GetTime() - hitAt >= BEAT then
        hitAt = GetTime()
        Addon:FlareUp()
    end
    ShowAmount(math.floor(full * left + 0.5))
end

---Has a row of the example come in, as those of the game do.
---@param icon AddonIcon
---@param name string
local function ComeIn(icon, name)
    local entrance = icon.entrances[name] or Alive:Entrance(icon.button, name, APPEAR)
    icon.entrances[name] = entrance
    if entrance then entrance:Play() end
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
            icon = Addon.MakeIcon(CreateFrame("Frame", nil, tracker.frame))
            icon.icon:SetTexture(C_Spell.GetSpellTexture(example.spell))
            icon.bar:SetMinMaxValues(0, 1)
            tracker.examples[index] = icon
        end
        if icon then
            Addon:StyleIcon(icon, profile.iconSize, RowWidth(), Addon:LookOf(example.shield))
            -- After the styling, which gives it a font: a text without one refuses SetText.
            icon.name:SetText(C_Spell.GetSpellName(example.spell))
            icon.button:ClearAllPoints()
            icon.button:SetPoint(point, tracker.frame, to, startX + x, startY + y)
            icon.button:SetShown(on and profile.icons)
            if on and shownWith ~= profile.appear then ComeIn(icon, profile.appear) end
        end
    end
    shownWith = on and profile.appear or nil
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
    local look = self:LookOf((testing or editing) and EXAMPLES[1].shield or nil)
    self:StyleFill(tracker.fill, profile.width - 2, profile.height - 2, look, nil, not side)
    self:StyleArc(look)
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
    MakeCover()
    self.auraBars:Update()
    self:UpdateParty(true)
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
    local area = CreateFrame("Frame", nil, box)
    area:SetPoint("TOPLEFT", box, 1, -1)
    area:SetPoint("BOTTOMRIGHT", box, -1, 1)
    local fill = self.MakeFill(area, true)
    tracker.frame = frame
    local arc = self.MakeArc(clip)
    -- Above both, and their flares.
    local over = CreateFrame("Frame", nil, clip)
    over:SetAllPoints(frame)
    over:SetFrameLevel(fill.flare.frame:GetFrameLevel() + 5)
    local amount = over:CreateFontString(nil, "OVERLAY")
    tracker.arc, tracker.fill, tracker.levels = arc, fill, { fill.bar, arc.fill.bar }
    tracker.frame, tracker.gate, tracker.clip, tracker.box, tracker.bar, tracker.amount =
        frame, gate, clip, box, fill.bar, amount

    for _, event in ipairs({ "UNIT_ABSORB_AMOUNT_CHANGED", "UNIT_MAXHEALTH" }) do
        ---@param _ string the event
        ---@param unit string
        self:RegisterEvent(event, function(_, unit)
            if unit ~= "player" then return end
            Update()
            if event == "UNIT_ABSORB_AMOUNT_CHANGED" then self:FlareUp() end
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
