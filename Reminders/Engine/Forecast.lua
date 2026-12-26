-- Forecast.lua: which defensive each cast on a boss's timeline would call, if you press every one when you are told to.
local ns = _G.NaowhSmartReminders

local Reminders = ns.Reminders
local S = Reminders.Settings
local Pick = Reminders.Pick
local Timeline = Reminders.Timeline

local Forecast = {}
Reminders.Forecast = Forecast

-- Seconds between uses, and how many can be saved up. Base cooldowns: talents that shorten one are not counted.
local function Cooldown(sid)
    local trinket = Pick.TrinketLength(sid)
    if trinket then return trinket, 1 end
    local charges = C_Spell.GetSpellCharges(sid)
    if charges and charges.maxCharges > 1 then
        local stated = ns.DB().clientRecharge
        local recharge = stated and stated[tostring(sid)]
        if not recharge and not issecretvalue(charges.cooldownDuration) then recharge = charges.cooldownDuration end
        if recharge and recharge > 0 then return recharge, charges.maxCharges end
    end
    return (GetSpellBaseCooldown(sid) or 0) / 1000, 1
end
Forecast.Cooldown = Cooldown

-- ready[i] is when that charge is back; the earliest is spent first and refills after the ones already refilling.
local function Spend(state, now)
    local soonest, last = 1, now
    for i, at in ipairs(state.ready) do
        if at < state.ready[soonest] then soonest = i end
        last = math.max(last, at)
    end
    if state.ready[soonest] > now then return false end
    state.ready[soonest] = last + state.cooldown
    return true
end

local function Covered(usable, states, now)
    local window = S.Get("coveredCastWindow")
    if not S.Get("coveredSkip") or window <= 0 then return nil end
    for _, sid in ipairs(usable) do
        local state = states[sid]
        if state and now - state.used < window then return sid end
    end
end

-- casts: Rehearsal.Casts. Returns, in the order you would press them, { at = when it lands, spellID = the ability,
-- pick = the defensive, or nil when nothing would be ready, covered = whether that one is still up from the last hit }.
function Forecast.Build(enc, casts)
    local out, states, lists = {}, {}, {}
    for _, ability in ipairs(casts) do
        local wanted, binding = Timeline.Wanted(ability.spellID, enc)
        if wanted and not (binding and binding.mode == "sound") then
            local key = Timeline.Preset(binding, enc) or ""
            lists[key] = lists[key] or Pick.Usable((Pick.List(ns.CurrentSpec(), key ~= "" and key or nil)))
            local lead = binding and binding.leadTime or S.Get("leadTime")
            for _, at in ipairs(ability.times) do
                out[#out + 1] = { at = at, press = math.max(0, at - lead), spellID = ability.spellID, usable = lists[key] }
            end
        end
    end
    table.sort(out, function(a, b)
        if a.press ~= b.press then return a.press < b.press end
        return a.spellID < b.spellID
    end)
    for _, cast in ipairs(out) do
        cast.pick = Covered(cast.usable, states, cast.press)
        cast.covered = cast.pick ~= nil
        if not cast.covered then
            for _, sid in ipairs(cast.usable) do
                local state = states[sid]
                if not state then
                    local cooldown, charges = Cooldown(sid)
                    state = { cooldown = cooldown, ready = {} }
                    for i = 1, charges do state.ready[i] = 0 end
                    states[sid] = state
                end
                if Spend(state, cast.press) then
                    state.used, cast.pick = cast.press, sid
                    break
                end
            end
        end
    end
    return out
end
