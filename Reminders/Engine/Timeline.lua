-- Timeline.lua: fires reminders from the game's encounter timeline, recognising each bar by its length.
local ns = _G.NaowhSmartReminders

local GetTime = GetTime

local Reminders = ns.Reminders
local S = Reminders.Settings
local Diag = Reminders.Diagnostics
local Countdown = Reminders.Countdown
local Tanking = Reminders.Tanking

local MATCH = 0.05
local RECAST = 0.1
local ENCOUNTER = Enum.EncounterTimelineEventSource.Encounter
local STATE = Enum.EncounterTimelineEventState

local Timeline = {}
Reminders.Timeline = Timeline

local encounterID, abilities
local rehearsing, bossModNames = false, false
local pending, bars = {}, {}

-- A bar's spell is secret in combat; its length is not, so the length names the ability.
function Timeline.Match(list, duration)
    local found
    for _, ability in ipairs(list) do
        local length, within = duration, MATCH
        if ability.round then
            local unit = 10 ^ ability.round
            length, within = math.floor(duration * unit + 0.5) / unit, 0.001
        end
        for _, d in ipairs(ability.durations) do
            if math.abs(d - length) <= within then
                if found and found ~= ability.spellID then return nil end
                found = ability.spellID
            end
        end
    end
    return found
end

local function Binding(sid, enc)
    local bindings = ns.DB().abilityBindings
    local spec = bindings and bindings[tostring(ns.CurrentSpec())]
    local boss = spec and spec[tostring(enc or encounterID)]
    return boss and boss[sid]
end

local function Listed(sid)
    for _, ability in ipairs(abilities or {}) do
        if ability.spellID == sid and ability.listed ~= false then return true end
    end
    return false
end

-- Whether our data fires this ability on the boss, in any difficulty, unless the player removed it.
function Timeline.Lists(enc, sid)
    for _, list in pairs(Reminders.TIMELINE[enc] or {}) do
        for _, ability in ipairs(list) do
            if ability.spellID == sid and ability.listed ~= false then return true end
        end
    end
    return false
end

-- Whether our data has a time for this ability on the boss, in any difficulty.
function Timeline.Timed(enc, sid)
    for _, list in pairs(Reminders.TIMELINE[enc] or {}) do
        for _, ability in ipairs(list) do
            if ability.spellID == sid then return true end
        end
    end
    return false
end

local function BossOff(enc)
    local off = ns.DB().bossOff
    return off ~= nil and off[tostring(enc or encounterID)] == true
end

-- An ability fires when the player switched it on, or when it is in our data, for their role, and they left it alone.
-- enc: a boss to ask about out of the fight; nil for the one being fought.
function Timeline.Wanted(sid, enc)
    if BossOff(enc) then return false end
    local binding = Binding(sid, enc)
    if not binding then
        local listed
        if enc then listed = Timeline.Lists(enc, sid) else listed = Listed(sid) end
        return listed and not Reminders.SkipsTank(sid), nil
    end
    if binding.enabled ~= true or binding.mode == "custom" then return false, binding end
    return not binding.healerReminder or Reminders.HealerRemindersEnabled(), binding
end

-- The ability's own preset, else the one picked for this boss; nil leaves the spec's active preset.
function Timeline.Preset(binding, enc)
    if binding and binding.preset then return binding.preset end
    local picked = ns.DB().bossPreset
    return picked and picked[tostring(ns.CurrentSpec()) .. ":" .. tostring(enc or encounterID)]
end

-- source: what the ability was timed by, for the diagnostics. hitIn: seconds until it lands. Returns whether the
-- player got anything from it.
function Timeline.Call(source, sid, binding, hitIn, enc)
    local trigger = source .. ":" .. sid
    local text = binding ~= nil and binding.text ~= nil and S.Get("enabled")
    if text then
        Reminders.RaidDisplay.Ability(binding.text, sid, math.max(hitIn or 0, S.Get("lingerSec")))
    end
    if binding and binding.mode == "sound" then
        return Reminders.Alert.Sound(trigger, binding.sound or S.Get("soundKey")) or text
    end
    if source ~= "test" and Tanking.IsOthers(sid) then
        Diag.Note(trigger .. ": skipped, the other tank has the boss")
        return text
    end
    return Reminders.Alert.Fire(trigger, Timeline.Preset(binding, enc), binding and binding.external, hitIn, nil, nil,
        binding and binding.sound, binding and binding.countdownText or C_Spell.GetSpellName(sid)) or text
end

local function Requeues(sid)
    for _, ability in ipairs(abilities or {}) do
        if ability.spellID == sid and ability.requeue == false then return false end
    end
    return true
end

function Timeline.Abilities()
    return abilities
end

-- Finds which ability an event's timer is for and how the player wants it shown: entry.label is what it reads, which
-- can be secret, and entry.hidden keeps it off. Returns whether either may have changed.
function Timeline.Resolve(entry)
    local info = entry.info
    local bar = bars[info.id]
    local sid = Reminders.Rehearsal.Owns(info) and info.spellID or bar and bar.sid
    if entry.hidden ~= nil and (not sid or sid == entry.sid) then return false end
    local binding = sid and Binding(sid)
    local timer = binding and binding.timer
    entry.sid, entry.label = sid, binding and binding.countdownText or info.spellName
    entry.hidden = timer == "hide" or (timer ~= "show" and sid ~= nil and Reminders.SkipsTank(sid))
    return true
end

function Timeline.InEncounter()
    return encounterID ~= nil and not rehearsing
end

function Timeline.Encounter()
    return encounterID
end

-- The player may have changed the ability or the boss since the bar started.
local function Schedule(id, entry, delay)
    entry.fireAt = GetTime() + delay
    entry.timer = C_Timer.NewTimer(math.max(0, delay), function()
        pending[id] = nil
        local wanted, binding = Timeline.Wanted(entry.sid)
        if not wanted then return Countdown.Stop(id) end
        Timeline.Call("timeline", entry.sid, binding, entry.lead + math.min(0, delay))
    end)
end

local function Drop(id)
    Countdown.Stop(id)
    local entry = pending[id]
    if not entry then return end
    if entry.timer then entry.timer:Cancel() end
    pending[id] = nil
end

-- Many boss modules start bars without saying which ability they are for, so the chosen boss mod only takes over once it
-- has named one this pull.
local function BossModTimes()
    return bossModNames and Reminders.BossModSource() ~= nil
end

function Timeline.BossModNames()
    if bossModNames then return end
    bossModNames = true
    for id in pairs(bars) do Drop(id) end
end

local function Start(id, sid, duration)
    if BossModTimes() then return end
    local wanted, binding = Timeline.Wanted(sid)
    Diag.Key("timeline", sid, wanted and "calls" or binding and "switched off for this boss"
        or Reminders.SkipsTank(sid) and "left to the tanks" or "not on this boss")
    if not wanted then return end
    local lead = binding and binding.leadTime or S.Get("leadTime")
    local entry = { sid = sid, lead = lead }
    pending[id] = entry
    Schedule(id, entry, duration - lead)
    Countdown.Start(id, sid, binding, duration, lead)
end

-- A recast's bar is added as the previous bar's timer runs out, or in the frame that bar lands, just before it
-- finishes. It belongs to that ability whatever its length; many bosses give every recast the same length.
-- Several bars added in one frame are a rotation reset, and each goes by its own length.
local function Recast(now)
    local found
    for _, bar in pairs(bars) do
        if bar.sid and bar.ends and math.abs(bar.ends - now) < RECAST then
            if found and found ~= bar.sid then return nil end
            found = bar.sid
        end
    end
    return found
end

local function Added(info)
    if Reminders.Rehearsal.Owns(info) then return Start(info.id, info.spellID, info.duration) end
    if info.source ~= ENCOUNTER then return end
    Tanking.Sample()
    if not abilities then return end
    local now = GetTime()
    local sid, inherited, reset = Timeline.Match(abilities, info.duration)
    for id, bar in pairs(bars) do
        if bar.added == now then
            reset = true
            if bar.inherited then
                bar.inherited = nil
                local matched = Timeline.Match(abilities, bar.duration)
                if matched ~= bar.sid then
                    Drop(id)
                    bar.sid = matched
                    if matched then Start(id, matched, bar.duration) end
                end
            end
        end
    end
    if not reset then
        inherited = Recast(now)
        sid = inherited or sid
    end
    bars[info.id] = { sid = sid, inherited = inherited ~= nil, added = now, ends = now + info.duration,
        duration = info.duration }
    if not sid then
        if BossModTimes() then return end
        return Diag.Key("timeline", ("%.1fs bar"):format(info.duration), "no ability in our data has this length")
    end
    Start(info.id, sid, info.duration)
end

-- A requeue = false ability's recast bar is cancelled by the boss's next rotation reset after its reminder has fired.
local function Landed(id)
    local bar = bars[id]
    if not (bar and bar.sid) then return end
    local now, requeues = GetTime(), Requeues(bar.sid)
    local added = {}
    for other, recast in pairs(bars) do
        if other ~= id and recast.added == now then added[#added + 1] = other end
    end
    for _, other in ipairs(added) do
        local recast = bars[other]
        if (#added == 1 and recast.sid ~= bar.sid) or (recast.sid == bar.sid and not requeues) then
            Drop(other)
            recast.sid = bar.sid
            if requeues then Start(other, bar.sid, recast.duration) end
        end
    end
end

local function StateChanged(id)
    local state = C_EncounterTimeline.GetEventState(id)
    local bar = bars[id]
    if bar then
        if state == STATE.Paused and bar.ends then
            bar.left, bar.ends = bar.ends - GetTime(), nil
        elseif state == STATE.Active and bar.left then
            bar.ends, bar.left = GetTime() + bar.left, nil
        elseif state == STATE.Finished or state == STATE.Canceled then
            bar.ends = nil
        end
    end
    if state == STATE.Paused then
        Countdown.Pause(id)
    elseif state == STATE.Active then
        Countdown.Resume(id)
    elseif state == STATE.Finished then
        Countdown.Stop(id)
        Landed(id)
    elseif state == STATE.Canceled then
        Drop(id)
    end
    local entry = pending[id]
    if not entry then return end
    if state == STATE.Paused and entry.timer then
        entry.timer:Cancel()
        entry.timer, entry.left = nil, entry.fireAt - GetTime()
    elseif state == STATE.Active and not entry.timer then
        Schedule(id, entry, entry.left)
    elseif state == STATE.Finished then
        entry.finished = true
    end
end

local function Clear()
    for id in pairs(pending) do Drop(id) end
    encounterID, abilities, bars, rehearsing, bossModNames = nil, nil, {}, false, false
    Tanking.Reset()
end

-- Stands in for the boss while it is rehearsed; nil ends it.
function Timeline.Rehearse(enc, list)
    Clear()
    encounterID, abilities, rehearsing = enc, list, enc ~= nil
    Diag.Pull(enc)
end

local watch = CreateFrame("Frame")
watch:RegisterEvent("ENCOUNTER_START")
watch:RegisterEvent("ENCOUNTER_END")
watch:RegisterEvent("ENCOUNTER_TIMELINE_EVENT_ADDED")
watch:RegisterEvent("ENCOUNTER_TIMELINE_EVENT_STATE_CHANGED")
watch:RegisterEvent("ENCOUNTER_TIMELINE_EVENT_REMOVED")
watch:SetScript("OnEvent", function(_, event, arg1, _, difficultyID)
    if event == "ENCOUNTER_START" then
        Clear()
        local boss = Reminders.TIMELINE[arg1]
        encounterID, abilities = arg1, boss and (boss[difficultyID] or boss[0])
    elseif event == "ENCOUNTER_END" then
        Clear()
    elseif event == "ENCOUNTER_TIMELINE_EVENT_ADDED" then
        Added(arg1)
    elseif event == "ENCOUNTER_TIMELINE_EVENT_STATE_CHANGED" then
        StateChanged(arg1)
    else
        if bars[arg1] then bars[arg1].ends = nil end
        if not (pending[arg1] and pending[arg1].finished) then Drop(arg1) end
    end
end)
