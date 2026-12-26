-- Custom.lua: reminders the player writes for a boss, fired by a boss mod's message or bar for one ability, or the pull.
local ns = _G.NaowhSmartReminders

local Reminders = ns.Reminders
local Timeline = Reminders.Timeline

local Custom = {}
Reminders.Custom = Custom

local COUNTER_OPS = { ">=", "<=", ">", "<", "!", "=" }

-- owner[uid]: the first boss mod to match a reminder this pull, so running BigWigs and DBM together does not fire it twice.
local counts, delayed, bars, armed, paused, owner = {}, {}, {}, {}, {}, {}

-- profile.customReminders[encounterID][uid] = { name, preset, dur, enabled, healerReminder, specID,
--     trigger = { type = "bwmsg"|"bwtimer"|"pull", spellID, counter, delay, timeleft } }, the shape 1.x saved.
-- 1.x's editor stopped offering bars and the pull but kept firing reminders saved with them.
function Custom.Set(enc, create)
    local db, key = ns.DB(), tostring(enc)
    if create then
        db.customReminders = db.customReminders or {}
        db.customReminders[key] = db.customReminders[key] or {}
    end
    return db.customReminders and db.customReminders[key]
end

-- Seconds or M:SS(.ms); a comma list fires once for each.
function Custom.Delays(text)
    if type(text) ~= "string" then return nil end
    local out = {}
    for tok in text:gmatch("[^, ]+") do
        local n = tonumber(tok)
        if not n then
            local m, s, frac = tok:match("^(%d+):(%d+)%.?(%d*)$")
            if m then n = tonumber(m) * 60 + tonumber(s) + (frac ~= "" and tonumber("0." .. frac) or 0) end
        end
        if not n or n < 0 then return nil end
        out[#out + 1] = math.max(n, 0.01)
    end
    return #out > 0 and out or nil
end

local function Pred(tok)
    for _, op in ipairs(COUNTER_OPS) do
        if tok:sub(1, #op) == op then
            local num = tonumber(tok:sub(#op + 1))
            return num and { op = op, num = num }
        end
    end
    local num = tonumber(tok)
    return num and { op = "=", num = num }
end

local function Pass(p, n)
    if p.op == ">=" then return n >= p.num end
    if p.op == "<=" then return n <= p.num end
    if p.op == ">" then return n > p.num end
    if p.op == "<" then return n < p.num end
    if p.op == "!" then return n ~= p.num end
    return n == p.num
end

function Custom.ValidCounter(text)
    for tok in text:gmatch("[^,]+") do
        if not Pred((strtrim(tok):gsub("^%+", ""))) then return false end
    end
    return true
end

-- Comma-separated terms are OR'd; a leading + ANDs a term with the one before it, so ">3,+<7" is 4 to 6.
function Custom.Counted(text, n)
    local groups = {}
    for tok in tostring(text):gmatch("[^,]+") do
        tok = tok:match("^%s*(.-)%s*$")
        local both = tok:sub(1, 1) == "+"
        local p = Pred(both and tok:sub(2) or tok)
        if p then
            if both and #groups > 0 then
                table.insert(groups[#groups], p)
            else
                groups[#groups + 1] = { p }
            end
        end
    end
    if #groups == 0 then return true end
    for _, group in ipairs(groups) do
        local all = true
        for _, p in ipairs(group) do
            if not Pass(p, n) then
                all = false
                break
            end
        end
        if all then return true end
    end
    return false
end

function Custom.On(r)
    return r.enabled ~= false and (not r.specID or r.specID == ns.CurrentSpec())
        and (not r.healerReminder or Reminders.HealerRemindersEnabled())
end

function Custom.Fire(uid, r)
    return Reminders.Alert.Fire("custom:" .. uid, r.preset, nil, nil, r.dur)
end

local function BossOff(enc)
    local off = ns.DB().bossOff
    return off ~= nil and off[tostring(enc)] == true
end

-- Whether a reminder armed earlier in the pull is still there and still on.
local function Stands(enc, uid, r)
    return (Custom.Set(enc) or {})[uid] == r and Custom.On(r) and not BossOff(enc)
end

local function Activate(enc, uid, r)
    local delays = Custom.Delays(r.trigger.delay)
    if not delays then return Custom.Fire(uid, r) end
    for _, delay in ipairs(delays) do
        local timer
        timer = C_Timer.NewTimer(delay, function()
            delayed[timer] = nil
            if Stands(enc, uid, r) then Custom.Fire(uid, r) end
        end)
        delayed[timer] = true
    end
end

-- Whether a reminder owns this message; the ability's own callout stays quiet when one does.
function Custom.Message(mod, key)
    local enc = Timeline.Encounter()
    if not enc or BossOff(enc) then return false end
    local aliases = Reminders.DBM_TO_BIGWIGS
    local want = aliases[key] or key
    local matched = false
    for uid, r in pairs(Custom.Set(enc) or {}) do
        local trigger = r.trigger
        if trigger and trigger.type == "bwmsg" and (aliases[trigger.spellID] or trigger.spellID) == want
            and Custom.On(r) then
            matched = true
            owner[uid] = owner[uid] or mod
            if owner[uid] == mod then
                counts[uid] = (counts[uid] or 0) + 1
                if not trigger.counter or Custom.Counted(trigger.counter, counts[uid]) then Activate(enc, uid, r) end
            end
        end
    end
    return matched
end

local function Arm(id, delay, fire, timeleft)
    if bars[id] then bars[id]:Cancel() end
    delay = math.max(delay, 0.01)
    armed[id] = { GetTime() + delay, fire, timeleft }
    bars[id] = C_Timer.NewTimer(delay, function()
        bars[id], armed[id] = nil, nil
        fire()
    end)
end

-- A bar reminder fires timeleft seconds before the bar ends. identity is what a stop or pause hands back:
-- BigWigs' bar text, DBM's timer ID. A count the bar's text shows as "(n)" wins over our own.
function Custom.Bar(mod, key, duration, identity, text, retried)
    if not Timeline.InEncounter() then
        if not retried then
            local at = GetTime()
            C_Timer.After(0, function()
                if Timeline.InEncounter() then Custom.Bar(mod, key, duration - (GetTime() - at), identity, text, true) end
            end)
        end
        return
    end
    local enc = Timeline.Encounter()
    if BossOff(enc) then return end
    local aliases = Reminders.DBM_TO_BIGWIGS
    local want = aliases[key] or key
    local shown = type(text) == "string" and tonumber(text:match("%((%d%d?)%)"))
    for uid, r in pairs(Custom.Set(enc) or {}) do
        local trigger = r.trigger
        if trigger and trigger.type == "bwtimer" and (aliases[trigger.spellID] or trigger.spellID) == want
            and type(trigger.timeleft) == "number" and duration >= trigger.timeleft and Custom.On(r)
            and (owner[uid] or mod) == mod then
            owner[uid] = mod
            counts[uid] = (counts[uid] or 0) + 1
            if not trigger.counter or Custom.Counted(trigger.counter, shown or counts[uid]) then
                local id = uid .. "|" .. mod .. ":" .. tostring(identity)
                Arm(id, duration - trigger.timeleft, function()
                    if Stands(enc, uid, r) then Activate(enc, uid, r) end
                end, trigger.timeleft)
            end
        end
    end
end

-- No identity stops every bar from that boss mod.
function Custom.Stop(mod, identity)
    local tag = "|" .. mod .. ":"
    local suffix = identity ~= nil and tag .. tostring(identity)
    for _, list in ipairs({ bars, paused }) do
        for id, timer in pairs(list) do
            if suffix and id:sub(-#suffix) == suffix or not suffix and id:find(tag, 1, true) then
                if list == bars then timer:Cancel() end
                list[id], armed[id] = nil, nil
            end
        end
    end
end

function Custom.Pause(mod, identity)
    local suffix = "|" .. mod .. ":" .. tostring(identity)
    for id, timer in pairs(bars) do
        if id:sub(-#suffix) == suffix then
            timer:Cancel()
            paused[id] = { armed[id][1] - GetTime(), armed[id][2], armed[id][3] }
            bars[id], armed[id] = nil, nil
        end
    end
end

function Custom.Resume(mod, identity)
    local suffix = "|" .. mod .. ":" .. tostring(identity)
    for id, held in pairs(paused) do
        if id:sub(-#suffix) == suffix then
            paused[id] = nil
            Arm(id, unpack(held))
        end
    end
end

-- The boss mod corrected how long a bar has left.
function Custom.Retime(mod, identity, left)
    local suffix = "|" .. mod .. ":" .. tostring(identity)
    for id, call in pairs(armed) do
        if id:sub(-#suffix) == suffix then Arm(id, left - call[3], call[2], call[3]) end
    end
    for id, held in pairs(paused) do
        if id:sub(-#suffix) == suffix then held[1] = left - held[3] end
    end
end

local watch = CreateFrame("Frame")
watch:RegisterEvent("ENCOUNTER_START")
watch:RegisterEvent("ENCOUNTER_END")
watch:SetScript("OnEvent", function(_, event, enc)
    if event == "ENCOUNTER_START" then
        wipe(counts)
        wipe(owner)
        if BossOff(enc) then return end
        for uid, r in pairs(Custom.Set(enc) or {}) do
            if r.trigger and r.trigger.type == "pull" and Custom.On(r) then Activate(enc, uid, r) end
        end
        return
    end
    for timer in pairs(delayed) do timer:Cancel() end
    wipe(delayed)
    for _, timer in pairs(bars) do timer:Cancel() end
    wipe(bars)
    wipe(armed)
    wipe(paused)
end)
