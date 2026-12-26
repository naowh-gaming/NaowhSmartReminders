-- Rehearsal.lua: plays a boss's abilities out of combat on the timings in our data. They are the game's own practice
-- events, so the timers, colors, countdowns and callouts treat them as they would a pull's.
local ns = _G.NaowhSmartReminders

local Reminders = ns.Reminders
local Timeline = Reminders.Timeline
local Raid = Reminders.Raid

local SOURCE = Enum.EncounterTimelineEventSource
local DIFFICULTIES = { 8, 23, 16, 15, 14, 17, 0 }
local SAME = 1
-- A longest timer shorter than this is an ability's first cast, not how often it comes back.
local REPEAT = 15
-- How much of a fight is laid out when we have no recording of it.
local GUESSED_LENGTH = 200
local UNKNOWN_ICON = 134400
local TEXT_STARTED = ns.L("rehearsing |cff0091ed%s|r. It goes on until you stop it here or with /nsr stop, "
    .. "or enter combat.")
local TEXT_STOPPED = ns.L("the rehearsal is over.")
local TEXT_IN_COMBAT = ns.L("leave combat to rehearse a boss.")

local Rehearsal = {}
Reminders.Rehearsal = Rehearsal

local boss, startedAt
-- How many seconds of the fight go by in one.
local speed = 1
local adding = false
-- Timeline event IDs, and each ability's timer to its next cast.
local events, timers = {}, {}

local function Data(enc)
    local lists = Reminders.TIMELINE[enc] or {}
    for _, difficulty in ipairs(DIFFICULTIES) do
        if lists[difficulty] then return lists[difficulty] end
    end
end

function Rehearsal.Has(enc) return Data(enc) ~= nil end

function Rehearsal.Boss() return boss end

function Rehearsal.Speed() return speed end

-- For the next start.
function Rehearsal.SetSpeed(n) speed = n end

-- The game may announce an event before AddScriptEvent has returned its ID.
function Rehearsal.Owns(info)
    return info.source == SOURCE.Script and (adding or events[info.id] == true)
end

function Reminders.IsBossEvent(info)
    return info.source == SOURCE.Encounter or Rehearsal.Owns(info)
end

-- When an ability's cast number i lands, in seconds from the pull. A recording starts over once it has run out.
local function CastAt(ability, i)
    local times = ability.times
    local n = #times
    if i <= n then return times[i] or 0 end
    if ability.loop then return times[(i - 1) % n + 1] + math.floor((i - 1) / n) * ability.loop end
    return times[n] + (i - n) * math.max(ability.longest, REPEAT)
end

-- Abilities we recorded come at the times they were cast. Without a recording an ability's shortest timer comes first,
-- then the longer ones, and its longest repeats.
local function Abilities(enc, list)
    local out, bySpell = {}, {}
    for _, entry in ipairs(list) do
        local ability = bySpell[entry.spellID]
        if not ability then
            ability = { spellID = entry.spellID, lengths = {}, step = 0 }
            bySpell[entry.spellID], out[#out + 1] = ability, ability
        end
        tAppendAll(ability.lengths, entry.durations)
    end
    for _, ability in ipairs(out) do
        table.sort(ability.lengths)
        for i = #ability.lengths, 2, -1 do
            if ability.lengths[i] - ability.lengths[i - 1] < SAME then table.remove(ability.lengths, i) end
        end
        ability.longest = ability.lengths[#ability.lengths]
    end
    local recorded = Reminders.CASTS[enc]
    for i = #out, 1, -1 do
        local ability = out[i]
        if recorded then
            ability.times, ability.loop = recorded[ability.spellID], recorded.length
            if not ability.times then table.remove(out, i) end
        else
            local at = 0
            ability.times = {}
            for n, length in ipairs(ability.lengths) do
                at = at + length
                ability.times[n] = at
            end
        end
    end
    return out
end

function Rehearsal.Recorded(enc) return Reminders.CASTS[enc] ~= nil end

-- How many seconds of the fight Casts lays out.
function Rehearsal.Length(enc)
    local recorded = Reminders.CASTS[enc]
    return recorded and recorded.length or GUESSED_LENGTH
end

-- When each of a boss's abilities lands: { { spellID = n, times = { seconds from the pull, ... } }, ... }, or nil when
-- we have no timings for it. A rehearsal plays the same ones.
function Rehearsal.Casts(enc)
    local list = Data(enc)
    if not list then return nil end
    local out, length = {}, Rehearsal.Length(enc)
    for _, ability in ipairs(Abilities(enc, list)) do
        local times, i = {}, 1
        while CastAt(ability, i) <= length do
            times[i] = CastAt(ability, i)
            i = i + 1
        end
        out[#out + 1] = { spellID = ability.spellID, times = times }
    end
    return out
end

-- Where a running rehearsal is on that layout; nil once it has passed the end of a guessed one.
function Rehearsal.Elapsed()
    if not boss then return nil end
    local elapsed, length = (GetTime() - startedAt) * speed, Rehearsal.Length(boss)
    if Reminders.CASTS[boss] then return elapsed % length end
    return elapsed <= length and elapsed or nil
end

local function AddIcons(abilities)
    local bySpell = {}
    for _, ability in ipairs(abilities) do bySpell[ability.spellID] = ability end
    for _, id in ipairs(C_EncounterEvents.GetEventList()) do
        local info = C_EncounterEvents.GetEventInfo(id)
        local ability = info and bySpell[info.spellID]
        if ability then ability.icons = info.icons end
    end
end

local Cast

local function Add(ability, lands)
    local length = lands - GetTime()
    adding = true
    local id = C_EncounterTimeline.AddScriptEvent({ spellID = ability.spellID, duration = length,
        iconFileID = C_Spell.GetSpellTexture(ability.spellID) or UNKNOWN_ICON, icons = ability.icons })
    adding = false
    events[id] = true
    timers[ability] = C_Timer.NewTimer(length, function()
        events[id] = nil
        Cast(ability)
    end)
end

-- Its timer shows for no longer than the game ever shows it. A loading screen can hold a timer back past later casts.
function Cast(ability)
    local lands
    repeat
        ability.step = ability.step + 1
        lands = startedAt + CastAt(ability, ability.step) / speed
    until lands > GetTime()
    local wait = lands - ability.longest / speed - GetTime()
    if wait <= 0 then return Add(ability, lands) end
    timers[ability] = C_Timer.NewTimer(wait, function() Add(ability, lands) end)
end

local watch = CreateFrame("Frame")

local function Halt()
    boss, startedAt = nil, nil
    watch:UnregisterAllEvents()
    for _, timer in pairs(timers) do timer:Cancel() end
    wipe(timers)
    for id in pairs(events) do C_EncounterTimeline.CancelScriptEvent(id) end
    wipe(events)
    ns.UI:RefreshPage(true)
    ns.Print(TEXT_STOPPED)
end

function Rehearsal.Stop()
    if not boss then return end
    Halt()
    Timeline.Rehearse(nil)
    Raid.Pull(nil)
end

function Rehearsal.Start(enc, name)
    Rehearsal.Stop()
    if InCombatLockdown() or Timeline.InEncounter() then return ns.Print(TEXT_IN_COMBAT) end
    local list = Data(enc)
    boss, startedAt = enc, GetTime()
    watch:RegisterEvent("PLAYER_REGEN_DISABLED")
    watch:RegisterEvent("ENCOUNTER_START")
    Timeline.Rehearse(enc, list)
    Raid.Pull(enc, speed)
    local abilities = Abilities(enc, list)
    AddIcons(abilities)
    for _, ability in ipairs(abilities) do Cast(ability) end
    ns.Print(TEXT_STARTED:format(name))
end

-- A real pull resets the timeline and raid reminders itself, in no set order with this.
watch:SetScript("OnEvent", function(_, event)
    if event == "ENCOUNTER_START" then Halt() else Rehearsal.Stop() end
end)
