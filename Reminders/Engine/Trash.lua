-- Trash.lua: predicts when a trash mob casts again, from its nameplate and the casts it has made.
local ns = _G.NaowhSmartReminders

local GetTime = GetTime

local Reminders = ns.Reminders
local Diag = Reminders.Diagnostics

local MATCH = 0.1
local EARLY = 2
local EVENTS = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_INTERRUPTED",
    "UNIT_SPELLCAST_CHANNEL_START", "NAME_PLATE_UNIT_REMOVED" }

local Trash = {}
Reminders.Trash = Trash

local dungeon
local mobs = {}
local events = CreateFrame("Frame")

local function Candidates(unit)
    local level, power = UnitLevel(unit), UnitPowerType(unit)
    local out = {}
    if UnitClassification(unit) ~= "elite" then return out end
    for npcID, mob in pairs(dungeon.mobs) do
        if mob.level == level and mob.power == power then out[npcID] = mob end
    end
    return out
end

local function Fits(spell, cast)
    return spell.aimed == cast.aimed and spell.channel == cast.channel
        and math.abs((spell.cast or 0) - (cast.length or 0)) <= MATCH
end

-- due: when each spell is next expected. It settles which one a cast was when two look the same.
local function SpellFor(kind, cast, due)
    local best
    for _, spell in ipairs(kind.spells) do
        if Fits(spell, cast) and (not best or (due[spell.spellID] or 0) < (due[best.spellID] or 0)) then
            best = spell
        end
    end
    return best
end

-- A mob with two spells that look the same can cast that look twice within one cooldown.
local function Possible(kind, cast, casts)
    local ready = 0
    for _, spell in ipairs(kind.spells) do
        if Fits(spell, cast) then ready = ready + 1 end
    end
    if ready == 0 then return false end
    local spell = SpellFor(kind, cast, {})
    if spell.opens == false and #casts == 0 then return false end
    for _, seen in ipairs(casts) do
        if spell.cd and Fits(spell, seen) and cast.at - seen.at < spell.cd - EARLY then ready = ready - 1 end
    end
    return ready > 0
end

local function Cancel(mob, spellID)
    for _, timer in ipairs(mob.timers[spellID] or {}) do timer:Cancel() end
    mob.timers[spellID] = nil
end

local function Forget(unit)
    local mob = mobs[unit]
    if not mob then return end
    for spellID in pairs(mob.timers) do Cancel(mob, spellID) end
    Reminders.TrashIcons.Clear(unit)
    Reminders.TrashBars.Clear(unit)
    mobs[unit] = nil
end

local function Predict(unit, mob, spell, at)
    Cancel(mob, spell.spellID)
    mob.due[spell.spellID] = at
    Reminders.TrashIcons.Set(unit, spell, at)
    Reminders.TrashBars.Set(unit, spell, at)
    if at <= GetTime() then return end
    local I = Reminders.Integrations
    local timers = {}
    mob.timers[spell.spellID] = timers
    for uid, rule in pairs(I.Rules(false) or {}) do
        if I.Eligible(rule, "exboss") and rule.trigger.spellID == spell.spellID then
            timers[#timers + 1] = C_Timer.NewTimer(math.max(0, at - rule.trigger.timeleft - GetTime()), function()
                local rules = I.Rules(false)
                if rules and rules[uid] == rule and I.Eligible(rule, "exboss") and not UnitIsDead(unit) then
                    I.Display(rule, at - GetTime())
                end
            end)
        end
    end
end

-- Two mobs can share a cast, so casts are kept until only one kind of mob fits all of them.
local function Seen(unit, mob, cast)
    local casts = mob.casts
    if not mob.named then
        for npcID, kind in pairs(mob.kinds) do
            if not Possible(kind, cast, casts) then mob.kinds[npcID] = nil end
        end
    end
    casts[#casts + 1] = cast
    local npcID, kind = next(mob.kinds)
    if not kind or next(mob.kinds, npcID) then return end
    if not mob.named then
        mob.named = true
        Diag.Note("trash: " .. unit .. " is " .. kind.name)
    end
    for _, seen in ipairs(casts) do
        local spell = SpellFor(kind, seen, mob.due)
        if spell and spell.first then
            mob.known[spell.spellID] = true
            Predict(unit, mob, spell, seen.at + (spell.cd or 0))
            for _, other in ipairs(kind.spells) do
                if other.first and other.first > spell.first and not mob.known[other.spellID] then
                    Predict(unit, mob, other, seen.at + other.first - spell.first)
                end
            end
        end
    end
    mob.casts = {}
end

local function Started(unit, channel)
    local mob = mobs[unit]
    if not mob then
        mob = { kinds = Candidates(unit), casts = {}, known = {}, due = {}, timers = {} }
        mobs[unit] = mob
    end
    if not next(mob.kinds) then return end
    local cast = mob.current
    if channel and cast then
        cast.length, cast.channel, mob.current = GetTime() - cast.at, true, nil
        return Seen(unit, mob, cast)
    end
    cast = { at = GetTime(), aimed = UnitShouldDisplaySpellTargetName(unit), channel = channel }
    if channel then return Seen(unit, mob, cast) end
    mob.current = cast
end

events:SetScript("OnEvent", function(_, event, unit)
    if event == "NAME_PLATE_UNIT_REMOVED" then return Forget(unit) end
    if not unit:match("^nameplate%d+$") then return end
    if event == "UNIT_SPELLCAST_START" then return Started(unit) end
    if event == "UNIT_SPELLCAST_CHANNEL_START" then return Started(unit, true) end
    local mob = mobs[unit]
    local cast = mob and mob.current
    if not cast then return end
    mob.current = nil
    if event == "UNIT_SPELLCAST_STOP" then
        cast.length = GetTime() - cast.at
        Seen(unit, mob, cast)
    end
end)

function Trash.Times(instanceID, spellID)
    for _, mob in pairs(Reminders.TRASH[instanceID].mobs) do
        for _, spell in ipairs(mob.spells) do
            if spell.spellID == spellID then return true end
        end
    end
    return false
end

-- instanceID nil stops it: no events, no timers.
function Trash.Watch(instanceID)
    local want = instanceID and Reminders.TRASH[instanceID]
    if want == dungeon then return end
    dungeon = want
    for unit in pairs(mobs) do Forget(unit) end
    for _, event in ipairs(EVENTS) do
        if want then events:RegisterEvent(event) else events:UnregisterEvent(event) end
    end
end
