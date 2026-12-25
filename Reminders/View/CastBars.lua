-- CastBars.lua: one movable stack of cast bars for every enemy casting in a dungeon.
-- Names, icons, times and who a cast is aimed at are secret, so they go straight into the display unread.
local ns = _G.NaowhSmartReminders

local GetTime = GetTime

local UI = ns.UI
local T = ns.THEME
local S = ns.Reminders.Settings

local PAGE = "Smart Reminders/Setup"
local LABEL = "Enemy Cast Bars"
local BAR_TEXTURE = "Interface\\AddOns\\NaowhSmartReminders\\Core\\Media\\NaowhGradient.tga"
local MARKER_TEXTURE = "Interface\\TargetingFrame\\UI-RaidTargetingIcons"
local DEFAULT_POS = { point = "CENTER", relPoint = "CENTER", x = -320, y = 60 }
local GAP = 3
local TEXT_INSET = 4
local TARGET_SHARE = 0.35
local TICK = 0.1
local PREVIEW_LOOP = 8
local PREVIEW_CASTS = {
    { spellID = 116, time = 3, aimed = true, marker = 8 },
    { spellID = 133, time = 5, locked = true },
    { spellID = 2061, time = 7 },
}
local CAST_EVENTS = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_DELAYED",
    "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_CHANNEL_UPDATE",
    "UNIT_SPELLCAST_INTERRUPTIBLE", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE",
    "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "RAID_TARGET_UPDATE" }

local anchor, previewTicker
local casts, casting, bars, spare = {}, {}, {}, {}
local listening = false
local events = CreateFrame("Frame")

local function Style(bar)
    local width, height, size = S.Get("castBarWidth"), S.Get("castBarHeight"), S.Get("castBarTextSize")
    bar:SetSize(width, height)
    bar.icon:SetSize(height, height)
    bar.marker:SetSize(height - 4, height - 4)
    bar.time:SetWidth(size * 3)
    bar.target:SetWidth((width - height) * TARGET_SHARE)
    for _, text in ipairs({ bar.name, bar.target, bar.time }) do
        text:SetFont(UI.FontPath(S.Get("fontName")), size, "OUTLINE")
    end
end

local function NewBar()
    local bar = CreateFrame("Frame", nil, anchor)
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
    bar.marker = over:CreateTexture(nil, "OVERLAY")
    bar.marker:SetTexture(MARKER_TEXTURE)
    bar.marker:SetPoint("LEFT", 2, 0)
    bar.name = over:CreateFontString(nil, "OVERLAY")
    bar.name:SetJustifyH("LEFT")
    bar.name:SetWordWrap(false)
    bar.time = over:CreateFontString(nil, "OVERLAY")
    bar.time:SetJustifyH("RIGHT")
    bar.time:SetPoint("RIGHT", -TEXT_INSET, 0)
    bar.target = over:CreateFontString(nil, "OVERLAY")
    bar.target:SetJustifyH("RIGHT")
    bar.target:SetWordWrap(false)
    bar.target:SetPoint("RIGHT", bar.time, "LEFT", -TEXT_INSET, 0)
    bar.aimed = CreateFrame("Frame", nil, bar)
    bar.aimed:SetPoint("TOPLEFT", -2, 2)
    bar.aimed:SetPoint("BOTTOMRIGHT", 2, -2)
    ns.Border(bar.aimed, T.accent)
    ns.Border(bar)
    return bar
end

local function Color(bar, locked)
    if type(locked) == "nil" then locked = false end
    local open, shut = S.Get("castBarColor"), S.Get("castBarLockedColor")
    bar.fill:GetStatusBarTexture():SetVertexColorFromBoolean(locked, CreateColor(shut.r, shut.g, shut.b, 1),
        CreateColor(open.r, open.g, open.b, 1))
end

local function Marker(bar, index)
    local on = S.Get("castBarMarker") and type(index) == "number"
    if on then SetRaidTargetIconTexture(bar.marker, index) end
    bar.marker:SetShown(on)
    bar.name:ClearAllPoints()
    bar.name:SetPoint("LEFT", on and S.Get("castBarHeight") or TEXT_INSET, 0)
    if S.Get("castBarTarget") then
        bar.name:SetPoint("RIGHT", bar.target, "LEFT", -TEXT_INSET, 0)
    else
        bar.name:SetPoint("RIGHT", bar.time, "LEFT", -TEXT_INSET, 0)
    end
end

local function Target(bar, name, class)
    bar.target:SetShown(S.Get("castBarTarget"))
    if type(name) == "nil" then return bar.target:SetText("") end
    local color = type(class) ~= "nil" and C_ClassColor.GetClassColor(class)
    if color then bar.target:SetTextColor(color:GetRGB()) else bar.target:SetTextColor(1, 1, 1) end
    bar.target:SetText(name)
end

local function Aimed(bar, aimed)
    bar.aimed:SetShown(S.Get("castBarAimed"))
    bar.aimed:SetAlphaFromBoolean(aimed, 1, 0)
end

local function Run(bar, duration, channel)
    bar.duration = duration
    if not duration then return bar.time:SetText("") end
    bar.fill:SetTimerDuration(duration, Enum.StatusBarInterpolation.Immediate, channel
        and Enum.StatusBarTimerDirection.RemainingTime or Enum.StatusBarTimerDirection.ElapsedTime)
    bar.time:SetFormattedText("%.1f", duration:GetRemainingDuration())
end

local function CastInfo(unit, channel)
    if channel then
        local name, _, icon, _, _, _, locked, _, _, _, id = UnitChannelInfo(unit)
        return name, icon, locked, id
    end
    local name, _, icon, _, _, _, _, locked, _, id = UnitCastingInfo(unit)
    return name, icon, locked, id
end

local function Fill(bar, unit)
    local channel = casts[unit].channel
    local name, icon, locked = CastInfo(unit, channel)
    bar.icon:SetTexture(icon)
    bar.name:SetText(name)
    Color(bar, locked)
    Marker(bar, GetRaidTargetIndex(unit))
    if UnitShouldDisplaySpellTargetName(unit) then
        Target(bar, UnitSpellTargetName(unit), UnitSpellTargetClass(unit))
    else
        Target(bar)
    end
    Aimed(bar, PlayerIsSpellTarget(unit))
    local duration
    if channel then duration = UnitChannelDuration(unit) else duration = UnitCastingDuration(unit) end
    Run(bar, duration, channel)
end

local function FillPreview(bar, sample)
    bar.icon:SetTexture(C_Spell.GetSpellTexture(sample.spellID))
    bar.name:SetText(C_Spell.GetSpellName(sample.spellID))
    Color(bar, sample.locked)
    Marker(bar, sample.marker)
    if sample.aimed then Target(bar, UnitName("player"), UnitClassBase("player")) else Target(bar) end
    Aimed(bar, sample.aimed == true)
    local duration = C_DurationUtil.CreateDuration()
    duration:SetTimeFromStart(GetTime(), sample.time)
    Run(bar, duration)
end

local function Drop(key)
    local bar = bars[key]
    if not bar then return end
    bars[key] = nil
    bar.duration = nil
    bar:Hide()
    spare[#spare + 1] = bar
end

local function Tick(self, elapsed)
    self.wait = (self.wait or 0) - elapsed
    if self.wait > 0 then return end
    self.wait = TICK
    for _, bar in pairs(bars) do
        if bar.duration then bar.time:SetFormattedText("%.1f", bar.duration:GetRemainingDuration()) end
    end
end

-- The oldest casts keep their bars; one past the limit gets a bar when another ends.
local function Layout(fill)
    local step = S.Get("castBarHeight") + GAP
    local up = S.Get("castBarGrow") == "UP"
    for i, key in ipairs(casting) do
        if i <= S.Get("castBarMax") then
            local bar = bars[key]
            if not bar then
                bar = table.remove(spare) or NewBar()
                bars[key] = bar
                Style(bar)
                fill(bar, key)
                bar:Show()
            end
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", 0, (up and 1 or -1) * (i - 1) * step)
        else
            Drop(key)
        end
    end
    anchor:SetScript("OnUpdate", next(bars) and Tick or nil)
end

local function Place()
    local pos = S.Get("castBarPos") or DEFAULT_POS
    anchor:SetSize(S.Get("castBarWidth"), S.Get("castBarHeight"))
    anchor:ClearAllPoints()
    anchor:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
end

local function Build()
    if anchor then return end
    anchor = CreateFrame("Frame", nil, UIParent)
    anchor:SetFrameStrata("HIGH")
    anchor:SetMovable(true)
    anchor:SetClampedToScreen(true)
    anchor.mover = UI.AttachMover(anchor, LABEL, function(pos) S.Set("castBarPos", pos) end, PAGE)
    Place()
end

local function Clear()
    for i = #casting, 1, -1 do
        Drop(casting[i])
        casting[i] = nil
    end
    wipe(casts)
    if anchor then anchor:SetScript("OnUpdate", nil) end
end

local function Wanted(unit)
    if not UnitCanAttack("player", unit) or not UnitAffectingCombat(unit) then return false end
    if UnitIsBossMob(unit) then return S.Get("castBarBosses") end
    if UnitIsLieutenant(unit) then return S.Get("castBarLieutenants") end
    return true
end

local function Started(unit, channel, id)
    if not Wanted(unit) then return end
    if not casts[unit] then casting[#casting + 1] = unit end
    casts[unit] = { channel = channel, id = id }
    if bars[unit] then Fill(bars[unit], unit) end
    Layout(Fill)
end

local function Ended(unit)
    if not casts[unit] then return end
    casts[unit] = nil
    tDeleteItem(casting, unit)
    Drop(unit)
    Layout(Fill)
end

local function PickUp(unit)
    for _, channel in ipairs({ false, true }) do
        local name, _, _, id = CastInfo(unit, channel)
        if type(name) ~= "nil" then return Started(unit, channel, id) end
    end
end

-- A mob can start its next cast before the last one's stop arrives, so a stop has to match the cast shown.
local function Stopped(unit, id)
    if casts[unit] and casts[unit].id == id then Ended(unit) end
end

events:SetScript("OnEvent", function(_, event, unit, _, _, id, channelID)
    if event == "RAID_TARGET_UPDATE" then
        for key, bar in pairs(bars) do Marker(bar, GetRaidTargetIndex(key)) end
        return
    end
    if not unit:match("^nameplate%d+$") then return end
    if event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_CHANNEL_START" then
        Started(unit, event == "UNIT_SPELLCAST_CHANNEL_START", id)
    elseif event == "UNIT_SPELLCAST_STOP" then
        Stopped(unit, id)
    elseif event == "UNIT_SPELLCAST_CHANNEL_STOP" then
        Stopped(unit, channelID)
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        PickUp(unit)
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        Ended(unit)
    elseif bars[unit] then
        Fill(bars[unit], unit)
    end
end)

local function Refresh()
    local _, instanceType = GetInstanceInfo()
    local want = S.Get("enabled") and S.Get("castBars") and instanceType == "party" and not previewTicker
    if want == listening then return end
    listening = want
    if want then
        Build()
        for _, event in ipairs(CAST_EVENTS) do events:RegisterEvent(event) end
    else
        events:UnregisterAllEvents()
        Clear()
    end
end

local function Preview()
    Clear()
    for i, sample in ipairs(PREVIEW_CASTS) do casting[i] = sample end
    Layout(FillPreview)
end

local function Unlock()
    if previewTicker or not (S.Get("enabled") and S.Get("castBars")) then return end
    previewTicker = C_Timer.NewTicker(PREVIEW_LOOP, Preview)
    Refresh()
    Build()
    anchor.mover:Show()
    Preview()
end

local function Lock()
    if not previewTicker then return end
    previewTicker:Cancel()
    previewTicker = nil
    anchor.mover:Hide()
    Clear()
    Refresh()
end

local function Restyle()
    Refresh()
    if not anchor then return end
    Place()
    if previewTicker then return Preview() end
    for _, unit in ipairs(casting) do Drop(unit) end
    Layout(Fill)
end

local STYLE_KEYS = { enabled = true, fontName = true }
S.OnChange(function(key)
    if STYLE_KEYS[key] or key:find("^castBar") then Restyle() end
end)
ns.OnApply(Restyle)
hooksecurefunc(ns, "ShowUnlockMode", Unlock)
hooksecurefunc(ns, "HideUnlockMode", Lock)
