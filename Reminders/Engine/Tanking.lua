-- Tanking.lua: whether a raid boss's tank hit is headed for the other tank.
local ns = _G.NaowhSmartReminders

local GetTime = GetTime

local Reminders = ns.Reminders

-- Threat drops for a moment while a boss casts or changes phase, so a boss held this recently still counts.
local GRACE = 6
local UNITS = { "boss1", "boss2", "boss3", "boss4", "boss5" }

local Tanking = {}
Reminders.Tanking = Tanking

local heldAt = {}

-- Nil when the game hides both answers.
local function Holds(unit)
    local status = UnitThreatSituation("player", unit)
    if not issecretvalue(status) then return status ~= nil and status >= 2 end
    local same = UnitIsUnit(unit .. "target", "player")
    if not issecretvalue(same) then return same end
end

local function Held(unit)
    local now, holds = GetTime(), Holds(unit)
    if holds then heldAt[unit] = now end
    return holds ~= false or (heldAt[unit] ~= nil and now - heldAt[unit] <= GRACE)
end

local function Applies()
    return IsInRaid() and select(2, ns.CurrentSpec())
end

-- The next pull's bosses take over these units.
function Tanking.Reset()
    wipe(heldAt)
end

-- Called as timers start, so there is a recent answer when a callout falls in one of those drops.
function Tanking.Sample()
    if not Applies() then return end
    for _, unit in ipairs(UNITS) do
        if UnitExists(unit) then Held(unit) end
    end
end

-- False when it cannot be told: a spare callout costs less than a missed one.
function Tanking.IsOthers(spellID)
    if not (Applies() and Reminders.IsTankHit(spellID)) then return false end
    local caster = Reminders.TANK_HIT_UNIT[spellID]
    if caster and UnitExists(caster) then return not Held(caster) end
    local seen = false
    for _, unit in ipairs(UNITS) do
        if UnitExists(unit) then
            if Held(unit) then return false end
            seen = true
        end
    end
    return seen
end
