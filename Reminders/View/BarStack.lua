-- BarStack.lua: a movable stack of timer bars, for dungeons or everywhere, that previews itself in the HUD Editor.
local ns = _G.NaowhSmartReminders

local GetTime = GetTime

local UI = ns.UI
local Reminders = ns.Reminders
local S = Reminders.Settings
local Parts = ns.Shared.Parts

local CARD = "Smart Reminders/Setup:%ss"
local BAR_TEXTURE = "Interface\\AddOns\\NaowhSmartReminders\\Core\\Media\\NaowhGradient.tga"
local MARKER_TEXTURE = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_%d"
local TEXT_INSET = 4
local TIME_WIDTH = 3
local TICK = 0.1
local PREVIEW_LOOP = 8

local Stack = {}
Stack.__index = Stack

function Reminders.Span(start, length)
    local duration = C_DurationUtil.CreateDuration()
    duration:SetTimeFromStart(start, length)
    return duration
end

-- Bar Style's part of a bar's looks. The bar has icon, fill, back, border, name and time; size is the name's.
-- Returns the width taken by the icon and the size of the time.
function Reminders.StyleBar(bar, height, size, icon)
    local side, fill = S.Get("barIconSide"), bar.fill
    icon = icon and side ~= "NONE"
    local taken = icon and height + 1 or 0
    bar.icon:SetShown(icon)
    bar.icon:SetSize(height, height)
    bar.icon:ClearAllPoints()
    side = side == "RIGHT" and side or "LEFT"
    bar.icon:SetPoint(side, bar, side)
    fill:ClearAllPoints()
    fill:SetPoint("TOPLEFT", side == "RIGHT" and 0 or taken, 0)
    fill:SetPoint("BOTTOMRIGHT", side == "RIGHT" and -taken or 0, 0)
    fill:SetStatusBarTexture(UI.TexturePath(S.Get("barTexture"), BAR_TEXTURE))
    fill:SetReverseFill(S.Get("barFillFrom") == "RIGHT")
    local back, edge, pixels = S.Get("barBackColor"), S.Get("barBorderColor"), S.Get("barBorder")
    bar.back:SetColorTexture(back.r, back.g, back.b, S.Get("barBackOpacity") / 100)
    bar.border:SetColor(edge.r, edge.g, edge.b, edge.a)
    bar.border:SetPixels(pixels)
    bar.border._frame:SetShown(pixels > 0)
    local timeSize = size * S.Get("barTimeSize") / 100
    for _, text in ipairs(bar.texts or { bar.name, bar.time }) do
        local isTime = text == bar.time
        local font = S.Get(isTime and "barTimeFont" or "barNameFont")
        Parts.HudFont(text, font ~= "" and font or S.Get("fontName"), isTime and timeSize or size, S.Get("barOutline"))
    end
    local name, time = S.Get("barNameColor"), S.Get("barTimeColor")
    bar.name:SetTextColor(name.r, name.g, name.b)
    bar.time:SetTextColor(time.r, time.g, time.b)
    return taken, timeSize
end

function Stack:Get(name) return S.Get(self.prefix .. name) end

local function Style(stack, bar)
    local width, height, size = stack:Get("Width"), stack:Get("Height"), stack:Get("TextSize")
    bar:SetSize(width, height)
    bar.marker:SetSize(height - 4, height - 4)
    local taken, timeSize = Reminders.StyleBar(bar, height, size, true)
    bar.time:SetWidth(timeSize * (stack.timeWidth or TIME_WIDTH))
    if stack.Style then stack.Style(bar, width - taken) end
end

local function NewBar(stack)
    local bar = CreateFrame("Frame", nil, stack.anchor)
    bar.icon = bar:CreateTexture(nil, "ARTWORK")
    bar.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local fill = CreateFrame("StatusBar", nil, bar)
    bar.back = fill:CreateTexture(nil, "BACKGROUND")
    bar.back:SetAllPoints()
    bar.fill = fill
    local over = CreateFrame("Frame", nil, bar)
    over:SetAllPoints(fill)
    over:SetFrameLevel(fill:GetFrameLevel() + 1)
    bar.over = over
    bar.marker = over:CreateTexture(nil, "OVERLAY")
    bar.marker:SetPoint("LEFT", 2, 0)
    bar.name = over:CreateFontString(nil, "OVERLAY")
    bar.name:SetJustifyH("LEFT")
    bar.name:SetWordWrap(false)
    bar.time = over:CreateFontString(nil, "OVERLAY")
    bar.time:SetJustifyH("RIGHT")
    bar.time:SetPoint("RIGHT", -TEXT_INSET, 0)
    bar.texts = { bar.name, bar.time }
    if stack.Decorate then stack.Decorate(bar) end
    bar.border = ns.Border(bar)
    return bar
end

local function Tick(anchor, elapsed)
    anchor.wait = (anchor.wait or 0) - elapsed
    if anchor.wait > 0 then return end
    anchor.wait = TICK
    local stack, running = anchor.stack, false
    for _, bar in pairs(stack.bars) do
        if bar.duration then
            running = true
            bar.time:SetFormattedText("%.1f", bar.duration:GetRemainingDuration())
        end
    end
    if not running then return anchor:SetScript("OnUpdate", nil) end
    if stack.live and stack.OnTick then stack.OnTick() end
end

function Stack:Run(bar, duration, direction)
    bar.duration = duration
    if not duration then return bar.time:SetText("") end
    bar.fill:SetTimerDuration(duration, Enum.StatusBarInterpolation.Immediate, direction)
    bar.time:SetFormattedText("%.1f", duration:GetRemainingDuration())
    self.anchor:SetScript("OnUpdate", Tick)
end

function Stack:RunDown(bar, duration)
    local way = Enum.StatusBarTimerDirection
    self:Run(bar, duration, S.Get("barCountdown") == "FILL" and way.ElapsedTime or way.RemainingTime)
end

-- A span that is already over keeps the bar full.
function Stack:Full(bar)
    self:Run(bar, Reminders.Span(GetTime() - 2, 1), Enum.StatusBarTimerDirection.ElapsedTime)
    self:Run(bar)
end

-- The index can be secret; its type is not. From 12.2 the game refuses a secret one in SetRaidTargetIconTexture. rightOf is the text the name has to stop at.
function Stack:Label(bar, name, index, rightOf)
    local marked = self:Get("Marker") and type(index) == "number"
    if marked then bar.marker:SetTexture(MARKER_TEXTURE:format(index)) end
    bar.marker:SetShown(marked)
    bar.name:ClearAllPoints()
    bar.name:SetPoint("LEFT", marked and self:Get("Height") or TEXT_INSET, 0)
    bar.name:SetPoint("RIGHT", rightOf or bar.time, "LEFT", -TEXT_INSET, 0)
    bar.name:SetText(name)
end

function Stack:Drop(key)
    local bar = self.bars[key]
    if not bar then return end
    self.bars[key] = nil
    bar.duration = nil
    bar:Hide()
    self.spare[#self.spare + 1] = bar
end

-- Keys past the limit wait without a bar until one ahead of them is removed.
function Stack:Layout()
    local fill = self.preview and self.FillPreview or self.Fill
    local step = self:Get("Height") + S.Get("barGap")
    if self:Get("Grow") ~= "UP" then step = -step end
    for i, key in ipairs(self.keys) do
        if i <= self:Get("Max") then
            local bar = self.bars[key]
            if not bar then
                bar = table.remove(self.spare) or NewBar(self)
                self.bars[key] = bar
                Style(self, bar)
                fill(bar, key)
                bar:Show()
            end
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", 0, (i - 1) * step)
        else
            self:Drop(key)
        end
    end
end

function Stack:Remove(key)
    tDeleteItem(self.keys, key)
    self:Drop(key)
    self:Layout()
end

local function Clear(stack)
    for i = #stack.keys, 1, -1 do
        stack:Drop(stack.keys[i])
        stack.keys[i] = nil
    end
end

local function Place(stack)
    local pos = stack:Get("Pos") or stack.pos
    local anchor = stack.anchor
    anchor:SetSize(stack:Get("Width"), stack:Get("Height"))
    Reminders.Stage.Place(anchor, pos)
end

local function Build(stack)
    if stack.anchor then return end
    local anchor = CreateFrame("Frame", nil, UIParent)
    anchor.stack, stack.anchor = stack, anchor
    anchor:SetFrameStrata("HIGH")
    anchor:SetMovable(true)
    anchor:SetClampedToScreen(true)
    anchor.mover = UI.AttachMover(anchor, stack.label, function(pos) S.Set(stack.prefix .. "Pos", pos) end,
        CARD:format(stack.prefix))
    Place(stack)
end

local function On(stack) return S.Get("enabled") and S.Get(stack.prefix .. "s") end

local function Refresh(stack)
    local _, instanceType = GetInstanceInfo()
    local live = On(stack) and (stack.everywhere or instanceType == "party") and not stack.preview or false
    if live == stack.live then return end
    stack.live = live
    if live then
        Build(stack)
        for _, event in ipairs(stack.events) do stack.listener:RegisterEvent(event) end
    else
        stack.listener:UnregisterAllEvents()
        Clear(stack)
    end
    if stack.OnLive then stack.OnLive(live) end
end

local function Preview(stack)
    Clear(stack)
    for i, sample in ipairs(stack.samples) do stack.keys[i] = sample end
    stack:Layout()
end

local function Unlock(stack, staged)
    if stack.preview or not (staged or On(stack)) then return end
    stack.preview = C_Timer.NewTicker(PREVIEW_LOOP, function() Preview(stack) end)
    Refresh(stack)
    Build(stack)
    stack.anchor.mover:SetShown(not staged)
    Preview(stack)
end

local function Lock(stack)
    if not stack.preview then return end
    stack.preview:Cancel()
    stack.preview = nil
    stack.anchor.mover:Hide()
    Clear(stack)
    Refresh(stack)
end

local function Extent(stack)
    local width, height = stack:Get("Width") / 2, stack:Get("Height")
    local rest = (math.min(#stack.samples, stack:Get("Max")) - 1) * (height + S.Get("barGap"))
    local up = stack:Get("Grow") == "UP"
    return width, width, height / 2 + (up and rest or 0), height / 2 + (up and 0 or rest)
end

local function Restyle(stack)
    Refresh(stack)
    if not stack.anchor then return end
    Place(stack)
    if stack.preview then return Preview(stack) end
    for _, key in ipairs(stack.keys) do stack:Drop(key) end
    stack:Layout()
end

-- Settings are read as prefix .. name, with prefix .. "s" as the switch.
-- timeWidth is the room for the time, in multiples of its size.
function Reminders.BarStack(stack)
    setmetatable(stack, Stack)
    stack.keys, stack.bars, stack.spare, stack.live = {}, {}, {}, false
    stack.listener = CreateFrame("Frame")
    stack.listener:SetScript("OnEvent", function(_, ...) stack.OnEvent(...) end)
    S.OnChange(function(key)
        if key == "enabled" or key == "fontName" or key:find("^bar%u") or key:find("^ability")
            or key:find("^" .. stack.prefix) then
            Restyle(stack)
        end
    end)
    ns.OnApply(function() Restyle(stack) end)
    hooksecurefunc(ns, "ShowUnlockMode", function() Unlock(stack) end)
    hooksecurefunc(ns, "HideUnlockMode", function() Lock(stack) end)
    Reminders.Stage.Add(stack.prefix, {
        On = function() return On(stack) end, Show = function(staged) Unlock(stack, staged) end,
        Hide = function() Lock(stack) end, Frame = function() return stack.anchor end,
        Extent = function() return Extent(stack) end,
    })
    return stack
end
