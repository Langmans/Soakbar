-- What moves: the texture, the light over it, the flare of a hit, and how a shield comes in (Core\Fill.lua).

describe("the bar lives:", function()
    local client, Addon, tracker

    local function start(opts)
        client = NewClient(opts):login()
        client:loadLayout("Modern"):advance(1)
        Addon = client.Addon
        tracker = Addon.tracker
    end
    local function set(key, value)
        Addon:Set(key, value)
        client:advance(1)
    end
    local function rowAnimation()
        for _, container in ipairs(client.containers) do
            if container.on and container.group then
                return container.group.buttons[1].given.AddAuraAssignedAnimation
            end
        end
    end
    before_each(function()
        start()
    end)
    after_each(function()
        assert.are.same({}, client.errors)
    end)

    it("its texture flows and a light beats over it, of the kind that suits the texture", function()
        local fill = tracker.fill
        assert.is_true(fill.flow.playing and fill.slide.playing and fill.beat.playing)
        assert.is_true(fill.light.shown)
        assert.is_truthy(fill.light.texture:find("glint", 1, true), "Bubble")
        set("texture", "Soakbar Rune")
        assert.is_truthy(fill.light.texture:find("lightning", 1, true))
        set("texture", "Solid")
        assert.is_truthy(fill.light.texture:find("sheen", 1, true), "another addon's texture has a gleam")
        assert.is_true(fill.beat.playing)
    end)

    it("the light is a brighter version of your colour, over a darker texture", function()
        local fill = tracker.fill
        set("color", { 1, 0.5, 0 })
        assert.are.same({ 1, 0.75, 0.5 }, fill.light.color)
        assert.is_true(fill.paint.color[1] < 1)
        set("motion", "flow")
        assert.are.same({ 1, 0.5, 0 }, fill.paint.color)
    end)

    it("or only flows, or stands still", function()
        local fill = tracker.fill
        set("motion", "flow")
        assert.is_true(fill.flow.playing)
        assert.is_false(fill.slide.playing or fill.beat.playing or fill.light.shown)
        set("motion", "still")
        assert.is_false(fill.flow.playing)
        set("motion", "alive")
        assert.is_true(fill.flow.playing and fill.slide.playing and fill.beat.playing)
    end)

    it("the texture goes along the bar, the light up in its file, over and over", function()
        local fill = tracker.fill
        assert.are.same({ -1, 0 }, fill.flow.Slide.offset)
        assert.are.same({ 0, 1 }, fill.slide.Slide.offset)
        assert.are.same({ 0, 1 }, fill.rush.Slide.offset)
        assert.are.equal("REPEAT", fill.flow.looping)
    end)

    it("as fast as you like", function()
        local flow = tracker.fill.flow.Slide
        local before = flow.duration
        set("speed", 2)
        assert.are.equal(before / 2, flow.duration)
    end)

    it("the half circle too, and only the one of the two that shows", function()
        set("shape", "arcLeft")
        local fill = tracker.arc.fill
        assert.is_true(fill.flow.playing and fill.slide.playing and fill.beat.playing)
        assert.is_false(tracker.fill.flow.playing)
        set("shape", "bar")
        assert.is_false(fill.flow.playing)
        assert.is_true(tracker.fill.flow.playing)
    end)

    it("goes on when the interface comes back from being hidden", function()
        local fill = tracker.fill
        fill.flow:Stop()
        fill.bar.hooks.OnShow[1](fill.bar)
        assert.is_true(fill.flow.playing)
    end)

    it("glides to where it goes, or jumps", function()
        client:absorb(120)
        assert.are.equal(Enum.StatusBarInterpolation.ExponentialEaseOut, tracker.bar.interpolation)
        set("smooth", false)
        client:absorb(90)
        assert.are.equal(Enum.StatusBarInterpolation.Immediate, tracker.bar.interpolation)
        set("smooth", true)
        client:slash("test")
        client:advance(1)
        assert.are.equal(
            Enum.StatusBarInterpolation.Immediate,
            tracker.bar.interpolation,
            "the example moves by itself"
        )
    end)

    it("flares up when a shield takes a hit, also when the game hides how hard", function()
        local group = tracker.fill.flare.group
        client:fire("UNIT_MAXHEALTH", "player")
        assert.are.equal(0, group.plays)
        client:absorb(120)
        assert.are.equal(1, group.plays)
        client:advance(1)
        client:absorb(SECRET)
        assert.are.equal(2, group.plays)
        client:advance(1)
        client:absorb(50, "target")
        assert.are.equal(2, group.plays, "somebody else's")
        set("motion", "flow")
        client:absorb(90)
        assert.are.equal(2, group.plays)
        assert.are.equal(0, tracker.arc.fill.flare.group.plays)
    end)

    it("shows in the example how it takes hits", function()
        client:slash("test")
        client:advance(3)
        assert.is_true(tracker.fill.flare.group.plays > 0)
    end)

    it("a shield's row comes in with an animation, or at once", function()
        assert.are.equal("AnimationGroup", rowAnimation().region.kind)
        set("appear", "none")
        assert.is_nil(rowAnimation())
    end)

    it("the example shows how that looks, once for every choice", function()
        client:slash("test")
        client:advance(1)
        local entrances = tracker.examples[1].entrances
        assert.are.equal(1, entrances.fadeIn.plays)
        set("iconSize", 30)
        assert.are.equal(1, entrances.fadeIn.plays)
        set("appear", "bounceIn")
        assert.are.equal(1, entrances.bounceIn.plays)
        set("appear", "none")
        client:slash("test")
        client:slash("test")
        assert.are.equal(1, entrances.fadeIn.plays)
        set("appear", "fadeIn")
        assert.are.equal(2, entrances.fadeIn.plays)
    end)

    it("the options have it all", function()
        local args = Addon:GetOptionsTable().args.general.args.motionBox.args
        assert.are.same({ "alive", "flow", "still" }, args.motion.sorting)
        assert.are.equal("none", args.appear.sorting()[1])
        assert.are.equal("Fade in", args.appear.values().fadeIn)
        assert.is_string(args.appear.values().none)
        assert.is_false(args.speed.hidden())
        set("motion", "still")
        assert.is_true(args.speed.hidden())
    end)
end)
