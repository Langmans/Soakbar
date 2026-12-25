local _, ns = ...

-- The shields that absorb damage and can be on you, from yourself or somebody else: the class they come from,
-- and every rank by the ID of the buff that absorbs, which is not always the spell that is cast.

---@type Addon
local Addon = ns

-- stylua: ignore
---@type AddonShield[]
Addon.SHIELDS = {
    { key = "powerWordShield", class = "PRIEST",
        spells = { 17, 592, 600, 3747, 6065, 6066, 10898, 10899, 10900, 10901, 27607, 1236154 } },
    { key = "divineAegis", class = "PRIEST", spells = { 431624 } },
    { key = "contingencyPlan", class = "PRIEST", spells = { 1277463, 1277464, 1277465, 1277466, 1277467 } },
    -- Light's Fury: what the hits of Seal of Fury give.
    { key = "sealOfFury", class = "PALADIN", spells = { 1310927 } },
    { key = "templarsBulwark", class = "PALADIN", spells = { 1311015 } },
    { key = "iceBarrier", class = "MAGE", spells = { 11426, 13031, 13032, 13033, 1213278 } },
    { key = "manaShield", class = "MAGE",
        spells = { 1463, 8494, 8495, 10191, 10192, 10193, 412116, 412118, 412120, 412121, 412122, 412123 } },
    { key = "fireWard", class = "MAGE",
        spells = { 543, 8457, 8458, 10223, 10225, 412214, 412218, 412230, 412231, 412232 } },
    { key = "frostWard", class = "MAGE",
        spells = { 6143, 8461, 8462, 10177, 28609, 412202, 412205, 412207, 412209, 412210 } },
    { key = "sacrifice", class = "WARLOCK", spells = { 7812, 19438, 19440, 19441, 19442, 19443 } },
    { key = "shadowWard", class = "WARLOCK", spells = { 6229, 11739, 11740, 28610 } },
    { key = "spellstone", class = "WARLOCK", spells = { 128, 17729, 17730 } },
    -- Fire, shadow, frost, holy, nature and arcane.
    { key = "potions", name = "POTIONS",
        spells = {
            7230, 7231, 7232, 7233, 7234, 12561, 17543, 29432, 1220538,
            7235, 7241, 7242, 7243, 7244, 17548,
            7236, 7237, 7238, 7239, 7240, 17544,
            7245, 7246, 7247, 7248, 7249, 17545,
            7250, 7251, 7252, 7253, 7254, 17546,
            17549,
        } },
    { key = "other", name = "OTHER",
        spells = {
            4057, 4077, 9800, 10368, 10618, 11657, 12040, 13234, 13744, 17252, 20620, 20706, 21956, 22417, 23506,
            23991, 25746, 25747, 25750, 26470, 27533, 27534, 27535, 27536, 27538, 27540, 27779, 28810, 29506,
            58597, 412018, 435168, 440651, 450654, 474116, 1213232, 1213375, 1215509, 1215510, 1215511, 1215512,
            1215513, 1215514, 1271632, 1291097, 1293733, 1295780, 1302362, 1314412, 1316048,
        } },
}

---What a shield is called, in the colour of its class: the game's name of its first rank, or a text for a kind
---of several spells.
---@param shield AddonShield
---@return string
function Addon.ShieldName(shield)
    if shield.name then return Addon.L[shield.name] end
    local name = C_Spell.GetSpellName(shield.spells[1]) or shield.key
    local color = RAID_CLASS_COLORS[shield.class] --[[@as AddonClassColor]]
    return color:WrapTextInColorCode(name)
end
