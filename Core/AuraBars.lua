local _, ns = ...

-- Keeps the shields that have a row here off ElvUI's aura bars of the player. Those have filter groups, each with
-- a list of spells to block. Every group that is on gets a list of the addon's own: what its list had, plus the
-- shields. ElvUI's lists stay as they are, as other frames use them too, and what a group had is kept to put back.

---@type Addon
local Addon = ns

local ELVUI_LIST = "Blacklist" -- the list a group has in a new ElvUI profile

---ElvUI's engine and the filter groups of the player's aura bars; nil without ElvUI's unit frames.
---@return AddonElvEngine?
---@return table<string, AddonElvGroup>?
local function Groups()
    if not ElvUI then return nil end
    local E = (ElvUI --[[@as AddonElvEngine[] ]])[1]
    if not E.filterMax or not E.private.unitframe.enable then return nil end
    return E, E.db.unitframe.units.player.aurabar.friendlyFilter.filterLists
end

---The name of the addon's list for a group, "group1" and so on.
---@param group string
---@return string
local function ListName(group)
    return Addon.NAME .. " " .. group:match("%d+")
end

---@return boolean
function Addon.HasAuraBars()
    return Groups() ~= nil
end

---Whether this ElvUI profile's aura bars leave the shields out.
---@return boolean
function Addon:HidesOnAuraBars()
    local E = Groups()
    return E ~= nil and self.db.global.auraBars[E.data:GetCurrentProfile()] ~= nil
end

---Whether two lists block the same spells.
---@param a table<number|string, AddonElvSpell>
---@param b table<number|string, AddonElvSpell>
---@return boolean
local function Same(a, b)
    for id in pairs(a) do
        if not b[id] then return false end
    end
    for id in pairs(b) do
        if not a[id] then return false end
    end
    return true
end

---What a group should block: what it blocked before, and the shields that have a row here.
---@param before table<number|string, AddonElvSpell>?
---@return table<number|string, AddonElvSpell>
local function Blocked(before)
    ---@type table<number|string, AddonElvSpell>
    local spells = {}
    for id, spell in pairs(before or {}) do
        if spell.enable then spells[id] = { enable = true, priority = 0 } end
    end
    if Addon.db.profile.icons then
        for id in pairs(Addon.ShownSpells()) do
            spells[id] = { enable = true, priority = 0 }
        end
    end
    return spells
end

---Brings the lists up to date with the settings, when the option is on. Not for combat.
function Addon:UpdateAuraBars()
    local E, groups = Groups()
    local saved = E and self.db.global.auraBars[E.data:GetCurrentProfile()]
    if not E or not groups or not saved then return end
    local filters, changed = E.global.unitframe.aurafilters, false
    for name, group in pairs(groups) do
        if group.enable and not saved[name] then
            -- A profile copied from one with the addon's list has that list already: then ElvUI's default.
            local ours = group.blockList == ListName(name)
            saved[name] = {
                useBlocklist = group.useBlocklist and not ours,
                blockList = ours and ELVUI_LIST or group.blockList,
            }
            group.useBlocklist, group.blockList = true, ListName(name)
            changed = true
        end
    end
    for name, before in pairs(saved) do
        local list, mine = filters[before.blockList], filters[ListName(name)]
        local spells = Blocked(before.useBlocklist and list and list.spells or nil)
        if not mine or not Same(mine.spells, spells) then
            filters[ListName(name)] = { type = "Blacklist", spells = spells }
            changed = true
        end
    end
    if changed then E:GetModule("UnitFrames"):CreateAndUpdateUF("player") end
end

---Switches the option, for the ElvUI profile in use. Off gives the groups back what they had, unless you
---picked another list since. Not for combat.
---@param on boolean
function Addon:HideOnAuraBars(on)
    local E, groups = Groups()
    if not E or not groups then return end
    local all, filters = self.db.global.auraBars, E.global.unitframe.aurafilters
    local profile = E.data:GetCurrentProfile() --[[@as string]]
    if on then
        all[profile] = all[profile] or {}
        self:UpdateAuraBars()
        return
    end
    for name, before in pairs(all[profile] or {}) do
        local group = groups[name]
        if group.blockList == ListName(name) then
            group.useBlocklist = before.useBlocklist
            group.blockList = filters[before.blockList] and before.blockList or ELVUI_LIST
        end
    end
    all[profile] = nil
    E:GetModule("UnitFrames"):CreateAndUpdateUF("player")
    -- Another profile may still use the lists.
    if next(all) then return end
    for index = 1, E.filterMax do
        filters[ListName("group" .. index)] = nil
    end
end
