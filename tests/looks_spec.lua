-- Each shield its own texture and colour, on its row and on the bar (Core\Looks.lua).

describe("each shield's own look", function()
    local client, Addon, tracker
    local SPELLS = { powerWordShield = 17, iceBarrier = 11426, fireWard = 543, frostWard = 6143, sealOfFury = 1310927 }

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
    local function options()
        return Addon:GetOptionsTable().args.shields.args
    end
    ---What of a container's groups or slots draws a shield.
    local function of(list, key)
        for index, drawn in ipairs(list) do
            if drawn.options.candidateFilters.includeSpellIDs[SPELLS[key]] then return drawn, index end
        end
    end
    ---The bar in a shield's row.
    local function row(key)
        return of(tracker.container.groups, key).buttons[1].given.SetDurationBar.region
    end
    ---The textures of a shield's look on the bar: its paint and its light.
    local function onBar(key)
        local slot, index = of(tracker.cover.slots, key)
        local textures = {}
        for _, region in ipairs(client.regions) do
            if region.parent == slot.button and region.kind == "Texture" then textures[#textures + 1] = region end
        end
        return textures[1], textures[2], slot, index
    end
    before_each(function()
        start()
    end)
    after_each(function()
        assert.are.same({}, client.errors)
    end)

    it("is on its row", function()
        assert.is_truthy(row("fireWard").barTexture:find("Ember", 1, true))
        assert.is_truthy(row("iceBarrier").barTexture:find("Frost", 1, true))
        local fire, frost = row("fireWard").barColor, row("iceBarrier").barColor
        assert.is_true(fire[1] > fire[3] and frost[3] > frost[1])
    end)

    it("is on the bar while you have that shield, which only the game knows", function()
        assert.is_true(tracker.cover.on)
        assert.are.equal("player", tracker.cover.unit)
        local paint, light, slot = onBar("fireWard")
        assert.are.equal("HELPFUL", slot.filter)
        assert.is_truthy(paint.texture:find("Ember", 1, true))
        assert.is_truthy(light.texture:find("flare", 1, true))
        assert.are.same({ tracker.fill.mask }, paint.masks, "as much of it as the shields still take")
        assert.are.same({ tracker.fill.mask }, light.masks)
        assert.are.equal(3, #slot.button.animations, "the paint flows, the light flows and beats")
    end)

    it("is of the first in the list when you have several", function()
        local _, _, first, one = onBar("powerWordShield")
        local _, _, last, two = onBar("fireWard")
        assert.is_true(one < two)
        assert.is_true(first.button.level > last.button.level)
        assert.is_true(tracker.fill.flare.frame.level > first.button.level, "the flare over them all")
        assert.is_true(tracker.amount.parent.level > tracker.fill.flare.frame.level)
    end)

    it("is on the bar for a shield without a row too", function()
        assert.is_nil(of(tracker.container.groups, "sealOfFury"))
        assert.is_table(of(tracker.cover.slots, "sealOfFury"))
    end)

    it("goes round the half circle, cut to its shape", function()
        set("shape", "arcLeft")
        local paint = onBar("fireWard")
        assert.are.same({ tracker.arc.fill.mask, tracker.arc.cut }, paint.masks)
        assert.are.equal(tracker.arc.frame, tracker.cover.parent)
    end)

    it("moves as the bar does", function()
        set("motion", "flow")
        local _, light, slot = onBar("fireWard")
        assert.are.equal(1, #slot.button.animations)
        assert.is_false(light.shown)
        set("motion", "still")
        assert.are.equal(0, #select(3, onBar("fireWard")).button.animations)
    end)

    it("is yours to choose, per shield, and to put back", function()
        local args = options()
        assert.are.equal("Soakbar Ember", args.fireWardTexture.get())
        assert.are.equal("Soakbar Frost", args.frostWardTexture.get())
        args.fireWardTexture.set(nil, "Solid")
        args.fireWardColor.set(nil, 0.1, 0.2, 0.3)
        client:advance(1)
        assert.are.equal("Solid", options().fireWardTexture.get())
        assert.are.same({ 0.1, 0.2, 0.3 }, { options().fireWardColor.get() })
        assert.are.same({ 0.1, 0.2, 0.3 }, row("fireWard").barColor)
        assert.is_nil(row("fireWard").barTexture:find("Ember", 1, true))
        assert.is_truthy(row("iceBarrier").barTexture:find("Frost", 1, true))
        options().reset.func()
        client:advance(1)
        assert.is_truthy(row("fireWard").barTexture:find("Ember", 1, true))
    end)

    it("can be off: then all have the bar's", function()
        local general = Addon:GetOptionsTable().args.general.args.bar.args
        assert.is_true(general.texture.hidden() and general.color.hidden())
        set("ownLooks", false)
        assert.is_false(general.texture.hidden() or general.color.hidden())
        assert.is_true(
            options().fireWardTexture.hidden() and options().fireWardColor.hidden() and options().reset.hidden()
        )
        assert.is_nil(tracker.cover)
        assert.are.equal(1, #tracker.container.groups, "one group will do")
        assert.are.same({ 0.55, 0.8, 1 }, row("fireWard").barColor)
    end)

    it("shares a group between shields that look the same, for each costs the game ten buttons", function()
        assert.are.equal(of(tracker.container.groups, "iceBarrier"), (of(tracker.container.groups, "frostWard")))
        assert.is_true(#tracker.container.groups < 10)
    end)

    it("is made anew only when something of it changes", function()
        local rows, cover = tracker.container, tracker.cover
        set("partyGap", 9)
        assert.are.equal(rows, tracker.container)
        assert.are.equal(cover, tracker.cover)
        set("speed", 2)
        assert.are.equal(rows, tracker.container)
        assert.are_not.equal(cover, tracker.cover)
        cover = tracker.cover
        set("iconSize", 30)
        assert.are_not.equal(rows, tracker.container)
        assert.are.equal(cover, tracker.cover)
        assert.is_false(rows.on)
    end)

    it("waits until you are done with a slider or the colour wheel, but the example follows", function()
        local count = #client.containers
        for step = 1, 10 do
            options().fireWardColor.set(nil, step / 10, 0, 0)
            client:advance(0.2)
        end
        assert.are.equal(count, #client.containers)
        client:advance(1)
        assert.are.equal(count + 2, #client.containers, "the rows and the bar")
        client:slash("test")
        for step = 1, 10 do
            options().fireWardColor.set(nil, 0, step / 10, 0)
            client:advance(0.2)
        end
        assert.is_true(tracker.examples[3].bar.barColor[2] > 0.5)
    end)

    it("shows in the example", function()
        client:slash("test")
        assert.is_nil(tracker.cover)
        assert.is_truthy(tracker.fill.paint.texture:find("Bubble", 1, true))
        assert.is_truthy(tracker.examples[3].bar.barTexture:find("Ember", 1, true))
        client:slash("test")
        assert.is_table(tracker.cover)
    end)

    it("the list says which have a row", function()
        assert.is_true(options().fireWard.get())
        assert.is_false(options().sealOfFury.get())
        options().fireWard.set(nil, false)
        client:advance(1)
        assert.is_nil(of(tracker.container.groups, "fireWard"))
    end)
end)
