-- Voice.lua: speaks a callout, from a voice pack addon when it has the line, else with the game's text to speech.
-- Tools/voicepack/README.md describes a pack.
local ns = _G.NaowhSmartReminders

local Reminders = ns.Reminders
local S = Reminders.Settings

local PACK_FIELD = "X-SmartReminders-VoicePack"
local LINE = "Interface\\AddOns\\%s\\Sounds\\%s.ogg"
local TEXT_NO_PACK = ns.L("None (Text to Speech)")

local packs

function Reminders.VoicePacks()
    if not packs then
        packs = {}
        for i = 1, C_AddOns.GetNumAddOns() do
            local title = C_AddOns.GetAddOnMetadata(i, PACK_FIELD)
            if title and title ~= "" then packs[(C_AddOns.GetAddOnInfo(i))] = title end
        end
    end
    local values, order = { [""] = TEXT_NO_PACK }, {}
    for folder, title in pairs(packs) do
        values[folder] = title
        order[#order + 1] = folder
    end
    table.sort(order)
    table.insert(order, 1, "")
    return ns.UI.KeepMissing(values, order, S.Get("voicePack"))
end

-- "Shield Wall!" is shield_wall. Letters outside ASCII stay as they are.
local function FileName(text)
    return (text:lower():gsub("[^%w\128-\255]+", "_"):gsub("^_", ""):gsub("_$", ""))
end

function Reminders.Speak(text)
    local pack, file = S.Get("voicePack"), FileName(text)
    if pack ~= "" and file ~= "" and PlaySoundFile(LINE:format(pack, file), "Master") then return end
    C_VoiceChat.SpeakText(ns.TTSVoiceID(), text, C_TTSSettings.GetSpeechRate(), S.Get("voiceVol"), true)
end
