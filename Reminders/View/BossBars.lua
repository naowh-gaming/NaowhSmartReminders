-- BossBars.lua: the game's boss timeline as a stack of bars that empty as each ability lands, soonest first.
-- An event's name, icon and role icons are secret and go straight into the display; its time left is not.
local ns = _G.NaowhSmartReminders

local Reminders = ns.Reminders
local S = Reminders.Settings

local STATE = Enum.EncounterTimelineEventState
local TICK = 0.05
local HELD_ALPHA = 0.5
local ROLES = 2
local ROLE_GAP = 2

local stack
-- Every event the game has queued; stack.keys holds the ones close enough for a bar.
local entries = {}
local watcher = CreateFrame("Frame")
watcher:Hide()

local function Decorate(bar)
    bar.roles = {}
    for i = 1, ROLES do bar.roles[i] = bar:CreateTexture(nil, "ARTWORK") end
end

local function Style(bar)
    local size = S.Get("bossBarHeight")
    for i, role in ipairs(bar.roles) do
        role:SetSize(size, size)
        role:SetPoint("LEFT", bar, "RIGHT", ROLE_GAP + (i - 1) * size, 0)
    end
end

local function Paint(bar, left)
    local near = left <= S.Get("bossBarMark")
    local color = bar.color or S.Get(near and "bossBarNearColor" or "bossBarColor")
    bar.fill:SetValue(S.Get("barCountdown") == "FILL" and bar.length - left or left)
    bar.fill:SetStatusBarColor(color.r, color.g, color.b)
    bar.time:SetFormattedText(near and "%.1f" or "%.0f", left)
end

local function Hold(bar, id)
    local held = C_EncounterTimeline.GetEventState(id) == STATE.Paused or C_EncounterTimeline.IsEventBlocked(id)
    bar:SetAlpha(held and HELD_ALPHA or 1)
    bar.color = Reminders.EventColor(id)
end

local function Fill(bar, entry)
    local info = entry.info
    bar.icon:SetTexture(info.iconFileID)
    stack:Label(bar, entry.label)
    bar.length = math.min(info.duration, S.Get("bossBarSeconds"))
    bar.fill:SetMinMaxValues(0, bar.length)
    for _, role in ipairs(bar.roles) do role:SetShown(S.Get("bossBarRoles")) end
    C_EncounterTimeline.SetEventIconTextures(info.id, Constants.EncounterTimelineIconMasks.EncounterTimelineAllIcons,
        bar.roles)
    Hold(bar, info.id)
    Paint(bar, entry.left)
end

local function FillPreview(bar, sample)
    bar.icon:SetTexture(C_Spell.GetSpellTexture(sample.spellID))
    stack:Label(bar, C_Spell.GetSpellName(sample.spellID))
    bar.length = S.Get("bossBarSeconds")
    bar.fill:SetMinMaxValues(0, bar.length)
    for _, role in ipairs(bar.roles) do role:Hide() end
    bar:SetAlpha(1)
    bar.color = Reminders.AbilityColor(sample.spellID, sample.kind)
    Paint(bar, sample.time)
end

local function Sooner(a, b)
    if a.left == b.left then return a.info.id < b.info.id end
    return a.left < b.left
end

local function Update()
    for i = #entries, 1, -1 do
        local left = C_EncounterTimeline.GetEventTimeRemaining(entries[i].info.id)
        if left then entries[i].left = math.max(0, left) else table.remove(entries, i) end
    end
    table.sort(entries, Sooner)
    local keys, near, changed = stack.keys, {}, false
    for _, entry in ipairs(entries) do
        if entry.left > S.Get("bossBarSeconds") then break end
        if Reminders.Timeline.Resolve(entry) and stack.bars[entry] then
            stack:Drop(entry)
            changed = true
        end
        if not entry.hidden then
            near[#near + 1] = entry
            changed = changed or keys[#near] ~= entry
        end
    end
    if changed or #keys ~= #near then
        for _, key in ipairs(keys) do
            if not tContains(near, key) then stack:Drop(key) end
        end
        stack.keys = near
        stack:Layout()
    end
    for entry, bar in pairs(stack.bars) do Paint(bar, entry.left) end
    watcher:SetShown(#entries > 0)
end

local wait = 0
watcher:SetScript("OnUpdate", function(_, elapsed)
    wait = wait - elapsed
    if wait > 0 then return end
    wait = TICK
    Update()
end)

local function Over(id)
    local state = C_EncounterTimeline.GetEventState(id)
    return state == STATE.Finished or state == STATE.Canceled
end

local function Add(info)
    if not Reminders.IsBossEvent(info) or Over(info.id) then return end
    entries[#entries + 1] = { info = info }
    watcher:Show()
end

local function OnEvent(event, arg1)
    if event == "ENCOUNTER_TIMELINE_EVENT_ADDED" then return Add(arg1) end
    for i, entry in ipairs(entries) do
        if entry.info.id == arg1 then
            if Over(arg1) then
                table.remove(entries, i)
                return Update()
            end
            local bar = stack.bars[entry]
            return bar and Hold(bar, arg1)
        end
    end
end

local function OnLive(live)
    wipe(entries)
    watcher:Hide()
    if not live then return end
    for _, id in ipairs(C_EncounterTimeline.GetEventList()) do Add(C_EncounterTimeline.GetEventInfo(id)) end
end

stack = Reminders.BarStack({
    prefix = "bossBar", label = "Boss Timers", everywhere = true,
    pos = { point = "CENTER", relPoint = "CENTER", x = 420, y = -150 },
    events = { "ENCOUNTER_TIMELINE_EVENT_ADDED", "ENCOUNTER_TIMELINE_EVENT_STATE_CHANGED",
        "ENCOUNTER_TIMELINE_EVENT_BLOCK_STATE_CHANGED", "ENCOUNTER_TIMELINE_EVENT_COLOR_CHANGED" },
    samples = { { spellID = 116, time = 3, kind = "move" }, { spellID = 133, time = 12, kind = "tank" },
        { spellID = 2061, time = 24, kind = "group" } },
    timeWidth = 2.5, Decorate = Decorate, Style = Style,
    Fill = Fill, FillPreview = FillPreview, OnEvent = OnEvent, OnLive = OnLive,
})
