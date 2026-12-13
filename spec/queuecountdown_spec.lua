-- QueueCountdown on a simulated 3.3.5a client (spec/client.lua): each test
-- makes a fresh client, loads the addon the way the game does, and plays
-- invitations to check what the windows show.
-- Run with `busted` from the repository root.

local Client = dofile("spec/client.lua")

--- The addon's bar on `window`, with its spark and its text.
local function barOf(client, window)
    for _, frame in ipairs(client.made) do
        if frame.kind == "StatusBar" and frame.parent == window then
            local spark, label
            for _, layer in ipairs(frame.layers) do
                if layer.kind == "Texture" then
                    spark = layer
                else
                    label = layer
                end
            end
            return frame, spark, label
        end
    end
    return nil
end

local YELLOW = { 1, 0.82, 0 }
local RED = { 1, 0.1, 0.1 }
local GREEN = { 0.1, 1, 0.1 }

local function loaded(options)
    local client = Client.new(options)
    client:load()
    return client
end

describe("at load", function()
    it("makes one frame, listens for one event and sets no clock", function()
        local client = loaded()
        assert.are.equal(1, #client.made)
        local listener = client.made[1]
        assert.is_true(listener:IsEventRegistered("LFG_PROPOSAL_SHOW"))
        local events = 0
        for _ in pairs(listener.events) do
            events = events + 1
        end
        assert.are.equal(1, events)
        assert.are.equal(0, #client:ticking())
    end)

    it("leaves other popups alone", function()
        local client = loaded()
        local popup = _G.StaticPopup_Show("PARTY_INVITE")
        client:run(1)
        assert.are.equal(1, #client.made)
        assert.are.equal(0, #client:ticking())
        assert.is_true(_G[popup.name .. "Button2"]:IsShown())
        assert.are.equal("Accept", _G[popup.name .. "Button1"]:GetText())
    end)
end)

describe("battleground invitation", function()
    it("shows the time left on a bar, under it and on the Enter button", function()
        local client = loaded()
        local popup = client:inviteBattlefield(1, 80)
        local bar, _, label = barOf(client, popup)

        assert.is_true(bar:IsVisible())
        assert.are.equal("1 Min 20 Sec", label:GetText())
        assert.are.equal("Enter Battle (80)", _G.StaticPopup1Button1:GetText())
        assert.are.same(YELLOW, bar.barColor)
        assert.are.same(GREEN, label.textColor)
        assert.are.equal(1, #client:ticking())
    end)

    it("takes away Leave Queue and puts Enter in the middle", function()
        local client = loaded()
        client:inviteBattlefield(1, 80)
        local enter = _G.StaticPopup1Button1
        assert.is_false(_G.StaticPopup1Button2:IsShown())
        assert.is_nil(enter:PointFor("BOTTOMRIGHT"))
        local point = enter:PointFor("BOTTOM")
        assert.are.equal(_G.StaticPopup1, point.relative)
        assert.are.same({ 0, 16 }, { point.x, point.y })
    end)

    for _, rounding in ipairs({ "floor", "ceil" }) do
        it("moves smoothly and never back, when the game rounds with " .. rounding, function()
            local client = loaded({ rounding = rounding })
            local popup = client:inviteBattlefield(1, 80)
            local bar = barOf(client, popup)
            local before = bar:GetValue()
            local steps, biggest = 0, 0
            client:run(30, 30, function()
                local value = bar:GetValue()
                assert.is_true(value < before, "the bar went back or stood still")
                biggest = math.max(biggest, before - value)
                before = value
                steps = steps + 1
                -- Never far from the real time left.
                assert.is_true(math.abs(value - (client.battlefields[1] - client.now)) <= 1)
            end)
            assert.are.equal(900, steps)
            -- One frame is 1/30 s; a jump would be several frames at once.
            assert.is_true(biggest < 0.1, "the bar jumped by " .. biggest)
        end)
    end

    it("writes the game's own number of seconds", function()
        local client = loaded()
        client:inviteBattlefield(1, 80)
        client:run(10.5)
        local seconds = _G.GetBattlefieldPortExpiration(1)
        assert.are.equal(69, seconds)
        assert.are.equal("Enter Battle (69)", _G.StaticPopup1Button1:GetText())
    end)

    it("turns red with 15 seconds left", function()
        local client = loaded()
        local popup = client:inviteBattlefield(1, 20)
        local bar, _, label = barOf(client, popup)
        client:run(4.5) -- 15.5 left: the game says 15
        assert.are.same(RED, bar.barColor)
        assert.are.same(YELLOW, label.textColor)

        client = loaded()
        popup = client:inviteBattlefield(1, 20)
        bar = barOf(client, popup)
        client:run(3.5) -- 16.5 left
        assert.are.same(YELLOW, bar.barColor)
    end)

    it("lies on the bottom edge of the border, with an outlined text under the window", function()
        local client = loaded()
        local popup = client:inviteBattlefield(1, 80)
        local bar, spark, label = barOf(client, popup)
        local left, right = bar:PointFor("BOTTOMLEFT"), bar:PointFor("BOTTOMRIGHT")
        assert.are.same({ 12, 6 }, { left.x, left.y })
        assert.are.same({ -12, 6 }, { right.x, right.y })
        assert.are.same({ 10, 14 }, { spark.width, spark.height })
        assert.are.equal("OUTLINE", label.font[3])
        local under = label:PointFor("TOP")
        assert.are.same({ popup, "BOTTOM", -4 }, { under.relative, under.relativePoint, under.y })
    end)

    it("never narrows the Enter button while counting", function()
        local client = loaded()
        client:inviteBattlefield(1, 12)
        local enter = _G.StaticPopup1Button1
        local wide = enter.width
        assert.are.equal(#"Enter Battle (12)" * 7 + 20, wide)
        client:run(3.5) -- "(8)": one digit fewer
        assert.are.equal("Enter Battle (8)", enter:GetText())
        assert.are.equal(wide, enter.width)
    end)

    it("writes the time under the window only while no popup hangs below it", function()
        local client = loaded()
        local first = client:inviteBattlefield(1, 80)
        local _, _, firstLabel = barOf(client, first)
        local second = client:inviteBattlefield(2, 60)
        local _, _, secondLabel = barOf(client, second)
        client:run(1 / 30)
        assert.is_false(firstLabel:IsShown())
        assert.is_true(secondLabel:IsVisible())

        client:endBattlefield(2)
        client:run(1 / 30)
        assert.is_true(firstLabel:IsVisible())
        assert.are.equal("Enter Battle (79)", _G[first.name .. "Button1"]:GetText())
    end)

    it("shows nothing under the bar at zero, and no number on the button", function()
        local client = loaded()
        local popup = client:inviteBattlefield(1, 2)
        local bar, spark, label = barOf(client, popup)
        client:run(2.5)
        assert.are.equal("", label:GetText())
        assert.are.equal("Enter Battle", _G.StaticPopup1Button1:GetText())
        assert.are.equal(0, bar:GetValue())
        assert.is_false(spark:IsShown())
    end)

    it("stops the clock and hides the bar when the invitation ends", function()
        local client = loaded()
        local popup = client:inviteBattlefield(1, 80)
        client:run(5)
        client:endBattlefield(1)
        client:run(0.1)
        assert.are.equal(0, #client:ticking())
        assert.is_false(barOf(client, popup):IsShown())
    end)

    it("takes the bar off a window the game gives to another popup at once", function()
        local client = loaded()
        local popup = client:inviteBattlefield(1, 80)
        client.battlefields[1] = nil
        popup:Hide()
        local again = _G.StaticPopup_Show("DEATH")
        assert.are.equal(popup, again)
        assert.is_false(barOf(client, popup):IsShown())
        assert.are.equal("Release Spirit", _G.StaticPopup1Button1:GetText())
        assert.are.equal(0, #client:ticking())
    end)

    it("keeps the count when the window is hidden and shown again", function()
        local client = loaded()
        local popup = client:inviteBattlefield(1, 80)
        client:run(10)
        popup:Hide() -- its close button
        client:run(1)
        assert.are.equal(0, #client:ticking())

        _G.StaticPopup_Show("CONFIRM_BATTLEFIELD_ENTRY", "Warsong Gulch", nil, 1) -- from the minimap
        local bar = barOf(client, popup)
        assert.is_true(bar:IsVisible())
        local _, longest = bar:GetMinMaxValues()
        assert.are.equal(80.5, longest) -- the whole wait, not what was left
        assert.is_true(math.abs(bar:GetValue() - 69) <= 1)
        assert.is_false(_G.StaticPopup1Button2:IsShown())
        assert.are.equal("Enter Battle (69)", _G.StaticPopup1Button1:GetText())
    end)

    it("does not let an invitation that ran out unseen set the length of the next", function()
        local client = loaded()
        local popup = client:inviteBattlefield(1, 120)
        client:run(5)
        popup:Hide() -- closed, and left to run out
        client:run(120)
        client:inviteBattlefield(1, 90) -- before the game says "none" for it
        local _, longest = barOf(client, popup):GetMinMaxValues()
        assert.are.equal(90.5, longest)
    end)

    it("does not jump when the game shows the same invitation again", function()
        local client = loaded()
        local popup = client:inviteBattlefield(1, 80)
        client:run(3.3)
        local bar = barOf(client, popup)
        local before = bar:GetValue()
        _G.StaticPopup_Show("CONFIRM_BATTLEFIELD_ENTRY", "Warsong Gulch", nil, 1)
        assert.are.equal(before, bar:GetValue())
        assert.is_false(_G.StaticPopup1Button2:IsShown())
        assert.are.equal("Enter Battle (76)", _G.StaticPopup1Button1:GetText())
    end)

    it("counts two invitations apart", function()
        local client = loaded()
        local first = client:inviteBattlefield(1, 80)
        client:run(5)
        local second = client:inviteBattlefield(2, 60)
        assert.are_not.equal(first, second)
        assert.are.equal("Enter Battle (75)", _G[first.name .. "Button1"]:GetText())
        assert.are.equal("Enter Battle (60)", _G[second.name .. "Button1"]:GetText())

        client:endBattlefield(1)
        client:run(1)
        assert.is_false(barOf(client, first):IsShown())
        assert.is_true(barOf(client, second):IsVisible())
        assert.are.equal(1, #client:ticking())
    end)

    it("makes a window's bar once and keeps it for the next invitation", function()
        local client = loaded()
        client:inviteBattlefield(1, 80)
        client:endBattlefield(1)
        client:run(0.1)
        local made = #client.made
        client:inviteBattlefield(1, 80)
        assert.are.equal(made, #client.made)
        assert.are.equal(2, made) -- the listener and one bar
    end)

    it("widens the Enter button when the text needs it", function()
        local client = Client.new()
        _G.ENTER_BATTLE = "Entrar en el campo de batalla"
        client:load()
        client:inviteBattlefield(1, 80)
        local enter = _G.StaticPopup1Button1
        assert.are.equal("Entrar en el campo de batalla (80)", enter:GetText())
        assert.are.equal(#enter:GetText() * 7 + 20, enter.width)
    end)

    it("hides a bar another addon puts on the window, and keeps it hidden", function()
        local client = loaded()
        local other = client:addStraightBar(_G.StaticPopup1)
        client:inviteBattlefield(1, 80)
        client:run(1 / 30)
        assert.is_false(other:IsShown())
        other:Show() -- the other addon tries again
        client:run(1 / 30)
        assert.is_false(other:IsShown())
        assert.is_true(_G.StaticPopup1Button1:IsShown())
    end)
end)

describe("dungeon is ready", function()
    it("counts 40 seconds on a bar, under it and on the Enter button", function()
        local client = loaded()
        client:proposeDungeon()
        local bar, _, label = barOf(client, _G.LFDDungeonReadyDialog)
        assert.is_true(bar:IsVisible())
        assert.are.equal(40, bar:GetValue())
        assert.are.equal("40 Sec", label:GetText())
        assert.are.equal("Enter Dungeon (40)", _G.LFDDungeonReadyDialogEnterDungeonButton:GetText())
        assert.are.equal(1, #client:ticking())

        client:run(10.5)
        assert.is_true(math.abs(bar:GetValue() - 29.5) < 0.01)
        assert.are.equal("30 Sec", label:GetText()) -- rounded up
    end)

    it("takes away Leave Queue and puts Enter in the middle", function()
        local client = loaded()
        client:proposeDungeon()
        local enter = _G.LFDDungeonReadyDialogEnterDungeonButton
        assert.is_false(_G.LFDDungeonReadyDialogLeaveQueueButton:IsShown())
        local point = enter:PointFor("BOTTOM")
        assert.are.equal(_G.LFDDungeonReadyDialog, point.relative)
        assert.are.same({ 0, 25 }, { point.x, point.y })
        assert.is_nil(enter:PointFor("BOTTOMRIGHT"))
    end)

    it("listens for the end of the proposal only while it is open", function()
        local client = loaded()
        local listener = client.made[1]
        assert.is_false(listener:IsEventRegistered("LFG_PROPOSAL_FAILED"))
        client:proposeDungeon()
        assert.is_true(listener:IsEventRegistered("LFG_PROPOSAL_FAILED"))
        assert.is_true(listener:IsEventRegistered("LFG_PROPOSAL_SUCCEEDED"))
        client:endDungeon("LFG_PROPOSAL_SUCCEEDED")
        assert.is_false(listener:IsEventRegistered("LFG_PROPOSAL_FAILED"))
        assert.is_false(listener:IsEventRegistered("LFG_PROPOSAL_SUCCEEDED"))
        assert.is_true(listener:IsEventRegistered("LFG_PROPOSAL_SHOW"))
    end)

    for _, event in ipairs({ "LFG_PROPOSAL_FAILED", "LFG_PROPOSAL_SUCCEEDED" }) do
        it("stops the clock and gives the button its text back on " .. event, function()
            local client = loaded()
            client:proposeDungeon()
            client:run(5)
            client:endDungeon(event)
            assert.are.equal(0, #client:ticking())
            assert.is_false(barOf(client, _G.LFDDungeonReadyDialog):IsShown())
            assert.are.equal("Enter Dungeon", _G.LFDDungeonReadyDialogEnterDungeonButton:GetText())
            assert.are.equal(115, _G.LFDDungeonReadyDialogEnterDungeonButton.width)
        end)
    end

    it("turns red with 15 seconds left", function()
        local client = loaded()
        client:proposeDungeon()
        local bar = barOf(client, _G.LFDDungeonReadyDialog)
        client:run(24.5) -- 15.5 left, shown as 16
        assert.are.same(YELLOW, bar.barColor)
        client:run(1) -- 14.5 left, shown as 15
        assert.are.same(RED, bar.barColor)
    end)

    it("starts again from 40 with a new proposal", function()
        local client = loaded()
        client:proposeDungeon()
        client:run(10)
        client:proposeDungeon() -- someone declined; the game finds another group
        assert.are.equal("Enter Dungeon (40)", _G.LFDDungeonReadyDialogEnterDungeonButton:GetText())
        assert.are.equal(40, barOf(client, _G.LFDDungeonReadyDialog):GetValue())
    end)

    it("goes on counting while the window is hidden", function()
        local client = loaded()
        client:proposeDungeon()
        local bar = barOf(client, _G.LFDDungeonReadyDialog)
        _G.LFDDungeonReadyPopup:Hide() -- its minimize button
        client:run(5)
        _G.LFDDungeonReadyPopup:Show() -- from the minimap
        client:run(1 / 30)
        assert.is_true(math.abs(bar:GetValue() - (40 - 5 - 1 / 30)) < 0.01)
    end)

    it("draws nothing after the player has answered", function()
        local client = loaded()
        client:proposeDungeon()
        local bar = barOf(client, _G.LFDDungeonReadyDialog)
        client:run(2)
        client:answerDungeon()
        local before = bar:GetValue()
        client:run(2)
        assert.are.equal(before, bar:GetValue())
        assert.is_false(bar:IsVisible())
    end)

    it("hides KPack's bar and leaves the game's own frames alone", function()
        local client = loaded()
        local kpack = client:addHeldBar(_G.LFDDungeonReadyDialog)
        client:proposeDungeon()
        client:run(1 / 30)
        assert.is_false(kpack:IsShown())
        assert.is_true(_G.LFDDungeonReadyDialogCloseButton:IsShown())
        assert.is_true(_G.LFDDungeonReadyDialogEnterDungeonButton:IsShown())
        assert.is_true(_G.LFDDungeonReadyDialog:IsShown())
    end)

    it("stops by itself if the end of the proposal never comes", function()
        local client = loaded()
        client:proposeDungeon()
        client:run(40 + 31)
        assert.are.equal(0, #client:ticking())
        assert.is_false(client.made[1]:IsEventRegistered("LFG_PROPOSAL_FAILED"))
    end)
end)
