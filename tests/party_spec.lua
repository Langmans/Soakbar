-- The shields on the party frames (Core\Party.lua): ElvUI's and the game's own.

describe("the party's shields", function()
    local client, Addon

    ---A party frame as an addon or the game makes it.
    ---@param name string
    ---@param unit string?
    ---@return table frame
    local function partyFrame(name, unit)
        local frame = CreateFrame("Button", name)
        frame.attributes = { unit = unit }
        return frame
    end
    ---Logs in with the frames `make` makes.
    ---@param make fun()?
    local function start(make)
        client = NewClient({ saved = { profiles = { Default = { party = true } } } })
        if make then make() end
        client:login()
        client:loadLayout("Modern"):advance(1)
        Addon = client.Addon
    end
    ---The containers that are on for the party, by unit.
    ---@return table<string, table>
    ---@return number count
    local function live()
        local on, count = {}, 0
        for _, container in ipairs(client.containers) do
            if container.on and container.unit ~= "player" then
                on[container.unit], count = container, count + 1
            end
        end
        return on, count
    end
    local function elvParty()
        partyFrame("ElvUF_PartyGroup1UnitButton1", "party2")
        partyFrame("ElvUF_PartyGroup1UnitButton2", "player")
        partyFrame("ElvUF_PartyGroup1UnitButton3", "party1")
        partyFrame("ElvUF_PartyGroup1UnitButton4")
    end
    ---@param name string of a party frame
    ---@return table
    local function mark(name)
        return Addon.partyMarks[_G[name]]
    end

    after_each(function()
        assert.are.same({}, client.errors)
    end)

    it("has the game show the shield that runs out first, with its time, on ElvUI's frames", function()
        start(elvParty)
        local on, count = live()
        assert.are.equal(2, count, "not on your own frame, nor on an empty one")
        local group = on.party1.group
        assert.are.equal("HELPFUL", group.filter)
        assert.are.equal(1, group.options.maxFrameCount)
        assert.are.equal(AuraContainerSortMethod.Expiration, group.options.sortMethod)
        assert.is_true(group.options.candidateFilters.includeSpellIDs[17])
        local given = group.buttons[1].given
        assert.is_truthy(given.SetIcon and given.SetDurationText and given.SetDurationBar)
        assert.is_nil(given.SetSpellName)
        assert.are.equal(_G.ElvUF_PartyGroup1UnitButton3, mark("ElvUF_PartyGroup1UnitButton3").holder.parent)
    end)

    it("knows the game's party frames, both kinds", function()
        start(function()
            partyFrame("CompactPartyFrameMember1", "party3")
            _G.PartyFrame = { MemberFrame1 = partyFrame("Member1") }
        end)
        local on, count = live()
        assert.are.equal(2, count)
        assert.is_truthy(on.party3 and on.party1)
    end)

    it("writes what the member's shields still take, hidden or not, and cuts it off without one", function()
        start(elvParty)
        local own = mark("ElvUF_PartyGroup1UnitButton3")
        client:absorb(250, "party1")
        assert.are.equal("250", own.amount.text)
        assert.are.equal(250, own.gate.value)
        assert.are.same({ 0, 1 }, { own.gate.least, own.gate.most })
        assert.is_true(own.clip.clips)
        client:absorb(SECRET, "party1")
        assert.are.equal(SECRET, own.amount.text)
        assert.are.equal(SECRET, own.gate.value)
        assert.are.equal("0", mark("ElvUF_PartyGroup1UnitButton1").amount.text, "each their own")
        client:absorb(70, "party4"):absorb(80, "target")
        assert.are.equal(SECRET, own.amount.text)
    end)

    it("follows who is on which frame, without new containers", function()
        start(elvParty)
        local made = #client.containers
        _G.ElvUF_PartyGroup1UnitButton1.attributes.unit = "party1"
        _G.ElvUF_PartyGroup1UnitButton3.attributes.unit = "party2"
        client.shields.party2 = 60
        client:fire("GROUP_ROSTER_UPDATE"):fire("GROUP_ROSTER_UPDATE"):advance(1)
        assert.are.equal(made, #client.containers)
        assert.are.equal("party2", mark("ElvUF_PartyGroup1UnitButton3").unit)
        assert.are.equal("60", mark("ElvUF_PartyGroup1UnitButton3").amount.text)
        _G.ElvUF_PartyGroup1UnitButton3.attributes.unit = nil
        client:fire("GROUP_ROSTER_UPDATE"):advance(1)
        assert.is_false(mark("ElvUF_PartyGroup1UnitButton3").holder.shown)
        _G.ElvUF_PartyGroup1UnitButton3.attributes.unit = "party3"
        _G.ElvUF_PartyGroup1UnitButton4.attributes.unit = "party2"
        client:fire("GROUP_ROSTER_UPDATE"):advance(1)
        assert.is_true(mark("ElvUF_PartyGroup1UnitButton3").holder.shown)
        assert.are.equal(made + 1, #client.containers, "one for the frame that was empty")
    end)

    it("waits for the end of combat with who came and went", function()
        start(elvParty)
        client.inCombat = true
        _G.ElvUF_PartyGroup1UnitButton4.attributes.unit = "party3"
        client:fire("GROUP_ROSTER_UPDATE"):advance(1)
        assert.is_nil(live().party3)
        client.inCombat = false
        client:fire("PLAYER_REGEN_ENABLED"):advance(1)
        assert.is_truthy(live().party3)
        client.inCombat = true
        local own = mark("ElvUF_PartyGroup1UnitButton4")
        _G.ElvUF_PartyGroup1UnitButton4.attributes.unit = "party4"
        client:fire("GROUP_ROSTER_UPDATE"):advance(1)
        assert.are.equal(0, own.holder.alpha, "no shield of somebody who moved")
        client.inCombat = false
        client:fire("PLAYER_REGEN_ENABLED"):advance(1)
        assert.are.equal(1, own.holder.alpha)
        assert.is_truthy(live().party4)
        local made = #client.containers
        client:fire("PLAYER_REGEN_ENABLED"):advance(1)
        assert.are.equal(made, #client.containers)
    end)

    it("stands left, right or in the middle of the frame, as large as you want", function()
        start(elvParty)
        local frame = _G.ElvUF_PartyGroup1UnitButton3
        for place, points in pairs({
            left = { "RIGHT", "LEFT" },
            right = { "LEFT", "RIGHT" },
            center = { "CENTER", "CENTER" },
        }) do
            Addon:Set("partyPlace", place)
            client:advance(1)
            local point, to, relative = mark("ElvUF_PartyGroup1UnitButton3").holder:GetPoint(1)
            assert.are.same({ points[1], points[2] }, { point, relative })
            assert.are.equal(frame, to)
        end
        Addon:Set("partySize", 30)
        client:advance(1)
        assert.are.equal(30, mark("ElvUF_PartyGroup1UnitButton3").holder.width)
        assert.are.equal(30, live().party1.group.buttons[1].width)
    end)

    it("leaves out the shields, the time and the amount you don't want, and all of it", function()
        start(elvParty)
        Addon:ShowShield("powerWordShield", false)
        Addon:Set("times", false)
        Addon:Set("amount", false)
        client:advance(1)
        local group = live().party1.group
        assert.is_nil(group.options.candidateFilters.includeSpellIDs[17])
        assert.is_nil(group.buttons[1].given.SetDurationText)
        assert.is_false(mark("ElvUF_PartyGroup1UnitButton3").amount.shown)
        Addon:Set("party", false)
        client:advance(1)
        local _, count = live()
        assert.are.equal(0, count)
        assert.is_false(mark("ElvUF_PartyGroup1UnitButton3").holder.shown)
        local made = #client.containers
        client:fire("GROUP_ROSTER_UPDATE"):advance(1)
        assert.are.equal(made, #client.containers)
        Addon:Set("party", true)
        client:advance(1)
        assert.is_truthy(live().party1)
        assert.is_true(mark("ElvUF_PartyGroup1UnitButton3").holder.shown)
    end)

    it("knows EllesmereUI's party frames", function()
        start(function()
            CreateFrame("Frame", "ERFPartyHeader")[1] = partyFrame("Ellesmere1", "party2")
        end)
        local on, count = live()
        assert.are.equal(1, count)
        assert.is_truthy(on.party2)
    end)

    it("is off until you ask for it: those frames show a part of it already", function()
        client = NewClient()
        elvParty()
        client:login():advance(1)
        local _, count = live()
        assert.are.equal(0, count)
        assert.is_nil(next(client.Addon.partyMarks))
    end)

    it("makes nothing without party frames", function()
        start()
        local _, count = live()
        assert.are.equal(0, count)
    end)
end)
