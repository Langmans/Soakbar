-- The shields kept off ElvUI's aura bars (Core\AuraBars.lua). How that goes is in LibLeaveItOut's own specs.

describe("ElvUI's aura bars", function()
    local client, Addon, filters, groups
    local LIST = "Shown elsewhere 1"

    local function start(opts)
        client = NewClient(opts or { elvui = true }):login()
        Addon = client.Addon
        if not ElvUI then return end
        groups = ElvUI[1].db.unitframe.units.player.aurabar.friendlyFilter.filterLists
        filters = ElvUI[1].global.unitframe.aurafilters
    end
    local function option()
        return LibStub("AceConfigRegistry-3.0"):GetOptionsTable(TOC_NAME, "dialog", "test-1").args.general.args.icons.args.auraBars
    end

    before_each(function()
        start()
    end)
    after_each(function()
        assert.are.same({}, client.errors)
    end)

    it("leave the shields out, on top of what they left out, and get their own list back", function()
        groups.group1.useBlocklist = true
        filters.Blacklist.spells[111] = { enable = true, priority = 0 }
        filters.Blacklist.spells[222] = { enable = false, priority = 0 }
        assert.is_false(option().hidden())
        assert.is_false(option().get())
        option().set(nil, true)
        assert.is_true(option().get())
        assert.are.equal(LIST, groups.group1.blockList)
        local spells = filters[LIST].spells
        assert.is_true(spells[17].enable and spells[543].enable and spells[111].enable)
        assert.is_nil(spells[222])
        assert.is_nil(spells[1310927], "has no icon here either")
        assert.are.equal("Blacklist", groups.group2.blockList, "a group that is off")
        assert.is_nil(filters.Blacklist.spells[17])
        assert.are.equal(1, client.elvUpdated)

        Addon:ShowShield("fireWard", false)
        client:advance(1)
        assert.is_nil(filters[LIST].spells[543])
        assert.are.equal(2, client.elvUpdated)
        Addon:Set("width", 200)
        client:advance(1)
        assert.are.equal(2, client.elvUpdated, "nothing new")
        Addon:Set("icons", false)
        client:advance(1)
        assert.is_nil(filters[LIST].spells[17], "shown there again without icons here")

        option().set(nil, false)
        assert.are.equal("Blacklist", groups.group1.blockList)
        assert.is_true(groups.group1.useBlocklist)
        assert.is_nil(filters[LIST])
    end)

    it("are left alone in combat", function()
        client.inCombat = true
        assert.is_true(option().disabled())
        client.inCombat = false
        assert.is_false(option().disabled())
    end)

    it("are no option without ElvUI or its unit frames", function()
        ElvUI[1].private.unitframe.enable = false
        assert.is_true(option().hidden())
        start({})
        assert.is_true(option().hidden())
        Addon.auraBars:Set(true)
        assert.is_false(option().get())
    end)
end)
