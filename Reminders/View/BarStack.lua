-- BarStack.lua: a movable stack of timer bars, for dungeons or everywhere, that previews itself in the HUD Editor.
local ns = _G.NaowhSmartReminders

local GetTime = GetTime

local UI = ns.UI
local T = ns.THEME
local Reminders = ns.Reminders
local S = Reminders.Settings

local PAGE = "Smart Reminders/Setup"
local BAR_TEXTURE = "Interface\\AddOns\\NaowhSmartReminders\\Core\\Media\\NaowhGradient.tga"
local MARKER_TEXTURE = "Interface\\TargetingFrame\\UI-RaidTargetingIcons"
local GAP = 3
local TEXT_INSET = 4
local TICK = 0.1
local PREVIEW_LOOP = 8

local Stack = {}
Stack.__index = Stack

function Reminders.Span(start, length)
    local duration = C_DurationUtil.CreateDuration()
    duration:SetTimeFromStart(start, length)
    return duration
end

function Stack:Get(name) return S.Get(self.prefix .. name) end

local function Style(stack, bar)
    local width, height, size = stack:Get("Width"), stack:Get("Height"), stack:Get("TextSize")
    bar:SetSize(width, height)
    bar.icon:SetSize(height, height)
    bar.marker:SetSize(height - 4, height - 4)
    bar.time:SetWidth(size * 3)
    for _, text in ipairs(bar.texts) do
        text:SetFont(UI.FontPath(S.Get("fontName")), size, "OUTLINE")
    end
    if stack.Style then stack.Style(bar, width - height) end
end

local function NewBar(stack)
    local bar = CreateFrame("Frame", nil, stack.anchor)
    bar.icon = bar:CreateTexture(nil, "ARTWORK")
    bar.icon:SetPoint("LEFT")
    bar.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local fill = CreateFrame("StatusBar", nil, bar)
    fill:SetPoint("TOPLEFT", bar.icon, "TOPRIGHT", 1, 0)
    fill:SetPoint("BOTTOMRIGHT")
    fill:SetStatusBarTexture(BAR_TEXTURE)
    ns.Solid(fill, "BACKGROUND", T.bg, 0.8):SetAllPoints()
    bar.fill = fill
    local over = CreateFrame("Frame", nil, bar)
    over:SetAllPoints(fill)
    over:SetFrameLevel(fill:GetFrameLevel() + 1)
    bar.over = over
    bar.marker = over:CreateTexture(nil, "OVERLAY")
    bar.marker:SetTexture(MARKER_TEXTURE)
    bar.marker:SetPoint("LEFT", 2, 0)
    bar.name = over:CreateFontString(nil, "OVERLAY")
    bar.name:SetJustifyH("LEFT")
    bar.name:SetWordWrap(false)
    bar.time = over:CreateFontString(nil, "OVERLAY")
    bar.time:SetJustifyH("RIGHT")
    bar.time:SetPoint("RIGHT", -TEXT_INSET, 0)
    bar.texts = { bar.name, bar.time }
    if stack.Decorate then stack.Decorate(bar) end
    ns.Border(bar)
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

-- A span that is already over keeps the bar full.
function Stack:Full(bar)
    self:Run(bar, Reminders.Span(GetTime() - 2, 1), Enum.StatusBarTimerDirection.ElapsedTime)
    self:Run(bar)
end

-- The index can be secret; its type is not. rightOf is the text the name has to stop at.
function Stack:Label(bar, name, index, rightOf)
    local marked = self:Get("Marker") and type(index) == "number"
    if marked then SetRaidTargetIconTexture(bar.marker, index) end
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
    local step = self:Get("Height") + GAP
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
    anchor:ClearAllPoints()
    anchor:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
end

local function Build(stack)
    if stack.anchor then return end
    local anchor = CreateFrame("Frame", nil, UIParent)
    anchor.stack, stack.anchor = stack, anchor
    anchor:SetFrameStrata("HIGH")
    anchor:SetMovable(true)
    anchor:SetClampedToScreen(true)
    anchor.mover = UI.AttachMover(anchor, stack.label, function(pos) S.Set(stack.prefix .. "Pos", pos) end, PAGE)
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

local function Unlock(stack)
    if stack.preview or not On(stack) then return end
    stack.preview = C_Timer.NewTicker(PREVIEW_LOOP, function() Preview(stack) end)
    Refresh(stack)
    Build(stack)
    stack.anchor.mover:Show()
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

local function Restyle(stack)
    Refresh(stack)
    if not stack.anchor then return end
    Place(stack)
    if stack.preview then return Preview(stack) end
    for _, key in ipairs(stack.keys) do stack:Drop(key) end
    stack:Layout()
end

-- Settings are read as prefix .. name, with prefix .. "s" as the switch.
function Reminders.BarStack(stack)
    setmetatable(stack, Stack)
    stack.keys, stack.bars, stack.spare, stack.live = {}, {}, {}, false
    stack.listener = CreateFrame("Frame")
    stack.listener:SetScript("OnEvent", function(_, ...) stack.OnEvent(...) end)
    S.OnChange(function(key)
        if key == "enabled" or key == "fontName" or key:find("^" .. stack.prefix) then Restyle(stack) end
    end)
    ns.OnApply(function() Restyle(stack) end)
    hooksecurefunc(ns, "ShowUnlockMode", function() Unlock(stack) end)
    hooksecurefunc(ns, "HideUnlockMode", function() Lock(stack) end)
    return stack
end
