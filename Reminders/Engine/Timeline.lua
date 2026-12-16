-- Timeline.lua: fires reminders from the game's encounter timeline, recognising each bar by its length.
local ns = _G.NaowhSmartReminders

local GetTime = GetTime

local Reminders = ns.Reminders
local S = Reminders.Settings
local Diag = Reminders.Diagnostics

local MATCH = 0.05
local ENCOUNTER = Enum.EncounterTimelineEventSource.Encounter
local STATE = Enum.EncounterTimelineEventState

local Timeline = {}
Reminders.Timeline = Timeline

local encounterID, abilities
local pending, matched = {}, {}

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

local function Binding(sid)
    local bindings = ns.DB().abilityBindings
    local spec = bindings and bindings[tostring(ns.CurrentSpec())]
    local boss = spec and spec[tostring(encounterID)]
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

local function BossOff()
    local off = ns.DB().bossOff
    return off ~= nil and off[tostring(encounterID)] == true
end

-- An ability fires when the player switched it on, or when it is in our data and they left it alone.
function Timeline.Wanted(sid)
    if BossOff() then return false end
    local binding = Binding(sid)
    if not binding then return Listed(sid), nil end
    if binding.enabled ~= true or binding.mode == "custom" then return false, binding end
    return not binding.healerReminder or Reminders.HealerRemindersEnabled(), binding
end

-- The ability's own preset, else the one picked for this boss; nil leaves the spec's active preset.
function Timeline.Preset(binding, enc)
    if binding and binding.preset then return binding.preset end
    local picked = ns.DB().bossPreset
    return picked and picked[tostring(ns.CurrentSpec()) .. ":" .. tostring(enc or encounterID)]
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

function Timeline.InEncounter()
    return encounterID ~= nil
end

function Timeline.Encounter()
    return encounterID
end

local function Schedule(id, entry, delay)
    entry.fireAt = GetTime() + delay
    entry.timer = C_Timer.NewTimer(math.max(0, delay), function()
        pending[id] = nil
        Reminders.Alert.Fire("timeline:" .. entry.sid, entry.preset, entry.external, entry.lead + math.min(0, delay))
    end)
end

local function Drop(id)
    local entry = pending[id]
    if not entry then return end
    if entry.timer then entry.timer:Cancel() end
    pending[id] = nil
end

local function Added(info)
    if not abilities or info.source ~= ENCOUNTER then return end
    if Reminders.BossModSource and Reminders.BossModSource() then return end
    local sid = Timeline.Match(abilities, info.duration)
    if not sid then
        return Diag.Key("timeline", ("%.1fs bar"):format(info.duration), "no ability in our data has this length")
    end
    matched[info.id] = sid
    local wanted, binding = Timeline.Wanted(sid)
    Diag.Key("timeline", sid, wanted and "calls" or binding and "switched off for this boss" or "not on this boss")
    if not wanted then return end
    local lead = binding and binding.leadTime or S.Get("leadTime")
    local entry = { sid = sid, preset = Timeline.Preset(binding), external = binding and binding.external, lead = lead,
        added = GetTime() }
    pending[info.id] = entry
    Schedule(info.id, entry, info.duration - lead)
end

-- Some abilities get a bar for their next cast in the frame one lands, added just before the landed one finishes,
-- and the boss's next rotation reset cancels it after its reminder has fired.
local function Landed(id)
    local sid = matched[id]
    if not sid or Requeues(sid) then return end
    local now = GetTime()
    for other, entry in pairs(pending) do
        if other ~= id and entry.sid == sid and entry.added == now then Drop(other) end
    end
end

local function StateChanged(id)
    local state = C_EncounterTimeline.GetEventState(id)
    if state == STATE.Finished then Landed(id) end
    local entry = pending[id]
    if not entry then return end
    if state == STATE.Paused and entry.timer then
        entry.timer:Cancel()
        entry.timer, entry.left = nil, entry.fireAt - GetTime()
    elseif state == STATE.Active and not entry.timer then
        Schedule(id, entry, entry.left)
    elseif state == STATE.Finished then
        entry.finished = true
    elseif state == STATE.Canceled then
        Drop(id)
    end
end

local function Clear()
    for id in pairs(pending) do Drop(id) end
    encounterID, abilities, matched = nil, nil, {}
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
    elseif pending[arg1] and not pending[arg1].finished then
        Drop(arg1)
    end
end)
