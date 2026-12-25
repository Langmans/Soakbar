-- The tracker's place with ElvUI: its movers instead of the game's Edit Mode (Core\Place.lua).

describe("ElvUI's movers", function()
    local client, Addon, tracker, E

    local function start(profile)
        client = NewClient({ elvui = true, saved = profile and { profiles = { Default = profile } } }):login()
        client:loadLayout("Modern"):advance(1)
        Addon, E = client.Addon, ElvUI[1]
        tracker = Addon.tracker
    end
    ---The only mover there is now.
    local function mover()
        local name, holder = next(E.CreatedMovers)
        assert.is_nil(next(E.CreatedMovers, name), "one at a time")
        return holder, name
    end
    local function general()
        return LibStub("AceConfigRegistry-3.0"):GetOptionsTable(TOC_NAME, "dialog", "test-1").args.general.args
    end

    before_each(function()
        start()
    end)
    after_each(function()
        assert.are.same({}, client.errors)
    end)

    it("move the tracker, and Edit Mode does not", function()
        local holder, name = mover()
        assert.are.equal(1, (name:find(TOC_NAME, 1, true)))
        assert.are.equal(TOC_NAME, holder.mover.text)
        assert.are.same({ "CENTER", UIParent, "CENTER", 0, -235 }, holder.originPoint)
        assert.are.equal(holder.parent, select(2, tracker.frame:GetPoint(1)))
        assert.are.equal(180, holder.parent.width)
        assert.is_nil(client.editMode.frames[tracker.frame])
    end)

    it("grow with the tracker", function()
        Addon:Set("width", 240)
        client:advance(1)
        assert.are.equal(240, mover().parent.width)
    end)

    it("are one per shape, each with its own place", function()
        local _, bar = mover()
        E.db.movers = { [bar] = { "TOP", UIParent, "TOP", 5, -40 } }
        Addon:Set("shape", "arcRight")
        client:advance(1)
        local holder, arc = mover()
        assert.are_not.equal(bar, arc)
        assert.are.same({ "CENTER", UIParent, "CENTER", 0.85 * 185, 0 }, holder.originPoint)
        Addon:Set("radius", 200)
        client:advance(1)
        assert.are.equal(0.85 * 200, mover().originPoint[4], "round the character still")
        Addon:Set("shape", "bar")
        client:advance(1)
        holder, arc = mover()
        assert.are.equal(bar, arc)
        assert.are.equal(-40, holder.mover.points[1][5])
    end)

    it("show the example while ElvUI is moving things", function()
        E:ToggleMoveMode()
        assert.is_true(tracker.examples[1].button.shown)
        Addon:Set("shape", "arcLeft")
        client:advance(1)
        assert.is_true(tracker.arc.example.bar.shown, "for another shape too")
        E:ToggleMoveMode()
        assert.is_false(tracker.examples[1].button.shown)
        assert.is_table(tracker.container)
    end)

    it("are a button away in the options", function()
        assert.is_false(general().move.hidden())
        general().move.func()
        assert.is_true(mover().mover.shown)
        general().move.func()
        assert.is_false(mover().mover.shown)
    end)

    it("are your choice: without them it is Edit Mode's, after a reload", function()
        local option = general().mover
        assert.is_false(option.hidden())
        assert.are.same({ elvui = "ElvUI", editmode = "Edit Mode" }, option.values())
        assert.are.equal("elvui", option.get())
        option.set({ "mover" }, "editmode")
        assert.are.equal("editmode", Addon.db.profile.mover)
        assert.are.equal(1, client.reloads)
        start({ mover = "editmode" })
        assert.is_nil(next(E.CreatedMovers))
        assert.is_table(client.editMode.frames[tracker.frame])
        assert.is_true(general().move.hidden())
    end)

    it("are no option without ElvUI", function()
        client = NewClient():login()
        assert.is_true(general().mover.hidden())
        assert.is_true(general().move.hidden())
    end)
end)
