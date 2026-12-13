-- QueueCountdown: how long is left to answer a queue invitation, and no Leave
-- Queue button to click by mistake. For the 3.3.5a client.
--
-- Two windows are counted down:
--   * the battleground and arena invitation (the popup CONFIRM_BATTLEFIELD_ENTRY),
--     whose time left the game gives in whole seconds;
--   * the "dungeon is ready" window (LFDDungeonReadyDialog), whose time left the
--     game does not give, so it is counted from the moment the proposal shows.
--
-- Nothing runs while there is no invitation: one frame listens for one event,
-- the clock (OnUpdate) is set only while a window is counted down, and the bar
-- of a window is made the first time that window needs one.

local _, ns = ...

local GetTime = GetTime
local ceil = math.ceil
local pairs, ipairs = pairs, ipairs

local BATTLEFIELD_POPUP = "CONFIRM_BATTLEFIELD_ENTRY"

-- The client's own wait for a dungeon proposal. TrinityCore servers wait 45
-- seconds, so on them the bar reaches zero a little early, never late.
local DUNGEON_SECONDS = 40
local WARN_SECONDS = 15 -- from here down the bar turns red
local IN_SECOND = 0.5 -- a whole second read from the game is drawn as its middle
local CATCH_UP = 0.5 -- while it corrects itself the bar runs this much faster or slower
local GIVE_UP_AFTER = 30 -- seconds past zero to wait for an end that never came

-- The bar lies on the bottom edge of the window's border: the client's
-- dialog border ends 11 px from the bottom and 11-12 px from the sides.
local BAR_HEIGHT = 5
local BAR_BOTTOM = 6
local BAR_SIDE = 12
local BAR_TEXTURE = "Interface\\TargetingFrame\\UI-StatusBar"
local SPARK_TEXTURE = "Interface\\CastingBar\\UI-CastingBar-Spark"

-- Where the client puts a lone button, and how wide it makes it.
local BATTLEFIELD_BUTTON_Y, BATTLEFIELD_BUTTON_WIDTH = 16, 120
local DUNGEON_BUTTON_Y, DUNGEON_BUTTON_WIDTH = 25, 115

ns.DUNGEON_SECONDS = DUNGEON_SECONDS
ns.WARN_SECONDS = WARN_SECONDS

local listener = CreateFrame("Frame")
local countdowns = {} -- window -> its countdown
local counting = 0
local views = {} -- window -> { bar, spark, label }, kept for the next invitation
local longestWait = {} -- battlefield index -> longest time left seen for it
local waitEnds = {} -- battlefield index -> when that invitation runs out
local tick -- the clock, below

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------

local function newView(window)
    local bar = CreateFrame("StatusBar", nil, window)
    bar:SetStatusBarTexture(BAR_TEXTURE)
    bar:SetHeight(BAR_HEIGHT)
    bar:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", BAR_SIDE, BAR_BOTTOM)
    bar:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -BAR_SIDE, BAR_BOTTOM)
    bar:SetFrameLevel(window:GetFrameLevel() + 5)

    -- Small enough to stay off the button above the bar.
    local spark = bar:CreateTexture(nil, "OVERLAY")
    spark:SetTexture(SPARK_TEXTURE)
    spark:SetBlendMode("ADD")
    spark:SetSize(10, 14)

    -- Under the window, so it never covers the buttons; outlined, so it
    -- reads over snow and sky as well as over dark ground.
    local label = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    local font, size = GameFontNormal:GetFont()
    label:SetFont(font, size, "OUTLINE")
    label:SetPoint("TOP", window, "BOTTOM", 0, -4)

    return { bar = bar, spark = spark, label = label }
end

local function setWarning(view, warn)
    if view.warn == warn then
        return
    end
    view.warn = warn
    if warn then
        view.bar:SetStatusBarColor(1, 0.1, 0.1)
        view.label:SetTextColor(1, 0.82, 0)
    else
        view.bar:SetStatusBarColor(1, 0.82, 0)
        view.label:SetTextColor(0.1, 1, 0.1)
    end
end

-- A button is its minimum width, or the text's with 10 px on each side.
-- While counting it only grows: digits are not all as wide, and a button
-- whose edges move every second is a worse target.
local function fitText(button, text, minWidth, onlyGrow)
    button:SetText(text)
    local width = button:GetTextWidth() + 20
    if width < minWidth then
        width = minWidth
    end
    if onlyGrow and width < button:GetWidth() then
        width = button:GetWidth()
    end
    button:SetWidth(width)
end

-- The client hangs each new popup from the bottom of the one shown before it,
-- right where the time left is written. While one hangs there, the time
-- stays only on the Enter button.
local function windowBelow(frame)
    local shown = StaticPopup_DisplayedFrames
    for i = 1, #shown - 1 do
        if shown[i] == frame then
            return shown[i + 1]:IsShown()
        end
    end
    return false
end

local function placeLabel(countdown)
    local frame = countdown.kind == "dungeon" and countdown.window:GetParent() or countdown.window
    local label = countdown.view.label
    if windowBelow(frame) then
        if label:IsShown() then
            label:Hide()
        end
    elseif not label:IsShown() then
        label:Show()
    end
end

local function paint(countdown, now)
    local view = countdown.view
    local left = (countdown.drawn or countdown.deadline) - now
    if left < 0 then
        left = 0
    end
    view.bar:SetValue(left)

    local width = view.bar:GetWidth()
    if left > 0 and width > 0 then
        view.spark:SetPoint("CENTER", view.bar, "LEFT", width * left / countdown.length, 0)
        view.spark:Show()
    else
        view.spark:Hide()
    end

    -- The number shown: the game's own for a battlefield, the bar's rounded
    -- up for a dungeon. Text is only written when that number changes.
    -- At zero the window may still take a click (servers often wait a
    -- little longer), so the button does not say "(0)".
    local whole = countdown.reading or ceil(left)
    if whole ~= countdown.shown then
        countdown.shown = whole
        if whole > 0 then
            view.label:SetText(SecondsToTime(whole))
            fitText(countdown.enter, countdown.enterText .. " (" .. whole .. ")", countdown.minWidth, true)
        else
            view.label:SetText("")
            fitText(countdown.enter, countdown.enterText, countdown.minWidth, true)
        end
        setWarning(view, whole <= WARN_SECONDS)
    end
    placeLabel(countdown)
end

---------------------------------------------------------------------------
-- Bars that other addons put on the same window (KPack, Leatrix Plus)
---------------------------------------------------------------------------

local function isBar(frame)
    return frame:GetObjectType() == "StatusBar"
end

local function holdsBar(frame)
    for _, child in ipairs({ frame:GetChildren() }) do
        if isBar(child) then
            return true
        end
    end
    return false
end

-- Neither window has a bar of its own in the client, so any bar on it is
-- another addon's: a bar, or a frame without a name that holds one.
local function collectOtherBars(countdown, frame, found)
    for _, child in ipairs({ frame:GetChildren() }) do
        if child ~= countdown.view.bar and (isBar(child) or (not child:GetName() and holdsBar(child))) then
            found[#found + 1] = child
        end
    end
end

-- Looked for once, on the first frame of an invitation, when the other
-- addons have made theirs; hidden again if they show it again.
local function hideOtherBars(countdown)
    local others = countdown.others
    if not others then
        others = {}
        collectOtherBars(countdown, countdown.window, others)
        local parent = countdown.window:GetParent()
        if parent and parent ~= UIParent then
            collectOtherBars(countdown, parent, others)
        end
        countdown.others = others
    end
    for i = 1, #others do
        if others[i]:IsShown() then
            others[i]:Hide()
        end
    end
end

---------------------------------------------------------------------------
-- Starting and stopping
---------------------------------------------------------------------------

local function begin(window, kind)
    local view = views[window]
    if not view then
        view = newView(window)
        views[window] = view
    end
    view.bar:Show()

    local countdown = { window = window, kind = kind, view = view }
    countdowns[window] = countdown
    counting = counting + 1
    if counting == 1 then
        listener:SetScript("OnUpdate", tick)
    end
    return countdown
end

local function stop(countdown)
    countdowns[countdown.window] = nil
    counting = counting - 1
    countdown.view.bar:Hide()

    if countdown.kind == "dungeon" then
        -- The client never writes this button again: give it back its text.
        fitText(countdown.enter, countdown.enterText, countdown.minWidth)
    elseif GetBattlefieldStatus(countdown.index) ~= "confirm" then
        longestWait[countdown.index] = nil
    end

    if counting == 0 then
        listener:SetScript("OnUpdate", nil)
    end
end

-- Only the Enter button, in the middle, where the client puts a lone button.
local function keepOnlyEnter(countdown, y)
    countdown.leave:Hide()
    countdown.enter:ClearAllPoints()
    countdown.enter:SetPoint("BOTTOM", countdown.window, "BOTTOM", 0, y)
end

---------------------------------------------------------------------------
-- Battleground and arena invitation
---------------------------------------------------------------------------

-- The window still asks about this battlefield (the client reuses its popups).
local function stillAsked(countdown)
    local window = countdown.window
    return window:IsShown() and window.which == BATTLEFIELD_POPUP and window.data == countdown.index
end

-- The game counts in whole seconds. Read on every frame, the moment its number
-- changes says where the second starts, so the end of the wait is set again
-- then, always at the same point of the second. The first reading does not
-- know that point yet and guesses the middle.
local function readBattlefield(countdown, now)
    local seconds = GetBattlefieldPortExpiration(countdown.index) or 0
    if seconds == countdown.reading then
        return
    end
    countdown.reading = seconds
    countdown.deadline = seconds > 0 and now + seconds + IN_SECOND or now

    -- The whole wait is kept while the window is hidden and shown again, but
    -- not past the end of that invitation: one that ran out unseen must not
    -- set the length of the next.
    local index = countdown.index
    if longestWait[index] and now > waitEnds[index] + 1 then
        longestWait[index] = nil
    end
    if seconds + IN_SECOND > (longestWait[index] or 0) then
        longestWait[index] = seconds + IN_SECOND
    end
    waitEnds[index] = countdown.deadline
    if countdown.length ~= longestWait[index] then
        countdown.length = longestWait[index]
        countdown.view.bar:SetMinMaxValues(0, countdown.length)
    end
end

-- The drawn end of the wait follows the one read from the game without ever
-- jumping: when they differ, the bar runs a little faster or slower until
-- they meet, and it never goes back.
local function follow(countdown, elapsed)
    local target, drawn = countdown.deadline, countdown.drawn or countdown.deadline
    if drawn > target then
        drawn = drawn - elapsed * CATCH_UP
        if drawn < target then
            drawn = target
        end
    elseif drawn < target then
        drawn = drawn + elapsed * CATCH_UP
        if drawn > target then
            drawn = target
        end
    end
    countdown.drawn = drawn
end

local function watchBattlefield(window, index)
    local countdown = countdowns[window]
    if countdown and countdown.index ~= index then
        stop(countdown)
        countdown = nil
    end
    if not countdown then
        countdown = begin(window, "battlefield")
        countdown.index = index
        countdown.enter = _G[window:GetName() .. "Button1"]
        countdown.leave = _G[window:GetName() .. "Button2"]
        countdown.enterText = ENTER_BATTLE
        countdown.minWidth = BATTLEFIELD_BUTTON_WIDTH
    end

    -- The client has just laid the window out again and written its own
    -- button text: write ours again. The time read so far still holds.
    countdown.shown = nil
    keepOnlyEnter(countdown, BATTLEFIELD_BUTTON_Y)
    local now = GetTime()
    readBattlefield(countdown, now)
    follow(countdown, 0)
    paint(countdown, now)
end

local function onPopupShow(which, _, _, data)
    -- A window given to another popup loses its bar now, not one frame later.
    if counting > 0 then
        for _, countdown in pairs(countdowns) do
            if countdown.kind == "battlefield" and not stillAsked(countdown) then
                stop(countdown)
            end
        end
    end
    if which == BATTLEFIELD_POPUP then
        local window = StaticPopup_FindVisible(which, data)
        if window then
            watchBattlefield(window, data)
        end
    end
end

---------------------------------------------------------------------------
-- "Dungeon is ready"
---------------------------------------------------------------------------

local function stopDungeon()
    local countdown = countdowns[LFDDungeonReadyDialog]
    if countdown then
        stop(countdown)
    end
    listener:UnregisterEvent("LFG_PROPOSAL_FAILED")
    listener:UnregisterEvent("LFG_PROPOSAL_SUCCEEDED")
end

local function watchDungeon()
    local window = LFDDungeonReadyDialog
    local countdown = countdowns[window]
    if not countdown then
        countdown = begin(window, "dungeon")
        countdown.enter = LFDDungeonReadyDialogEnterDungeonButton
        countdown.leave = LFDDungeonReadyDialogLeaveQueueButton
        countdown.enterText = ENTER_DUNGEON
        countdown.minWidth = DUNGEON_BUTTON_WIDTH
        countdown.length = DUNGEON_SECONDS
        countdown.view.bar:SetMinMaxValues(0, DUNGEON_SECONDS)
    end

    -- A new proposal starts the count again.
    local now = GetTime()
    countdown.deadline = now + DUNGEON_SECONDS
    countdown.shown = nil
    countdown.others = nil
    keepOnlyEnter(countdown, DUNGEON_BUTTON_Y)
    listener:RegisterEvent("LFG_PROPOSAL_FAILED")
    listener:RegisterEvent("LFG_PROPOSAL_SUCCEEDED")
    paint(countdown, now)
end

---------------------------------------------------------------------------
-- The clock: set only while something is counted down
---------------------------------------------------------------------------

tick = function(_, elapsed)
    local now = GetTime()
    for window, countdown in pairs(countdowns) do
        if countdown.kind == "battlefield" then
            if stillAsked(countdown) then
                readBattlefield(countdown, now)
                follow(countdown, elapsed)
                hideOtherBars(countdown)
                paint(countdown, now)
            else
                stop(countdown)
            end
        elseif now > countdown.deadline + GIVE_UP_AFTER then
            stopDungeon()
        elseif window:IsVisible() then
            -- Hidden after answering or with its minimize button: the count
            -- goes on and shows again with the window.
            hideOtherBars(countdown)
            paint(countdown, now)
        end
    end
end

listener:SetScript("OnEvent", function(_, event)
    if event == "LFG_PROPOSAL_SHOW" then
        watchDungeon()
    else
        stopDungeon()
    end
end)
listener:RegisterEvent("LFG_PROPOSAL_SHOW")

hooksecurefunc("StaticPopup_Show", onPopupShow)
