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
local COVERS = 20 -- levels between the fill and its flare, for the looks of the shields (Looks.lua)
local WHITE = { 1, 1, 1 }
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

---@param parent Frame
---@param level number
---@param over Frame it is as large as that
---@param masks MaskTexture[]
---@return Texture
local function Layer(parent, level, over, masks)
    local texture = parent:CreateTexture(nil, "ARTWORK", nil, level)
    texture:SetAllPoints(over)
    for _, mask in ipairs(masks) do
        texture:AddMaskTexture(mask)
    end
    return texture
end

---Which way up a bar's texture goes: along the bar, or on its end in the half circle. What was left is then below, what
---was on top is on the outer side.
---@param texture Texture
---@param side number? as ArcSide's
local function TurnPaint(texture, side)
    if not side then
        texture:SetTexCoord(0, 1, 0, 1)
        return
    end
    local outer, inner = side == 1 and 1 or 0, side == 1 and 0 or 1
    texture:SetTexCoord(1, outer, 0, outer, 1, inner, 0, inner)
end

---The same for a light. Its file stands up already, its top on the right.
---@param texture Texture
---@param side number? as ArcSide's
local function TurnLight(texture, side)
    if not side then
        texture:SetTexCoord(1, 1, 0, 1, 1, 0, 0, 0)
        return
    end
    texture:SetTexCoord(side == 1 and 0 or 1, side == 1 and 1 or 0, 0, 1)
end

---@param look AddonLook
---@return AddonLight
local function LightOf(look)
    return LIGHTS[look.texture] or OTHER
end

---@param paint Texture
---@param look AddonLook
---@param side number? as ArcSide's
local function DressPaint(paint, look, side)
    local color, bright = look.color, Addon.db.profile.motion == MOTIONS.alive and UNDER_LIGHT or 1
    paint:SetTexture(look.file, "REPEAT", "CLAMP")
    paint:SetVertexColor(color[1] * bright, color[2] * bright, color[3] * bright)
    TurnPaint(paint, side)
end

---@param light Texture
---@param look AddonLook
---@param color number[]
---@param side number? as ArcSide's
local function DressLight(light, look, color, side)
    light:SetTexture(Alive:Light(LightOf(look).art), "CLAMP", "REPEAT")
    light:SetVertexColor(
        color[1] + (1 - color[1]) * PALER,
        color[2] + (1 - color[2]) * PALER,
        color[3] + (1 - color[3]) * PALER
    )
    light:SetShown(Addon.db.profile.motion == MOTIONS.alive)
    TurnLight(light, side)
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
    flare.frame:SetFrameLevel(parent:GetFrameLevel() + COVERS)
    local paint = Layer(parent, 0, parent, {})
    local mask = Alive:Reveal(bar, paint, 1, 1, along)
    ---@type MaskTexture[]
    local masks = { mask }
    if cut then
        paint:AddMaskTexture(cut)
        masks[2] = cut
    end
    local light, wild = Layer(parent, 1, parent, masks), Layer(flare.frame, 2, parent, masks)
    light:SetBlendMode("ADD")
    wild:SetBlendMode("ADD")
    ---@type AddonFill
    local fill = {
        bar = bar,
        frame = parent,
        mask = mask,
        masks = masks,
        paint = paint,
        light = light,
        wild = wild,
        flare = flare,
        beats = {},
        flow = Alive:Slide(parent, paint, FLOW, true, Addon.NAME),
        slide = Alive:Slide(parent, light, FLOW, false, Addon.NAME),
        rush = Alive:Slide(parent, wild, FLOW, false, Addon.NAME),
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
---@param look AddonLook
---@param side number? as ArcSide's
---@param on boolean it is the one that shows
function Addon:StyleFill(fill, width, height, look, side, on)
    local profile, light = self.db.profile, LightOf(look)
    local alive, moves = profile.motion == MOTIONS.alive, profile.motion ~= MOTIONS.still
    fill.bar:SetSize(width, height)
    fill.mask:SetSize(width, height)
    DressPaint(fill.paint, look, side)
    DressLight(fill.light, look, look.color, side)
    -- Over any of the shields' own colours.
    DressLight(fill.wild, look, profile.ownLooks and WHITE or look.color, side)
    fill.flow.Slide:SetDuration(FLOW / profile.speed)
    fill.slide.Slide:SetDuration(light.seconds / profile.speed)
    fill.rush.Slide:SetDuration(light.seconds / PACE / profile.speed)
    -- One per rhythm and speed: an animation once made stays.
    Run(fill.beat, false)
    local pace = light.rhythm .. profile.speed
    fill.beats[pace] = fill.beats[pace] or Alive:Beat(fill.bar, fill.light, light.rhythm, 1 / profile.speed)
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

---Draws a shield's look over a fill, in a button of the game's: it moves the same way.
---@param button AddonAuraButton
---@param fill AddonFill
---@param look AddonLook
---@param side number? as ArcSide's
function Addon:DrawLook(button, fill, look, side)
    local profile, light = self.db.profile, LightOf(look)
    local paint, glow = Layer(button, 0, fill.frame, fill.masks), Layer(button, 1, fill.frame, fill.masks)
    glow:SetBlendMode("ADD")
    DressPaint(paint, look, side)
    DressLight(glow, look, look.color, side)
    if profile.motion == MOTIONS.still then return end
    button:AddAuraAssignedAnimation(Alive:Slide(button, paint, FLOW / profile.speed, true, Addon.NAME))
    if profile.motion ~= MOTIONS.alive then return end
    button:AddAuraAssignedAnimation(Alive:Slide(button, glow, light.seconds / profile.speed, false, Addon.NAME))
    button:AddAuraAssignedAnimation(Alive:Beat(button, glow, light.rhythm, 1 / profile.speed))
end

---The shields took a hit, or there is a new one: what they still take changed.
function Addon:FlareUp()
    if self.db.profile.motion ~= MOTIONS.alive then return end
    local tracker = self.tracker
    local fill = self:ArcSide() and tracker.arc.fill or tracker.fill
    fill.flare:Stir(HIT)
end
