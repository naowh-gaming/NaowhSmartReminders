-- BossMods.lua: fires reminders from BigWigs' or DBM's public message and bar callbacks, when one is the chosen boss timer source.
local ns = _G.NaowhSmartReminders

local Reminders = ns.Reminders
local S = Reminders.Settings
local Timeline = Reminders.Timeline
local Raid = Reminders.Raid
local Diag = Reminders.Diagnostics
local Countdown = Reminders.Countdown
local Tanking = Reminders.Tanking

local MOD_GLOBAL = { bigwigs = "BigWigsLoader", dbm = "DBM" }
-- A bar and a message, or two bars, this close to each other are about one cast.
local SAME_CAST = 2
local REPEAT_MIN = 4
local UPTIME_WITHIN = 1.5
-- BigWigs bars and messages about what a cast leaves behind, sent under the cast's own key: the label they carry.
local UPTIME_LABEL = { [474197] = 3 } -- Xathuux the Annihilator: Demonic Rage

-- armed[identity] = { at, sid, fire, estimate, stopped }. estimate: a guess at the next cast, not an exact length.
-- called[sid] is when an ability last called, estimated[key] when BigWigs' latest estimate for it runs out.
local pending, armed, paused, called, estimated = {}, {}, {}, {}, {}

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
    wipe(called)
    wipe(estimated)
    Countdown.StopAll()
end

local function Arm(identity, delay, call)
    armed[identity], call.at = call, GetTime() + delay
    pending[identity] = C_Timer.NewTimer(delay, function()
        pending[identity], armed[identity] = nil, nil
        call.fire()
    end)
end

local function Stop(identity)
    Cancel(identity)
    Countdown.Stop(identity)
end

local function Pause(identity)
    Countdown.Pause(identity)
    local call = armed[identity]
    if not call then return end
    Cancel(identity)
    paused[identity] = { call.at - GetTime(), call }
end

local function Resume(identity)
    Countdown.Resume(identity)
    local held = paused[identity]
    if not held then return end
    paused[identity] = nil
    Arm(identity, math.max(0, held[1]), held[2])
end

local function Call(sid, binding, hitIn)
    called[sid] = GetTime()
    Timeline.Call("bossmod", sid, binding, hitIn)
end

-- A message is the cast itself, so it stays quiet when the cast's bar has called, and takes over from a bar that has yet
-- to. A bar whose warning comes after the hit still calls for it.
local function Landed(sid, binding, lead)
    local now = GetTime()
    if called[sid] and now - called[sid] < math.max(lead + 1, REPEAT_MIN) then return end
    for identity, call in pairs(armed) do
        if call.sid == sid then
            if lead < 0 then return end
            if call.stopped or call.at <= now + lead + SAME_CAST then Cancel(identity) end
        end
    end
    Call(sid, binding)
end

-- Boss mods can start a pull's first bars a frame before ENCOUNTER_START names the boss.
local function Start(identity, sid, duration, estimate, retried)
    if not Timeline.InEncounter() then
        if not retried then C_Timer.After(0, function() Start(identity, sid, duration, estimate, true) end) end
        return
    end
    Tanking.Sample()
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
    local lead = binding and binding.leadTime or S.Get("leadTime")
    if not duration then return Landed(sid, binding, lead) end
    Cancel(identity)
    local delay = math.max(0, duration - lead)
    for other, call in pairs(armed) do
        if call.sid == sid and call.stopped and call.at >= GetTime() + delay - SAME_CAST then Cancel(other) end
    end
    Arm(identity, delay, { sid = sid, estimate = estimate, fire = function()
        Call(sid, binding, math.min(lead, duration))
    end })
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

local function Label(module, key, slot)
    -- GetRename raises an error for a label the installed BigWigs does not have.
    local ok, label = pcall(module.GetRename, module, key, slot)
    return ok and label or nil
end

local function NamesUptime(module, key, text)
    local slot = UPTIME_LABEL[key]
    if not slot or Secret(text) then return false end
    local label = Label(module, key, slot)
    return label ~= nil and label == text and label ~= Label(module, key, 1)
end

-- An exact bar that starts while, or just as, an estimate for the same key runs out times what the cast left behind,
-- not the next cast. Under the estimate's own text it is that estimate made exact.
local function IsUptime(key, text)
    for identity, call in pairs(armed) do
        if call.sid == key and call.estimate and identity ~= text then return true end
    end
    return estimated[key] ~= nil and math.abs(GetTime() - estimated[key]) <= UPTIME_WITHIN
end

local function OnBigWigs(event, ...)
    if event == "BigWigs_Message" then
        local module, key, text = ...
        if key == nil or Secret(key) or NamesUptime(module, key, text) then return end
        Message("bigwigs", key)
        if Reminders.BossModSource() == "bigwigs" then Raid.Message(key) end
        return
    end
    local source = Reminders.BossModSource() == "bigwigs"
    if event == "BigWigs_Timer" then
        local module, key, duration, _, text, _, _, estimate = ...
        if key == nil or Secret(key, duration, text) or NamesUptime(module, key, text) then return end
        if estimate then
            estimated[key] = GetTime() + duration
        elseif estimate == false then
            if IsUptime(key, text) then return end
            estimated[key] = nil
        end
        Reminders.Custom.Bar("bigwigs", key, duration, text, text)
        if not source then return end
        Start(text, key, duration, estimate)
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
            local call = armed[text]
            if call and call.estimate then
                -- BigWigs drops an estimate when it has nothing better, without the cast being off.
                call.stopped = true
                Countdown.Stop(text)
            else
                Stop(text)
            end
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
