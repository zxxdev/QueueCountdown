-- A small stand-in for the 3.3.5a client: frames, events, the clock, the
-- popups (StaticPopup1..4) with the battleground invitation, and the
-- "dungeon is ready" window, laid out as the client's FrameXML does.
-- Only what QueueCountdown touches is played.

local Client = {}
Client.__index = Client

---------------------------------------------------------------------------
-- Regions: frames, status bars, buttons, textures and font strings
---------------------------------------------------------------------------

local Region = {}
Region.__index = Region

local function newRegion(client, kind, name, parent)
    local region = setmetatable({
        client = client,
        kind = kind,
        name = name,
        parent = parent,
        children = {},
        layers = {}, -- textures and font strings
        points = {},
        scripts = {},
        events = {},
        shown = true,
        width = 0,
        height = 0,
        level = parent and (parent.level + 1) or 0,
    }, Region)
    if parent and (kind == "Texture" or kind == "FontString") then
        table.insert(parent.layers, region)
    elseif parent then
        table.insert(parent.children, region)
    end
    if name then
        _G[name] = region
    end
    table.insert(client.regions, region)
    return region
end

function Region:GetName()
    return self.name
end

function Region:GetObjectType()
    return self.kind
end

function Region:GetParent()
    return self.parent
end

function Region:GetChildren()
    return unpack(self.children)
end

function Region:Show()
    if not self.shown then
        self.shown = true
        if self.scripts.OnShow then
            self.scripts.OnShow(self)
        end
    end
end

function Region:Hide()
    if self.shown then
        self.shown = false
        if self.scripts.OnHide then
            self.scripts.OnHide(self)
        end
    end
end

function Region:IsShown()
    return self.shown
end

function Region:IsVisible()
    if not self.shown then
        return false
    end
    if self.parent then
        return self.parent:IsVisible()
    end
    return true
end

function Region:SetPoint(point, relative, relativePoint, x, y)
    for i, existing in ipairs(self.points) do
        if existing.point == point then
            table.remove(self.points, i)
            break
        end
    end
    table.insert(self.points, { point = point, relative = relative, relativePoint = relativePoint, x = x or 0, y = y or 0 })
end

function Region:ClearAllPoints()
    self.points = {}
end

--- The point set for `point`, or nil (test helper).
function Region:PointFor(point)
    for _, existing in ipairs(self.points) do
        if existing.point == point then
            return existing
        end
    end
    return nil
end

function Region:SetWidth(width)
    self.width = width
end

function Region:SetHeight(height)
    self.height = height
end

function Region:SetSize(width, height)
    self.width, self.height = width, height
end

-- A region stretched between a left and a right point is as wide as the gap.
function Region:GetWidth()
    if self.width > 0 then
        return self.width
    end
    local left, right = self:PointFor("BOTTOMLEFT"), self:PointFor("BOTTOMRIGHT")
    if left and right and left.relative == right.relative then
        return left.relative:GetWidth() + right.x - left.x
    end
    return 0
end

function Region:SetFrameLevel(level)
    self.level = level
end

function Region:GetFrameLevel()
    return self.level
end

function Region:SetScript(script, handler)
    self.scripts[script] = handler
end

function Region:GetScript(script)
    return self.scripts[script]
end

function Region:RegisterEvent(event)
    self.events[event] = true
end

function Region:UnregisterEvent(event)
    self.events[event] = nil
end

function Region:IsEventRegistered(event)
    return self.events[event] == true
end

function Region:CreateTexture()
    return newRegion(self.client, "Texture", nil, self)
end

function Region:CreateFontString()
    return newRegion(self.client, "FontString", nil, self)
end

-- Textures
function Region:SetTexture(texture)
    self.texture = texture
end

function Region:SetBlendMode(mode)
    self.blendMode = mode
end

-- Font strings and buttons
function Region:SetText(text)
    self.text = text
end

function Region:GetText()
    return self.text
end

-- About as wide as the game's button font.
function Region:GetTextWidth()
    return #(self.text or "") * 7
end

function Region:SetFont(font, size, flags)
    self.font = { font, size, flags }
end

function Region:SetTextColor(r, g, b)
    self.textColor = { r, g, b }
end

function Region:Enable()
    self.enabled = true
end

function Region:Disable()
    self.enabled = false
end

-- Status bars
function Region:SetStatusBarTexture(texture)
    self.texture = texture
end

function Region:SetMinMaxValues(low, high)
    self.min, self.max = low, high
end

function Region:GetMinMaxValues()
    return self.min, self.max
end

function Region:SetValue(value)
    self.value = value
end

function Region:GetValue()
    return self.value
end

function Region:SetStatusBarColor(r, g, b)
    self.barColor = { r, g, b }
end

---------------------------------------------------------------------------
-- The client
---------------------------------------------------------------------------

local function secondsToTime(seconds)
    seconds = math.floor(seconds)
    if seconds <= 0 then
        return ""
    end
    local minutes, rest = math.floor(seconds / 60), seconds % 60
    if minutes > 0 and rest > 0 then
        return minutes .. " Min " .. rest .. " Sec"
    elseif minutes > 0 then
        return minutes .. " Min"
    end
    return rest .. " Sec"
end

--- A fresh client. `options.rounding` says how the game turns the time left
--- of a battlefield invitation into whole seconds: "floor" (default) or "ceil".
function Client.new(options)
    options = options or {}
    local client = setmetatable({
        now = 1000,
        regions = {},
        made = {}, -- frames made by the addon through CreateFrame
        battlefields = {},
        rounding = options.rounding == "ceil" and math.ceil or math.floor,
    }, Client)

    _G.GetTime = function()
        return client.now
    end
    _G.CreateFrame = function(kind, name, parent)
        local frame = newRegion(client, kind, name, parent)
        table.insert(client.made, frame)
        return frame
    end
    _G.hooksecurefunc = function(name, hook)
        local original = _G[name]
        _G[name] = function(...)
            local a, b, c = original(...)
            hook(...)
            return a, b, c
        end
    end
    _G.SecondsToTime = secondsToTime
    _G.GameFontNormal = {
        GetFont = function()
            return "Fonts\\FRIZQT__.TTF", 12, ""
        end,
    }
    _G.ENTER_BATTLE = "Enter Battle"
    _G.LEAVE_QUEUE = "Leave Queue"
    _G.ENTER_DUNGEON = "Enter Dungeon"
    _G.OKAY = "Okay"

    _G.GetBattlefieldStatus = function(index)
        return client.battlefields[index] and "confirm" or "none"
    end
    _G.GetBattlefieldPortExpiration = function(index)
        local deadline = client.battlefields[index]
        if not deadline then
            return 0
        end
        local left = deadline - client.now
        return left > 0 and client.rounding(left) or 0
    end

    client.UIParent = newRegion(client, "Frame", "UIParent", nil)
    client:makePopups()
    client:makeDungeonWindow()
    return client
end

--- Loads the addon as the game does, with its name and private table.
function Client:load()
    self.made = {}
    self.ns = {}
    local chunk = assert(loadfile("QueueCountdown.lua"))
    chunk("QueueCountdown", self.ns)
    return self.ns
end

--- The frames that run every frame (their OnUpdate is set and they are visible).
function Client:ticking()
    local found = {}
    for _, region in ipairs(self.regions) do
        if region.scripts.OnUpdate and region:IsVisible() then
            table.insert(found, region)
        end
    end
    return found
end

--- Moves the clock on by `seconds`, drawing `fps` frames a second.
function Client:run(seconds, fps, onFrame)
    local step = 1 / (fps or 30)
    local frames = math.floor(seconds / step + 0.5)
    for _ = 1, frames do
        self.now = self.now + step
        for _, region in ipairs(self:ticking()) do
            region.scripts.OnUpdate(region, step)
        end
        if onFrame then
            onFrame()
        end
    end
end

function Client:fire(event, ...)
    for _, region in ipairs(self.regions) do
        if region.events[event] and region.scripts.OnEvent then
            region.scripts.OnEvent(region, event, ...)
        end
    end
end

---------------------------------------------------------------------------
-- Popups (StaticPopup.lua and StaticPopup.xml of the client)
---------------------------------------------------------------------------

-- The popups on screen, in the order they hang from each other
-- (StaticPopup_SetUpPosition and StaticPopup_CollapseTable).
local function setUpPosition(frame)
    for _, shown in ipairs(_G.StaticPopup_DisplayedFrames) do
        if shown == frame then
            return
        end
    end
    table.insert(_G.StaticPopup_DisplayedFrames, frame)
end

local function collapseTable()
    local shown = _G.StaticPopup_DisplayedFrames
    while #shown > 0 and not shown[#shown]:IsShown() do
        table.remove(shown)
    end
end

function Client:makePopups()
    _G.STATICPOPUP_NUMDIALOGS = 4
    _G.StaticPopup_DisplayedFrames = {}
    for i = 1, 4 do
        local popup = newRegion(self, "Frame", "StaticPopup" .. i, self.UIParent)
        popup.width = 320
        popup.shown = false
        popup.scripts.OnHide = collapseTable
        local one = newRegion(self, "Button", "StaticPopup" .. i .. "Button1", popup)
        local two = newRegion(self, "Button", "StaticPopup" .. i .. "Button2", popup)
        one.width, two.width = 120, 120
    end

    _G.StaticPopupDialogs = {
        CONFIRM_BATTLEFIELD_ENTRY = { button1 = _G.ENTER_BATTLE, button2 = _G.LEAVE_QUEUE, multiple = 1 },
        DEATH = { button1 = "Release Spirit" },
        PARTY_INVITE = { button1 = "Accept", button2 = "Decline" },
    }

    _G.StaticPopup_FindVisible = function(which, data)
        local info = _G.StaticPopupDialogs[which]
        for i = 1, 4 do
            local frame = _G["StaticPopup" .. i]
            if frame:IsShown() and frame.which == which and (not info.multiple or frame.data == data) then
                return frame
            end
        end
        return nil
    end

    _G.StaticPopup_Show = function(which, _, _, data)
        local info = _G.StaticPopupDialogs[which]
        local dialog = _G.StaticPopup_FindVisible(which, data)
        if not dialog then
            for i = 1, 4 do
                if not _G["StaticPopup" .. i]:IsShown() then
                    dialog = _G["StaticPopup" .. i]
                    break
                end
            end
        end
        if not dialog then
            return nil
        end
        local one, two = _G[dialog.name .. "Button1"], _G[dialog.name .. "Button2"]
        one:ClearAllPoints()
        two:ClearAllPoints()
        if info.button2 then
            one:SetPoint("BOTTOMRIGHT", dialog, "BOTTOM", -6, 16)
            two:SetPoint("LEFT", one, "RIGHT", 13, 0)
            two:SetText(info.button2)
            two:SetWidth(120)
            two:Show()
        else
            one:SetPoint("BOTTOM", dialog, "BOTTOM", 0, 16)
            two:Hide()
        end
        one:SetText(info.button1)
        local width = one:GetTextWidth()
        one:SetWidth(width > 120 and width + 20 or 120)
        one:Show()
        dialog.which = which
        dialog.data = data
        setUpPosition(dialog)
        dialog:Show()
        return dialog
    end

    _G.StaticPopup_Hide = function(which, data)
        for i = 1, 4 do
            local dialog = _G["StaticPopup" .. i]
            if dialog.which == which and (not data or data == dialog.data) then
                dialog:Hide()
            end
        end
    end
end

--- The game invites to battlefield `index`, with `seconds` to answer, the
--- way BattlefieldFrame.lua does it.
function Client:inviteBattlefield(index, seconds)
    self.battlefields[index] = self.now + seconds
    return _G.StaticPopup_Show("CONFIRM_BATTLEFIELD_ENTRY", "Warsong Gulch", nil, index)
end

--- The invitation ends (entered, left or expired): the game hides its popup.
function Client:endBattlefield(index)
    self.battlefields[index] = nil
    _G.StaticPopup_Hide("CONFIRM_BATTLEFIELD_ENTRY", index)
end

---------------------------------------------------------------------------
-- "Dungeon is ready" (LFDFrame.lua and LFDFrame.xml of the client)
---------------------------------------------------------------------------

function Client:makeDungeonWindow()
    local popup = newRegion(self, "Frame", "LFDDungeonReadyPopup", self.UIParent)
    popup.width = 306
    popup.shown = false
    popup.scripts.OnHide = collapseTable
    local dialog = newRegion(self, "Frame", "LFDDungeonReadyDialog", popup)
    dialog.width = 306
    newRegion(self, "Frame", "LFDDungeonReadyStatus", popup).shown = false
    local enter = newRegion(self, "Button", "LFDDungeonReadyDialogEnterDungeonButton", dialog)
    local leave = newRegion(self, "Button", "LFDDungeonReadyDialogLeaveQueueButton", dialog)
    enter.width, leave.width = 115, 115
    enter.text, leave.text = _G.ENTER_DUNGEON, _G.LEAVE_QUEUE
    enter:SetPoint("BOTTOMRIGHT", dialog, "BOTTOM", -7, 25)
    leave:SetPoint("BOTTOMLEFT", dialog, "BOTTOM", 7, 25)
    newRegion(self, "Button", "LFDDungeonReadyDialogCloseButton", dialog)
end

--- A dungeon proposal: the client shows its window first, then the addons hear the event.
function Client:proposeDungeon()
    _G.LFDDungeonReadyStatus:Hide()
    _G.LFDDungeonReadyDialog:Show()
    setUpPosition(_G.LFDDungeonReadyPopup)
    _G.LFDDungeonReadyPopup:Show()
    self:fire("LFG_PROPOSAL_SHOW")
end

--- The player has answered: the client shows who is ready instead.
function Client:answerDungeon()
    self.answered = true
    _G.LFDDungeonReadyDialog:Hide()
    _G.LFDDungeonReadyStatus:Show()
end

function Client:endDungeon(event)
    self:fire(event)
    _G.LFDDungeonReadyPopup:Hide()
end

---------------------------------------------------------------------------
-- Other addons' bars
---------------------------------------------------------------------------

--- A bar put straight on `window`, as Leatrix Plus does.
function Client:addStraightBar(window)
    return newRegion(self, "StatusBar", nil, window)
end

--- A frame without a name holding a bar, put on `window`, as KPack does.
function Client:addHeldBar(window)
    local holder = newRegion(self, "Frame", nil, window)
    newRegion(self, "StatusBar", nil, holder)
    return holder
end

return Client
