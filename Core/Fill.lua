local _, ns = ...

-- What fills the bar and the half circle, and lives: the texture flows on, a light that suits it beats over it, and
-- a wilder one flares up when a shield takes a hit. LibComeAlive makes the animations, and the game plays them.
-- The texture itself stands behind a bar without a colour, which says how much of it shows.

---@type Addon
local Addon = ns
local Alive = LibStub("LibComeAlive-1.0") --[[@as LibComeAlive]]

Addon.MOTIONS = { alive = "alive", flow = "flow", still = "still" }
local MOTIONS = Addon.MOTIONS

local FLOW = 24 -- seconds in which a texture flows on by its own length
local UNDER_LIGHT = 0.75 -- how bright it stays under a light, for that to stand out
local PALER = 0.5 -- how far a light's colour is from the bar's to white
local CALM = 2.5 -- seconds in which all of a flare sinks away
local HIT = 0.5 -- how much of a flare one hit gives
local PACE = 1.6 -- how much faster than the calm light the wild one moves

-- The light over each texture of ours; `seconds` as FLOW.
---@type table<string, AddonLight>
local LIGHTS = {
    Bubble = { art = "glint", seconds = 18, rhythm = "breath" },
    Frost = { art = "sheen", seconds = 14, rhythm = "swell" },
    Ember = { art = "flare", seconds = 12, rhythm = "heartbeat" },
    Void = { art = "sparks", seconds = 30, rhythm = "twinkle" },
    Rune = { art = "lightning", seconds = 15, rhythm = "flicker" },
    Stone = { art = "sheen", seconds = 22, rhythm = "breath" },
}
local OTHER = { art = "sheen", seconds = 16, rhythm = "breath" } -- over another addon's

---@param group AnimationGroup?
---@param on boolean
local function Run(group, on)
    if not group then return end
    group:Stop()
    if on then group:Play() end
end

---Makes a fill, once.
---@param parent Frame it is as large as that
---@param along boolean from left to right; else from below
---@param cut MaskTexture? the shape it is cut to
---@return AddonFill
function Addon.MakeFill(parent, along, cut)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetPoint("CENTER", parent)
    local flare = Alive:Surge(parent, CALM)
    ---@param frame Frame
    ---@param level number
    ---@return Texture
    local function Layer(frame, level)
        local texture = frame:CreateTexture(nil, "ARTWORK", nil, level)
        texture:SetAllPoints(parent)
        if cut then texture:AddMaskTexture(cut) end
        return texture
    end
    local paint, light, wild = Layer(parent, 0), Layer(parent, 1), Layer(flare.frame, 2)
    local mask = Alive:Reveal(bar, paint, 1, 1, along)
    for _, texture in ipairs({ light, wild }) do
        texture:SetBlendMode("ADD")
        texture:AddMaskTexture(mask)
    end
    ---@type AddonFill
    local fill = {
        bar = bar,
        mask = mask,
        paint = paint,
        light = light,
        wild = wild,
        flare = flare,
        beats = {},
        flow = Alive:Slide(parent, paint, FLOW, true),
        slide = Alive:Slide(parent, light, FLOW),
        rush = Alive:Slide(parent, wild, FLOW),
        plays = {},
    }
    -- The game stops what plays while the interface is hidden.
    bar:HookScript("OnShow", function()
        for group, on in pairs(fill.plays) do
            if on and not group:IsPlaying() then group:Play() end
        end
    end)
    return fill
end

---Dresses a fill in the settings.
---@param fill AddonFill
---@param width number of the bar that says how much shows
---@param height number
---@param on boolean it is the one that shows
function Addon:StyleFill(fill, width, height, on)
    local profile, color = self.db.profile, self.db.profile.color
    local file, texture = self:BarTexture()
    local look = LIGHTS[texture] or OTHER
    local alive, moves = profile.motion == MOTIONS.alive, profile.motion ~= MOTIONS.still
    fill.bar:SetSize(width, height)
    fill.mask:SetSize(width, height)
    fill.paint:SetTexture(file, "REPEAT", "CLAMP")
    local bright = alive and UNDER_LIGHT or 1
    fill.paint:SetVertexColor(color[1] * bright, color[2] * bright, color[3] * bright)
    for _, light in ipairs({ fill.light, fill.wild }) do
        light:SetTexture(Alive:Light(look.art), "CLAMP", "REPEAT")
        light:SetVertexColor(
            color[1] + (1 - color[1]) * PALER,
            color[2] + (1 - color[2]) * PALER,
            color[3] + (1 - color[3]) * PALER
        )
        light:SetShown(alive)
    end
    fill.flow.Slide:SetDuration(FLOW / profile.speed)
    fill.slide.Slide:SetDuration(look.seconds / profile.speed)
    fill.rush.Slide:SetDuration(look.seconds / PACE / profile.speed)
    -- One per rhythm and speed: an animation once made stays.
    Run(fill.beat, false)
    local pace = look.rhythm .. profile.speed
    fill.beats[pace] = fill.beats[pace] or Alive:Beat(fill.bar, fill.light, look.rhythm, 1 / profile.speed)
    fill.beat = fill.beats[pace]
    fill.plays = {
        [fill.flow] = on and moves,
        [fill.slide] = on and alive,
        [fill.rush] = on and alive,
        [fill.beat] = on and alive,
    }
    for group, wanted in pairs(fill.plays) do
        Run(group, wanted)
    end
end

---The shields took a hit, or there is a new one: what they still take changed.
function Addon:FlareUp()
    if self.db.profile.motion ~= MOTIONS.alive then return end
    local tracker = self.tracker
    local fill = self:ArcSide() and tracker.arc.fill or tracker.fill
    fill.flare:Stir(HIT)
end
