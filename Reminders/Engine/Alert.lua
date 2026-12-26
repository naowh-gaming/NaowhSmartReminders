-- Alert.lua: firing a reminder: the gates, the pick, and what the player sees and hears.
local ns = _G.NaowhSmartReminders

local GetTime = GetTime

local UI = ns.UI
local S = ns.Reminders.Settings
local Pick = ns.Reminders.Pick
local Callout = ns.Reminders.Callout
local Diag = ns.Reminders.Diagnostics

local EXTERNAL = 0
local REPEAT_SAME_TRIGGER, REPEAT_OTHER_TRIGGER = 12, 3
local CHAT_GAP = 3
local BOSSES = { "boss1", "boss2", "boss3", "boss4", "boss5" }
local TEXT_EXTERNAL_CHAT = "EXTERNAL!"
local TEXT_AND = ns.L(" and ")

local Alert = {}
ns.Reminders.Alert = Alert

local shown
local spoken = { at = 0 }
local chatAt = 0

local function CalloutText(sid)
    local callouts = ns.DB().callouts
    return callouts and callouts[sid] or C_Spell.GetSpellName(sid)
end

local function Muted(sid)
    local off = ns.DB().audioOff
    return off and off[tostring(sid)] == true
end

-- heard: whose own sound to play, nil when nothing is to be heard.
local function Announce(trigger, sid, heard, text, speak)
    local now = GetTime()
    local gap = trigger == spoken.trigger and REPEAT_SAME_TRIGGER or REPEAT_OTHER_TRIGGER
    if sid == spoken.sid and now - spoken.at < gap then return end
    spoken.trigger, spoken.sid, spoken.at = trigger, sid, now
    if not heard then return end
    local sounds = ns.DB().sounds
    local own = sounds and sounds[tostring(heard)]
    if own and own ~= "none" then
        UI.PlaySoundKey(own)
    elseif S.Get("voiceOn") or speak then
        ns.Reminders.Speak(text)
    end
end

-- The callout names every member; the voice leaves out members whose audio is off. The third return is the first member
-- to be heard.
local function Lines(members)
    local shownNames, spokenNames, heard = {}, {}, nil
    for _, sid in ipairs(members) do
        local text = CalloutText(sid)
        shownNames[#shownNames + 1] = text
        if not Muted(sid) then
            spokenNames[#spokenNames + 1] = text
            heard = heard or sid
        end
    end
    return table.concat(shownNames, TEXT_AND), table.concat(spokenNames, TEXT_AND), heard
end

-- Group channels only: SAY would carry the call to strangers in the open world.
local function ExternalChat()
    local now = GetTime()
    if now - chatAt < CHAT_GAP or C_ChatInfo.InChatMessagingLockdown() then return end
    local channel = (IsInGroup(LE_PARTY_CATEGORY_INSTANCE) and "INSTANCE_CHAT") or (IsInRaid() and "RAID")
        or (IsInGroup() and "PARTY")
    if not channel then return end
    chatAt = now
    C_ChatInfo.SendChatMessage(TEXT_EXTERNAL_CHAT, channel)
end

-- external: true or false from the ability's own setting, nil to follow the profile's fallback switch.
-- hitIn: seconds until the hit lands, for the countdown. linger: seconds on screen, nil for the setting.
-- speak: say the pick even with the voice switched off. sound: the ability's own, which names the mechanic. It plays
-- whatever your defensives are doing, in place of the Alert Sound and the voice. ability: the name of what it is for.
function Alert.Fire(trigger, presetKey, external, hitIn, linger, speak, sound, ability)
    if not S.Get("enabled") then return false end
    if sound then UI.PlaySoundKey(sound) end
    local list, together = Pick.List(ns.CurrentSpec(), presetKey)
    if S.Get("coveredSkip") and Pick.Covered(list) then
        Diag.Note(trigger .. ": skipped, a defensive is already up or was just used")
        return false
    end
    if S.Get("soundOn") and not sound then UI.PlaySoundKey(S.Get("soundKey")) end
    local sid = Pick.Choose(list)
    if sid then
        local members = Pick.Members(list, together, sid)
        local textures = {}
        for i, member in ipairs(members) do textures[i] = Pick.Texture(member) end
        local text, said, heard = Lines(members)
        shown = members
        Callout.Show(textures, text, ability, hitIn, linger)
        if S.Get("cdmGlow") then Callout.Glow(members) end
        if speak or not sound then Announce(trigger, sid, heard, said, speak) end
        Diag.Note(trigger .. ": called " .. text)
        return true
    end
    if external == nil then external = S.Get("fallbackOn") end
    if not external then
        Diag.Note(trigger .. ": nothing ready, and no external call")
        return false
    end
    local line = S.Get("voiceNone")
    shown = nil
    Callout.Show({}, line, ability, hitIn, linger)
    if speak or not sound then Announce(trigger, EXTERNAL, EXTERNAL, line, speak) end
    if S.Get("externalChat") and not trigger:find("^test") and not ns.Reminders.Rehearsal.Boss() then
        ExternalChat()
    end
    Diag.Note(trigger .. ": called for an external")
    return true
end

-- For a sound only ability: no defensive is picked and nothing is shown.
function Alert.Sound(trigger, sound)
    if not S.Get("enabled") then return false end
    UI.PlaySoundKey(sound)
    Diag.Note(trigger .. ": played its sound only")
    return UI.SoundPathFor(sound) ~= nil
end

local bosses = CreateFrame("Frame")
bosses:SetScript("OnEvent", function(_, _, unit) Callout.ShowTarget(unit) end)

local function WatchBosses()
    if S.Get("enabled") and S.Get("castTargetBoss") then
        bosses:RegisterUnitEvent("UNIT_SPELLCAST_START", unpack(BOSSES))
    else
        bosses:UnregisterAllEvents()
    end
end
S.OnChange(function(key) if key == "enabled" or key == "castTargetBoss" then WatchBosses() end end)
ns.OnApply(WatchBosses)

local watch = CreateFrame("Frame")
watch:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
watch:SetScript("OnEvent", function(_, _, _, _, castID)
    if not (shown and S.Get("hideOnCast")) then return end
    for _, sid in ipairs(shown) do
        if Pick.Matches(sid, castID) then
            shown = nil
            return Callout.Hide()
        end
    end
end)
