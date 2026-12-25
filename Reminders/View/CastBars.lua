-- CastBars.lua: a cast bar for every enemy casting in a dungeon.
-- Names, icons, times and who a cast is aimed at are secret, so they go straight into the display unread.
local ns = _G.NaowhSmartReminders

local GetTime = GetTime

local T = ns.THEME
local Reminders = ns.Reminders
local S = Reminders.Settings

local TEXT_INSET = 4
local TARGET_SHARE = 0.35

local casts = {}
local kickDown = false
local stack

local function Decorate(bar)
    bar.target = bar.over:CreateFontString(nil, "OVERLAY")
    bar.target:SetJustifyH("RIGHT")
    bar.target:SetWordWrap(false)
    bar.target:SetPoint("RIGHT", bar.time, "LEFT", -TEXT_INSET, 0)
    bar.texts[#bar.texts + 1] = bar.target
    bar.aimed = CreateFrame("Frame", nil, bar)
    bar.aimed:SetPoint("TOPLEFT", -2, 2)
    bar.aimed:SetPoint("BOTTOMRIGHT", 2, -2)
    ns.Border(bar.aimed, T.accent)
end

local function Style(bar, width) bar.target:SetWidth(width * TARGET_SHARE) end

local function Color(bar, locked)
    if type(locked) == "nil" then locked = false end
    local open, shut = S.Get(kickDown and "castBarKickColor" or "castBarColor"), S.Get("castBarLockedColor")
    bar.fill:GetStatusBarTexture():SetVertexColorFromBoolean(locked, CreateColor(shut.r, shut.g, shut.b, 1),
        CreateColor(open.r, open.g, open.b, 1))
end

local function Label(bar, name, index)
    stack:Label(bar, name, index, S.Get("castBarTarget") and bar.target)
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
    Color(bar, locked)
    Label(bar, name, GetRaidTargetIndex(unit))
    if UnitShouldDisplaySpellTargetName(unit) then
        Target(bar, UnitSpellTargetName(unit), UnitSpellTargetClass(unit))
    else
        Target(bar)
    end
    Aimed(bar, PlayerIsSpellTarget(unit))
    local duration
    if channel then duration = UnitChannelDuration(unit) else duration = UnitCastingDuration(unit) end
    stack:Run(bar, duration, channel and Enum.StatusBarTimerDirection.RemainingTime
        or Enum.StatusBarTimerDirection.ElapsedTime)
end

local function FillPreview(bar, sample)
    bar.icon:SetTexture(C_Spell.GetSpellTexture(sample.spellID))
    Color(bar, sample.locked)
    Label(bar, C_Spell.GetSpellName(sample.spellID), sample.marker)
    if sample.aimed then Target(bar, UnitName("player"), UnitClassBase("player")) else Target(bar) end
    Aimed(bar, sample.aimed == true)
    local duration = C_DurationUtil.CreateDuration()
    duration:SetTimeFromStart(GetTime(), sample.time)
    stack:Run(bar, duration, Enum.StatusBarTimerDirection.ElapsedTime)
end

local function ReadKick() return S.Get("castBarKick") and Reminders.Kick.Down() end

local function OnTick()
    local down = ReadKick()
    if down == kickDown then return end
    kickDown = down
    for unit, bar in pairs(stack.bars) do
        local _, _, locked = CastInfo(unit, casts[unit].channel)
        Color(bar, locked)
    end
end

local function Wanted(unit)
    if not UnitCanAttack("player", unit) or not UnitAffectingCombat(unit) then return false end
    if UnitIsBossMob(unit) then return S.Get("castBarBosses") end
    if UnitIsLieutenant(unit) then return S.Get("castBarLieutenants") end
    return true
end

local function Started(unit, channel, id)
    if not Wanted(unit) then return end
    if not next(casts) then kickDown = ReadKick() end
    if not casts[unit] then stack.keys[#stack.keys + 1] = unit end
    casts[unit] = { channel = channel, id = id }
    if stack.bars[unit] then Fill(stack.bars[unit], unit) end
    stack:Layout()
end

local function Ended(unit)
    if not casts[unit] then return end
    casts[unit] = nil
    stack:Remove(unit)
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

local function OnEvent(event, unit, _, _, id, channelID)
    if event == "RAID_TARGET_UPDATE" then
        for key, bar in pairs(stack.bars) do Fill(bar, key) end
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
    elseif stack.bars[unit] then
        Fill(stack.bars[unit], unit)
    end
end

stack = Reminders.BarStack({
    prefix = "castBar", label = "Enemy Cast Bars",
    pos = { point = "CENTER", relPoint = "CENTER", x = -320, y = 60 },
    events = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_DELAYED",
        "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_CHANNEL_UPDATE",
        "UNIT_SPELLCAST_INTERRUPTIBLE", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE",
        "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "RAID_TARGET_UPDATE" },
    samples = {
        { spellID = 116, time = 3, aimed = true, marker = 8 },
        { spellID = 133, time = 5, locked = true },
        { spellID = 2061, time = 7 },
    },
    Decorate = Decorate, Style = Style, Fill = Fill, FillPreview = FillPreview,
    OnTick = OnTick, OnEvent = OnEvent,
    OnLive = function()
        kickDown = false
        wipe(casts)
    end,
})
