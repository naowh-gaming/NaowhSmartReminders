-- Interrupts.lua: the player's own interrupt cooldown and the interrupts the group has just landed.
-- Who landed one and what it stopped are secret, so they go straight into the display unread.
local ns = _G.NaowhSmartReminders

local GetTime = GetTime

local Reminders = ns.Reminders
local S = Reminders.Settings
local Kick = Reminders.Kick

local RECORD_TIME = 15
local OWN = "own"

local stack
local ownSpell, ownDown

local function Paint(bar, icon, name, class, marker)
    bar.icon:SetTexture(icon)
    stack:Label(bar, name, marker)
    local color = type(class) ~= "nil" and C_ClassColor.GetClassColor(class)
    if color then bar.fill:SetStatusBarColor(color:GetRGB()) else bar.fill:SetStatusBarColor(0.6, 0.6, 0.6) end
end

local function Span(start, length)
    local duration = C_DurationUtil.CreateDuration()
    duration:SetTimeFromStart(start, length)
    return duration
end

local function RunDown(bar, duration) stack:Run(bar, duration, Enum.StatusBarTimerDirection.RemainingTime) end

local function Ready(bar)
    -- A span that is already over keeps the bar full.
    stack:Run(bar, Span(GetTime() - 2, 1), Enum.StatusBarTimerDirection.ElapsedTime)
    stack:Run(bar)
end

local function FillOwn(bar)
    ownSpell, ownDown = Kick.Spell(), Kick.Down()
    Paint(bar, C_Spell.GetSpellTexture(ownSpell), (UnitName("player")), (UnitClassBase("player")))
    if ownDown then RunDown(bar, C_Spell.GetSpellCooldownDuration(ownSpell, true)) else Ready(bar) end
end

local function Fill(bar, key)
    if key == OWN then return FillOwn(bar) end
    Paint(bar, C_Spell.GetSpellTexture(key.spellID), (UnitNameFromGUID(key.by)),
        (select(2, UnitClassFromGUID(key.by))), key.marker)
    RunDown(bar, key.duration)
end

local function FillPreview(bar, sample)
    Paint(bar, C_Spell.GetSpellTexture(sample.spellID), LOCALIZED_CLASS_NAMES_MALE[sample.class], sample.class,
        sample.marker)
    if sample.time then RunDown(bar, Span(GetTime(), sample.time)) else Ready(bar) end
end

local function UpdateOwn()
    local shown = tContains(stack.keys, OWN)
    if (S.Get("kickBarOwn") and Kick.Spell() ~= nil) ~= shown then
        if shown then return stack:Remove(OWN) end
        table.insert(stack.keys, 1, OWN)
        return stack:Layout()
    end
    if stack.bars[OWN] and (Kick.Spell() ~= ownSpell or Kick.Down() ~= ownDown) then FillOwn(stack.bars[OWN]) end
end

-- A cast that ends any other way has no interrupter, or an empty one.
local function Landed(unit, spellID, by)
    if type(by) == "nil" or (not issecretvalue(by) and by == "") then return end
    local record = { spellID = spellID, by = by, marker = GetRaidTargetIndex(unit),
        duration = Span(GetTime(), RECORD_TIME) }
    table.insert(stack.keys, stack.keys[1] == OWN and 2 or 1, record)
    stack:Layout()
    C_Timer.After(RECORD_TIME, function()
        if tContains(stack.keys, record) then stack:Remove(record) end
    end)
end

local function OnEvent(event, unit, _, spellID, by)
    if event == "SPELL_UPDATE_COOLDOWN" or event == "SPELLS_CHANGED" then return UpdateOwn() end
    if unit:match("^nameplate%d+$") then Landed(unit, spellID, by) end
end

stack = Reminders.BarStack({
    prefix = "kickBar", label = "Party Interrupts",
    pos = { point = "CENTER", relPoint = "CENTER", x = -320, y = 20 },
    events = { "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_CHANNEL_STOP", "SPELL_UPDATE_COOLDOWN",
        "SPELLS_CHANGED" },
    samples = {
        { spellID = 6552, class = "WARRIOR" },
        { spellID = 116, class = "MAGE", time = 7, marker = 8 },
        { spellID = 133, class = "SHAMAN", time = 5 },
    },
    Fill = Fill, FillPreview = FillPreview, OnTick = UpdateOwn, OnEvent = OnEvent,
    OnLive = function(live) if live then UpdateOwn() end end,
})
S.OnChange(function(key) if key == "kickBarOwn" and stack.live then UpdateOwn() end end)
