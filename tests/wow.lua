-- A simulated WoW client, Forever or Classic Era: the API the addon and the Ace3 libraries touch, with
-- every value a test may want to vary exposed on the client object. NewClient() resets the globals
-- and loads the .toc's files (Ace3 included) into a fresh namespace, so tests never share state.
-- The load order and the .toc's metadata come from tests/helper.lua. Grow it with the addon: a new
-- call the addon makes gets its stand-in here, spec first.

-- What a hidden value looks like to the addon: only issecretvalue tells it apart.
SECRET = setmetatable({}, {
    __tostring = function()
        return "<secret>"
    end,
})

---A file's source as a release has it: the packager (BigWigsMods) comments out the lines
---between `--@debug@` and `--@end-debug@`, unless `dev` (a copy straight from the repository).
---The line count stays, so coverage still points at the right lines.
---@param file string
---@param dev boolean
---@return string
local function AsPackaged(file, dev)
    local handle = assert(io.open(file, "rb"))
    local source = handle:read("*a")
    handle:close()
    if dev or not source:find("--@debug@", 1, true) then return source end
    local lines, inDebug = {}, false
    for line in (source .. "\n"):gmatch("(.-)\r?\n") do
        if line:match("^%s*%-%-@end%-debug@") then
            inDebug = false
        elseif inDebug then
            line = "--" .. line
        elseif line:match("^%s*%-%-@debug@") then
            inDebug = true
        end
        lines[#lines + 1] = line
    end
    return table.concat(lines, "\n")
end

---Compiled once per run and kind of copy: a file's chunk runs again for every client, each time
---from the top.
---@type table<string, function>
local chunks = {}
---@param file string
---@param dev boolean
---@return function
local function Chunk(file, dev)
    local key = (dev and "dev:" or "release:") .. file
    chunks[key] = chunks[key] or assert(loadstring(AsPackaged(file, dev), "@" .. file))
    return chunks[key]
end

---Packs varargs with their count, nils included (Lua 5.1 has no table.pack).
local function pack(...)
    return { n = select("#", ...), ... }
end

-- WoW's Lua 5.1 passes xpcall's extra arguments on to the function, as Lua 5.2 does; plain 5.1
-- drops them. Ace3 relies on it (AceAddon calls OnInitialize as xpcall(func, handler, addon)).
local plainXpcall = xpcall
function xpcall(func, handler, ...)
    local args = pack(...)
    return plainXpcall(function()
        return func(unpack(args, 1, args.n))
    end, handler)
end

---@class TestClientOptions
---@field saved table? the saved variables as the saved file left them
---@field addonName string? the addon's folder name: every name it shows the game comes from it
---@field dev boolean? a copy straight from the repository: `--@debug@` blocks run
---@field era boolean? Classic Era instead of WoW: Forever; by default Forever when the addon has
---a Forever .toc
---@field locale string? the client's language, enUS by default
---@field elvui boolean? ElvUI is loaded
---@field addons table<string, string>? the other addons that are on, name -> title

---@param opts TestClientOptions?
function NewClient(opts)
    opts = opts or {}
    local addonName = opts.addonName or TOC_NAME
    local function noop() end
    local era = opts.era
    if era == nil then era = TOCS.forever == nil end
    local toc = era and TOCS.era or TOCS.forever
    local client = {
        regions = {}, -- every frame, texture and text made
        time = 1000,
        frames = {},
        printed = {},
        errors = {},
        loggedIn = false,
        inCombat = false,
        screenshots = 0,
    }

    WOW_PROJECT_MAINLINE, WOW_PROJECT_CLASSIC, WOW_PROJECT_CAMELOT = 1, 2, 18
    WOW_PROJECT_ID = era and WOW_PROJECT_CLASSIC or WOW_PROJECT_CAMELOT
    function GetLocale()
        return opts.locale or "enUS"
    end
    function GetTime()
        return client.time
    end
    date = os.date
    function Screenshot()
        client.screenshots = client.screenshots + 1
    end
    function IsLoggedIn()
        return client.loggedIn
    end
    -- An error the addon or a library reports without raising is kept for the test to check.
    function geterrorhandler()
        return function(err)
            client.errors[#client.errors + 1] = tostring(err)
        end
    end
    function securecallfunction(func, ...)
        return func(...)
    end
    function hooksecurefunc(target, name, hook)
        if type(target) ~= "table" then
            target, name, hook = _G, target, name
        end
        local original = target[name]
        target[name] = function(...)
            local results = pack(original(...))
            hook(...)
            return unpack(results, 1, results.n)
        end
    end
    function InCombatLockdown()
        return client.inCombat
    end
    C_EventUtils = {
        IsEventValid = function()
            return true
        end,
    }
    issecretvalue = not era and function(value)
        return value == SECRET
    end or nil

    -- The player, as AceDB names its sections.
    function UnitName()
        return "Aldo"
    end
    UnitNameUnmodified = UnitName
    function UnitClass()
        return "Paladin", "PALADIN"
    end
    function UnitRace()
        return "Human", "Human", 1
    end
    function UnitFactionGroup()
        return "Alliance", "Alliance"
    end
    function GetRealmName()
        return "Doomhowl"
    end
    GetNormalizedRealmName = GetRealmName
    function GetCurrentRegion()
        return 3
    end
    function GetCurrentRegionName()
        return "EU"
    end

    -- The client's bit library; plain Lua 5.1 has none.
    bit = {
        band = function(a, b)
            local result, place = 0, 1
            while a > 0 and b > 0 do
                if a % 2 == 1 and b % 2 == 1 then result = result + place end
                a, b, place = math.floor(a / 2), math.floor(b / 2), place * 2
            end
            return result
        end,
    }

    -- WoW's string and table shorthands.
    strmatch, strfind, strsub, strlower, strupper, strlen, format, gsub =
        string.match, string.find, string.sub, string.lower, string.upper, string.len, string.format, string.gsub
    tinsert, tremove, tconcat = table.insert, table.remove, table.concat
    min, max, floor = math.min, math.max, math.floor
    -- Counts characters, not bytes; the names in the tests are ASCII, so bytes will do.
    strlenutf8 = string.len
    function strtrim(text, chars)
        chars = chars or " \t\r\n"
        local set = "[" .. chars:gsub("[%]%%%-%^]", "%%%0") .. "]"
        return (text:gsub("^" .. set .. "+", ""):gsub(set .. "+$", ""))
    end
    function strsplit(sep, text, limit)
        local parts, start = {}, 1
        while true do
            if limit and #parts == limit - 1 then break end
            local at = text:find(sep, start, true)
            if not at then break end
            parts[#parts + 1] = text:sub(start, at - 1)
            start = at + #sep
        end
        parts[#parts + 1] = text:sub(start)
        return unpack(parts)
    end
    string.split = strsplit
    function strjoin(sep, ...)
        return table.concat({ ... }, sep)
    end
    function wipe(tbl)
        for key in pairs(tbl) do
            tbl[key] = nil
        end
        return tbl
    end
    table.wipe = wipe
    function tostringall(...)
        local out = pack(...)
        for i = 1, out.n do
            out[i] = tostring(out[i])
        end
        return unpack(out, 1, out.n)
    end
    function CopyTable(source)
        local copy = {}
        for key, value in pairs(source) do
            copy[key] = type(value) == "table" and CopyTable(value) or value
        end
        return copy
    end

    -- Frames: a frame keeps its events, scripts, shown state, points, size, text and the like; any
    -- other capitalised method is a no-op.
    local Region = {}
    Region.__index = function(_, key)
        if Region[key] then return Region[key] end
        if type(key) == "string" and key:match("^%u") then return noop end
    end
    function Region:Show()
        if self.shown then return end
        self.shown = true
        if self.scripts.OnShow then self.scripts.OnShow(self) end
    end
    -- Hiding a shown frame runs its OnHide script and hooks, as on the client.
    function Region:Hide()
        if not self.shown then return end
        self.shown = false
        if self.scripts.OnHide then self.scripts.OnHide(self) end
        for _, hook in ipairs(self.hooks.OnHide or {}) do
            hook(self)
        end
    end
    function Region:SetShown(shown)
        if shown then
            self:Show()
        else
            self:Hide()
        end
    end
    function Region:IsShown()
        return self.shown
    end
    function Region:IsVisible()
        return self.shown and (not self.parent or self.parent:IsVisible())
    end
    function Region:SetResizeBounds(minWidth, minHeight)
        self.resizeBounds = { minWidth, minHeight }
    end
    function Region:RegisterEvent(event)
        assert(C_EventUtils.IsEventValid(event), "unknown event " .. event)
        self.events[event] = true
    end
    function Region:UnregisterEvent(event)
        self.events[event] = nil
    end
    function Region:UnregisterAllEvents()
        self.events = {}
    end
    function Region:SetScript(script, handler)
        self.scripts[script] = handler
    end
    function Region:GetScript(script)
        return self.scripts[script]
    end
    function Region:HookScript(script, handler)
        self.hooks[script] = self.hooks[script] or {}
        table.insert(self.hooks[script], handler)
    end
    function Region:GetName()
        return self.name
    end
    function Region:GetParent()
        return self.parent
    end
    -- Sizes: what was set, else a plausible number, so layout code that does arithmetic on them
    -- (AceGUI's) runs.
    function Region:SetWidth(width)
        self:SetSize(width, self.height)
    end
    function Region:SetHeight(height)
        self:SetSize(self.width, height)
    end
    function Region:SetSize(width, height)
        self.width, self.height = width, height
        for _, hook in ipairs(self.hooks and self.hooks.OnSizeChanged or {}) do
            hook(self, width, height)
        end
    end
    function Region:GetWidth()
        return self.width or 100
    end
    function Region:GetHeight()
        return self.height or 20
    end
    function Region:GetSize()
        return self:GetWidth(), self:GetHeight()
    end
    function Region:GetStringWidth()
        return #(self.text or "") * 6
    end
    Region.GetTextWidth = Region.GetStringWidth
    for _, getter in ipairs({ "GetStringHeight", "GetLeft", "GetBottom", "GetRight", "GetTop" }) do
        Region[getter] = function()
            return 0
        end
    end
    function Region:SetFrameLevel(level)
        self.level = level
    end
    -- One above its parent until it is set.
    function Region:GetFrameLevel()
        return self.level or self.parent and self.parent:GetFrameLevel() + 1 or 0
    end
    function Region:GetEffectiveScale()
        return 1
    end
    function Region:GetScale()
        return 1
    end
    function Region:GetAttribute(name)
        return self.attributes and self.attributes[name]
    end
    function Region:SetAlpha(alpha)
        self.alpha = alpha
    end
    function Region:GetAlpha()
        return 1
    end
    function Region:SetPoint(point, relativeTo, relativePoint, x, y)
        self.points[#self.points + 1] = { point, relativeTo, relativePoint, x, y }
    end
    function Region:ClearAllPoints()
        self.points = {}
    end
    function Region:GetPoint(index)
        local p = self.points[index or 1]
        if p then return p[1], p[2], p[3], p[4], p[5] end
    end
    function Region:GetText()
        return self.text
    end
    function Region:SetText(text)
        if self.kind == "FontString" and not self.font then error("FontString:SetText(): Font not set", 2) end
        self.text = text
    end
    function Region:GetFont()
        if self.font then return unpack(self.font, 1, 3) end
    end
    function Region:SetFont(path, size, flags)
        self.font = { path, size, flags }
        return true
    end
    local function newRegion(fields)
        fields = fields or {}
        fields.shown = true
        fields.events, fields.scripts, fields.hooks, fields.points = {}, {}, {}, {}
        client.regions[#client.regions + 1] = fields
        return setmetatable(fields, Region)
    end
    function Region:CreateTexture()
        return newRegion({ parent = self, kind = "Texture" })
    end
    -- A template brings a font; without one the text needs SetFont before SetText.
    function Region:CreateFontString(_, _, template)
        return newRegion({ parent = self, kind = "FontString", font = template and { template } })
    end
    -- A template has to be in the .xml files, which are renamed along with the folder.
    function Region:CreateAnimationGroup(_, template)
        local group = newRegion({ parent = self, kind = "AnimationGroup", plays = 0 })
        if template then
            local xml = TEMPLATES[(template:gsub("^" .. addonName, TOC_NAME))]
            if not xml then error("no template " .. template, 2) end
            group.looping, group[xml.key] = xml.looping, newRegion({ offset = xml.offset })
        end
        return group
    end
    function Region:CreateAnimation()
        return newRegion()
    end
    function Region:SetDuration(duration)
        self.duration = duration
    end
    function Region:Play()
        self.plays, self.playing = self.plays + 1, true
    end
    function Region:Stop()
        self.playing = false
    end
    function Region:IsPlaying()
        return self.playing == true
    end
    -- A button's textures and label, made on first ask, as AceGUI's widgets style them.
    for _, getter in ipairs({
        "GetNormalTexture",
        "GetPushedTexture",
        "GetHighlightTexture",
        "GetDisabledTexture",
        "GetCheckedTexture",
        "GetFontString",
    }) do
        Region[getter] = function(self)
            local key = "_" .. getter
            if not rawget(self, key) then rawset(self, key, newRegion()) end
            return rawget(self, key)
        end
    end

    -- A status bar, and what else the tracker sets: kept as it was given.
    function Region:SetMinMaxValues(least, most)
        self.least, self.most = least, most
    end
    function Region:SetValue(value, interpolation)
        self.value, self.interpolation = value, interpolation
    end
    function Region:SetStatusBarTexture(texture)
        self.barTexture = texture
    end
    function Region:SetStatusBarColor(...)
        self.barColor = { ... }
    end
    function Region:GetStatusBarTexture()
        self.fill = self.fill or newRegion({ parent = self, kind = "Texture" })
        return self.fill
    end
    function Region:SetTexture(texture)
        self.texture = texture
    end
    function Region:SetVertexColor(...)
        self.color = { ... }
    end
    function Region:CreateMaskTexture()
        return newRegion({ parent = self, kind = "MaskTexture" })
    end
    function Region:AddMaskTexture(mask)
        assert(mask.kind == "MaskTexture")
        self.masks = self.masks or {}
        self.masks[#self.masks + 1] = mask
    end
    function Region:SetAllPoints(to)
        self.points = { { "ALL", to or self.parent } }
    end
    function Region:SetClipsChildren(clips)
        self.clips = clips
    end
    if opts.elvui then
        function Region:SetTemplate(template, _, ignoreUpdates)
            self.elvTemplate, self.ignoreUpdates = template, ignoreUpdates
        end
    end
    -- ElvUI's engine: its look, and the filter groups of the player's aura bars, of which only the first is on.
    -- client.elvUpdated: how often its player frame was set up again; client.elvProfile: its profile's name.
    ElvUI = nil
    -- One level deep: enough for a mover's holder, whose frames stay the same.
    local function CopyTable(from)
        local copy = {}
        for key, value in pairs(from) do
            copy[key] = value
        end
        return copy
    end
    if opts.elvui then
        client.elvUpdated, client.elvProfile = 0, "DPS"
        local lists = {}
        for index = 1, 8 do
            lists["group" .. index] = { enable = index == 1, useBlocklist = false, blockList = "Blacklist" }
        end
        local unitFrames = {
            CreateAndUpdateUF = function(_, unit)
                assert(unit == "player" and not client.inCombat)
                client.elvUpdated = client.elvUpdated + 1
            end,
        }
        ElvUI = {
            {
                media = { normTex = "elv-bar", normFont = "elv-font" },
                filterMax = 8,
                global = { unitframe = { aurafilters = { Blacklist = { type = "Blacklist", spells = {} } } } },
                data = {
                    GetCurrentProfile = function()
                        return client.elvProfile
                    end,
                },
                db = { unitframe = { units = { player = { aurabar = { friendlyFilter = { filterLists = lists } } } } } },
                private = { unitframe = { enable = true } },
                -- Its movers by name: each with its button, the frame it carries and where that began.
                CreatedMovers = {},
                DisabledMovers = {},
                CreateMover = function(E, parent, name, text)
                    assert(not E.CreatedMovers[name] and not E.DisabledMovers[name], "a mover twice")
                    local mover = CreateFrame("Button", name)
                    mover.text, mover.shown = text, false
                    E.CreatedMovers[name] = { mover = mover, parent = parent, originPoint = { parent:GetPoint(1) } }
                    E:SetMoverPoints(name, parent)
                end,
                SetMoverPoints = function(E, name, parent)
                    local holder = E.CreatedMovers[name]
                    holder.mover.points = { E.db.movers and E.db.movers[name] or holder.originPoint }
                    if parent then parent.points = { { "CENTER", holder.mover } } end
                end,
                DisableMover = function(E, name)
                    if E.DisabledMovers[name] then return end
                    local holder = assert(E.CreatedMovers[name], "no such mover")
                    E.DisabledMovers[name], E.CreatedMovers[name] = CopyTable(holder), nil
                    if E.configMode then holder.mover:Hide() end
                end,
                EnableMover = function(E, name)
                    if E.CreatedMovers[name] then return end
                    local holder = assert(E.DisabledMovers[name], "no such mover")
                    E.CreatedMovers[name], E.DisabledMovers[name] = CopyTable(holder), nil
                    if E.configMode then holder.mover:Show() end
                end,
                ToggleMovers = function(E, show, which)
                    E.configMode = show
                    for name, holder in pairs(E.CreatedMovers) do
                        holder.mover:SetShown(show and (which == "all" or which == name))
                    end
                end,
                -- With a mover's name: on, for that one. Without: on or off, for all.
                ToggleMoveMode = function(E, which)
                    E.ConfigurationMode = which ~= nil or not E.ConfigurationMode
                    E:ToggleMovers(E.ConfigurationMode, which or "all")
                end,
                GetModule = function(_, name)
                    assert(name == "UnitFrames")
                    return unitFrames
                end,
            },
        }
    end

    -- client.absorbs, client.maxHealth: what the game says of the player, SECRET when it hides them.
    -- client.shields: the same of the party's members, by unit.
    client.absorbs, client.maxHealth, client.shields = 0, 1000, {}
    function UnitGetTotalAbsorbs(unit)
        if unit == "player" then return client.absorbs end
        assert(unit:find("^party%d$"), "yours or the party's")
        return client.shields[unit] or 0
    end
    -- The party frames of ElvUI, EllesmereUI and the game: a spec makes those it needs, after NewClient.
    PartyFrame, ERFPartyHeader = nil, nil
    for index = 1, 5 do
        _G["ElvUF_PartyGroup1UnitButton" .. index], _G["CompactPartyFrameMember" .. index] = nil, nil
    end
    function UnitHealthMax(unit)
        assert(unit == "player")
        return client.maxHealth
    end
    -- Both take a hidden number; what they make of it is hidden too.
    function AbbreviateNumbers(number)
        return number == SECRET and SECRET or tostring(number)
    end
    ---Someone's shields change, all together: the player's, or `unit`'s.
    function client:absorb(amount, unit)
        if unit then
            self.shields[unit] = amount
        else
            self.absorbs = amount
        end
        return self:fire("UNIT_ABSORB_AMOUNT_CHANGED", unit or "player")
    end
    C_UIFileAsset = {
        IsKnownFile = function()
            return true
        end,
    }
    Enum = {
        StatusBarTimerDirection = { ElapsedTime = 0, RemainingTime = 1 },
        StatusBarInterpolation = { Immediate = 0, ExponentialEaseOut = 1 },
    }
    RAID_CLASS_COLORS = setmetatable({}, {
        __index = function(_, class)
            return {
                WrapTextInColorCode = function(_, text)
                    return class .. " " .. text
                end,
            }
        end,
    })
    C_Spell = {
        GetSpellName = function(id)
            return "Spell " .. id
        end,
        GetSpellTexture = function(id)
            return "icon " .. id
        end,
    }

    -- Forever's aura containers (CustomAuraContainerTemplate): client.containers lists them, each with its
    -- unit, whether it is on, its groups (the first also as `group`) and its slots: the filter, the spells, the
    -- layout, and two buttons or the slot's one, each with what it was given to draw in. As in the game they are made out of combat, and a button is closed
    -- to the addon once it is made.
    client.containers = {}
    AnchorUtil = {
        FlowLayoutAxis = { Horizontal = "across", Vertical = "down" },
        FlowDirection = { Left = "left", Right = "right", Down = "down" },
    }
    AuraContainerSortMethod = { Default = 0, Expiration = 4 }
    local DRAWN = {
        SetIcon = "Texture",
        SetDurationText = "FontString",
        SetDurationBar = "StatusBar",
        AddAuraAssignedAnimation = "AnimationGroup",
        SetSpellName = "FontString",
    }
    local function makeButton(container, options)
        local button = CreateFrame("AuraButton", nil, container)
        button.given, button.animations = {}, {}
        for method, kind in pairs(DRAWN) do
            button[method] = function(_, region, how)
                assert(not button.closed, method .. " after the button was made")
                assert(region.kind == kind, method .. " takes a " .. kind)
                button.given[method] = { region = region, how = how }
                if kind == "AnimationGroup" then button.animations[#button.animations + 1] = region end
            end
        end
        options.initializeFrame(button)
        button.closed = true
        return button
    end
    local function makeContainer(container)
        assert(not client.inCombat, "a container in combat")
        client.containers[#client.containers + 1] = container
        container.on, container.updates, container.groups, container.slots = false, 0, {}, {}
        function container:SetUnit(unit)
            self.unit = unit
        end
        function container:SetFlowLayoutAxis(axis)
            self.axis = axis
        end
        function container:SetFlowLayoutAnchorPoint(point)
            self.anchorPoint = point
        end
        function container:SetEnabled(on)
            self.on = on
        end
        function container:UpdateAllAuras()
            self.updates = self.updates + 1
        end
        function container:AddAuraGroup(key, filter, options)
            assert(not self.on, "groups before it is on")
            for _, group in ipairs(self.groups) do
                assert(group.key ~= key, "a group twice")
            end
            local buttons = { makeButton(self, options), makeButton(self, options) }
            self.groups[#self.groups + 1] = { key = key, filter = filter, options = options, buttons = buttons }
            self.group = self.groups[1]
        end
        function container:AddAuraSlot(key, filter, options)
            assert(not self.on and not self.slots[key], "a slot once, before it is on")
            local slot = { key = key, filter = filter, options = options, button = makeButton(self, options) }
            self.slots[key], self.slots[#self.slots + 1] = slot, slot
        end
    end

    function CreateFrame(kind, name, parent, template)
        local frame = newRegion({ kind = kind, name = name, parent = parent, template = template })
        client.frames[#client.frames + 1] = frame
        if kind == "AuraContainer" then
            assert(template == "CustomAuraContainerTemplate", "Forever's custom aura container")
            makeContainer(frame)
        end
        if name then _G[name] = frame end
        return frame
    end
    UIParent = newRegion({ name = "UIParent", width = 1920, height = 1080 })
    WorldFrame = newRegion()
    GameTooltip = newRegion({ name = "GameTooltip", shown = false })

    -- Global strings and constants the Ace3 GUI reads.
    FONT_COLOR_CODE_CLOSE, NORMAL_FONT_COLOR_CODE = "|r", "|cffffd200"
    NORMAL_FONT_COLOR = { r = 1, g = 0.82, b = 0 }
    STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
    ACCEPT, CANCEL, CLOSE, OKAY, NOT_BOUND, YES, NO = "Accept", "Cancel", "Close", "Okay", "Not Bound", "Yes", "No"

    -- The settings window: every page added, by ID; client.pageNames in the order they came.
    client.categories, client.pageNames = {}, {}
    local nextID = 1
    local function newCategory(frame, name, parent)
        local category = { frame = frame, name = name, parent = parent, ID = nextID }
        nextID = nextID + 1
        function category:GetID()
            return self.ID
        end
        return category
    end
    Settings = {
        RegisterCanvasLayoutCategory = newCategory,
        RegisterCanvasLayoutSubcategory = function(parent, frame, name)
            local category = newCategory(frame, name, parent)
            client.categories[category.ID] = category
            client.pageNames[#client.pageNames + 1] = name
            return category
        end,
        RegisterAddOnCategory = function(category)
            client.categories[category.ID] = category
            client.pageNames[#client.pageNames + 1] = category.name
        end,
        GetCategory = function(id)
            return client.categories[id]
        end,
        OpenToCategory = noop,
    }

    -- client.timers: pending C_Timer callbacks; client:advance runs the ones that come due.
    client.timers = {}
    C_Timer = {
        After = function(seconds, callback)
            client.timers[#client.timers + 1] = { at = client.time + seconds, callback = callback }
        end,
        NewTicker = function(seconds, callback)
            local timer = { at = client.time + seconds, callback = callback, every = seconds }
            client.timers[#client.timers + 1] = timer
            function timer:Cancel()
                self.cancelled = true
            end
            return timer
        end,
    }

    -- client.printed: every chat line, whether through print or the default chat frame.
    DEFAULT_CHAT_FRAME = newRegion()
    function DEFAULT_CHAT_FRAME:AddMessage(text)
        client.printed[#client.printed + 1] = text
    end
    function print(...)
        client.printed[#client.printed + 1] = table.concat({ tostringall(...) }, " ")
    end

    C_AddOns = {
        GetAddOnMetadata = function(name, key)
            if name == addonName then return toc.metadata[key] end
            return key == "Title" and opts.addons and opts.addons[name] or nil
        end,
        IsAddOnLoaded = function(name)
            local loaded = opts.addons ~= nil and opts.addons[name] ~= nil
            return loaded, loaded
        end,
    }

    -- What the client was asked to reload.
    client.reloads = 0
    C_UI = {
        Reload = function()
            client.reloads = client.reloads + 1
        end,
    }

    SlashCmdList = {}
    hash_SlashCmdList = {}
    _G[addonName .. "DB"] = opts.saved
    UISpecialFrames = {}

    -- LibEditMode drives Blizzard's Edit Mode, which this client does not have; a stand-in with
    -- the same calls takes its place. client.editMode: the frames added, their default position,
    -- settings and move callback, and the layout callbacks. client:loadLayout, :enterEditMode,
    -- :exitEditMode and :moveInEditMode act as the game would.
    local editMode = {
        frames = {},
        layout = {},
        enter = {},
        exit = {},
        active = nil,
        SettingType = { Dropdown = 0, Checkbox = 1, Slider = 2, ColorPicker = 10 },
    }
    client.editMode = editMode
    function editMode:AddFrame(frame, callback, default, name)
        self.frames[frame] = { callback = callback, default = default, name = name, settings = {} }
    end
    function editMode:AddFrameSettings(frame, settings)
        assert(self.frames[frame], "frame must be registered")
        self.frames[frame].settings = settings
    end
    function editMode:RegisterCallback(event, callback)
        table.insert(self[event], callback)
        if event == "layout" and self.active then callback(self.active) end
    end
    function editMode:GetActiveLayoutName()
        return self.active
    end
    ---The game loads an Edit Mode layout (at login, or the player picks another).
    function client:loadLayout(name)
        editMode.active = name
        for _, callback in ipairs(editMode.layout) do
            callback(name)
        end
        return self
    end
    function client:enterEditMode()
        for _, callback in ipairs(editMode.enter) do
            callback()
        end
        return self
    end
    function client:exitEditMode()
        for _, callback in ipairs(editMode.exit) do
            callback()
        end
        return self
    end
    ---The player drags a frame in Edit Mode; LibEditMode then anchors it to UIParent.
    function client:moveInEditMode(frame, point, x, y)
        frame:ClearAllPoints()
        frame:SetPoint(point, x, y)
        editMode.frames[frame].callback(frame, editMode.active, point, x, y)
        return self
    end
    ---A setting of a frame's Edit Mode dialog, by name.
    function client:editModeSetting(frame, name)
        for _, setting in ipairs(editMode.frames[frame].settings) do
            if setting.name == name then return setting end
        end
    end

    -- The libraries keep themselves in globals; a fresh client starts without any.
    LibStub = nil
    local ns = {}
    for _, file in ipairs(toc.files) do
        local path = file:gsub("^%./", "")
        if not path:match("^Libs/LibEditMode/") then Chunk(file, opts.dev == true)(addonName, ns) end
        if path:match("LibStub%.lua$") and not LibStub:GetLibrary("LibEditMode", true) then
            local lib = LibStub:NewLibrary("LibEditMode", 1)
            for key, value in pairs(editMode) do
                lib[key] = value
            end
            client.editMode, editMode = lib, lib
        end
    end
    -- client.Addon: the addon object, which is also the namespace the client hands its files.
    client.Addon = ns

    ---Delivers an event to every frame registered for it.
    function client:fire(event, ...)
        for _, frame in ipairs(self.frames) do
            if frame.events[event] and frame.scripts.OnEvent then frame.scripts.OnEvent(frame, event, ...) end
        end
        return self
    end

    ---Moves the clock on in steps of a tenth of a second: each step runs the timers that came due (a
    ---timer set by another one too) and draws a frame, so every shown frame's OnUpdate runs.
    function client:advance(seconds)
        local till = self.time + seconds
        while self.time < till - 0.001 do
            self.time = math.min(till, self.time + 0.1)
            local due = {}
            for i = #self.timers, 1, -1 do
                local timer = self.timers[i]
                if timer.cancelled then
                    table.remove(self.timers, i)
                elseif timer.at <= self.time + 0.001 then
                    table.insert(due, 1, timer)
                    if timer.every then
                        timer.at = timer.at + timer.every
                    else
                        table.remove(self.timers, i)
                    end
                end
            end
            for _, timer in ipairs(due) do
                timer.callback()
            end
            for _, frame in ipairs(self.frames) do
                local onUpdate = frame.scripts.OnUpdate
                if frame.shown and onUpdate then onUpdate(frame, 0.1) end
            end
        end
        return self
    end

    ---What the client does at login: ADDON_LOADED, PLAYER_LOGIN, then the loading screen ends.
    function client:login()
        self:fire("ADDON_LOADED", "SomeOtherAddon")
        self:fire("ADDON_LOADED", addonName)
        self.loggedIn = true
        self:fire("PLAYER_LOGIN")
        self:fire("PLAYER_ENTERING_WORLD", true, false)
        return self:advance(1)
    end

    function client:logout()
        return self:fire("PLAYER_LOGOUT")
    end

    ---Runs a line of the addon's slash command the way the chat box does; `command` picks another
    ---of its commands (the alias), the addon's own name by default.
    function client:slash(message, command)
        SlashCmdList["ACECONSOLE_" .. (command or addonName):upper()](message)
        return self:advance(0.5)
    end

    function client:printedContains(text)
        for _, line in ipairs(self.printed) do
            if line:find(text, 1, true) then return true end
        end
        return false
    end

    return client
end

function Saved()
    return _G[TOC_SAVED]
end
