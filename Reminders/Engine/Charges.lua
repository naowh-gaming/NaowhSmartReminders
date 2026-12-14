-- Charges.lua: how many charges a charge-based defensive holds. The count is secret in combat,
-- so it is tracked from the player's own casts and the client's recharge clock.
local ns = _G.NaowhSmartReminders

local GetTime = GetTime

local GCD_MAX = 1.5
-- Recharge to assume until the client states one. Too long only costs silence about a spell
-- that is up; too short calls one that is down.
local SEED = {
    [1966] = 15,   -- Feint
    [642] = 300,   -- Divine Shield
    [86659] = 300, -- Guardian of Ancient Kings
}

local Charges = {}
ns.Reminders.Charges = Charges

local states = {}

-- maxCharges and isActive are NeverSecret. nil: the client declined; false: not a charge spell.
local function Shape(sid)
    local info = C_Spell.GetSpellCharges(sid)
    if not info then return nil end
    if info.maxCharges < 2 then return false end
    return info.maxCharges, info.isActive
end

local function Duration(fn, ...)
    local duration = fn(...)
    if not duration then return nil end
    local total, remaining = duration:GetTotalDuration(), duration:GetRemainingDuration()
    if issecretvalue(total) or total <= GCD_MAX then return nil end
    if issecretvalue(remaining) or remaining < 0 or remaining > total then return total end
    return total, remaining
end

-- Only answers while a recharge runs. The spell's cooldown stands in for the charge clock but can
-- describe a shorter one (8s against a 180s recharge), so it is floored by the seed. The third
-- return says the client stated the figure rather than the seed.
local function Recharge(sid)
    local total, remaining = Duration(C_Spell.GetSpellChargeDuration, sid)
    if total then return total, remaining, true end
    total, remaining = Duration(C_Spell.GetSpellCooldownDuration, sid, true)
    if not total then return nil end
    local seed = SEED[sid] or 0
    if total < seed then return seed, nil, false end
    return total, remaining, true
end

local function Climb(st, now)
    if st.recharge <= 0 or st.count >= st.max then return end
    local gained = math.floor((now - st.tick) / st.recharge)
    if gained <= 0 then return end
    st.count = math.min(st.max, st.count + gained)
    st.tick = st.tick + gained * st.recharge
    if st.rechargeStart then st.rechargeStart = st.rechargeStart + gained * st.recharge end
end

local function State(sid, max, active)
    local st = states[sid]
    if st then
        if st.max ~= max then st.max, st.count = max, math.min(st.count, max) end
        return st
    end
    local stated = ns.DB().clientRecharge
    -- isActive says a charge is out, never how many; starting from zero cannot overcount.
    st = { max = max, count = (active or Recharge(sid)) and 0 or max, tick = GetTime(),
        recharge = stated and stated[tostring(sid)] or SEED[sid] or 0 }
    states[sid] = st
    return st
end

-- The charges in hand, or nil for a spell without charges.
function Charges.Available(sid)
    local max, active = Shape(sid)
    if max == false then
        states[sid] = nil
        return nil
    end
    local st = max and State(sid, max, active) or states[sid]
    if not st then return nil end
    local now = GetTime()

    local real, remaining, stated = Recharge(sid)
    if real then
        active = true
        st.recharge = real
        if stated then
            local db = ns.DB()
            db.clientRecharge = db.clientRecharge or {}
            db.clientRecharge[tostring(sid)] = real
        end
        -- A landed charge moves the client's recharge start forward by one recharge.
        if remaining then
            local start = now - (real - remaining)
            if st.rechargeStart then
                local landed = math.floor((start - st.rechargeStart) / real + 0.5)
                if landed > 0 then st.count = math.min(st.max, st.count + landed) end
            end
            st.rechargeStart, st.tick = start, start
        end
    end

    if not C_Secrets.ShouldSpellCooldownBeSecret(sid) then
        local info = C_Spell.GetSpellCharges(sid)
        local current = info and info.currentCharges
        if current and not issecretvalue(current) then
            if current ~= st.count then st.tick = now end
            st.count = current
            return current
        end
    end

    Climb(st, now)
    -- Recharging means the stack cannot be full. Not recharging is not taken as full: the flag
    -- is wrong for a talent-granted extra charge.
    if active and st.count >= st.max then st.count = st.max - 1 end
    return st.count
end

function Charges.Cast(sid)
    local max, active = Shape(sid)
    if max == false then return end
    local st = max and State(sid, max, active) or states[sid]
    if not st then return end
    local now = GetTime()
    Climb(st, now)
    -- The recharge clock starts on the drop from full; a cast at zero spent a landing not yet counted.
    if st.count >= st.max or st.count == 0 then st.tick, st.rechargeStart = now, nil end
    st.count = math.max(0, st.count - 1)
end
