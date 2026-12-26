-- Integrations.lua: trash alerts off our own or ExBoss's trash timers, and aura sounds the game plays itself.
local ns = _G.NaowhSmartReminders

local GetTime = GetTime

local UI = ns.UI
local Reminders = ns.Reminders
local S = Reminders.Settings

local MIN_DELAY = 0.01
local PLATES = 40
local UNITS = { player = { "player" }, party = { "party1", "party2", "party3", "party4" },
    boss = { "boss1", "boss2", "boss3", "boss4", "boss5" }, enemy = {} }
for i = 1, PLATES do UNITS.enemy[i] = "nameplate" .. i end
local TEXT_NO_ENGINE = ns.L("|cffff6060ExBoss is missing or too old, "
    .. "so only the dungeons listed here can fire trash alerts.|r")
local TEXT_ENGINE_CHANGED = ns.L("The trash timer engine changed; reload before using trash alerts.")
local TEXT_CONNECTED = ns.L("Trash timers connected. Alerts predict readiness, not a confirmed cast.")
local TEXT_NO_RULES = ns.L("No enabled trash alerts for this instance and spec.")
local TEXT_PENDING = ns.L("Sound changes wait until combat and encounter restrictions end. "
    .. "Sounds already set keep playing.")
local TEXT_MISSING = ns.L("Some alerts could not load: check their sound files.")
local TEXT_REFUSED = ns.L("The game refused some debuff sounds.")
local TEXT_ACTIVE = ns.L("%d debuff sounds active. Changes apply outside combat.")
local TEXT_NOT_READY = ns.L("%s: not ready, its voice stays silent")

-- The client plays a racial's voice itself, so while the racial is down its file is muted instead;
-- the preview plays a second copy the mute never touches.
local RACIALS = {
    ["voice:stoneform-ready"] = { spellID = 20594, name = ns.L("Stoneform"), preview = "voice:stoneform-preview" },
    ["voice:shadowmeld-ready"] = { spellID = 58984, name = ns.L("Shadowmeld"), preview = "voice:shadowmeld-preview" },
}
local RACIAL_EVENTS = { "SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_USABLE", "SPELLS_CHANGED",
    "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST" }

local I = {}
Reminders.Integrations = I
I.RACIALS = RACIALS

local pending, sounds, gatedSounds = {}, {}, {}
local delivered = setmetatable({}, { __mode = "k" })
local racialState = {}
for key in pairs(RACIALS) do racialState[key] = {} end
local hooked, running, racialEventsOn
local revision = 0
local events

-- profile.integrationRules[specID][uid] = { name, enabled, healerReminder, preset, mode ("sound" only plays the sound),
--     trigger = { type = "exboss"|"auraSound", spellID, mapID (0 = anywhere), timeleft, auraEvent,
--         target = "player"|"party"|"boss"|"enemy" },
--     display = { type, text, sound, tts, spellID, dur } }, the shape 1.x saved.
function I.Rules(create, spec)
    local db, key = ns.DB(), tostring(spec or ns.CurrentSpec())
    if create then
        db.integrationRules = db.integrationRules or {}
        db.integrationRules[key] = db.integrationRules[key] or {}
    end
    return db.integrationRules and db.integrationRules[key]
end

-- The same check a shared pack's rules pass; Profiles loads after this file.
function I.Valid(rule)
    return ns.ValidIntegrationRule(rule)
end

function I.On(rule)
    return rule.enabled ~= false and (not rule.healerReminder or Reminders.HealerRemindersEnabled())
end

local function ByName(a, b)
    if a.name == b.name then return a.spellID < b.spellID end
    return a.name < b.name
end

local function OwnDungeons()
    local out = {}
    for instanceID, dungeon in pairs(Reminders.TRASH) do
        local entry = { id = instanceID, name = dungeon.name, abilities = {} }
        for _, mob in pairs(dungeon.mobs) do
            for _, spell in ipairs(mob.spells) do
                if spell.name then
                    entry.abilities[#entry.abilities + 1] = { spellID = spell.spellID,
                        name = C_Spell.GetSpellName(spell.spellID) or spell.name,
                        icon = C_Spell.GetSpellTexture(spell.spellID), mob = mob.name }
                end
            end
        end
        table.sort(entry.abilities, ByName)
        out[#out + 1] = entry
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- ExBoss keys its trash data by challenge map and its encounter data by instance; the dungeon's name joins them.
function I.Catalogue()
    local data, store = ExBoss and ExBoss.TrashCD and ExBoss.TrashCD.Data, _G.EXBossData
    local out = OwnDungeons()
    if not (data and data.GetTrashCDDataRoot and store and store.GetEncounterDataRoot) then return out end
    local byName = {}
    for key, row in pairs(store.GetEncounterDataRoot()) do
        if type(row) == "table" and type(row.mapName) == "string" then
            local id = tonumber(row.instanceID or row.mapID or key)
            local prior = byName[row.mapName]
            if prior ~= nil and prior ~= id then byName[row.mapName] = false else byName[row.mapName] = id end
        end
    end
    local locale = _G.EXBOSS_TRASH_CD_LOCALE or {}
    for key, dungeon in pairs(data.GetTrashCDDataRoot()) do
        local instanceID = type(dungeon) == "table" and byName[dungeon.mapName]
        if instanceID and not Reminders.TRASH[instanceID] then
            local entry = { id = instanceID, name = C_ChallengeMode.GetMapUIInfo(tonumber(key)) or dungeon.mapName,
                abilities = {} }
            local seen = {}
            for npcID, mob in pairs(dungeon.mobs or {}) do
                for spellID in pairs(mob.spells or {}) do
                    if type(spellID) == "number" and not seen[spellID] then
                        seen[spellID] = true
                        local names = locale[npcID] or {}
                        entry.abilities[#entry.abilities + 1] = { spellID = spellID,
                            name = C_Spell.GetSpellName(spellID) or ns.L("Spell %d"):format(spellID),
                            icon = C_Spell.GetSpellTexture(spellID),
                            mob = names[GetLocale()] or names.enUS or ns.L("NPC %d"):format(npcID) }
                    end
                end
            end
            table.sort(entry.abilities, ByName)
            out[#out + 1] = entry
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- The Season 3 dungeons whose debuffs and enemy buffs Data/Auras.lua lists.
function I.AuraCatalogue()
    local out = {}
    for instanceID, dungeon in pairs(Reminders.AURAS) do
        local entry = { id = instanceID, name = dungeon.name, abilities = {} }
        for _, aura in ipairs(dungeon.auras) do
            entry.abilities[#entry.abilities + 1] = { spellID = aura.spellID, mob = aura.by, on = aura.on,
                name = C_Spell.GetSpellName(aura.spellID) or aura.name }
        end
        out[#out + 1] = entry
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- The sound key of the call listed for an aura.
function I.AuraPick(spellID)
    for _, dungeon in pairs(Reminders.AURAS) do
        for _, aura in ipairs(dungeon.auras) do
            if aura.spellID == spellID then return Reminders.NaowhCall(aura.call) end
        end
    end
end

function I.Eligible(rule, kind)
    if not (I.Valid(rule) and rule.trigger.type == kind and I.On(rule) and S.Get("enabled")) then return false end
    local _, instanceType, _, _, _, _, _, instanceID = GetInstanceInfo()
    return (instanceType == "party" or instanceType == "raid")
        and (rule.trigger.mapID == 0 or rule.trigger.mapID == instanceID)
end

-- rule.text shows on top of the call. A display.text from 1.x takes the place of the defensive.
function I.Display(rule, hitIn, preview)
    local d, t = rule.display, rule.trigger
    if rule.text then Reminders.RaidDisplay.Ability(rule.text, t.spellID, d.dur) end
    local sound = d.sound ~= "none" and d.sound or nil
    local source = (preview and "test:" or "trash:") .. t.spellID
    if rule.mode == "sound" then
        return Reminders.Alert.Sound(source, sound or S.Get("soundKey")) or rule.text ~= nil
    end
    if d.text ~= "" then
        Reminders.Callout.Show({ C_Spell.GetSpellTexture(d.spellID or t.spellID) }, d.text,
            C_Spell.GetSpellName(t.spellID), hitIn, d.dur)
        if d.tts then Reminders.Speak(d.text) end
        if sound then UI.PlaySoundKey(sound) end
        return true
    end
    return Reminders.Alert.Fire(source, rule.preset, false, hitIn,
        d.dur, d.tts, sound, C_Spell.GetSpellName(t.spellID))
end

function I.Preview(rule)
    if rule.trigger.type == "auraSound" then
        local racial = RACIALS[rule.display.sound]
        UI.PlaySoundKey(racial and racial.preview or rule.display.sound)
    else
        return I.Display(rule, rule.trigger.timeleft, true)
    end
end

local function ClearPending(id)
    for _, entry in pairs(pending[id] or {}) do
        if entry.handle then entry.handle:Cancel() end
    end
    pending[id] = nil
end

local function TimerAt(scheduler, id)
    local all = scheduler:GetActiveTimers()
    return type(all) == "table" and all[id] or nil
end

-- A trash timer's castTime is when ExBoss expects the ability ready again; each rule fires timeleft before it.
local function Observe(scheduler, id)
    if not running or type(id) ~= "number" then return end
    local timer = TimerAt(scheduler, id)
    if type(timer) ~= "table" or timer.source ~= "trash" or type(timer.spellID) ~= "number"
        or type(timer.castTime) ~= "number" then return end
    local rules = I.Rules(false)
    local at, generation = timer.castTime, revision
    local anchor
    if timer.trashFixedCombatTimeline == true then
        anchor = at
    elseif type(timer.trashRuntime) == "table" and type(timer.trashRuntime.nextSpellAnchorAt) == "table" then
        anchor = tonumber(timer.trashRuntime.nextSpellAnchorAt[timer.spellID])
    end
    for uid, rule in pairs(rules or {}) do
        local prior = delivered[timer] and delivered[timer][rule]
        -- A new anchor is a new cast cycle. Without one, a corrected deadline stays quiet until the
        -- cycle already announced has ended.
        local announced = prior and ((anchor ~= nil and prior.anchor == anchor)
            or (anchor == nil and (prior.at == at or GetTime() < prior.at)))
        if announced then prior.at = at end
        if not announced and I.Eligible(rule, "exboss") and rule.trigger.spellID == timer.spellID then
            local old = pending[id] and pending[id][uid]
            if not old or old.at ~= at or old.anchor ~= anchor or old.rule ~= rule then
                if old and old.handle then old.handle:Cancel() end
                local entry = { at = at, anchor = anchor, rule = rule }
                pending[id] = pending[id] or {}
                pending[id][uid] = entry
                if at > GetTime() then
                    entry.handle = C_Timer.NewTimer(math.max(MIN_DELAY, at - GetTime() - rule.trigger.timeleft),
                        function()
                            entry.handle = nil
                            local current = TimerAt(scheduler, id)
                            if not running or revision ~= generation or I.Rules(false) ~= rules or rules[uid] ~= rule
                                or not I.Eligible(rule, "exboss") or not pending[id] or pending[id][uid] ~= entry
                                or current ~= timer or current.castTime ~= at or current.source ~= "trash" then
                                return
                            end
                            delivered[timer] = delivered[timer] or setmetatable({}, { __mode = "k" })
                            delivered[timer][rule] = { at = at, anchor = anchor }
                            I.Display(rule, at - GetTime())
                        end)
                end
            end
        end
    end
end

local function Engine()
    local scheduler = ExBoss and ExBoss.Timeline and ExBoss.Timeline.Scheduler
    if scheduler and scheduler.GetActiveTimers and scheduler.RegisterTrashLocalTimer
        and scheduler._RemoveActiveTimerByID then
        return scheduler
    end
end

-- Post-hooks on ExBoss's scheduler only: nothing of its is replaced or written to.
local function Connect()
    local scheduler = Engine()
    if hooked and hooked ~= scheduler then
        I.trashStatus = TEXT_ENGINE_CHANGED
        return
    end
    if not hooked then
        hooked = scheduler
        hooksecurefunc(scheduler, "RegisterTrashLocalTimer", function(self, runtime, _, spell)
            if running and type(runtime) == "table" and type(spell) == "table"
                and type(runtime.localTimerIDsBySpellID) == "table" then
                Observe(self, runtime.localTimerIDsBySpellID[spell.spellID])
            end
        end)
        -- Fixed combat timelines advance in place without RegisterTrashLocalTimer.
        if scheduler._AdvanceTrashFixedCombatTimeline then
            hooksecurefunc(scheduler, "_AdvanceTrashFixedCombatTimeline", function(self, timer)
                if running and type(timer) == "table" then Observe(self, timer.id) end
            end)
        end
        hooksecurefunc(scheduler, "_RemoveActiveTimerByID", function(_, id)
            if running then ClearPending(id) end
        end)
    end
    I.trashStatus = TEXT_CONNECTED
    for id in pairs(scheduler:GetActiveTimers() or {}) do Observe(scheduler, id) end
end

local function Restricted()
    local state, kind = C_RestrictedActions.GetAddOnRestrictionState, Enum.AddOnRestrictionType
    local inactive = Enum.AddOnRestrictionState.Inactive
    return InCombatLockdown() or Reminders.Timeline.InEncounter()
        or state(kind.Combat) ~= inactive or state(kind.Encounter) ~= inactive
end

local function RacialReady(spellID)
    if not C_SpellBook.IsSpellKnown(spellID) or UnitIsDeadOrGhost("player") then return false end
    local cd = C_Spell.GetSpellCooldown(spellID)
    return cd ~= nil and cd.isActive == false and cd.isEnabled == true and C_Spell.IsSpellUsable(spellID) == true
end

local function RacialStatus()
    local parts = {}
    for key, racial in pairs(RACIALS) do
        local st = racialState[key]
        if st.owned and st.muted then parts[#parts + 1] = TEXT_NOT_READY:format(racial.name) end
    end
    table.sort(parts)
    I.racialStatus = #parts > 0 and table.concat(parts, "  ") or nil
end

local function UpdateRacial(key)
    local st = racialState[key]
    if not st.owned then return end
    local muted = not (st.enabled and RacialReady(RACIALS[key].spellID))
    if muted == st.muted then return end
    local path = UI.SoundPathFor(key)
    if muted then MuteSoundFile(path) else UnmuteSoundFile(path) end
    st.muted = muted
    RacialStatus()
    if I.OnStatusChanged then I.OnStatusChanged() end
end

local function SetRacialEnabled(key, enabled)
    racialState[key].enabled = enabled
    local any = false
    for k in pairs(RACIALS) do any = any or racialState[k].enabled == true end
    if any ~= racialEventsOn then
        racialEventsOn = any
        for _, event in ipairs(RACIAL_EVENTS) do
            if any then events:RegisterEvent(event) else events:UnregisterEvent(event) end
        end
    end
    UpdateRacial(key)
end

-- The game only takes aura sound changes outside combat and encounters; until then the old set stays.
local function RefreshSounds()
    for key in pairs(RACIALS) do SetRacialEnabled(key, false) end
    local wanted, missing = {}, false
    for _, rule in pairs(I.Rules(false) or {}) do
        if I.Eligible(rule, "auraSound") then
            local t, path = rule.trigger, UI.SoundPathFor(rule.display.sound)
            local gated = RACIALS[rule.display.sound] and rule.display.sound or nil
            if type(path) == "string" and path ~= "" then
                for _, unit in ipairs(UNITS[t.target]) do
                    wanted[unit .. ":" .. t.spellID .. ":" .. t.auraEvent .. ":" .. path] = {
                        trigger = Enum.UnitAuraSoundTrigger[t.auraEvent], gated = gated, rule = rule,
                        info = { unitToken = unit, spellID = t.spellID, soundFileName = path,
                            outputChannel = "Master" } }
                end
            else
                missing = true
            end
        end
    end
    if Restricted() then
        local matched, any = true, false
        for key in pairs(gatedSounds) do
            any = true
            if not (wanted[key] and wanted[key].gated) then matched = false end
        end
        for key, request in pairs(wanted) do
            if request.gated and not gatedSounds[key] then matched = false end
        end
        for key in pairs(RACIALS) do SetRacialEnabled(key, any and matched) end
        I.auraStatus = TEXT_PENDING
        return
    end
    for key, id in pairs(sounds) do
        if not wanted[key] then
            C_UnitAuras.RemoveAuraSound(id)
            sounds[key], gatedSounds[key] = nil, nil
        end
    end
    local count, refused, live, counted = 0, false, {}, {}
    for key, request in pairs(wanted) do
        if request.gated then racialState[request.gated].owned = true end
        sounds[key] = sounds[key] or C_UnitAuras.AddAuraSound(request.trigger, request.info)
        if not sounds[key] then
            refused = true
        elseif not counted[request.rule] then
            counted[request.rule], count = true, count + 1
        end
        if sounds[key] and request.gated then
            live[request.gated] = true
            gatedSounds[key] = request.gated
        end
    end
    for key in pairs(RACIALS) do
        SetRacialEnabled(key, live[key] == true)
        local st = racialState[key]
        -- A racial nothing is set for any more must not leave its file muted for anything else that plays it.
        if not live[key] and st.owned then
            UnmuteSoundFile(UI.SoundPathFor(key))
            st.owned, st.muted = nil, nil
        end
    end
    RacialStatus()
    I.auraStatus = missing and TEXT_MISSING or refused and TEXT_REFUSED or TEXT_ACTIVE:format(count)
end

function I.Refresh()
    revision = revision + 1
    running = false
    for id in pairs(pending) do ClearPending(id) end
    local instanceID = select(8, GetInstanceInfo())
    local ours, watch = Reminders.TRASH[instanceID] ~= nil, false
    local shown = ours and (Reminders.TrashIcons.Enabled() or Reminders.TrashBars.Enabled())
    for _, rule in pairs(I.Rules(false) or {}) do
        if I.Eligible(rule, "exboss") then
            if not ours then
                running = true
            elseif Reminders.Trash.Times(instanceID, rule.trigger.spellID) then
                watch = true
            end
        end
    end
    Reminders.Trash.Watch((watch or shown) and instanceID or nil)
    if ours then
        I.trashStatus = watch and TEXT_CONNECTED or TEXT_NO_RULES
    elseif not running then
        I.trashStatus = TEXT_NO_RULES
    elseif Engine() then
        Connect()
    else
        I.trashStatus = TEXT_NO_ENGINE
    end
    RefreshSounds()
    if I.OnStatusChanged then I.OnStatusChanged() end
end

-- Whether a trash alert is for a cast in one of our own dungeons that we have no timing for, so it can never fire.
function I.Untimed(rule)
    local t = rule.trigger
    return t.type == "exboss" and Reminders.TRASH[t.mapID] ~= nil and not Reminders.Trash.Times(t.mapID, t.spellID)
end

function I.NewKey(rules)
    local index = 1
    while rules["i" .. index] do index = index + 1 end
    return "i" .. index
end

function I.Save(uid, rule)
    local rules = I.Rules(true)
    uid = uid or I.NewKey(rules)
    rules[uid] = rule
    I.Refresh()
    return uid
end

-- The same ability watched the same way in the same place; more than one rule per ability is allowed.
local function RuleKey(r)
    local t = r.trigger
    return table.concat({ tostring(t.type), tostring(t.spellID), tostring(t.mapID), tostring(t.target),
        tostring(t.auraEvent), tostring(t.timeleft) }, ":")
end

local function OfKind(rule, kind)
    return type(rule) == "table" and type(rule.trigger) == "table" and rule.trigger.type == kind
end

function I.SpecsWithRules(kind)
    local mine, out = tostring(ns.CurrentSpec()), {}
    for spec, rules in pairs(ns.DB().integrationRules or {}) do
        if spec ~= mine and type(rules) == "table" then
            local n = 0
            for _, r in pairs(rules) do if OfKind(r, kind) then n = n + 1 end end
            if n > 0 then
                local _, name = GetSpecializationInfoByID(tonumber(spec) or 0)
                out[#out + 1] = { key = spec, name = name or spec, total = n }
            end
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- Additive: a rule this spec already has is left alone. Copies land on fresh uids.
function I.CopyFromSpec(spec, kind)
    local src = I.Rules(false, spec)
    if not src then return 0, 0 end
    local dst, have = I.Rules(true), {}
    for _, r in pairs(dst) do
        if OfKind(r, kind) then have[RuleKey(r)] = true end
    end
    local uids = {}
    for uid in pairs(src) do uids[#uids + 1] = tostring(uid) end
    table.sort(uids)
    local copied, skipped, index = 0, 0, 1
    for _, uid in ipairs(uids) do
        local r = src[uid]
        if OfKind(r, kind) and I.Valid(r) then
            if have[RuleKey(r)] then
                skipped = skipped + 1
            else
                while dst["i" .. index] do index = index + 1 end
                local copy = CopyTable(r)
                copy.preset = Reminders.Pick.SamePreset(r.preset, tostring(spec))
                dst["i" .. index] = copy
                have[RuleKey(r)], copied = true, copied + 1
            end
        end
    end
    if copied > 0 then I.Refresh() end
    return copied, skipped
end

events = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "ENCOUNTER_END",
    "PLAYER_SPECIALIZATION_CHANGED", "ADDON_LOADED", "ADDON_RESTRICTION_STATE_CHANGED" }) do
    events:RegisterEvent(event)
end
local RACIAL_EVENT = {}
for _, event in ipairs(RACIAL_EVENTS) do RACIAL_EVENT[event] = true end
events:SetScript("OnEvent", function(_, event, arg, state)
    if RACIAL_EVENT[event] then
        for key in pairs(RACIALS) do UpdateRacial(key) end
        return
    end
    if event == "ADDON_LOADED" and arg ~= "EXBoss" then return end
    if event == "PLAYER_SPECIALIZATION_CHANGED" and arg ~= "player" then return end
    if event == "ADDON_RESTRICTION_STATE_CHANGED" and ((arg ~= Enum.AddOnRestrictionType.Combat
        and arg ~= Enum.AddOnRestrictionType.Encounter) or state ~= Enum.AddOnRestrictionState.Inactive) then
        return
    end
    I.Refresh()
end)

S.OnChange(function(key)
    if key == "enabled" or key == "trashIcons" or key == "trashBars" then I.Refresh() end
end)
ns.OnApply(I.Refresh)
hooksecurefunc(Reminders, "SetHealerRemindersEnabled", I.Refresh)
