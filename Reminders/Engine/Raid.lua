-- Raid.lua: raid and dungeon reminders, shown to the players they are assigned to off a BigWigs bar or message,
-- the pull or a phase.
local ns = _G.NaowhSmartReminders

local GetTime = GetTime

local Reminders = ns.Reminders
local S = Reminders.Settings
local Timeline = Reminders.Timeline

local DEFAULT_LEAD = 3
local MIN_BAR = 0.5
local SOON = 0.01

local Raid = {}
Reminders.Raid = Raid

local bars, pulled, phased, paused, armed = {}, {}, {}, {}, {}
local stage

-- profile.raidReminders[encounterID][uid] = { name, enabled, healerReminder, abilitySpellID,
--     trigger = { type = "bwmsg"|"bwtimer"|"pull"|"stage", spellID, leadTime, delay, stage },
--     target = { all, roles, classes, specs, names, subgroups },
--     display = { type, text, spellID, color, dur, sound, tts, glowTarget, hideAfterCastID } }, the shape 1.x saved.
function Raid.Set(enc, create)
    local db, key = ns.DB(), tostring(enc)
    if create then
        db.raidReminders = db.raidReminders or {}
        db.raidReminders[key] = db.raidReminders[key] or {}
    end
    return db.raidReminders and db.raidReminders[key]
end

local function Subgroup()
    local index = UnitInRaid("player")
    return index and select(3, GetRaidRosterInfo(index)) or 1
end

-- AND across categories, OR within one; an empty category matches everyone.
function Raid.TargetsMe(target)
    if not target or target.all then return true end
    if target.roles and next(target.roles) and not target.roles[UnitGroupRolesAssigned("player")] then return false end
    if target.classes and next(target.classes) and not target.classes[UnitClassBase("player")] then return false end
    if target.specs and next(target.specs) and not target.specs[(ns.CurrentSpec())] then return false end
    if target.names and next(target.names) and not target.names[UnitName("player")] then return false end
    if target.subgroups and next(target.subgroups) and not target.subgroups[Subgroup()] then return false end
    return true
end

function Raid.On(entry)
    return entry.enabled ~= false and (not entry.healerReminder or Reminders.HealerRemindersEnabled())
end

local function Fire(enc, uid, entry)
    if Timeline.Encounter() ~= enc or (Raid.Set(enc) or {})[uid] ~= entry then return end
    local off = ns.DB().bossOff
    if not S.Get("enabled") or (off and off[tostring(enc)]) then return end
    if Raid.On(entry) and Raid.TargetsMe(entry.target) then Reminders.RaidDisplay.Show(entry) end
end

local function Schedule(list, key, delay, enc, uid, entry)
    if list[key] then list[key]:Cancel() end
    delay = math.max(delay, SOON)
    if list == bars then armed[key] = { GetTime() + delay, enc, uid, entry } end
    list[key] = C_Timer.NewTimer(delay, function()
        list[key] = nil
        Fire(enc, uid, entry)
    end)
end

local function Cancel(list)
    for key, timer in pairs(list) do
        timer:Cancel()
        list[key] = nil
    end
end

-- Boss mods can send a pull's first messages, bars and phase a frame before ENCOUNTER_START names the boss.
local function Later(fn, ...)
    local args, at = { ... }, GetTime()
    C_Timer.After(0, function()
        if Timeline.InEncounter() then fn(GetTime() - at, unpack(args)) end
    end)
end

function Raid.Message(sid, retried)
    if not Timeline.InEncounter() then
        if not retried then Later(function(_, key) Raid.Message(key, true) end, sid) end
        return
    end
    local enc = Timeline.Encounter()
    for uid, entry in pairs(Raid.Set(enc) or {}) do
        local trigger = entry.trigger
        if trigger and trigger.type == "bwmsg" and trigger.spellID == sid then Fire(enc, uid, entry) end
    end
end

-- identity is the bar's text, which is all a stop or pause hands back.
function Raid.Bar(sid, duration, identity, retried)
    if not Timeline.InEncounter() then
        if not retried then
            Later(function(waited, key, left, name) Raid.Bar(key, left - waited, name, true) end, sid, duration, identity)
        end
        return
    end
    if duration <= MIN_BAR then return end
    local enc = Timeline.Encounter()
    for uid, entry in pairs(Raid.Set(enc) or {}) do
        local trigger = entry.trigger
        if trigger and trigger.type == "bwtimer" and trigger.spellID == sid then
            local lead = trigger.leadTime and trigger.leadTime >= 0 and trigger.leadTime or DEFAULT_LEAD
            Schedule(bars, uid .. "|" .. tostring(identity), lead < duration and duration - lead or SOON,
                enc, uid, entry)
        end
    end
end

function Raid.Stop(identity)
    local suffix = "|" .. tostring(identity)
    for key, timer in pairs(bars) do
        if key:sub(-#suffix) == suffix then
            timer:Cancel()
            bars[key] = nil
        end
    end
    for key in pairs(paused) do
        if key:sub(-#suffix) == suffix then paused[key] = nil end
    end
end

function Raid.Pause(identity)
    local suffix = "|" .. tostring(identity)
    for key, timer in pairs(bars) do
        if key:sub(-#suffix) == suffix then
            timer:Cancel()
            local at = armed[key]
            paused[key] = { at[1] - GetTime(), at[2], at[3], at[4] }
            bars[key] = nil
        end
    end
end

function Raid.Resume(identity)
    local suffix = "|" .. tostring(identity)
    for key, held in pairs(paused) do
        if key:sub(-#suffix) == suffix then
            paused[key] = nil
            Schedule(bars, key, unpack(held))
        end
    end
end

-- pull and stage reminders fire delay seconds after their moment, leadTime early so a countdown ends on it.
local function Timed(list, kind, enc, wanted, speed)
    for uid, entry in pairs(Raid.Set(enc) or {}) do
        local trigger = entry.trigger
        if trigger and trigger.type == kind and (kind ~= "stage" or trigger.stage == wanted) then
            local delay = trigger.delay and trigger.delay >= 0 and trigger.delay or SOON
            Schedule(list, uid, delay / (speed or 1) - (trigger.leadTime or 0), enc, uid, entry)
        end
    end
end

-- Only a change arms phase reminders, so both boss mods reporting the same phase fire it once.
function Raid.Stage(n, retried)
    if not Timeline.InEncounter() then
        if not retried then Later(function(_, new) Raid.Stage(new, true) end, n) end
        return
    end
    if n == stage then return end
    stage = n
    Cancel(phased)
    Timed(phased, "stage", Timeline.Encounter(), n)
end

-- The boss module turning off mid-pull ends its bars and its phase.
function Raid.StopAll()
    Cancel(bars)
    wipe(paused)
    wipe(armed)
    Cancel(phased)
    stage = nil
end

-- enc is nil when the pull ends.
function Raid.Pull(enc, speed)
    Raid.StopAll()
    Cancel(pulled)
    if enc then Timed(pulled, "pull", enc, nil, speed) end
end

local watch = CreateFrame("Frame")
watch:RegisterEvent("ENCOUNTER_START")
watch:RegisterEvent("ENCOUNTER_END")
watch:SetScript("OnEvent", function(_, event, enc)
    Raid.Pull(event == "ENCOUNTER_START" and enc or nil)
end)
