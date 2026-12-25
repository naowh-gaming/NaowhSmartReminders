-- BossMods.lua: fires reminders from BigWigs' or DBM's public message and bar callbacks, when one is the chosen boss timer source.
local ns = _G.NaowhSmartReminders

local Reminders = ns.Reminders
local S = Reminders.Settings
local Timeline = Reminders.Timeline
local Raid = Reminders.Raid
local Diag = Reminders.Diagnostics
local Countdown = Reminders.Countdown

local MOD_GLOBAL = { bigwigs = "BigWigsLoader", dbm = "DBM" }

local pending, armed, paused = {}, {}, {}

function Reminders.BossModSource()
    local source = S.Get("bossSource")
    local global = MOD_GLOBAL[source]
    if global and _G[global] then return source end
end

local function Secret(...)
    for i = 1, select("#", ...) do
        if issecretvalue((select(i, ...))) then return true end
    end
    return false
end

local function Cancel(identity)
    if pending[identity] then
        pending[identity]:Cancel()
        pending[identity] = nil
    end
    armed[identity], paused[identity] = nil, nil
end

local function CancelAll()
    for identity in pairs(pending) do Cancel(identity) end
    wipe(paused)
    Countdown.StopAll()
end

local function Arm(identity, delay, fire)
    armed[identity] = { GetTime() + delay, fire }
    pending[identity] = C_Timer.NewTimer(delay, function()
        pending[identity], armed[identity] = nil, nil
        fire()
    end)
end

local function Stop(identity)
    Cancel(identity)
    Countdown.Stop(identity)
end

local function Pause(identity)
    Countdown.Pause(identity)
    local at = armed[identity]
    if not at then return end
    Cancel(identity)
    paused[identity] = { at[1] - GetTime(), at[2] }
end

local function Resume(identity)
    Countdown.Resume(identity)
    local held = paused[identity]
    if not held then return end
    paused[identity] = nil
    Arm(identity, math.max(0, held[1]), held[2])
end

-- Boss mods can start a pull's first bars a frame before ENCOUNTER_START names the boss.
local function Start(identity, sid, duration, retried)
    if not Timeline.InEncounter() then
        if not retried then C_Timer.After(0, function() Start(identity, sid, duration, true) end) end
        return
    end
    local wanted, binding = Timeline.Wanted(sid)
    -- A binding made from the BigWigs list is under BigWigs' ID; one from the journal list may be under DBM's.
    local bigwigs = Reminders.DBM_TO_BIGWIGS[sid]
    if not wanted and not binding and bigwigs then
        sid = bigwigs
        wanted, binding = Timeline.Wanted(sid)
    end
    Diag.Key(duration and "bar" or "message", sid,
        wanted and "calls" or binding and "switched off for this boss"
        or Reminders.SkipsTank(sid) and "left to the tanks" or "not on this boss")
    if not wanted then return end
    Cancel(identity)
    if not duration then return Timeline.Call("bossmod", sid, binding) end
    local lead = binding and binding.leadTime or S.Get("leadTime")
    Arm(identity, math.max(0, duration - lead), function()
        Timeline.Call("bossmod", sid, binding, math.min(lead, duration))
    end)
    Countdown.Start(identity, sid, binding, duration, lead)
end

-- Custom reminders listen to either boss mod; the ability callouts only to the chosen source.
local function Message(mod, key, retried)
    if not Timeline.InEncounter() then
        if not retried then C_Timer.After(0, function() Message(mod, key, true) end) end
        return
    end
    if Reminders.Custom.Message(mod, key) then return Diag.Key("message", key, "custom reminder") end
    if Reminders.BossModSource() ~= mod then return end
    Start("message", key)
end

local function OnBigWigs(event, ...)
    if event == "BigWigs_Message" then
        local _, key = ...
        if key == nil or Secret(key) then return end
        Message("bigwigs", key)
        if Reminders.BossModSource() == "bigwigs" then Raid.Message(key) end
        return
    end
    local source = Reminders.BossModSource() == "bigwigs"
    if event == "BigWigs_Timer" then
        local _, key, duration, _, text = ...
        if key == nil or Secret(key, duration, text) then return end
        Reminders.Custom.Bar("bigwigs", key, duration, text, text)
        if not source then return end
        Start(text, key, duration)
        Raid.Bar(key, duration, text)
    elseif event == "BigWigs_StopBar" or event == "BigWigs_PauseBar" or event == "BigWigs_ResumeBar" then
        local _, text = ...
        -- BigWigs' fallback bars for timeline events it has no option for stop and pause by event ID, with no text.
        if text == nil or Secret(text) then return end
        if event == "BigWigs_PauseBar" then
            Reminders.Custom.Pause("bigwigs", text)
            if not source then return end
            Pause(text)
            Raid.Pause(text)
        elseif event == "BigWigs_ResumeBar" then
            Reminders.Custom.Resume("bigwigs", text)
            if not source then return end
            Resume(text)
            Raid.Resume(text)
        else
            Reminders.Custom.Stop("bigwigs", text)
            if not source then return end
            Stop(text)
            Raid.Stop(text)
        end
    elseif event == "BigWigs_SetStage" then
        local _, stage = ...
        if source and type(stage) == "number" and not Secret(stage) then Raid.Stage(stage) end
    else
        Reminders.Custom.Stop("bigwigs")
        if not source then return end
        CancelAll()
        Raid.StopAll()
    end
end

local function OnDBM(event, ...)
    if event == "DBM_Announce" then
        local spellID = select(4, ...)
        if spellID ~= nil and not Secret(spellID) then Message("dbm", spellID) end
        return
    end
    local source = Reminders.BossModSource() == "dbm"
    if event == "DBM_TimerBegin" then
        local id, text, duration, _, _, spellID = ...
        if spellID == nil or Secret(id, text, duration, spellID) then return end
        Reminders.Custom.Bar("dbm", spellID, duration, id, text)
        if source then Start(id, spellID, duration) end
    elseif event == "DBM_SetStage" then
        local _, _, stage = ...
        if source and type(stage) == "number" and not Secret(stage) then Raid.Stage(stage) end
    elseif not Secret(...) then
        local id = ...
        if event == "DBM_TimerPause" then
            Reminders.Custom.Pause("dbm", id)
            if source then Pause(id) end
        elseif event == "DBM_TimerResume" then
            Reminders.Custom.Resume("dbm", id)
            if source then Resume(id) end
        else
            Reminders.Custom.Stop("dbm", id)
            if source then Stop(id) end
        end
    end
end

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:RegisterEvent("ENCOUNTER_END")
boot:SetScript("OnEvent", function(self, event)
    if event == "ENCOUNTER_END" then return CancelAll() end
    self:UnregisterEvent("PLAYER_LOGIN")
    local loader = _G.BigWigsLoader
    if loader then
        for _, message in ipairs({ "BigWigs_Message", "BigWigs_Timer", "BigWigs_StopBar", "BigWigs_PauseBar",
            "BigWigs_ResumeBar", "BigWigs_StopBars", "BigWigs_OnBossDisable", "BigWigs_SetStage" }) do
            loader.RegisterMessage(Reminders, message, OnBigWigs)
        end
    end
    local dbm = _G.DBM
    if dbm then
        for _, callback in ipairs({ "DBM_Announce", "DBM_TimerBegin", "DBM_TimerStop", "DBM_TimerPause",
            "DBM_TimerResume", "DBM_SetStage" }) do
            dbm:RegisterCallback(callback, OnDBM)
        end
    end
end)
