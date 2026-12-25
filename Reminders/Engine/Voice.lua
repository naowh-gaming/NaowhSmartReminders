-- Voice.lua: speaks a callout, from recordings when they have the line, else with the game's text to speech.
-- Naowh's recordings are the sounds NaowhUI_Media registers with SharedMedia; Tools/voicepack/README.md describes
-- the packs anyone can make.
local ns = _G.NaowhSmartReminders

local Reminders = ns.Reminders
local S = Reminders.Settings

local PACK_FIELD = "X-SmartReminders-VoicePack"
local LINE = "Interface\\AddOns\\%s\\Sounds\\%s.ogg"
local NAOWH = "NaowhUI_Media"
local NAOWH_SOUND = "^|cff0091ed(.+) %-Naowh|r$"
local TEXT_NO_PACK = ns.L("None (Text to Speech)")
local TEXT_NAOWH_MISSING = ns.L("Naowh (Needs NaowhUI_Media)")

local packs, naowh

-- "Shield Wall!" is shield_wall. Letters outside ASCII stay as they are.
local function FileName(text)
    return (text:lower():gsub("[^%w\128-\255]+", "_"):gsub("^_", ""):gsub("_$", ""))
end

-- Naowh's sounds are named both "TankHit" and "Stop Cast".
local function Word(text)
    return (FileName(text):gsub("_", ""))
end

local function NaowhSounds()
    if naowh then return naowh end
    naowh = {}
    local names = {}
    ns.UI.AppendSharedMediaSounds({}, names, {})
    for key, name in pairs(names) do
        local word = name:match(NAOWH_SOUND)
        if word then naowh[Word(word)] = key end
    end
    naowh.callforexternal, naowh.dispel = naowh.external, naowh.dispell
    return naowh
end

function Reminders.HasNaowhSounds()
    return next(NaowhSounds()) ~= nil
end

function Reminders.NaowhCall(word)
    return word and NaowhSounds()[Word(word)]
end

-- The call picked for an ability in Data/Sounds.lua.
function Reminders.CallFor(spellID)
    return Reminders.SOUNDS[spellID] or Reminders.SOUNDS[Reminders.DBM_TO_BIGWIGS[spellID]]
end

function Reminders.NaowhPick(spellID)
    return Reminders.NaowhCall(Reminders.CallFor(spellID))
end

function Reminders.VoicePacks()
    if not packs then
        packs = {}
        for i = 1, C_AddOns.GetNumAddOns() do
            local title = C_AddOns.GetAddOnMetadata(i, PACK_FIELD)
            if title and title ~= "" then packs[(C_AddOns.GetAddOnInfo(i))] = title end
        end
    end
    local order = {}
    local values = { [""] = TEXT_NO_PACK, [NAOWH] = Reminders.HasNaowhSounds() and "Naowh" or TEXT_NAOWH_MISSING }
    for folder, title in pairs(packs) do
        values[folder] = title
        order[#order + 1] = folder
    end
    table.sort(order)
    table.insert(order, 1, "")
    table.insert(order, 2, NAOWH)
    return ns.UI.KeepMissing(values, order, S.Get("voicePack"))
end

local function Recording(text)
    local pack = S.Get("voicePack")
    if pack == NAOWH then return ns.UI.SoundPathFor(NaowhSounds()[Word(text)]) end
    local file = FileName(text)
    return pack ~= "" and file ~= "" and LINE:format(pack, file)
end

function Reminders.Speak(text)
    local path = Recording(text)
    if path and PlaySoundFile(path, "Master") then return end
    C_VoiceChat.SpeakText(ns.TTSVoiceID(), text, C_TTSSettings.GetSpeechRate(), S.Get("voiceVol"), true)
end
