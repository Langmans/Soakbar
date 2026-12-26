local _, ns = ...

-- Keeps the shields that have a row here off ElvUI's aura bars of the player, by LibLeaveItOut.

---@type Addon
local Addon = ns

Addon.auraBars = (LibStub("LibLeaveItOut-1.0") --[[@as LibLeaveItOut]]):New({
    ---@return LibLeaveItOutSaved
    saved = function()
        return Addon.db.global.auraBars
    end,
    ---@param spells table<number, boolean>
    spells = function(spells)
        if not Addon.db.profile.icons then return end
        for id in pairs(Addon.ShownSpells()) do
            spells[id] = true
        end
    end,
})
