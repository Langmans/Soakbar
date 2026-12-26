local addonName, ns = ...

-- The addon object and its saved data. The addon object is the namespace the client hands every
-- file (`Addon`), and other addons reach it through AceAddon. Every name the game and other addons
-- see is made from the folder's name, NAME (README > Renaming).

---@type Addon
local Addon = LibStub("AceAddon-3.0"):NewAddon(ns, addonName, "AceConsole-3.0", "AceEvent-3.0")
Addon.L = LibStub("AceLocale-3.0"):GetLocale(addonName)

-- The folder's name; the slash command is NAME in lower case, plus SLASH_ALIAS.
Addon.NAME = addonName
Addon.SLASH_ALIAS = "soak"

-- Classic Era; else WoW: Forever.
Addon.isEra = WOW_PROJECT_ID == WOW_PROJECT_CLASSIC

---A global name of the addon's own (a frame's, the saved variables'), NAME first.
---@param suffix string
---@return string
function Addon.Global(suffix)
    return addonName .. suffix
end

-- The saved data: the settings per profile, what is the same for every character in global.
-- shape: a SHAPES value; full: the bar is, at that percentage of your health; from: it shows above that one;
-- ownLooks: each shield its own texture and colour, in looks when chosen (Looks.lua);
-- texture, font: nil for ElvUI's or the usual one; partyPlace: a PLACES key (Party.lua); mover: a LibPutItThere way, nil for the best there is;
-- places: its spot -> where the tracker stands; hidden: the shields without an icon.
---@type { profile: AddonProfile, global: AddonGlobal }
Addon.DEFAULTS = {
    profile = {
        shape = "bar",
        radius = 185,
        width = 180,
        height = 16,
        full = 30,
        from = 2,
        color = { 0.55, 0.8, 1 },
        ownLooks = true,
        looks = { ["*"] = {} },
        motion = "alive",
        speed = 1,
        smooth = true, -- the bar glides to where it goes
        appear = "fadeIn", -- how a shield's row comes in: an animation of LibAnimate, or NO_ANIMATION
        amount = true,
        fontSize = 12,
        outline = "thin",
        icons = true,
        iconSize = 20,
        names = true,
        times = true,
        party = false, -- ElvUI and the game show a part of it already
        partyPlace = "right",
        partyGap = 4,
        partySize = 24,
        places = {},
        hidden = { sealOfFury = true }, -- a little on every hit
    },
    -- ElvUI profile -> what its aura bars had before (AuraBars.lua).
    global = { auraBars = {} },
}

function Addon:OnInitialize()
    self.db = LibStub("AceDB-3.0"):New(Addon.Global("DB"), Addon.DEFAULTS, true) --[[@as AddonDB]]
    self:SetupCommands()
    self:SetupOptions()
end
