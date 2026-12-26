local addonName, ns = ...

-- The options, in the game's own AddOns settings and in a window of their own (`options` of the
-- slash command): the general page, then Profiles.

---@type Addon
local Addon = ns
local L = Addon.L
---@type LibSharedMedia-3.0
local LSM = LibStub("LibSharedMedia-3.0")
local Alive = LibStub("LibComeAlive-1.0") --[[@as LibComeAlive]]

-- The entries of AceDBOptions' own Profiles page. AceDBOptions hands every addon the same args
-- table, and other addons write into it, so only these are copied.
local PROFILE_OPTIONS = {
    "desc",
    "descreset",
    "reset",
    "current",
    "choosedesc",
    "new",
    "choose",
    "copydesc",
    "copyfrom",
    "deldesc",
    "delete",
}

-- The options' own window: the size it opens at and the least it can be dragged to. AceGUI's
-- frames are shared between addons, so its own least size comes back when the window closes.
local WINDOW_WIDTH, WINDOW_HEIGHT = 560, 520
local MIN_WIDTH, MIN_HEIGHT = 460, 400
local ACEGUI_MIN_WIDTH, ACEGUI_MIN_HEIGHT = 400, 200

-- The AceGUI frames the window has been on, each hooked once.
---@type table<Frame, true>
local hookedFrames = {}

---Gives a frame the window closed on back AceGUI's own least size.
---@param frame Frame
local function ResetBounds(frame)
    frame:SetResizeBounds(ACEGUI_MIN_WIDTH, ACEGUI_MIN_HEIGHT)
end

---The Profiles page: AceDBOptions' group with a copy of only its own entries.
---@return table
local function ProfileOptions()
    local shared = LibStub("AceDBOptions-3.0"):GetOptionsTable(Addon.db)
    -- GetOptionsTable always sets args.
    local sharedArgs = shared.args --[[@as table<string, AceConfig.OptionsTable>]]
    ---@type table<string, AceConfig.OptionsTable>
    local args = {}
    for _, key in ipairs(PROFILE_OPTIONS) do
        args[key] = sharedArgs[key]
    end
    return { type = "group", name = shared.name, desc = shared.desc, handler = shared.handler, order = 100, args = args }
end

---An option kept in the profile under its own name.
---@param option table
---@return table option
local function Setting(option)
    ---@param info table AceConfig's
    ---@return boolean|number|string
    option.get = function(info)
        return Addon.db.profile[info[#info]] --[[@as boolean|number|string]]
    end
    ---@param info table AceConfig's
    ---@param value boolean|number|string
    option.set = function(info, value)
        Addon:Set(info[#info], value)
    end
    return option
end

---A choice of what other addons share, with what is used now chosen.
---@param kind string LibSharedMedia's
---@param get fun(): string
---@param set fun(value: string)
---@return table option
local function MediaChoice(kind, get, set)
    return {
        type = "select",
        dialogControl = kind == "font" and "TakeYourPick-Font" or "TakeYourPick-Statusbar",
        ---@return table<string, string>
        values = function()
            ---@type table<string, string>
            local values = {}
            for _, medium in ipairs(LSM:List(kind)) do
                values[medium] = medium
            end
            return values
        end,
        get = get,
        ---@param _ table AceConfig's info
        ---@param value string
        set = function(_, value)
            set(value)
        end,
    }
end

---The same for one of the profile's own.
---@param kind string LibSharedMedia's
---@param key "texture"|"font" the profile's
---@param name string
---@param order number
---@return table option
local function MediaOption(kind, key, name, order)
    local option = MediaChoice(kind, function()
        return Addon.db.profile[key] or Addon.DefaultMedium(kind)
    end, function(value)
        Addon:Set(key, value)
    end)
    option.name, option.desc, option.order = name, L.MEDIA_DESC, order
    return option
end

---@param get fun(): number[]
---@param set fun(color: number[])
---@return table option
local function ColorChoice(get, set)
    return {
        type = "color",
        ---@return number, number, number
        get = function()
            local color = get()
            return color[1], color[2], color[3]
        end,
        ---@param _ table AceConfig's info
        ---@param r number
        ---@param g number
        ---@param b number
        set = function(_, r, g, b)
            set({ r, g, b })
        end,
    }
end

---Whether each shield has its own look, in place of the bar's.
---@return boolean
local function OwnLooks()
    return Addon.db.profile.ownLooks
end

---@return boolean
local function SharedLook()
    return not Addon.db.profile.ownLooks
end

---The bar's texture and colour, for while the shields have none of their own.
---@return table texture
---@return table color
local function BarLook()
    local texture = MediaOption("statusbar", "texture", L.TEXTURE, 5)
    local color = ColorChoice(function()
        return Addon.db.profile.color
    end, function(value)
        Addon:Set("color", value)
    end)
    color.name, color.order = L.COLOR, 6
    texture.hidden, color.hidden = OwnLooks, OwnLooks
    return texture, color
end

---@param key string
---@param order number
---@param arc boolean? only for the half circle, or only for the bar
---@return table option
local function SliderOption(key, order, arc)
    local slider = Addon.SLIDERS[key]
    return Setting({
        type = "range",
        name = slider.name,
        order = order,
        min = slider.min,
        max = slider.max,
        step = slider.step,
        ---@return boolean
        hidden = function()
            return arc ~= nil and arc == (Addon:ArcSide() == nil)
        end,
    })
end

---How fast the texture and the light move, while they do.
---@return table option
local function SpeedOption()
    local option = SliderOption("speed", 2)
    ---@return boolean
    option.hidden = function()
        return Addon.db.profile.motion == Addon.MOTIONS.still
    end
    return option
end

---How a shield's row comes in, with "at once" on top.
---@return table option
local function AppearOption()
    local NONE = Addon.NO_ANIMATION
    return Setting({
        type = "select",
        name = L.APPEAR,
        desc = L.APPEAR_DESC,
        order = 3,
        ---@return table<string, string>
        values = function()
            local names = Alive:Entrances()
            names[NONE] = L.APPEAR_NONE
            return names
        end,
        ---@return string[]
        sorting = function()
            ---@type string[]
            local order = {}
            for name in pairs(Alive:Entrances()) do
                order[#order + 1] = name
            end
            table.sort(order)
            table.insert(order, 1, NONE)
            return order
        end,
    })
end

---@param name string
---@param order number
---@param args table<string, table>
---@return table option
local function Box(name, order, args)
    return { type = "group", inline = true, name = name, order = order, args = args }
end

---The general page's own entries.
---@return table<string, table>
local function TrackerOptions()
    local texture, color = BarLook()
    return {
        desc = { type = "description", name = C_AddOns.GetAddOnMetadata(Addon.NAME, "Notes"), order = 1 },
        test = {
            type = "execute",
            name = L.TEST,
            desc = L.TEST_DESC,
            order = 2,
            func = function()
                Addon:ToggleTest()
            end,
        },
        move = {
            type = "execute",
            name = L.MOVE,
            desc = L.MOVE_DESC,
            order = 2.1,
            ---@return boolean
            hidden = function()
                return not Addon.place:CanToggle()
            end,
            func = function()
                Addon.place:Toggle()
            end,
        },
        mover = {
            type = "select",
            name = L.MOVER,
            desc = L.MOVER_DESC,
            order = 2.2,
            confirm = true,
            confirmText = L.MOVER_CONFIRM,
            ---@return table<string, string>
            values = function()
                local lib = LibStub("LibPutItThere-1.0") --[[@as LibPutItThere]]
                ---@type table<string, string>
                local values = {}
                for _, way in ipairs(lib:GetWays()) do
                    values[way] = lib.names[way]
                end
                return values
            end,
            ---@return boolean
            hidden = function()
                return #LibStub("LibPutItThere-1.0"):GetWays() < 2
            end,
            ---@return string?
            get = function()
                return Addon.place.way
            end,
            ---@param _ table AceConfig's info
            ---@param way LibPutItThereWay
            set = function(_, way)
                Addon:Set("mover", way)
                C_UI.Reload()
            end,
        },
        bar = Box(L.BAR, 3, {
            shape = Setting({
                type = "select",
                name = L.SHAPE,
                desc = L.SHAPE_DESC,
                order = 0.5,
                values = { bar = L.SHAPE_BAR, arcLeft = L.SHAPE_LEFT, arcRight = L.SHAPE_RIGHT },
                sorting = { "bar", "arcLeft", "arcRight" },
            }),
            radius = SliderOption("radius", 1, true),
            width = SliderOption("width", 1),
            height = SliderOption("height", 2, false),
            full = Setting({
                type = "range",
                name = L.FULL,
                desc = L.FULL_DESC,
                order = 3,
                min = 5,
                max = 100,
                step = 5,
            }),
            from = Setting({
                type = "range",
                name = L.FROM,
                desc = L.FROM_DESC,
                order = 4,
                min = 0,
                max = 20,
                step = 1,
            }),
            ownLooks = Setting({
                type = "toggle",
                name = L.OWN_LOOKS,
                desc = L.OWN_LOOKS_DESC,
                order = 4.5,
                width = "full",
            }),
            texture = texture,
            color = color,
        }),
        motionBox = Box(L.MOTION, 3.5, {
            motion = Setting({
                type = "select",
                name = L.MOTION_TEXTURE,
                desc = L.MOTION_DESC,
                order = 1,
                values = { alive = L.MOTION_ALIVE, flow = L.MOTION_FLOW, still = L.MOTION_STILL },
                sorting = { "alive", "flow", "still" },
            }),
            speed = SpeedOption(),
            appear = AppearOption(),
            smooth = Setting({ type = "toggle", name = L.SMOOTH, desc = L.SMOOTH_DESC, order = 4, width = "full" }),
        }),
        text = Box(L.TEXT, 4, {
            amount = Setting({ type = "toggle", name = L.AMOUNT, order = 1 }),
            times = Setting({ type = "toggle", name = L.TIMES, order = 2 }),
            font = MediaOption("font", "font", L.FONT, 3),
            fontSize = SliderOption("fontSize", 4),
            outline = Setting({
                type = "select",
                name = L.OUTLINE,
                order = 5,
                values = { none = L.OUTLINE_NONE, thin = L.OUTLINE_THIN, thick = L.OUTLINE_THICK },
                sorting = { "none", "thin", "thick" },
            }),
        }),
        icons = Box(L.ICONS, 5, {
            icons = Setting({ type = "toggle", name = L.SHOW_ICONS, order = 1 }),
            names = Setting({ type = "toggle", name = L.NAMES, desc = L.NAMES_DESC, order = 1.5 }),
            iconSize = SliderOption("iconSize", 2),
            auraBars = {
                type = "toggle",
                name = L.AURA_BARS,
                desc = L.AURA_BARS_DESC,
                order = 3,
                width = "full",
                ---@return boolean
                hidden = function()
                    return not Addon.auraBars:IsThere()
                end,
                ---@return boolean
                disabled = function()
                    return InCombatLockdown()
                end,
                ---@return boolean
                get = function()
                    return Addon.auraBars:IsOn()
                end,
                ---@param _ table AceConfig's info
                ---@param on boolean
                set = function(_, on)
                    Addon.auraBars:Set(on)
                end,
            },
        }),
        party = Box(L.PARTY, 5.5, {
            party = Setting({ type = "toggle", name = L.PARTY_SHOW, desc = L.PARTY_DESC, order = 1, width = "full" }),
            partyPlace = Setting({
                type = "select",
                name = L.PARTY_PLACE,
                order = 2,
                values = { left = L.PARTY_LEFT, right = L.PARTY_RIGHT, center = L.PARTY_CENTER },
                sorting = { "left", "center", "right" },
            }),
            partyGap = SliderOption("partyGap", 3),
            partySize = SliderOption("partySize", 4),
        }),
    }
end

---The page with a line per shield: whether it has a row, its texture and its colour.
---@return table<string, table>
local function ShieldOptions()
    ---@type table<string, table>
    local args = {
        desc = { type = "description", name = L.SHIELDS_DESC, order = 1 },
        reset = {
            type = "execute",
            name = L.LOOKS_RESET,
            order = 100,
            hidden = SharedLook,
            func = function()
                Addon:ResetLooks()
            end,
        },
    }
    for index, shield in ipairs(Addon.SHIELDS) do
        local key = shield.key
        args[key] = {
            type = "toggle",
            name = Addon.ShieldName(shield),
            desc = L.SHIELD_ROW_DESC,
            order = index + 1,
            width = 1.1,
            ---@return boolean
            get = function()
                return not Addon.db.profile.hidden[key]
            end,
            ---@param _ table AceConfig's info
            ---@param shown boolean
            set = function(_, shown)
                Addon:ShowShield(key, shown)
            end,
        }
        local texture = MediaChoice("statusbar", function()
            return (Addon:ShieldLook(key))
        end, function(value)
            Addon:SetShieldLook(key, "texture", value)
        end)
        local color = ColorChoice(function()
            return (select(2, Addon:ShieldLook(key)))
        end, function(value)
            Addon:SetShieldLook(key, "color", value)
        end)
        texture.name, texture.order, texture.width, texture.hidden = "", index + 1.1, 1.1, SharedLook
        color.name, color.order, color.width, color.hidden = "", index + 1.2, 0.3, SharedLook
        args[key .. "Texture"], args[key .. "Color"] = texture, color
    end
    return args
end

---@return table
function Addon:GetOptionsTable()
    local general = TrackerOptions()
    -- Only in a copy straight from the repository (Core\Dev.lua).
    general.dev = Addon.DevOptions and Addon:DevOptions() or nil
    return {
        type = "group",
        name = addonName,
        childGroups = "tab",
        args = {
            general = {
                type = "group",
                name = L.GENERAL,
                order = 1,
                args = general,
            },
            shields = { type = "group", name = L.ICONS, order = 2, args = ShieldOptions() },
            profiles = ProfileOptions(),
        },
    }
end

function Addon:SetupOptions()
    LibStub("AceConfig-3.0"):RegisterOptionsTable(addonName, function()
        return self:GetOptionsTable()
    end)
    local dialog = LibStub("AceConfigDialog-3.0")
    dialog:SetDefaultSize(addonName, WINDOW_WIDTH, WINDOW_HEIGHT)
    dialog:AddToBlizOptions(addonName, addonName, nil, "general")
    -- Every other tab becomes a page under it, in the window's order.
    ---@type table<string, { name: string, order: number }>
    local tabs = self:GetOptionsTable().args
    ---@type string[]
    local keys = {}
    for key in pairs(tabs) do
        if key ~= "general" then keys[#keys + 1] = key end
    end
    ---@param a string
    ---@param b string
    table.sort(keys, function(a, b)
        return tabs[a].order < tabs[b].order
    end)
    for _, key in ipairs(keys) do
        dialog:AddToBlizOptions(addonName, tabs[key].name, addonName, key)
    end
end

---Opens the options in their own window, which can be moved and resized, or closes it when open.
function Addon:OpenOptions()
    local dialog = LibStub("AceConfigDialog-3.0")
    if dialog.OpenFrames[addonName] then
        dialog:Close(addonName)
        return
    end
    dialog:Open(addonName)
    local frame = dialog.OpenFrames[addonName].frame --[[@as Frame]]
    frame:SetResizeBounds(MIN_WIDTH, MIN_HEIGHT)
    if not hookedFrames[frame] then
        hookedFrames[frame] = true
        frame:HookScript("OnHide", ResetBounds)
    end
end
