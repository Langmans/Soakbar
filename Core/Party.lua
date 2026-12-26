local _, ns = ...

-- The party's shields, on the party frames of ElvUI, EllesmereUI or the game: the one that runs out first, with its time, and
-- what all of a member's shields still take. A mark hangs on the frame itself, so it moves and hides with it. The
-- game draws the icon, and cuts the amount off without a shield, as it does for the tracker (Tracker.lua).

---@type Addon
local Addon = ns

local MEMBERS = 5 -- the frames in a party, yours included
local ELVUI, COMPACT, MEMBER = "ElvUF_PartyGroup1UnitButton%d", "CompactPartyFrameMember%d", "MemberFrame%d"
local ROSTER_DELAY = 0.3 -- seconds for the frames to follow who is in the party
local ABOVE = 10 -- levels over the frame it hangs on
local AMOUNT_WIDTH, GAP = 60, 3

---Which side of the frame it stands on: its own point, the frame's, and the way out.
---@type table<string, { point: string, to: string, side: number }>
local PLACES = {
    left = { point = "RIGHT", to = "LEFT", side = -1 },
    right = { point = "LEFT", to = "RIGHT", side = 1 },
    center = { point = "CENTER", to = "CENTER", side = 1 },
}

---@type AceEvent-3.0
local events = {}
LibStub("AceEvent-3.0"):Embed(events)
---@type table<Frame, AddonPartyMark>
local marks = {}
Addon.partyMarks = marks
local waiting = false -- a look at the frames is on its way
local late = false -- one was asked for in combat

---The names of the frames that have a name of their own.
---@type string[]
local named = {}
for index = 1, MEMBERS do
    named[#named + 1] = ELVUI:format(index)
    named[#named + 1] = COMPACT:format(index)
end

---Whose frame it is; nil for your own and for one without a member.
---@param frame Frame?
---@return string?
local function Member(frame)
    local unit = frame and frame:GetAttribute("unit") --[[@as string?]]
    return unit and unit:match("^party%d$")
end

---@param mark AddonPartyMark
local function ShowAmount(mark)
    if not mark.unit then return end
    local amount = UnitGetTotalAbsorbs(mark.unit)
    mark.gate:SetValue(amount)
    mark.amount:SetText(AbbreviateNumbers(amount))
end

---@param frame Frame
---@return AddonPartyMark
local function MakeMark(frame)
    local holder = CreateFrame("Frame", nil, frame)
    holder:SetFrameLevel(frame:GetFrameLevel() + ABOVE)
    local gate = CreateFrame("StatusBar", nil, holder)
    gate:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    gate:SetStatusBarColor(0, 0, 0, 0)
    gate:SetMinMaxValues(0, 1)
    local clip = CreateFrame("Frame", nil, holder)
    clip:SetAllPoints(gate:GetStatusBarTexture())
    clip:SetClipsChildren(true)
    return { holder = holder, gate = gate, clip = clip, amount = clip:CreateFontString(nil, "OVERLAY") }
end

---Dresses a mark in the settings and puts it beside its frame, the amount on the far side of the icon.
---@param frame Frame
---@param mark AddonPartyMark
local function StyleMark(frame, mark)
    local profile = Addon.db.profile
    local place, size, holder = PLACES[profile.partyPlace], profile.partySize, mark.holder
    holder:SetSize(size, size)
    holder:ClearAllPoints()
    holder:SetPoint(place.point, frame, place.to, place.side * profile.partyGap, 0)
    local near, far = "LEFT", "RIGHT"
    if place.side < 0 then
        near, far = far, near
    end
    mark.gate:SetSize(AMOUNT_WIDTH, math.max(size, profile.fontSize * 2))
    mark.gate:ClearAllPoints()
    mark.gate:SetPoint(near, holder, far, place.side * GAP, 0)
    mark.amount:ClearAllPoints()
    mark.amount:SetPoint(near, mark.gate)
    Addon:SetFont(mark.amount, profile.fontSize)
    mark.amount:SetShown(profile.amount)
end

---@param mark AddonPartyMark
---@return AddonAuraContainer
local function MakeContainer(mark)
    local size, look = Addon.db.profile.partySize, Addon:LookOf()
    local container = Addon.MakeContainer(mark.holder)
    container:SetPoint("TOPLEFT", mark.holder)
    container:SetFlowLayoutAnchorPoint("TOPLEFT")
    Addon.AddShields(container, {
        maxFrameCount = 1,
        sortMethod = AuraContainerSortMethod.Expiration,
        layout = { elementWidth = size, elementHeight = size, elementSpacing = 0 },
        ---@param button AddonAuraButton
        initializeFrame = function(button)
            Addon:FillButton(button, size, nil, look)
        end,
    })
    return container
end

---Brings one frame's mark in line with who is on it.
---@param frame Frame?
---@param unit string?
---@param anew boolean the settings changed
local function UpdateFrame(frame, unit, anew)
    if not frame then return end
    local mark = marks[frame]
    if InCombatLockdown() then
        -- The game goes on drawing the old member's shield until the end of combat.
        if mark and mark.unit then mark.holder:SetAlpha(unit == mark.unit and 1 or 0) end
        return
    end
    if not Addon.db.profile.party then unit = nil end
    if not mark then
        if not unit or not frame:IsVisible() then return end
        mark = MakeMark(frame)
        marks[frame], anew = mark, true
    end
    if anew then
        Addon.DropContainer(mark.container)
        mark.container = nil
        StyleMark(frame, mark)
    end
    mark.holder:SetShown(unit ~= nil)
    mark.holder:SetAlpha(1)
    if unit then
        -- Also for the same unit: it may be somebody else by now.
        mark.container = mark.container or MakeContainer(mark)
        Addon.Watch(mark.container, unit)
    elseif mark.container then
        mark.container:SetEnabled(false)
    end
    mark.unit = unit
    ShowAmount(mark)
end

---Looks who is on which party frame.
---@param anew boolean the settings changed
function Addon:UpdateParty(anew)
    late = InCombatLockdown()
    for _, name in ipairs(named) do
        local frame = _G[name] --[[@as Frame?]]
        UpdateFrame(frame, Member(frame), anew)
    end
    local ellesmere, own = ERFPartyHeader, PartyFrame
    for index = 1, MEMBERS do
        local frame = ellesmere and ellesmere[index] --[[@as Frame?]]
        UpdateFrame(frame, Member(frame), anew)
        if own and index < MEMBERS then UpdateFrame(own[MEMBER:format(index)], "party" .. index, anew) end
    end
end

---The same a little later, once for all that happens until then.
local function QueueUpdate()
    if waiting then return end
    waiting = true
    C_Timer.After(ROSTER_DELAY, function()
        waiting = false
        Addon:UpdateParty(false)
    end)
end

events:RegisterEvent("GROUP_ROSTER_UPDATE", QueueUpdate)
events:RegisterEvent("PLAYER_ENTERING_WORLD", QueueUpdate)
events:RegisterEvent("PLAYER_REGEN_ENABLED", function()
    if late then QueueUpdate() end
end)
---@param _ string the event
---@param unit string
events:RegisterEvent("UNIT_ABSORB_AMOUNT_CHANGED", function(_, unit)
    for _, mark in pairs(marks) do
        if mark.unit == unit then ShowAmount(mark) end
    end
end)
