-- TrashBars.lua: a stack of bars that count down to each trash mob's next timed casts, soonest first.
local ns = _G.NaowhSmartReminders

local GetTime = GetTime

local Reminders = ns.Reminders
local S = Reminders.Settings

local TIME_WIDTH = 4
local TEXT_READY = ns.L("Ready")

local TrashBars = {}
Reminders.TrashBars = TrashBars

local stack

local function Style(bar) bar.time:SetWidth(S.Get("trashBarTextSize") * TIME_WIDTH) end

local function Color(bar, key)
    local color = S.Get(key)
    bar.fill:SetStatusBarColor(color.r, color.g, color.b)
end

local function Ready(bar)
    stack:Full(bar)
    Color(bar, "trashBarReadyColor")
    bar.time:SetText(TEXT_READY)
end

local function Paint(bar, spellID, marker, from, at)
    bar.icon:SetTexture(C_Spell.GetSpellTexture(spellID))
    stack:Label(bar, C_Spell.GetSpellName(spellID), marker)
    if at <= GetTime() then return Ready(bar) end
    Color(bar, "trashBarColor")
    stack:Run(bar, Reminders.Span(from, at - from), Enum.StatusBarTimerDirection.RemainingTime)
end

local function Fill(bar, entry)
    Paint(bar, entry.spell.spellID, GetRaidTargetIndex(entry.unit), entry.from, entry.at)
end

local function FillPreview(bar, sample)
    Paint(bar, sample.spellID, sample.marker, GetTime(), GetTime() + sample.time)
end

local function OnTick()
    for entry, bar in pairs(stack.bars) do
        if bar.duration and entry.at <= GetTime() then Ready(bar) end
    end
end

local function OnEvent()
    for entry, bar in pairs(stack.bars) do Fill(bar, entry) end
end

local function Sooner(a, b) return a.at < b.at end

function TrashBars.Enabled()
    return S.Get("enabled") and S.Get("trashBars")
end

function TrashBars.Clear(unit)
    for i = #stack.keys, 1, -1 do
        if stack.keys[i].unit == unit then stack:Remove(stack.keys[i]) end
    end
end

-- at: when the spell is next expected. A spell cast only once leaves the stack when it has been.
function TrashBars.Set(unit, spell, at)
    if not stack.live then return end
    local entry
    for _, key in ipairs(stack.keys) do
        if key.unit == unit and key.spell == spell then entry = key end
    end
    if at <= GetTime() and not spell.cd then
        if entry then stack:Remove(entry) end
        return
    end
    if not entry then
        entry = { unit = unit, spell = spell }
        stack.keys[#stack.keys + 1] = entry
    end
    entry.from, entry.at = GetTime(), at
    stack:Drop(entry)
    table.sort(stack.keys, Sooner)
    stack:Layout()
end

stack = Reminders.BarStack({
    prefix = "trashBar", label = "Trash Timers",
    pos = { point = "CENTER", relPoint = "CENTER", x = -320, y = -150 },
    events = { "RAID_TARGET_UPDATE" },
    samples = {
        { spellID = 133, time = 0, marker = 8 },
        { spellID = 116, time = 5 },
        { spellID = 2061, time = 7, marker = 7 },
    },
    Style = Style, Fill = Fill, FillPreview = FillPreview, OnTick = OnTick, OnEvent = OnEvent,
})
