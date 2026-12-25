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
local UNKNOWN_ICON = 134400
local TEXT_STARTED = ns.L("rehearsing |cff0091ed%s|r. It goes on until you stop it here or with /nsr stop, "
    .. "or enter combat.")
local TEXT_STOPPED = ns.L("the rehearsal is over.")
local TEXT_IN_COMBAT = ns.L("leave combat to rehearse a boss.")

local Rehearsal = {}
Reminders.Rehearsal = Rehearsal

local boss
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

-- The game may announce an event before AddScriptEvent has returned its ID.
function Rehearsal.Owns(info)
    return info.source == SOURCE.Script and (adding or events[info.id] == true)
end

function Reminders.IsBossEvent(info)
    return info.source == SOURCE.Encounter or Rehearsal.Owns(info)
end

-- An ability's shortest timer comes first, then the longer ones, and its longest repeats.
local function Abilities(list)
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
    end
    for _, id in ipairs(C_EncounterEvents.GetEventList()) do
        local info = C_EncounterEvents.GetEventInfo(id)
        local ability = info and bySpell[info.spellID]
        if ability then ability.icons = info.icons end
    end
    return out
end

local function Cast(ability)
    ability.step = math.min(ability.step + 1, #ability.lengths)
    local length = ability.lengths[ability.step]
    adding = true
    local id = C_EncounterTimeline.AddScriptEvent({ spellID = ability.spellID, duration = length,
        iconFileID = C_Spell.GetSpellTexture(ability.spellID) or UNKNOWN_ICON, icons = ability.icons })
    adding = false
    events[id] = true
    local gap = ability.step == #ability.lengths and math.max(length, REPEAT) or length
    timers[ability] = C_Timer.NewTimer(gap, function()
        events[id] = nil
        Cast(ability)
    end)
end

local watch = CreateFrame("Frame")

local function Halt()
    boss = nil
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
    boss = enc
    watch:RegisterEvent("PLAYER_REGEN_DISABLED")
    watch:RegisterEvent("ENCOUNTER_START")
    Timeline.Rehearse(enc, list)
    Raid.Pull(enc)
    for _, ability in ipairs(Abilities(list)) do Cast(ability) end
    ns.Print(TEXT_STARTED:format(name))
end

-- A real pull resets the timeline and raid reminders itself, in no set order with this.
watch:SetScript("OnEvent", function(_, event)
    if event == "ENCOUNTER_START" then Halt() else Rehearsal.Stop() end
end)
