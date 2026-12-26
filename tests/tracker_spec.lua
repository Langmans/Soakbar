-- The bar with what the shields still take, and the shields' icons (Core\Tracker.lua).

describe("the tracker", function()
    local client, Addon, tracker

    local function start(opts)
        client = NewClient(opts):login()
        client:loadLayout("Modern"):advance(1)
        Addon = client.Addon
        tracker = Addon.tracker
    end
    ---@return table the container with the rows that is on
    local function live()
        local on
        for _, container in ipairs(client.containers) do
            if container.on and container.group then
                assert.is_nil(on, "one at a time")
                on = container
            end
        end
        return on
    end
    local function shown(id)
        for _, group in ipairs(live().groups) do
            if group.options.candidateFilters.includeSpellIDs[id] then return true end
        end
        return false
    end

    before_each(function()
        start()
    end)
    after_each(function()
        assert.are.same({}, client.errors)
    end)

    it("shows what the shields still take, as a share of your health", function()
        client:absorb(120)
        assert.are.equal(120, tracker.bar.value)
        assert.are.equal(300, tracker.bar.most, "full at 30%")
        assert.are.equal("120", tracker.amount.text)
        client:absorb(450)
        assert.are.equal(450, tracker.bar.most, "a bigger one just fits")
        client:absorb(120)
        assert.are.equal(300, tracker.bar.most)
    end)

    it("hands a hidden amount to the game without looking at it", function()
        client.maxHealth = SECRET
        client:absorb(SECRET)
        assert.are.equal(SECRET, tracker.bar.value)
        assert.are.equal(300, tracker.bar.most, "by the health it saw last")
        assert.are.equal(SECRET, tracker.amount.text)
        assert.are.equal(SECRET, tracker.gate.value)
    end)

    it("is cut off by the game when there is no shield", function()
        client:absorb(0)
        assert.are.same({ 20, 21 }, { tracker.gate.least, tracker.gate.most }, "from 2% of your health")
        Addon:Set("from", 0)
        client:advance(1)
        assert.are.same({ 0, 1 }, { tracker.gate.least, tracker.gate.most })
        assert.are.equal(0, tracker.gate.value)
        assert.is_true(tracker.clip.clips)
        assert.are.equal(tracker.gate:GetStatusBarTexture(), tracker.clip.points[1][2])
        assert.are.equal(tracker.clip, tracker.box.parent)
        assert.are.equal(tracker.box, tracker.bar.parent.parent)
    end)

    it("follows your health, and nobody else's shield", function()
        client:absorb(120)
        client.maxHealth = 2000
        client:fire("UNIT_MAXHEALTH", "player")
        assert.are.equal(600, tracker.bar.most)
        client.absorbs = 5
        client:fire("UNIT_ABSORB_AMOUNT_CHANGED", "target")
        assert.are.equal(120, tracker.bar.value)
        client:fire("PLAYER_ENTERING_WORLD", false, false)
        assert.are.equal(5, tracker.bar.value)
    end)

    it("has the game show an icon with its time per shield on you", function()
        local container = live()
        assert.are.equal("player", container.unit)
        assert.are.equal("HELPFUL", container.group.filter)
        assert.is_true(shown(17) and shown(10901) and shown(11426) and shown(6229))
        assert.is_true(shown(1277463), "a priest's Contingency Plan")
        assert.is_false(shown(1310927), "Seal of Fury's is too small to bother")
        Addon:ShowShield("sealOfFury", true)
        client:advance(1)
        assert.is_true(shown(1310927), "until you ask for it")
        assert.is_false(shown(20925), "Holy Shield blocks, it doesn't absorb")
        local given = container.group.buttons[1].given
        assert.is_truthy(given.SetIcon and given.SetDurationText and given.SetDurationBar)
        assert.are.equal(Enum.StatusBarTimerDirection.RemainingTime, given.SetDurationBar.how.direction)
        assert.are.equal(1, container.updates)
    end)

    it("writes each shield's name in its row, or shows icons alone", function()
        local container = live()
        local button = container.group.buttons[1]
        assert.are.equal("down", container.axis)
        assert.are.equal(180, container.group.options.layout.elementWidth)
        assert.are.equal(180, button.width)
        assert.is_table(button.given.SetSpellName)
        Addon:Set("names", false)
        client:advance(1)
        container = live()
        button = container.group.buttons[1]
        assert.are.equal("across", container.axis)
        assert.are.equal(20, container.group.options.layout.elementWidth)
        assert.are.equal(20, button.width)
        assert.is_nil(button.given.SetSpellName)
    end)

    it("leaves out the shields, the times and the icons you don't want", function()
        Addon:Set("times", false)
        Addon:ShowShield("fireWard", false)
        client:advance(1)
        assert.is_false(shown(543))
        assert.is_true(shown(17))
        assert.is_nil(live().group.buttons[1].given.SetDurationText)
        Addon:ShowShield("fireWard", true)
        client:advance(1)
        assert.is_true(shown(543))
        Addon:Set("icons", false)
        client:advance(1)
        assert.is_nil(live())
        Addon:Set("amount", false)
        client:advance(1)
        assert.is_false(tracker.amount.shown)
    end)

    it("makes nothing in combat: what you change waits for its end", function()
        client.inCombat = true
        local count = #client.containers
        Addon:ShowShield("fireWard", false)
        client:advance(1)
        assert.are.equal(count, #client.containers)
        client.inCombat = false
        client:fire("PLAYER_REGEN_ENABLED"):advance(1)
        assert.is_false(shown(543))
    end)

    it("leaves the icons as they are after a fight in which nothing changed", function()
        local count = #client.containers
        client.inCombat = true
        client:fire("PLAYER_REGEN_DISABLED")
        client.inCombat = false
        client:fire("PLAYER_REGEN_ENABLED"):advance(1)
        assert.are.equal(count, #client.containers)
    end)

    it("starts in combat too, and makes the icons after it", function()
        client = NewClient()
        client.inCombat = true
        client:login()
        client:absorb(120)
        local own = client.Addon.tracker
        assert.are.equal("120", own.amount.text)
        assert.is_table(own.amount.font)
        assert.are.equal(180, own.frame.width)
        assert.are.equal(0, #client.containers)
        client.inCombat = false
        client:fire("PLAYER_REGEN_ENABLED"):advance(1)
        assert.are.equal(2, #client.containers, "the rows, and the looks on the bar")
    end)

    it("follows another profile, its place too", function()
        client:moveInEditMode(tracker.frame, "TOP", 5, -40)
        Addon:Set("width", 240)
        client:advance(1)
        Addon.db:SetProfile("Other")
        client:advance(1)
        assert.are.equal(180, tracker.frame.width)
        assert.are.same({ "CENTER", UIParent, "CENTER", 0, -235 }, { tracker.frame:GetPoint(1) })
        Addon.db:SetProfile("Default")
        client:advance(1)
        assert.are.equal(240, tracker.frame.width)
        assert.are.same({ "TOP", UIParent, "TOP", 5, -40 }, { tracker.frame:GetPoint(1) })
    end)

    it("makes the icons anew once for a burst of changes", function()
        local count = #client.containers
        for size = 20, 30 do
            Addon:Set("iconSize", size)
        end
        client:advance(1)
        assert.are.equal(count + 1, #client.containers)
        assert.are.equal(30, live().group.options.layout.elementHeight)
    end)

    it("looks like ElvUI when that is there, plain when it isn't or you don't want it", function()
        assert.is_nil(tracker.box.elvTemplate)
        start({ elvui = true })
        assert.are.equal("Default", tracker.box.elvTemplate)
        assert.are.equal("elv-bar", tracker.fill.paint.texture)
        assert.are.equal("elv-font", tracker.amount.font[1])
        local box = live().group.buttons[1].given.SetIcon.region.parent
        assert.is_true(box.ignoreUpdates, "closed to addons, ElvUI too")
        Addon:Set("texture", "Solid")
        client:advance(1)
        assert.are_not.equal("elv-bar", tracker.fill.paint.texture)
        Addon:Set("font", "Skurri")
        client:advance(1)
        assert.are_not.equal("elv-font", tracker.amount.font[1])
    end)

    it("stands where you put it, per Edit Mode layout", function()
        local frame = tracker.frame
        client:moveInEditMode(frame, "TOP", 5, -40)
        client:loadLayout("Raid")
        assert.are.same({ "CENTER", UIParent, "CENTER", 0, -235 }, { frame:GetPoint(1) })
        client:loadLayout("Modern")
        assert.are.same({ "TOP", UIParent, "TOP", 5, -40 }, { frame:GetPoint(1) })
        local width = client:editModeSetting(frame, "Width")
        width.set("Modern", 240)
        assert.are.equal(240, width.get("Modern"))
        client:advance(1)
        assert.are.equal(240, frame.width)
    end)

    it("moves an example in Edit Mode, and shows the real thing after", function()
        client:absorb(0)
        client:enterEditMode()
        assert.is_nil(live(), "no real icons behind the example")
        local before = tracker.bar.value
        assert.are.equal(0, tracker.gate.least, "an example always shows")
        assert.is_true(tracker.gate.value >= 1)
        client:advance(2)
        assert.is_true(tracker.bar.value < before, "goes down")
        client:absorb(77)
        assert.are_not.equal(77, tracker.bar.value)
        local example = tracker.examples[1]
        assert.is_true(example.button.shown)
        assert.is_string(example.time.text)
        assert.are.equal("icon 17", example.icon.texture)
        assert.are.equal("Spell 17", example.name.text)
        client:advance(20)
        client:editModeSetting(tracker.frame, "Icon size").set("Modern", 40)
        client:advance(1)
        assert.are.equal(40, example.button.height, "the example follows the sliders")
        client:exitEditMode()
        assert.are.equal(77, tracker.bar.value)
        assert.is_false(example.button.shown)
        client:advance(1)
        assert.is_table(live())
    end)

    it("ends Edit Mode's example when a fight starts, before the game locks it", function()
        client:enterEditMode()
        client:fire("PLAYER_REGEN_DISABLED")
        client.inCombat = true
        assert.is_false(tracker.examples[1].button.shown)
        assert.is_table(live())
        client:exitEditMode()
        client:absorb(55)
        assert.are.equal(55, tracker.bar.value)
    end)

    it("shows the example by command too, until combat", function()
        client:slash("test")
        assert.is_true(tracker.examples[1].button.shown)
        client:slash("test")
        assert.is_false(tracker.examples[1].button.shown)
        client:slash("test")
        client:fire("PLAYER_REGEN_DISABLED")
        assert.is_false(tracker.examples[1].button.shown)
        assert.is_table(live(), "back before the fight locks it out")
    end)
end)

describe("the half circle", function()
    local client, Addon, tracker

    before_each(function()
        client = NewClient():login()
        client:loadLayout("Modern"):advance(1)
        Addon = client.Addon
        tracker = Addon.tracker
        Addon:Set("shape", "arcRight")
        client:advance(1)
    end)
    after_each(function()
        assert.are.same({}, client.errors)
    end)

    it("fills with what the shields still take, in place of the bar", function()
        client:absorb(120)
        assert.is_true(tracker.arc.frame.shown)
        assert.is_false(tracker.box.shown)
        assert.are.equal(120, tracker.arc.fill.bar.value)
        assert.are.equal(300, tracker.arc.fill.bar.most)
        assert.are.equal("120", tracker.amount.text)
        client:absorb(SECRET)
        assert.are.equal(SECRET, tracker.arc.fill.bar.value)
        Addon:Set("shape", "bar")
        client:advance(1)
        assert.is_false(tracker.arc.frame.shown)
        assert.is_true(tracker.box.shown)
        assert.are.equal(SECRET, tracker.bar.value)
        assert.is_nil(tracker.rim)
    end)

    it("has the shield that runs out first along its rim", function()
        local group = tracker.rim.group
        assert.are.equal(1, group.options.maxFrameCount)
        assert.are.equal(AuraContainerSortMethod.Expiration, group.options.sortMethod)
        assert.is_true(group.options.candidateFilters.includeSpellIDs[17])
        local given = group.buttons[1].given
        assert.are.equal(Enum.StatusBarTimerDirection.RemainingTime, given.SetDurationBar.how.direction)
        assert.is_nil(given.SetIcon)
        assert.is_true(tracker.container.on, "with the rows under it")
        Addon:Set("times", false)
        client:advance(1)
        assert.is_nil(tracker.rim)
    end)

    it("stands round your character, on the side you choose, and keeps its own place", function()
        local radius = Addon.db.profile.radius
        assert.are.same({ "CENTER", UIParent, "CENTER", 0.85 * radius, 0 }, { tracker.frame:GetPoint(1) })
        client:moveInEditMode(tracker.frame, "TOP", 5, -40)
        Addon:Set("shape", "arcLeft")
        client:advance(1)
        assert.are.same({ "CENTER", UIParent, "CENTER", -0.85 * radius, 0 }, { tracker.frame:GetPoint(1) })
        assert.are.equal(
            -0.85 * radius,
            client.editMode.frames[tracker.frame].default.x,
            "where Edit Mode resets it to"
        )
        Addon:Set("shape", "bar")
        client:advance(1)
        assert.are.same({ "CENTER", UIParent, "CENTER", 0, -235 }, { tracker.frame:GetPoint(1) })
        Addon:Set("shape", "arcRight")
        client:advance(1)
        assert.are.same({ "TOP", UIParent, "TOP", 5, -40 }, { tracker.frame:GetPoint(1) })
    end)

    it("grows with its radius, the art mirrored on the left", function()
        Addon:Set("radius", 200)
        client:advance(1)
        assert.are.equal(120, tracker.frame.width)
        assert.are.equal(360, tracker.frame.height)
        assert.is_truthy(tracker.arc.back.texture:find("right", 1, true))
        Addon:Set("shape", "arcLeft")
        client:advance(1)
        assert.is_truthy(tracker.arc.back.texture:find("left", 1, true))
        assert.are.equal("TOPRIGHT", tracker.container.anchorPoint)
    end)

    it("has an example too", function()
        client:slash("test")
        client:advance(3)
        assert.is_true(tracker.arc.example.bar.shown)
        assert.is_near(1 - 3 / 9, tracker.arc.example.bar.value, 0.07, "of the one that runs out first")
        assert.is_true(tracker.arc.fill.bar.value > 0)
        Addon:Set("names", false)
        Addon:Set("shape", "arcLeft")
        client:advance(1)
        local first, second = { tracker.examples[1].button:GetPoint(1) }, { tracker.examples[2].button:GetPoint(1) }
        assert.are.equal("TOPRIGHT", first[1])
        assert.is_true(second[#second - 1] < first[#first - 1], "side by side, away from you")
        client:slash("test")
        assert.is_false(tracker.arc.example.bar.shown)
    end)
end)

describe("the shields", function()
    it("are each listed once, and named after the game's own spell", function()
        local client = NewClient():login()
        local seen = {}
        for _, shield in ipairs(client.Addon.SHIELDS) do
            for _, id in ipairs(shield.spells) do
                assert.is_nil(seen[id], id)
                seen[id] = shield.key
            end
        end
        assert.are.equal("PRIEST Spell 17", client.Addon.ShieldName(client.Addon.SHIELDS[1]))
        assert.are.equal(
            "Items and other shields",
            client.Addon.ShieldName(client.Addon.SHIELDS[#client.Addon.SHIELDS])
        )
    end)
end)

describe("the general page", function()
    it("sets what the tracker shows", function()
        local client = NewClient():login()
        local Addon = client.Addon
        local function general()
            return LibStub("AceConfigRegistry-3.0"):GetOptionsTable(TOC_NAME, "dialog", "test-1").args.general.args
        end
        local bar, icons = general().bar.args, general().icons.args
        local shields = Addon:GetOptionsTable().args.shields.args
        assert.are.equal(180, bar.width.get({ "width" }))
        bar.width.set({ "width" }, 200)
        assert.are.equal(200, Addon.db.profile.width)
        assert.are.equal(30, bar.full.get({ "full" }))
        assert.are.equal(2, bar.from.get({ "from" }))
        assert.is_true(icons.icons.get({ "icons" }))
        assert.is_true(icons.names.get({ "names" }))
        assert.are.equal("bar", bar.shape.get({ "shape" }))
        assert.is_true(bar.radius.hidden())
        assert.is_false(bar.width.hidden())
        bar.shape.set({ "shape" }, "arcLeft")
        assert.is_false(bar.radius.hidden())
        assert.is_true(bar.height.hidden())
        bar.shape.set({ "shape" }, "bar")
        bar.color.set(nil, 1, 0, 0)
        assert.are.same({ 1, 0, 0 }, { bar.color.get() })
        assert.is_string(bar.texture.get({ "texture" }))
        assert.is_table(bar.texture.values())
        assert.is_truthy(LibStub("AceGUI-3.0"):GetWidgetVersion(bar.texture.dialogControl))
        bar.texture.set({ "texture" }, "Solid")
        assert.are.equal("Solid", bar.texture.get({ "texture" }))
        assert.is_true(shields.fireWard.get())
        shields.fireWard.set(nil, false)
        assert.is_false(shields.fireWard.get())
        assert.are.equal("MAGE Spell 543", shields.fireWard.name)
        general().test.func()
        assert.is_true(Addon.tracker.examples[1].button.shown)
        client:advance(1)
        assert.are.same({}, client.errors)
    end)
end)
