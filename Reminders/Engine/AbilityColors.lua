-- AbilityColors.lua: sorts boss and trash abilities into types, each with its own color on every timer that shows them.
-- A boss ability is secret once it is on the timeline, so the game is given each one's color beforehand and hands it
-- back with the ability.
local ns = _G.NaowhSmartReminders

local Reminders = ns.Reminders
local S = Reminders.Settings

local CHUNK = 100
local AUTO = "auto"
local TYPES = { tank = "Tank Hit", group = "Group Damage", player = "On a Player", move = "Dodge, Move or Soak",
    stop = "Interrupt or Dispel", adds = "Adds or Shields", other = "Everything Else" }
local TYPE_ORDER = { "tank", "group", "player", "move", "stop", "adds", "other" }
local KEYS = { tank = "abilityTankColor", group = "abilityGroupColor", player = "abilityPlayerColor",
    move = "abilityMoveColor", stop = "abilityStopColor", adds = "abilityAddsColor", other = "abilityOtherColor" }
local CALLS = {
    tank = { "TankHit" },
    group = { "AoE" },
    player = { "Bomb", "Charge", "Debuff", "Fixate", "Linked", "Out", "Spread" },
    move = { "Avoid", "Beam", "Behind", "Dodge", "Frontal", "Inside", "Knock", "Leap", "LoS", "Move", "Orb", "Orbs",
        "Pull", "Push", "Run", "Soak", "Stack", "Trap" },
    stop = { "CC", "Dispell", "Kick" },
    adds = { "Add", "Adds", "Shield", "Switch", "Totem" },
}
local TEXT_AUTO = ns.L("Automatic")
local TEXT_AUTO_TYPE = ns.L("Automatic (%s)")

local typeOfCall = {}
for kind, calls in pairs(CALLS) do
    for _, call in ipairs(calls) do typeOfCall[call] = kind end
end

-- The game's own marks for a boss ability, by spell.
local marks = {}
local marked, given, generation = false, false, 0

local function On() return S.Get("enabled") and S.Get("abilityColors") end

local function Picked(spellID)
    local db, spec = ns.DB(), tostring(ns.CurrentSpec())
    for _, boss in pairs(db.abilityBindings and db.abilityBindings[spec] or {}) do
        if boss[spellID] and boss[spellID].abilityType then return boss[spellID].abilityType end
    end
    for _, rule in pairs(db.integrationRules and db.integrationRules[spec] or {}) do
        if rule.abilityType and rule.trigger.spellID == spellID then return rule.abilityType end
    end
end

local function AutoType(spellID)
    local mask, icons = Enum.EncounterEventIconmask, marks[spellID] or 0
    local function Marked(flag) return bit.band(icons, flag) ~= 0 end
    if Reminders.TANK_HITS[spellID] or Marked(mask.TankRole) then return "tank" end
    local kind = typeOfCall[Reminders.CallFor(spellID)]
    if kind then return kind end
    if Marked(mask.MagicEffect) or Marked(mask.CurseEffect) or Marked(mask.DiseaseEffect)
        or Marked(mask.PoisonEffect) then
        return "stop"
    end
    return Marked(mask.HealerRole) and "group" or "other"
end

local function TypeOf(spellID)
    local kind = Picked(spellID)
    return KEYS[kind] and kind or AutoType(spellID)
end

local function LoadMarks()
    if marked then return end
    for _, id in ipairs(C_EncounterEvents.GetEventList()) do
        local info = C_EncounterEvents.GetEventInfo(id)
        if info then marks[info.spellID] = info.icons end
    end
    marked = next(marks) ~= nil
end

function Reminders.IsTankHit(spellID)
    LoadMarks()
    return TypeOf(spellID) == "tank"
end

-- Whether the player's role leaves this ability to the tanks.
function Reminders.SkipsTank(spellID)
    local mode = S.Get("hideTank")
    if mode == "NONE" then return false end
    local role = select(5, GetSpecializationInfoByID((ns.CurrentSpec())))
    if role ~= "DAMAGER" and not (mode == "BOTH" and role == "HEALER") then return false end
    return Reminders.IsTankHit(spellID)
end

-- What an ability counts as and the color picked for that, whether or not the timers use the colors.
function Reminders.AbilityType(spellID)
    LoadMarks()
    local kind = TypeOf(spellID)
    return ns.L(TYPES[kind]), S.Get(KEYS[kind])
end

-- Nil while the colors are off. kind: a type to use whatever the ability is.
function Reminders.AbilityColor(spellID, kind)
    if On() then return S.Get(KEYS[kind or TypeOf(spellID)]) end
end

-- The color of an event on the boss timeline, secret for an encounter's own; nil while the colors are off.
function Reminders.EventColor(id)
    if not On() then return end
    local info = C_EncounterTimeline.GetEventInfo(id)
    if info and Reminders.Rehearsal.Owns(info) then return Reminders.AbilityColor(info.spellID) end
    return C_EncounterTimeline.GetEventColor(id, Enum.EncounterEventColorTrigger.TimelineEvent)
end

function Reminders.AbilityTypeChoices(spellID)
    local values = { [AUTO] = spellID and On() and TEXT_AUTO_TYPE:format(ns.L(TYPES[AutoType(spellID)])) or TEXT_AUTO }
    local order = { AUTO }
    for i, kind in ipairs(TYPE_ORDER) do values[kind], order[i + 1] = ns.L(TYPES[kind]), kind end
    return values, order
end

function Reminders.SetAbilityType(alert, kind)
    alert.abilityType = kind ~= AUTO and kind or nil
end

-- Also reads the marks ahead of the first pull, a few at a time, so asking for one mid-fight does not read them all.
function Reminders.RefreshAbilityColors()
    local on = On()
    if not (on or given or (S.Get("enabled") and not marked)) then return end
    local paint = on or given
    given = on
    generation = generation + 1
    local mine, i, ids, colors = generation, 1, nil, {}
    if on then
        for kind, key in pairs(KEYS) do
            local color = S.Get(key)
            colors[kind] = CreateColor(color.r, color.g, color.b)
        end
    end
    local function Step()
        if mine ~= generation then return end
        ids = ids or C_EncounterEvents.GetEventList()
        for n = i, math.min(i + CHUNK - 1, #ids) do
            local info = C_EncounterEvents.GetEventInfo(ids[n])
            if info then
                marks[info.spellID] = info.icons
                for _, trigger in pairs(paint and Enum.EncounterEventColorTrigger or {}) do
                    C_EncounterEvents.SetEventColor(ids[n], trigger, colors[TypeOf(info.spellID)])
                end
            end
        end
        i = i + CHUNK
        if i <= #ids then C_Timer.After(0, Step) else marked = next(marks) ~= nil end
    end
    C_Timer.After(0, Step)
end

S.OnChange(function(key)
    if key == "enabled" or key:find("^ability") then Reminders.RefreshAbilityColors() end
end)
ns.OnApply(Reminders.RefreshAbilityColors)
