-- TankSounds.lua: the Alert Sound registered with the game against every tank hit in its encounter data.
local ns = _G.NaowhSmartReminders

local UI = ns.UI
local Reminders = ns.Reminders
local S = Reminders.Settings

local CHUNK = 100
local TEXT_NOT_A_FILE = ns.L("tank hit sounds need a sound file; built-in game sounds cannot be used for them.")

local registered = {}
local generation = 0
local encounterID

local function Clear()
    generation = generation + 1
    local trigger = Enum.EncounterEventSoundTrigger.OnTimelineEventHighlight
    for id in pairs(registered) do
        C_EncounterEvents.SetEventSound(id, trigger, nil)
        registered[id] = nil
    end
end

local function HealerOnly(sid)
    if Reminders.HealerRemindersEnabled() or not encounterID then return false end
    local bindings = ns.DB().abilityBindings
    local spec = bindings and bindings[tostring(ns.CurrentSpec())]
    local boss = spec and spec[tostring(encounterID)]
    return boss ~= nil and boss[sid] ~= nil and boss[sid].healerReminder == true
end

-- The game plays a registered sound when its event highlights on the timeline, at most once per encounter.
-- Tank hits are the events carrying its TankRole bit, plus our list of the ones it leaves unflagged.
local function Register(changed)
    Clear()
    if not (S.Get("enabled") and S.Get("tankHitSound")) or Reminders.BossModSource() then return end
    local file = UI.SoundPathFor(S.Get("soundKey"))
    if type(file) ~= "string" then
        if changed and file ~= nil then ns.Print(TEXT_NOT_A_FILE) end
        return
    end
    local ids = C_EncounterEvents.GetEventList()
    local trigger = Enum.EncounterEventSoundTrigger.OnTimelineEventHighlight
    local mask = Enum.EncounterEventIconmask.TankRole
    local sound = { file = file, volume = 1 }
    local i, mine = 1, generation
    local function Step()
        if mine ~= generation then return end
        for n = i, math.min(i + CHUNK - 1, #ids) do
            local info = C_EncounterEvents.GetEventInfo(ids[n])
            if info and (bit.band(info.icons, mask) ~= 0 or Reminders.TANK_HITS[info.spellID])
                and not HealerOnly(info.spellID) then
                C_EncounterEvents.SetEventSound(ids[n], trigger, sound)
                registered[ids[n]] = true
            end
        end
        i = i + CHUNK
        if i <= #ids then C_Timer.After(0, Step) end
    end
    Step()
end

local WATCHED = { enabled = true, tankHitSound = true, soundKey = true, bossSource = true }
S.OnChange(function(key)
    if WATCHED[key] then Register(true) end
end)
ns.OnApply(function() Register() end)
hooksecurefunc(Reminders, "SetHealerRemindersEnabled", function() Register() end)

local watch = CreateFrame("Frame")
watch:RegisterEvent("PLAYER_LOGIN")
watch:RegisterEvent("ENCOUNTER_START")
watch:RegisterEvent("ENCOUNTER_END")
watch:SetScript("OnEvent", function(_, event, enc)
    if event == "PLAYER_LOGIN" then return Register() end
    encounterID = event == "ENCOUNTER_START" and enc or nil
    -- Which abilities a healer opt-out silences depends on the boss.
    if not Reminders.HealerRemindersEnabled() then Register() end
end)
