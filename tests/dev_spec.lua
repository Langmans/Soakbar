-- The development screenshots (Core\Dev.lua), only in a copy straight from the repository.

---The development box of the options, as AceConfig gets it.
---@return table
local function devOptions()
    return LibStub("AceConfigRegistry-3.0"):GetOptionsTable(TOC_NAME, "dialog", "test-1").args.general.args.dev
end

---A logged-in repository copy with the dev screenshots switched on.
---@return table
local function devClient()
    local client = NewClient({ dev = true }):login()
    devOptions().args.on.set({}, true)
    return client
end

---Opens the options window, or closes it, through the slash command.
---@param client table
local function toggle(client)
    client:slash("options")
end

describe("the dev screenshots", function()
    it("are switched off at first", function()
        local client = NewClient({ dev = true }):login()
        assert.is_false(devOptions().args.on.get())
        toggle(client)
        client:advance(1)
        assert.are.equal(0, client.screenshots)
    end)

    it("say the kind in grey, then take one screenshot a moment later", function()
        local client = devClient()
        client.Addon:OpenOptions()
        assert.is_true(client:printedContains("|cff888888[" .. TOC_NAME .. " dev] options window|r"))
        assert.are.equal(0, client.screenshots)
        client:advance(0.5)
        assert.are.equal(1, client.screenshots)
    end)

    it("take each kind once, until forgotten", function()
        local client = devClient()
        toggle(client)
        toggle(client)
        client:advance(3)
        toggle(client)
        toggle(client)
        assert.are.equal(1, client.screenshots)
        devOptions().args.forget.func()
        toggle(client)
        client:advance(1)
        assert.are.equal(2, client.screenshots)
    end)

    it("wait two seconds between screenshots: a kind too soon is taken the next time", function()
        local client = devClient()
        toggle(client)
        toggle(client)
        devOptions().args.forget.func()
        toggle(client)
        toggle(client)
        assert.are.equal(1, client.screenshots)
        client:advance(2)
        toggle(client)
        client:advance(0.5)
        assert.are.equal(2, client.screenshots)
    end)

    it("are not in a release", function()
        local client = NewClient():login()
        assert.is_nil(client.Addon.DevOptions)
    end)
end)

describe("the dev screenshot of the example", function()
    it("is taken when the command shows it", function()
        local client = devClient()
        client:slash("test")
        client:advance(1)
        assert.is_true(client:printedContains("dev] example"))
        assert.are.equal(1, client.screenshots)
    end)
end)

describe("the dev screenshots of shields", function()
    it("are of one in and out of a fight, of none left, and of a party frame", function()
        local client = devClient()
        client.absorbs = 300
        local function change(unit)
            client:fire("UNIT_ABSORB_AMOUNT_CHANGED", unit)
            client:advance(3)
        end
        change("player")
        client.inCombat = true
        change("player")
        client.inCombat = false
        client.absorbs = 0
        change("player")
        change("party1")
        assert.are.equal(3, client.screenshots, "the party frames are switched off")
        client.Addon.db.profile.party = true
        change("party1")
        change("target")
        for _, kind in ipairs({
            "a shield out of a fight, bar",
            "a shield in a fight, bar",
            "no shield left",
            "a shield on a party frame",
        }) do
            assert.is_true(client:printedContains("dev] " .. kind), kind)
        end
        assert.are.equal(4, client.screenshots)
    end)

    it("are of the example while frames are moved", function()
        local client = devClient()
        client.Addon:SetEditing(false)
        client.Addon:SetEditing(true)
        client:advance(1)
        assert.are.equal(1, client.screenshots)
    end)
end)
