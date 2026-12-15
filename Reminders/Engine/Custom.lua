-- Custom.lua: reminders the player writes for a boss, fired by a boss mod's message for one ability.
local ns = _G.NaowhSmartReminders

local Reminders = ns.Reminders
local Timeline = Reminders.Timeline

local Custom = {}
Reminders.Custom = Custom

local COUNTER_OPS = { ">=", "<=", ">", "<", "!", "=" }

local counts, delayed = {}, {}
local latched

-- profile.customReminders[encounterID][uid] = { name, preset, dur, enabled, healerReminder, specID,
--     trigger = { type = "bwmsg", spellID, counter, delay } }, the shape 1.x saved.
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

-- Comma-separated terms are OR'd; a leading + ANDs a term with the one before it, so ">3,+<7" is 4 to 6.
function Custom.Counted(text, n)
    local groups = {}
    for tok in text:gmatch("[^,]+") do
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

local function Activate(uid, r)
    local delays = Custom.Delays(r.trigger.delay)
    if not delays then return Custom.Fire(uid, r) end
    for _, delay in ipairs(delays) do
        local timer
        timer = C_Timer.NewTimer(delay, function()
            delayed[timer] = nil
            if Custom.On(r) then Custom.Fire(uid, r) end
        end)
        delayed[timer] = true
    end
end

-- Whether a reminder owns this message; the ability's own callout stays quiet when one does.
-- The first boss mod to match one owns the pull, so running BigWigs and DBM together does not fire twice.
function Custom.Message(mod, key)
    local enc = Timeline.Encounter()
    if not enc or (latched and latched ~= mod) then return false end
    local off = ns.DB().bossOff
    if off and off[tostring(enc)] then return false end
    local aliases = Reminders.DBM_TO_BIGWIGS
    local want = aliases[key] or key
    local matched = false
    for uid, r in pairs(Custom.Set(enc) or {}) do
        local trigger = r.trigger
        if trigger and trigger.type == "bwmsg" and (aliases[trigger.spellID] or trigger.spellID) == want
            and Custom.On(r) then
            matched = true
            counts[uid] = (counts[uid] or 0) + 1
            if not trigger.counter or Custom.Counted(trigger.counter, counts[uid]) then Activate(uid, r) end
        end
    end
    if matched then latched = mod end
    return matched
end

local watch = CreateFrame("Frame")
watch:RegisterEvent("ENCOUNTER_START")
watch:RegisterEvent("ENCOUNTER_END")
watch:SetScript("OnEvent", function(_, event)
    if event == "ENCOUNTER_START" then
        wipe(counts)
        latched = nil
        return
    end
    for timer in pairs(delayed) do timer:Cancel() end
    wipe(delayed)
end)
