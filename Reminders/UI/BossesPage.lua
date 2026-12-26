-- BossesPage.lua: Bosses > Dungeon Bosses and Raid Bosses: a boss's fight, what you would press for it, and the settings
-- of the ability that is picked.
local ns = _G.NaowhSmartReminders

local UI = ns.UI
local T = ns.THEME
local Reminders = ns.Reminders
local S = Reminders.Settings

local JOURNAL = "Blizzard_EncounterJournal"
local MAX_BOSSES, MAX_RAIDS = 40, 20
local SECTION_DEPTH, SECTION_GUARD = 12, 200
local RESCRAPE_DELAY = 2
local GAP, PAD = 14, 16
local HEADER = { sub = 42, tabs = 66, tabH = 44, tabGap = 6, portraitW = 72, portraitH = 36, tabRoom = 26, tight = 150 }
local TILE_W, TILE_H, TILE_GAP = 236, 74, 8
local DETAIL_SHARE, DETAIL_H, DETAIL_ICON, ROWS_TOP = 0.56, 312, 38, 104
local SPEEDS = { 1, 2, 4 }
local DETAIL_TABS_Y = -PAD - DETAIL_ICON - 12
local PREVIEW_ROOM = 60
local PORTRAIT_FALLBACK = "Interface\\EncounterJournal\\UI-EJ-BOSS-Default"
local PICK_ROW_H = 28
local CHOICE_ROW_H, CHOICE_LIST_H = 24, 120
local LEAD_MIN, LEAD_MAX = -30, 10
local DEFAULT = "_default"
local REMOVE_RED = { r = 1, g = 0.38, b = 0.38 }

-- Journal section icon flags, as the Adventure Guide labels them.
local FLAG_LABELS = {
    [0] = "Tank", [1] = "Dps", [2] = "Healer", [3] = "Heroic", [4] = "Deadly",
    [5] = "Important", [6] = "Interruptible", [7] = "Magic", [13] = "Bleed",
}
local ROLE_COLOR = { Tank = "|cffF0A830", Dps = "|cffFF6060", Healer = "|cff6DD09A" }
local TANK_HIT_TAG = "  |cff0091ed[tank hit]|r"

local TEXT_NO_DESCRIPTION = "|cff9a9ea6" .. ns.L("No description in the journal.") .. "|r"
local TEXT_SWITCH_ON = ns.L("switch Smart Reminders on first.")
local TEXT_UNTIMED = ns.L("Can't fire: we have no timing for it. Boss Timers From can use BigWigs or DBM instead.")
local TEXT_HEALER_OFF = ns.L("Can't fire: it is a Healer Reminder, and those are off under General.")
local TEXT_TOGGLED_OFF = ns.L("this ability is switched off for this boss, so it will not call out.")
local TEXT_NOTHING_TO_CALL = ns.L("nothing on that preset is talented and ready, so there is nothing to call.")
local TEXT_NO_SOUND = ns.L("this ability is sound only, but has no sound, and Alert Sound is None on the Sound page.")
local TEXT_CALLED = ns.L("%d of %d abilities called")
local TEXT_READY = ns.L("%d of %d casts have a defensive ready")
local TEXT_AHEAD = ns.L("%d seconds before it lands")
local TEXT_BEHIND = ns.L("%d seconds after it lands")
local COUNTS = { none = "Off", screen = "On Screen", voice = "Aloud", both = "On Screen and Aloud" }
local COUNT_ORDER = { "none", "screen", "voice", "both" }
local COUNT_LETTERS, TEXT_LETTERS = 40, 80
local TEXT_COPIED = ns.L("copied |cff0091ed%d|r abilities and reminders from %s%s.")
local TEXT_LEFT_ALONE = ns.L(", left %d already here alone")

local cache, rescrapeQueued
local optionCache = {}
local selectedInstance, selectedBoss, selectedAbility = {}, {}, {}
local detailTab = "call"

local function Refresh()
    UI:RefreshPage(true)
end

local function Changed()
    Reminders.RefreshAbilityColors()
    Refresh()
end

local function JournalBusy()
    return EncounterJournal ~= nil and EncounterJournal:IsShown()
end

-- The journal repeats an ability under its overview, role advice and stages; each spell is listed once.
local function WalkSections(id, out, depth, seen)
    if not id or depth > SECTION_DEPTH then return end
    local guard = 0
    while id and guard < SECTION_GUARD do
        guard = guard + 1
        local info = C_EncounterJournal.GetSectionInfo(id)
        if not info then break end
        local labels = {}
        for _, flag in ipairs(C_EncounterJournal.GetSectionIconFlags(id) or {}) do
            labels[#labels + 1] = FLAG_LABELS[flag]
        end
        local sid = info.spellID
        if sid and sid > 0 and info.title and info.title ~= "" and not C_Spell.IsSpellPassive(sid) then
            local entry = seen[sid]
            if not entry then
                entry = { title = info.title, spellID = sid, icon = info.abilityIcon, labels = {} }
                seen[sid] = entry
                out[#out + 1] = entry
            end
            if (not entry.description or entry.description == "") and info.description ~= "" then
                entry.description = info.description
            end
            for _, label in ipairs(labels) do
                if not tContains(entry.labels, label) then entry.labels[#entry.labels + 1] = label end
            end
        end
        WalkSections(info.firstChildSectionID, out, depth + 1, seen)
        id = info.siblingSectionID
    end
end

-- mapID is the instance map ID, which BigWigs loads its content packs by.
local function ScrapeInstance(instanceID, name, isRaid, mapID)
    local entry = { id = instanceID, name = name, isRaid = isRaid, mapID = mapID, bosses = {} }
    EJ_SelectInstance(instanceID)
    for i = 1, MAX_BOSSES do
        local bossName, _, bossID = EJ_GetEncounterInfoByIndex(i)
        if not bossName then break end
        local _, _, _, rootSection, _, _, encounterID = EJ_GetEncounterInfo(bossID)
        local abilities = {}
        WalkSections(rootSection, abilities, 1, {})
        local _, _, _, _, portrait = EJ_GetCreatureInfo(1, bossID)
        entry.bosses[#entry.bosses + 1] = { name = bossName, encounterID = encounterID, abilities = abilities,
            portrait = portrait or PORTRAIT_FALLBACK }
    end
    return entry
end

-- The season's dungeons and the current tier's raids. Scraping moves the journal's selection, so not while it is open.
local function Scrape(force)
    if cache and not force then return cache end
    local fresh = not C_AddOns.IsAddOnLoaded(JOURNAL)
    if fresh then C_AddOns.LoadAddOn(JOURNAL) end
    if JournalBusy() then return nil end
    local tier = EJ_GetCurrentTier()
    local out = {}
    for _, mapID in ipairs(C_ChallengeMode.GetMapTable() or {}) do
        local name, _, _, _, _, gameMapID = C_ChallengeMode.GetMapUIInfo(mapID)
        local journalID = gameMapID and C_EncounterJournal.GetInstanceForGameMap(gameMapID)
        if journalID then out[#out + 1] = ScrapeInstance(journalID, name, false, gameMapID) end
    end
    EJ_SelectTier(tier)
    for i = 1, MAX_RAIDS do
        local instanceID, name = EJ_GetInstanceByIndex(i, true)
        if not instanceID then break end
        local mapID = select(10, EJ_GetInstanceInfo(instanceID))
        out[#out + 1] = ScrapeInstance(instanceID, name, true, mapID)
    end
    EJ_SelectTier(tier)
    cache = out
    -- A journal loaded this instant can still be filling in its text; one quiet re-read a moment later catches up.
    if fresh and not rescrapeQueued then
        rescrapeQueued = true
        C_Timer.After(RESCRAPE_DELAY, function()
            rescrapeQueued = false
            if JournalBusy() then return end
            Scrape(true)
            Refresh()
        end)
    end
    return cache
end

-- A content pack's !Options.lua indexes the BigWigs global while it loads, so the core has to be up first.
local function BossModCoreUp()
    if _G.BigWigs then return true end
    C_AddOns.LoadAddOn("BigWigs_Core")
    return _G.BigWigs ~= nil
end

-- The boss module's option list: the IDs the boss mod hook will actually send, with the stage each sits under.
local function OptionList(enc, mapID)
    if not enc then return nil end
    local cached = optionCache[enc]
    if cached ~= nil then return cached or nil end
    -- Not cached when the core will not load: it comes up by itself once the player zones into an instance.
    if not (BigWigsLoader and mapID and BossModCoreUp()) then return nil end
    BigWigsLoader:LoadZone(mapID)
    local module
    for _, m in _G.BigWigs:IterateBossModules() do
        if m:IsEncounterID(enc) then
            module = m
            break
        end
    end
    if module and module.SetupOptions then module:SetupOptions() end
    local toggles = module and module.toggleOptions
    local list, seen, stage = {}, {}, nil
    -- Entries are IDs or {id, flags...}; string keys ("stages", "berserk") are not abilities.
    for _, opt in ipairs(toggles or {}) do
        if type(opt) == "table" then opt = opt[1] end
        local header = module.optionHeaders and module.optionHeaders[opt]
        if header ~= nil then stage = tostring(header) end
        if type(opt) == "number" and opt > 0 and not seen[opt] then
            seen[opt] = true
            list[#list + 1] = { id = opt, stage = stage }
        end
    end
    optionCache[enc] = #list > 0 and list or false
    return optionCache[enc] or nil
end

-- The journal can list an ability under another spell ID than the one it is timed by; the timed one is what fires.
local function TimedAbilities(boss)
    local timed, known, fires = {}, {}, {}
    for _, a in ipairs(boss.abilities) do known[a.spellID] = true end
    for _, list in pairs(Reminders.TIMELINE[boss.encounterID] or {}) do
        for _, ability in ipairs(list) do
            local sid = ability.spellID
            if sid and known[sid] then fires[sid] = true end
            local name = sid and not known[sid] and C_Spell.GetSpellName(sid)
            if name then timed[name] = sid end
        end
    end
    if not next(timed) then return boss.abilities end
    local out = {}
    for _, a in ipairs(boss.abilities) do
        local sid = timed[a.title]
        if not sid or fires[a.spellID] then out[#out + 1] = a end
        if sid then
            local copy = CopyTable(a)
            copy.spellID = sid
            out[#out + 1] = copy
            timed[a.title] = nil
        end
    end
    return out
end

-- With a boss module installed, its option list is the ability list; the journal entry for the same
-- mechanic, matched by spell ID then name (the two ID spaces do not always agree), adds text, icon and roles.
local function Available(boss, mapID)
    local opts = OptionList(boss.encounterID, mapID)
    if not opts then return TimedAbilities(boss) end
    local byId, byName = {}, {}
    for _, a in ipairs(boss.abilities) do
        byId[a.spellID] = a
        byName[a.title] = byName[a.title] or a
    end
    local list = {}
    for _, opt in ipairs(opts) do
        local name = C_Spell.GetSpellName(opt.id)
        local j = byId[opt.id] or (name and byName[name])
        local desc = j and j.description
        if not desc or desc == "" then desc = C_Spell.GetSpellDescription(opt.id) end
        list[#list + 1] = {
            title = (j and j.title) or name or ns.L("Spell %d"):format(opt.id),
            spellID = opt.id,
            icon = (j and j.icon) or C_Spell.GetSpellTexture(opt.id),
            labels = j and j.labels or {},
            description = desc,
            stage = opt.stage,
        }
    end
    return list
end

local function StageHeading(parent, y, ability, last)
    if not ability.stage or ability.stage == last then return y, last end
    local head = UI.KeepFont(parent, "stage", 11, nil, T.muted)
    head:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, y - 6)
    head:SetText(ability.stage)
    return y - 24, ability.stage
end

local function SpecKey()
    return tostring((ns.CurrentSpec()))
end

local function SpecName(key)
    local _, name = GetSpecializationInfoByID(tonumber(key))
    return name or key
end

-- profile.abilityBindings[spec][encounterID][spellID] = { enabled, preset, leadTime, external,
-- healerReminder, sound, text, countdown, countdownText, abilityType, mode }. mode "sound" only plays the sound.
-- countdownText is the short name on the callout and the countdown.
local function Bindings(enc, create)
    local db, spec, key = ns.DB(), SpecKey(), tostring(enc)
    if create then
        db.abilityBindings = db.abilityBindings or {}
        db.abilityBindings[spec] = db.abilityBindings[spec] or {}
        db.abilityBindings[spec][key] = db.abilityBindings[spec][key] or {}
    end
    local bySpec = db.abilityBindings and db.abilityBindings[spec]
    return bySpec and bySpec[key]
end

local function Binding(enc, sid)
    local bindings = Bindings(enc, false)
    return bindings and bindings[sid]
end

-- Whatever is saved for the boss is listed too, so anything that can call out can be seen and removed.
local function Abilities(boss, mapID)
    local out, listed, journal, saved = {}, {}, {}, {}
    for _, a in ipairs(boss.abilities) do journal[a.spellID] = a end
    for i, a in ipairs(Available(boss, mapID)) do out[i], listed[a.spellID] = a, true end
    for sid, binding in pairs(boss.encounterID and Bindings(boss.encounterID, false) or {}) do
        if not listed[sid] and not binding.removed and binding.mode ~= "custom" then saved[#saved + 1] = sid end
    end
    table.sort(saved)
    for _, sid in ipairs(saved) do
        out[#out + 1] = journal[sid] or { title = C_Spell.GetSpellName(sid) or ns.L("Spell %d"):format(sid),
            spellID = sid, icon = C_Spell.GetSpellTexture(sid), labels = {},
            description = C_Spell.GetSpellDescription(sid) }
    end
    return out
end

-- An ability our data lists is on the boss until removed, and stays as { removed = true } so it no longer fires.
local function OnBoss(enc, sid)
    local binding = Binding(enc, sid)
    if binding then return not binding.removed end
    return Reminders.Timeline.Lists(enc, sid)
end

local function AddAbility(enc, sid)
    local bindings = Bindings(enc, true)
    bindings[sid] = bindings[sid] or {}
    bindings[sid].enabled, bindings[sid].removed = true, nil
    return bindings[sid]
end

local function RemoveAbility(enc, sid)
    if Reminders.Timeline.Lists(enc, sid) then
        Bindings(enc, true)[sid] = { removed = true }
        return
    end
    local bindings = Bindings(enc, false)
    if bindings then bindings[sid] = nil end
end

-- spec: this one when left out.
local function Presets(spec)
    local presets = ns.DB().presets
    return presets and presets[spec and tostring(spec) or SpecKey()]
end

local function PresetChoices(spec)
    local values, order = {}, {}
    for key, preset in pairs(Presets(spec) or {}) do
        values[key] = preset.name or key
        order[#order + 1] = key
    end
    table.sort(order)
    return values, order
end

local function ActivePreset(spec)
    local active = ns.DB().activePreset
    return active and active[spec and tostring(spec) or SpecKey()]
end

-- profile.bossPreset["spec:encounterID"] = presetKey, the same keys 1.x saved.
local function BossPreset(enc)
    local picked = ns.DB().bossPreset
    local key = picked and picked[SpecKey() .. ":" .. tostring(enc)]
    local presets = Presets()
    return presets and presets[key] and key or nil
end

local function SetBossPreset(enc, key)
    local db = ns.DB()
    db.bossPreset = db.bossPreset or {}
    db.bossPreset[SpecKey() .. ":" .. tostring(enc)] = key
end

-- Whether an ability is switched on for the boss, saved or from our data.
local function IsOn(enc, sid)
    local binding = Binding(enc, sid)
    if binding then return binding.enabled == true end
    return Reminders.Timeline.Lists(enc, sid) and not Reminders.SkipsTank(sid)
end

local function SetOn(enc, sid, on)
    if on or OnBoss(enc, sid) then AddAbility(enc, sid).enabled = on end
end

-- Changes one of an ability's settings without switching it on or off.
local function SetOption(enc, sid, key, value)
    local on = IsOn(enc, sid)
    local binding = AddAbility(enc, sid)
    binding.enabled, binding[key] = on, value
end

local function BossOn(enc)
    local off = ns.DB().bossOff
    return not (off and off[tostring(enc)])
end

local function SetBossOn(enc, on)
    local db = ns.DB()
    db.bossOff = db.bossOff or {}
    db.bossOff[tostring(enc)] = not on or nil
end

local function Instances(isRaid)
    local list = {}
    for _, inst in ipairs(Scrape(false) or {}) do
        if inst.isRaid == isRaid then list[#list + 1] = inst end
    end
    return list
end

-- The instance and boss picked on the page, the first ones until then.
local function Picked(isRaid)
    local list = Instances(isRaid)
    local inst = list[1]
    for _, each in ipairs(list) do
        if each.id == selectedInstance[isRaid] then inst = each end
    end
    return inst, inst and inst.bosses[selectedBoss[inst.id] or 1]
end

local function EncounterSet(isRaid)
    local set = {}
    for _, inst in ipairs(Scrape(false) or {}) do
        if inst.isRaid == isRaid then
            for _, boss in ipairs(inst.bosses) do set[tostring(boss.encounterID)] = true end
        end
    end
    return set
end

-- { [spec] = { total, here } }: the abilities and custom reminders each spec has saved inside encSet, in all and on enc.
local function SpecCounts(enc, encSet)
    local counts = {}
    local function Count(spec, key)
        if not encSet[key] then return end
        counts[spec] = counts[spec] or { total = 0, here = 0 }
        counts[spec].total = counts[spec].total + 1
        if key == tostring(enc) then counts[spec].here = counts[spec].here + 1 end
    end
    for spec, byEnc in pairs(ns.DB().abilityBindings or {}) do
        for key, bySpell in pairs(byEnc) do
            for _, binding in pairs(bySpell) do
                if not binding.removed then Count(spec, key) end
            end
        end
    end
    for key, set in pairs(ns.DB().customReminders or {}) do
        for _, r in pairs(set) do
            if r.specID and r.trigger then Count(tostring(r.specID), key) end
        end
    end
    return counts
end

local function OtherSpecs(enc, encSet)
    local mine, out = SpecKey(), {}
    for spec, count in pairs(SpecCounts(enc, encSet)) do
        if spec ~= mine then
            out[#out + 1] = { key = spec, name = SpecName(spec), total = count.total, here = count.here }
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

local function TriggerKey(r)
    return r.trigger.type .. ":" .. tostring(r.trigger.spellID)
end

-- A trigger this spec already has a reminder for is left alone, as an ability it already has is.
local function CopyReminders(from, enc, encSet)
    local mine = ns.CurrentSpec()
    local copied, skipped = 0, 0
    for key, set in pairs(ns.DB().customReminders or {}) do
        if encSet[key] and (not enc or key == tostring(enc)) then
            local have, fresh = {}, {}
            for _, r in pairs(set) do
                if r.trigger and (not r.specID or r.specID == mine) then have[TriggerKey(r)] = true end
            end
            for _, r in pairs(set) do
                if r.trigger and tostring(r.specID) == from then
                    if have[TriggerKey(r)] then
                        skipped = skipped + 1
                    else
                        local copy = CopyTable(r)
                        copy.specID = mine
                        copy.preset = Reminders.Pick.SamePreset(r.preset, from) or ActivePreset()
                        fresh[#fresh + 1] = copy
                    end
                end
            end
            for _, copy in ipairs(fresh) do
                copied = copied + 1
                set["c" .. math.floor(GetTime() * 1000) .. "-" .. copied] = copy
            end
        end
    end
    return copied, skipped
end

-- Additive: an ability this spec already has is left as it is. enc limits the copy to one boss.
local function CopyFrom(from, enc, encSet)
    local all = ns.DB().abilityBindings or {}
    local copied, skipped = CopyReminders(from, enc, encSet)
    for key, bySpell in pairs(all[from] or {}) do
        if encSet[key] and (not enc or key == tostring(enc)) then
            local dst = Bindings(tonumber(key), true)
            for sid, binding in pairs(bySpell) do
                if dst[sid] then
                    skipped = skipped + 1
                else
                    dst[sid] = CopyTable(binding)
                    dst[sid].preset = Reminders.Pick.SamePreset(binding.preset, from)
                    copied = copied + 1
                end
            end
        end
    end
    return copied, skipped
end

local function SoundChoices(selected)
    local _, names, order = ns.SoundChoices()
    names[DEFAULT] = ns.L("Same as Usual")
    table.insert(order, 1, DEFAULT)
    return UI.KeepMissing(names, order, selected)
end

local function CountChoices()
    local values, order = { [DEFAULT] = ns.L("Same as Usual") }, { DEFAULT }
    for i, mode in ipairs(COUNT_ORDER) do values[mode], order[i + 1] = ns.L(COUNTS[mode]), mode end
    return values, order
end

-- An ability our data lists has no saved settings until it is changed; it is on. "sounds" are the ones we can time
-- that are not on the boss and have one of Naowh's calls.
local function Several(bosses, which, create)
    local out = {}
    for _, boss in ipairs(bosses) do
        local enc = boss.encounterID
        local saved = enc and Bindings(enc, create) or {}
        local function Add(sid, binding)
            if which == "sounds" then return end
            if which == "all" or (which == "on") == (binding.enabled == true) then
                out[#out + 1] = { saved = saved, key = sid, alert = binding, spellID = sid }
            end
        end
        for sid, binding in pairs(saved) do
            if not binding.removed and binding.mode ~= "custom" then Add(sid, binding) end
        end
        local listed, timed = {}, {}
        for _, list in pairs(Reminders.TIMELINE[enc] or {}) do
            for _, ability in ipairs(list) do
                local sid = ability.spellID
                if sid and not saved[sid] then
                    if ability.listed ~= false then listed[sid] = true else timed[sid] = true end
                end
            end
        end
        for sid in pairs(listed) do Add(sid, { enabled = not Reminders.SkipsTank(sid) }) end
        for sid in pairs(which == "sounds" and timed or {}) do
            local pick = not listed[sid] and Reminders.NaowhPick(sid)
            if pick then
                out[#out + 1] = { saved = saved, key = sid, spellID = sid,
                    alert = { enabled = true, mode = "sound", sound = pick } }
            end
        end
    end
    return out
end

local function ShowEditSeveral(isRaid, inst, boss)
    local Edit = Reminders.EditSeveral
    local every = {}
    for _, each in ipairs(Scrape(false) or {}) do
        if each.isRaid == isRaid then tAppendAll(every, each.bosses) end
    end
    local bosses = { boss = { boss }, instance = inst.bosses, all = every }
    local presets, order = PresetChoices()
    presets[DEFAULT] = ns.L("Each Boss's Own Preset")
    table.insert(order, 1, DEFAULT)
    local lead = Edit.Seconds("Warning Time", LEAD_MIN, LEAD_MAX,
        function(binding, v) binding.leadTime = v ~= DEFAULT and v or nil end)
    lead.values[DEFAULT] = ns.L("Same as Usual")
    table.insert(lead.order, 1, DEFAULT)
    local sounds, soundOrder = SoundChoices()
    local counts, countOrder = CountChoices()
    local kinds, kindOrder = Reminders.AbilityTypeChoices()
    Edit.Show({
        title = "Edit Several Boss Abilities",
        scopes = { boss = boss.name, instance = inst.name, all = ns.L(isRaid and "Every Raid" or "Every Dungeon") },
        scopeOrder = { "boss", "instance", "all" }, scope = "boss",
        which = { "all", "on", "off", Reminders.HasNaowhSounds() and "sounds" or nil },
        fields = {
            Edit.Switch("Enabled", function(binding, v) binding.enabled = v end),
            Edit.Switch("Healer Reminder", function(binding, v) binding.healerReminder = v or nil end),
            lead,
            Edit.Sound(sounds, soundOrder, function(binding, v) binding.sound = v ~= DEFAULT and v or nil end),
            Edit.Switch("Sound Only", function(binding, v) binding.mode = v and "sound" or nil end),
            { label = "Countdown", values = counts, order = countOrder,
              Set = function(binding, v) binding.countdown = v ~= DEFAULT and v or nil end },
            Edit.Text(),
            { label = "Color", values = kinds, order = kindOrder, Set = Reminders.SetAbilityType },
            { label = "Cooldown Preset", values = presets, order = order,
              Set = function(binding, v) binding.preset = v ~= DEFAULT and v or nil end },
            { label = "Call for an External", order = { DEFAULT, true, false },
              values = { [DEFAULT] = ns.L("Same as Cooldown Presets"), [true] = ns.L("On"), [false] = ns.L("Off") },
              Set = function(binding, v)
                  if v == DEFAULT then v = nil end
                  binding.external = v
              end },
        },
        Items = function(scope, which, create) return Several(bosses[scope], which, create) end,
        Changed = Changed,
    })
end

local function Test(enc, sid)
    if not S.Get("enabled") then return ns.Print(TEXT_SWITCH_ON) end
    local binding = Binding(enc, sid)
    if binding and not binding.enabled then return ns.Print(TEXT_TOGGLED_OFF) end
    local lead = binding and binding.leadTime or S.Get("leadTime")
    local function Call()
        if not Reminders.Timeline.Call("test", sid, binding, lead, enc) then
            ns.Print(binding and binding.mode == "sound" and TEXT_NO_SOUND or TEXT_NOTHING_TO_CALL)
        end
    end
    local length = math.max(lead, S.Get("countdownFrom"))
    if not Reminders.Countdown.Start("test", sid, binding, length, lead) then return Call() end
    C_Timer.After(length - lead, Call)
end

local function RoleTags(ability)
    local roles, rest = {}, {}
    for _, label in ipairs(ability.labels) do
        if ROLE_COLOR[label] then
            roles[#roles + 1] = ROLE_COLOR[label] .. ns.L(label) .. "|r"
        else
            rest[#rest + 1] = ns.L(label)
        end
    end
    return #roles > 0 and table.concat(roles, " ") or nil, #rest > 0 and table.concat(rest, ", ") or nil
end

local function NewPickRow(content)
    local row = CreateFrame("Frame", nil, content)
    row:SetHeight(PICK_ROW_H - 2)
    row.toggle = UI.BuildToggleControl(row, nil,
        function() return row.enc ~= nil and OnBoss(row.enc, row.sid) end,
        function(v)
            if v then AddAbility(row.enc, row.sid) else RemoveAbility(row.enc, row.sid) end
            Refresh()
        end)
    row.toggle:SetPoint("LEFT", row, "LEFT", 0, 0)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(20, 20)
    row.icon:SetPoint("LEFT", row.toggle, "RIGHT", 6, 0)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.label = ns.Font(row, 11)
    row.label:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
    row.label:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    row.label:SetJustifyH("LEFT")
    row.label:SetWordWrap(false)
    return row
end

local function NewPickScroll(panel)
    local scroll = UI.SlimScroll(panel)
    scroll.content = CreateFrame("Frame", nil, scroll)
    scroll:SetScrollChild(scroll.content)
    return scroll
end

local function NewChoiceRow(content)
    local row = CreateFrame("Button", nil, content)
    row:SetHeight(CHOICE_ROW_H)
    row.hl = ns.Solid(row, "BACKGROUND", T.accent, 0.14)
    row.hl:SetAllPoints()
    row.hl:Hide()
    row:SetScript("OnEnter", function(self) self.hl:Show() end)
    row:SetScript("OnLeave", function(self) self.hl:Hide() end)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(18, 18)
    row.icon:SetPoint("LEFT", 2, 0)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.label = ns.Font(row, 11)
    row.label:SetPoint("LEFT", 26, 0)
    row.label:SetPoint("RIGHT", -4, 0)
    row.label:SetJustifyH("LEFT")
    row.label:SetWordWrap(false)
    row:SetScript("OnClick", function(self) self.onPick() end)
    return row
end

-- The boss's abilities as a clickable list, for filling in a reminder's spell ID.
local function AbilityList(panel, x, y, width, inst, boss, onPick)
    local abilities = {}
    for _, ability in ipairs(Abilities(boss, inst.mapID)) do abilities[#abilities + 1] = ability end
    table.sort(abilities, function(a, b) return a.title < b.title end)
    local scroll = UI.Keep(panel, "abilityList", NewPickScroll)
    scroll:SetPoint("TOPLEFT", x, y)
    scroll:SetSize(width, CHOICE_LIST_H)
    local content = scroll.content
    content:SetSize(width, math.max(1, #abilities * CHOICE_ROW_H))
    UI.BeginReusableRows(content)
    for i, ability in ipairs(abilities) do
        local row = UI.Keep(content, "choice", NewChoiceRow)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * CHOICE_ROW_H)
        row:SetPoint("RIGHT")
        row.icon:SetTexture(ability.icon)
        row.label:SetText(ability.title)
        row.onPick = function() onPick(ability) end
    end
    local none = UI.KeepFont(content, "none", 11, nil, T.muted)
    none:SetPoint("TOPLEFT")
    none:SetShown(#abilities == 0)
    none:SetText(ns.L("No abilities listed for this boss. Enter a spell ID below."))
    return y - CHOICE_LIST_H - 10
end

-- Tick the journal abilities this boss should call a defensive for; unticking drops the ability and its settings.
local function ShowAbilityPicker(boss, abilities)
    local panelW = 460
    local dimmer, panel = ns.MakeModal(panelW, 560, "abilityPicker")
    local head = UI.KeepFont(panel, "head", 14, "OUTLINE")
    head:SetPoint("TOP", 0, -16)
    head:SetText(ns.L("Add Abilities"))
    local hint = UI.KeepFont(panel, "hint", 11, nil, T.muted)
    hint:SetPoint("TOPLEFT", 20, -42)
    hint:SetPoint("RIGHT", -20, 0)
    hint:SetJustifyH("LEFT")
    hint:SetWordWrap(true)
    hint:SetText(ns.L("Tick the abilities you want a defensive called for. Marked ones are known tank hits on "
        .. "this boss. Unticking one drops it from the boss, along with any warning time set up on it."))

    local scroll = UI.Keep(panel, "scroll", NewPickScroll)
    scroll:SetPoint("TOPLEFT", 20, -82)
    scroll:SetPoint("BOTTOMRIGHT", -40, 54)
    local content = scroll.content
    content:SetSize(panelW - 62, 1)
    UI.BeginReusableRows(content)
    local y, stage = 0
    for _, ability in ipairs(abilities) do
        y, stage = StageHeading(content, y, ability, stage)
        local row = UI.Keep(content, "pick", NewPickRow)
        row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
        row:SetPoint("RIGHT", content, "RIGHT", 0, 0)
        row.enc, row.sid = boss.encounterID, ability.spellID
        row.toggle._refreshValue()
        row.icon:SetTexture(ability.icon)
        local roles = RoleTags(ability)
        row.label:SetText(ability.title .. (roles and "  " .. roles or "")
            .. (Reminders.TANK_HITS[ability.spellID] and ns.L(TANK_HIT_TAG) or ""))
        y = y - PICK_ROW_H
    end
    if #abilities == 0 then
        local none = UI.KeepFont(content, "none", 11, nil, T.muted)
        none:SetPoint("TOPLEFT", 0, 0)
        none:SetText(ns.L("Nothing in the journal for this boss carries a spell ID."))
    end
    content:SetHeight(math.max(1, -y))
    UI.KeepButton(panel, "cancel", "Close", 100, 26, function() dimmer:Hide() end)
        :SetPoint("BOTTOM", panel, "BOTTOM", 0, 16)
    dimmer:Show()
end

-- Copy another spec's abilities; boss nil copies every boss on this page.
local function ShowCopy(isRaid, boss)
    local encSet = EncounterSet(isRaid)
    local enc = boss and boss.encounterID
    local specs = OtherSpecs(enc, encSet)
    local dimmer, panel = ns.MakeModal(420, 150 + math.max(1, #specs) * 30, "copyBindings")
    local all = not boss
    local head = UI.KeepFont(panel, "head", 14, "OUTLINE")
    head:SetPoint("TOP", 0, -16)
    head:SetText(ns.L(boss and "Copy Abilities From" or isRaid and "Copy Every Raid Boss From"
        or "Copy Every Dungeon Boss From"))
    local hint = UI.KeepFont(panel, "hint", 11, nil, T.muted)
    hint:SetPoint("TOPLEFT", 20, -46)
    hint:SetPoint("RIGHT", -20, 0)
    hint:SetJustifyH("LEFT")
    hint:SetWordWrap(true)
    hint:SetText(ns.L(#specs == 0 and "No other spec has any abilities saved yet."
        or "Anything this spec already has is left alone."))
    local y = -72
    local every = UI.Keep(panel, "every", function(p) return CreateFrame("Frame", nil, p) end)
    every:SetShown(boss ~= nil and #specs > 0)
    if every:IsShown() then
        every:SetPoint("TOPLEFT", 20, y)
        every:SetSize(380, 22)
        local toggle = UI.KeepToggle(every, "toggle", function() return all end, function(v) all = v end)
        toggle:SetPoint("LEFT")
        local label = UI.KeepFont(every, "label", 11)
        label:SetPoint("LEFT", toggle, "RIGHT", 8, 0)
        label:SetText(ns.L(isRaid and "Every raid boss, not just %s" or "Every dungeon boss, not just %s")
            :format(boss.name))
        y = y - 30
    end
    for _, spec in ipairs(specs) do
        local button = UI.KeepButton(panel, "spec", boss and spec.name or ("%s  (%d)"):format(spec.name, spec.total),
            200, 24, function()
                local copied, skipped = CopyFrom(spec.key, not all and enc or nil, encSet)
                ns.Print(TEXT_COPIED:format(copied, spec.name, skipped > 0 and TEXT_LEFT_ALONE:format(skipped) or ""))
                dimmer:Hide()
                Changed()
            end)
        button:SetPoint("TOPLEFT", 20, y)
        local count = UI.KeepFont(panel, "count", 11, nil, T.muted)
        count:SetPoint("LEFT", button, "RIGHT", 10, 0)
        count:SetText(ns.L("%d here, %d total"):format(spec.here, spec.total))
        y = y - 30
    end
    UI.KeepButton(panel, "cancel", "Cancel", 90, 26, function() dimmer:Hide() end)
        :SetPoint("BOTTOM", panel, "BOTTOM", 0, 16)
    dimmer:Show()
end

local function Tip(ability)
    local roles, rest = RoleTags(ability)
    local lines = {}
    if ability.stage then lines[1] = ability.stage end
    if roles or rest then lines[#lines + 1] = (roles or "") .. (roles and rest and "  " or "") .. (rest or "") end
    lines[#lines + 1] = ability.description and ability.description ~= "" and ability.description or TEXT_NO_DESCRIPTION
    return table.concat(lines, "\n\n")
end

-- Why an ability that is switched on is still never called.
local function Blocked(enc, sid)
    if not IsOn(enc, sid) then return nil end
    local binding = Binding(enc, sid)
    if binding and binding.healerReminder and not Reminders.HealerRemindersEnabled() then return TEXT_HEALER_OFF end
    if not Reminders.BossModSource() and not Reminders.Timeline.Timed(enc, sid) then return TEXT_UNTIMED end
end

-- How many of a boss's abilities are called, and how many are switched on but can't be. Goes by what is saved and our
-- data, so no boss mod has to load for it.
local function Called(enc)
    if not BossOn(enc) then return 0, 0 end
    local called, blocked, seen = 0, 0, {}
    local function Add(sid)
        if seen[sid] then return end
        seen[sid] = true
        if Blocked(enc, sid) then
            blocked = blocked + 1
        elseif Reminders.Timeline.Wanted(sid, enc) then
            called = called + 1
        end
    end
    for _, list in pairs(Reminders.TIMELINE[enc] or {}) do
        for _, ability in ipairs(list) do Add(ability.spellID) end
    end
    for sid in pairs(Bindings(enc, false) or {}) do Add(sid) end
    return called, blocked
end

local function Open(inst, index)
    selectedInstance[inst.isRaid], selectedBoss[inst.id] = inst.id, index or selectedBoss[inst.id]
    ns.OpenOptionsWindow(inst.isRaid and "Raid Bosses" or "Dungeon Bosses")
    UI:RefreshPage(true)
end

-- The boss's lanes: every ability on it, and every one our timings can place, switched on or not.
local function Lanes(boss, inst)
    local enc, out, casts, times = boss.encounterID, {}, Reminders.Rehearsal.Casts(boss.encounterID), {}
    for _, cast in ipairs(casts or {}) do times[cast.spellID] = cast.times end
    local function Add(ability)
        local sid = ability.spellID
        local kind, color = Reminders.AbilityType(sid)
        out[#out + 1] = { spellID = sid, title = ability.title, icon = ability.icon, tip = Tip(ability), kind = kind,
            color = color, on = IsOn(enc, sid), times = times[sid], roles = RoleTags(ability),
            blocked = Blocked(enc, sid) }
        times[sid] = nil
    end
    for _, ability in ipairs(Abilities(boss, inst.mapID)) do
        if OnBoss(enc, ability.spellID) or times[ability.spellID] then Add(ability) end
    end
    for _, cast in ipairs(casts or {}) do
        local sid = cast.spellID
        if times[sid] then
            Add({ title = C_Spell.GetSpellName(sid) or ns.L("Spell %d"):format(sid), spellID = sid, labels = {},
                icon = C_Spell.GetSpellTexture(sid), description = C_Spell.GetSpellDescription(sid) })
        end
    end
    return out, casts
end

local function Selected(enc, lanes)
    local first
    for _, ability in ipairs(lanes) do
        if ability.spellID == selectedAbility[enc] then return ability end
        if ability.on and not first then first = ability end
    end
    return first or lanes[1]
end

local function TimelineBar(panel, view, inst, boss, isRaid)
    local enc, Rehearsal = boss.encounterID, Reminders.Rehearsal
    local Timeline = Reminders.BossTimeline
    local function Place(widget, beside, gap)
        if beside then
            widget:SetPoint("RIGHT", beside, "LEFT", -gap, 0)
        else
            widget:SetPoint("RIGHT", panel, "TOPRIGHT", -PAD, -Timeline.BAR_H / 2)
        end
        return widget
    end
    local copy = Place(UI.KeepButton(panel, "copyBoss", "Copy From Spec", 122, 28, function() ShowCopy(isRaid, boss) end))
    ns.Tooltip(copy, "Copy From Spec", "Brings another spec's abilities for this boss over to this one. Abilities are "
        .. "saved per spec, so a spec you have not set up yet starts empty. Anything already set up here is left alone.")
    local several = Place(UI.KeepButton(panel, "editSeveral", "Edit Several", 104, 28,
        function() ShowEditSeveral(isRaid, inst, boss) end), copy, 8)
    ns.Tooltip(several, "Edit Several", "Makes the same change to many abilities at once, on this boss or on all of "
        .. "them.")
    local add = Place(UI.KeepButton(panel, "addAbility", "+ Add Ability", 112, 28,
        function() ShowAbilityPicker(boss, Abilities(boss, inst.mapID)) end), several, 8)
    if not view.length then return end

    local running = Rehearsal.Boss() == enc
    local rehearse = UI.KeepButton(panel, "rehearse", running and "Stop Rehearsal" or "Rehearse", 130, 30, function()
        if running then return Rehearsal.Stop() end
        if not S.Get("enabled") then return ns.Print(TEXT_SWITCH_ON) end
        Rehearsal.Start(enc, boss.name)
        Refresh()
    end)
    rehearse:SetPoint("LEFT", panel, "TOPLEFT", 14, -Timeline.BAR_H / 2)
    ns.PrimaryButton(rehearse)
    ns.Tooltip(rehearse, "Rehearse", ns.L("Plays this fight out of combat with every timer, countdown, sound and callout "
        .. "you have switched on. Raid and dungeon reminders set to the pull run too.") .. "\n\n"
        .. ns.L(Rehearsal.Recorded(enc) and "The times are from our own recording of this boss. Phases that depend on its "
            .. "health can come sooner or later for you."
            or "We have no full recording of this boss, so the order is a best guess and there are no phases."))
    local beside = rehearse
    for _, speed in ipairs(SPEEDS) do
        local button = UI.KeepButton(panel, "speed" .. speed, speed .. "x", 34, 26, function()
            Rehearsal.SetSpeed(speed)
            if running then Rehearsal.Start(enc, boss.name) end
            Refresh()
        end)
        button:SetPoint("LEFT", beside, "RIGHT", beside == rehearse and 10 or 4, 0)
        local color = Rehearsal.Speed() == speed and T.accent or T.line
        button._rest = color
        button._border:SetColor(color.r, color.g, color.b, 1)
        ns.Tooltip(button, "Rehearsal Speed", "How fast the fight plays. Callouts still come your usual number of "
            .. "seconds early. Changing it during a rehearsal starts the fight over.")
        beside = button
    end
    local length = UI.KeepFont(panel, "length", 13, nil, T.muted)
    length:SetPoint("LEFT", beside, "RIGHT", 12, 0)
    length:SetText(Timeline.Clock(view.length))

    local ready = 0
    for _, cast in ipairs(view.forecast) do
        if cast.pick then ready = ready + 1 end
    end
    if #view.forecast > 0 then
        local summary = Place(UI.KeepFont(panel, "summary", 13), add, 14)
        summary:SetPoint("LEFT", length, "RIGHT", 12, 0)
        summary:SetJustifyH("RIGHT")
        summary:SetWordWrap(false)
        summary:SetText(TEXT_READY:format(ready, #view.forecast))
        local c = ready == #view.forecast and T.fg or Reminders.BossTimeline.GOLD
        summary:SetTextColor(c.r, c.g, c.b, 1)
    end
end

local function DrawTimeline(host, inst, boss, isRaid)
    local enc = boss.encounterID
    local lanes, casts = Lanes(boss, inst)
    local selected = Selected(enc, lanes)
    local values, order = PresetChoices()
    if #order > 0 then
        local active = values[ActivePreset()]
        values[DEFAULT] = active and ns.L("Active (%s)"):format(active) or ns.L("Active Preset")
        table.insert(order, 1, DEFAULT)
    end
    local view = { enc = enc, abilities = lanes, length = casts and Reminders.Rehearsal.Length(enc),
        forecast = casts and Reminders.Forecast.Build(enc, casts) or {}, selected = selected and selected.spellID,
        presets = values, presetOrder = order,
        getPreset = function() return BossPreset(enc) or DEFAULT end,
        setPreset = function(v)
            SetBossPreset(enc, v ~= DEFAULT and v or nil)
            Refresh()
        end,
        onSelect = function(ability)
            selectedAbility[enc] = ability.spellID
            Refresh()
        end,
        onToggle = function(ability, on)
            selectedAbility[enc] = ability.spellID
            SetOn(enc, ability.spellID, on)
            Refresh()
        end }
    UI.BeginReusableRows(host)
    local panel = Reminders.BossTimeline.Build(host, view)
    TimelineBar(panel, view, inst, boss, isRaid)
    host:SetHeight(panel:GetHeight())
    return selected, view
end

local function TextRow(body, key, y, label, tip, letters, text, Set)
    local title = UI.KeepFont(body, key .. "Label", 14)
    title:SetPoint("TOPLEFT", 40, y - 17)
    title:SetText(ns.L(label))
    local box = UI.Keep(body, key, ns.NewEditBox)
    box:SetPoint("TOPRIGHT", -40, y - 12)
    box:SetSize(220, 26)
    box:SetMaxLetters(letters)
    box:SetScript("OnTextChanged", nil)
    box:SetText(text)
    box:SetScript("OnTextChanged", function(self) Set(strtrim(self:GetText())) end)
    ns.Tooltip(box, label, tip)
    return y - 50
end

-- Each setting saves as it changes. Set repaints the whole page; Live leaves the control being typed in or dragged alone.
local ROWS = {
    call = function(body, y, binding, Set, Live)
        local W, _, h = UI.Widgets
        local values, order = PresetChoices()
        values[DEFAULT] = ns.L("Same as the Boss")
        table.insert(order, 1, DEFAULT)
        local sounds, soundOrder = SoundChoices(binding.sound)
        _, h = W:DualRow(body, y,
            { type = "dropdown", text = ns.L("Cooldown Preset"), values = values, order = order,
              tooltip = ns.L("Calls out the highest defensive on this preset still ready when this ability lands."),
              getValue = function() return binding.preset or DEFAULT end,
              setValue = function(v) Set("preset", v ~= DEFAULT and v or nil) end })
        y = y - h
        _, h = W:DualRow(body, y,
            { type = "slider", text = ns.L("Warning Time"), min = LEAD_MIN, max = LEAD_MAX, step = 1,
              tooltip = ns.L("Seconds before the hit lands. Negative waits until that many seconds after it lands "
                  .. "instead, for a defensive that only matters once the mechanic is over."),
              getValue = function() return binding.leadTime or S.Get("leadTime") end,
              setValue = function(v) Live("leadTime", v ~= S.Get("leadTime") and v or nil) end })
        y = y - h
        _, h = W:DualRow(body, y,
            { type = "dropdown", text = ns.L("Sound"), values = sounds, order = soundOrder, preview = UI.PlaySoundKey,
              tooltip = ns.L("Plays when the callout is due, even with no defensive ready, in place of the Alert Sound "
                  .. "and the voice. Good for a word that names the mechanic, such as Frontal or Soak."),
              getValue = function() return binding.sound or DEFAULT end,
              setValue = function(v) Set("sound", v ~= DEFAULT and v or nil) end })
        y = y - h
        W:DualRow(body, y,
            { type = "toggle", text = ns.L("Sound Only"),
              tooltip = ns.L("Plays the sound, and its countdown if it has one, but calls no defensive. For a mechanic "
                  .. "you want named but do not press anything for. With no sound of its own it plays the Alert Sound."),
              getValue = function() return binding.mode == "sound" end,
              setValue = function(v) Set("mode", v and "sound" or nil) end })
    end,
    text = function(body, y, binding, Set, Live, ability)
        y = TextRow(body, "ownText", y, "On-Screen Text", "Shows when the callout is due, even with no defensive ready, "
            .. "and stays until the ability lands. %name is your name and {spell:12345} a spell's icon and name. Move "
            .. "it in the HUD Editor and size it under Callouts, as the raid reminder message.", TEXT_LETTERS,
            binding.text or "", function(v) Live("text", v ~= "" and v or nil) end)
        y = TextRow(body, "countText", y, "Short Name", "Shown in place of the ability's name on its callout and "
            .. "Ability Countdown, such as Frontal or Soak.", COUNT_LETTERS, binding.countdownText or "",
            function(v) Live("countdownText", v ~= "" and v or nil) end)
        local kinds, kindOrder = Reminders.AbilityTypeChoices(ability.spellID)
        UI.Widgets:DualRow(body, y,
            { type = "dropdown", text = ns.L("Color"), values = kinds, order = kindOrder,
              tooltip = ns.L("What the ability counts as for its color. Ability Countdown and the game's own "
                  .. "timeline use it when Ability Colors is on under Callouts."),
              getValue = function() return binding.abilityType or kindOrder[1] end,
              setValue = function(v) Set("abilityType", v ~= kindOrder[1] and v or nil) end })
    end,
    more = function(body, y, binding, Set)
        local W, _, h = UI.Widgets
        local counts, countOrder = CountChoices()
        _, h = W:DualRow(body, y,
            { type = "dropdown", text = ns.L("Countdown"), values = counts, order = countOrder,
              tooltip = ns.L("Counts the last seconds before it lands. The Ability Countdown card under Timers sets "
                  .. "where it starts and how it looks."),
              getValue = function() return binding.countdown or DEFAULT end,
              setValue = function(v) Set("countdown", v ~= DEFAULT and v or nil) end })
        y = y - h
        _, h = W:DualRow(body, y,
            { type = "toggle", text = ns.L("Healer Reminder"),
              tooltip = ns.L("Marks this callout for the Healer Reminders switch under General."),
              getValue = function() return binding.healerReminder == true end,
              setValue = function(v) Set("healerReminder", v or nil) end })
        y = y - h
        W:DualRow(body, y,
            { type = "toggle", text = ns.L("Call for an External"),
              tooltip = ns.L("When nothing of yours is up. Off keeps this ability silent instead of asking for help "
                  .. "on a hit nobody was going to answer. Untouched, it follows the setting on the Cooldown "
                  .. "Presets page."),
              getValue = function()
                  if binding.external ~= nil then return binding.external end
                  return S.Get("fallbackOn")
              end,
              setValue = function(v)
                  if v == S.Get("fallbackOn") then v = nil end
                  Set("external", v)
              end })
    end,
}

local function NewDetailTabs(panel)
    return ns.Shared.Parts.Tabs(panel, 400, {
        { key = "call", label = "Call" }, { key = "text", label = "Text and Color" },
        { key = "more", label = "Countdown and External" },
    }, function(key)
        detailTab = key
        Refresh()
    end, true, true)
end

local function AbilityIcon(panel)
    local icon = CreateFrame("Frame", nil, panel)
    icon:SetSize(DETAIL_ICON, DETAIL_ICON)
    icon.edge = icon:CreateTexture(nil, "ARTWORK", nil, 1)
    icon.edge:SetAllPoints()
    icon.texture = icon:CreateTexture(nil, "ARTWORK", nil, 2)
    icon.texture:SetPoint("TOPLEFT", 2, -2)
    icon.texture:SetPoint("BOTTOMRIGHT", -2, 2)
    icon.texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    return icon
end

-- The icon, name and kind of the picked ability, with its buttons. onRemove is nil when there is nothing to remove.
local function DetailHead(panel, ability, onTest, onRemove, removeTip, testText)
    local icon = UI.Keep(panel, "icon", AbilityIcon)
    icon:SetPoint("TOPLEFT", PAD, -PAD)
    icon.edge:SetColorTexture(ability.color.r, ability.color.g, ability.color.b, 1)
    icon.texture:SetTexture(ability.icon)
    local test = UI.KeepButton(panel, "test", testText or "Test This Call", 118, 28, onTest)
    test:SetPoint("TOPRIGHT", -PAD, -PAD - 5)
    if onRemove then
        local remove = UI.KeepButton(panel, "remove", "Remove", 80, 28, onRemove)
        remove:SetPoint("RIGHT", test, "LEFT", -8, 0)
        remove.label:SetTextColor(REMOVE_RED.r, REMOVE_RED.g, REMOVE_RED.b, 1)
        ns.Tooltip(remove, "Remove Ability", removeTip)
    end
    local title = UI.KeepFont(panel, "title", 17)
    title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 12, -1)
    title:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -PAD - (onRemove and 216 or 128), -PAD - 1)
    title:SetJustifyH("LEFT")
    title:SetWordWrap(false)
    title:SetText(ability.title)
    local kind = UI.KeepFont(panel, "kind", 12, nil, ability.color)
    kind:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT", 12, 1)
    kind:SetText(ability.kind .. (ability.roles and "  " .. ability.roles or ""))
end

local function DetailBody(panel)
    local body = UI.Keep(panel, "body", function(p) return CreateFrame("Frame", nil, p) end)
    body:SetPoint("TOPLEFT", 0, -ROWS_TOP)
    body:SetPoint("TOPRIGHT", 0, -ROWS_TOP)
    body:SetHeight(DETAIL_H - ROWS_TOP)
    return body
end

local function Details(panel, enc, ability, Repaint)
    local sid = ability.spellID
    DetailHead(panel, ability, function() Test(enc, sid) end, OnBoss(enc, sid) and function()
        ns.Confirm(ns.L("Remove |cff0091ed%s|r from this boss? Its preset and warning time go with it.")
            :format(ability.title), function()
                RemoveAbility(enc, sid)
                Changed()
            end, nil, "Remove", "Cancel")
    end or nil, "Take this ability off the boss. Its preset and warning time go with it.")

    local tabs = UI.Keep(panel, "tabs", NewDetailTabs)
    tabs:SetPoint("TOPLEFT", PAD, DETAIL_TABS_Y)
    ns.Shared.Parts.PaintTabs(tabs, detailTab)

    local body = DetailBody(panel)
    local binding = setmetatable({}, { __index = function(_, key)
        local saved = Binding(enc, sid)
        return saved and saved[key]
    end })
    local function Save(key, value)
        SetOption(enc, sid, key, value)
        if key == "abilityType" then Reminders.RefreshAbilityColors() end
    end
    ROWS[detailTab](body, 0, binding, function(key, value)
        Save(key, value)
        Refresh()
    end, function(key, value)
        Save(key, value)
        Repaint()
    end, ability)
end

local function PreviewNote(panel, text)
    local note = UI.KeepFont(panel, "note", 13, nil, T.muted)
    note:SetPoint("LEFT", 40, 0)
    note:SetPoint("RIGHT", -40, 0)
    note:SetWordWrap(true)
    note:SetText(ns.L(text))
end

local function PreviewArt(panel, mapID, name)
    local art = UI.Keep(panel, "art", function(p) return p:CreateTexture(nil, "BACKGROUND", nil, 1) end)
    art:SetPoint("TOPLEFT", 1, -1)
    art:SetPoint("BOTTOMRIGHT", -1, 1)
    art:SetAlpha(0.45)
    UI.PaintScene(art, mapID, panel:GetWidth(), panel:GetHeight())
    local title = UI.KeepFont(panel, "title", 14)
    title:SetPoint("TOPLEFT", PAD, -PAD - 4)
    title:SetText(ns.L(name))
end

-- The preview's art and head, the ability's own text and when it is called. Returns whether there is a call to show.
local function PreviewBase(panel, mapID, ability, text, when, soundOnly)
    PreviewArt(panel, mapID, "On Your Screen")
    local look = UI.KeepButton(panel, "look", "Change the Look", 130, 28,
        function() ns.OpenOptionsWindow("Callouts") end)
    look:SetPoint("TOPRIGHT", -PAD, -PAD + 2)
    if not S.Get("enabled") then
        return PreviewNote(panel, "Smart Reminders is switched off. Turn it on under General.")
    end
    if not ability.on then return PreviewNote(panel, "This ability is switched off, so nothing is called for it.") end
    if ability.blocked then return PreviewNote(panel, ability.blocked) end

    if text then
        local own = UI.KeepFont(panel, "ownText", 16, "OUTLINE", Reminders.AbilityColor(ability.spellID) or T.fg)
        own:SetPoint("TOP", 0, -62)
        own:SetText(Reminders.RaidDisplay.Format(text, {}))
    end
    local line = UI.KeepFont(panel, "when", 12, nil, T.muted)
    line:SetPoint("BOTTOM", 0, PAD)
    line:SetText(when)
    if not soundOnly then return true end
    if not text then PreviewNote(panel, "Only its sound plays. No defensive is called and nothing shows.") end
end

local function PreviewCallout(panel, textures, text, ability, lead)
    if not (S.Get("showIcon") or S.Get("showText")) then
        return PreviewNote(panel, "The callout has no icon or text. Turn on Show Icon or Show Text under Callouts.")
    end
    local callout = UI.Keep(panel, "callout", Reminders.Callout.New)
    callout:SetSize(1, 1)
    local box = Reminders.Callout.Draw(callout, textures, text, ability, lead, true)
    callout:SetScale(math.min(1, (panel:GetWidth() - PREVIEW_ROOM) / (box.right - box.left)))
    callout:SetPoint("CENTER", -(box.left + box.right) / 2, -(box.top + box.bottom) / 2)
end

-- The preset under the callout, with what it calls lit. lit: { [spellID] = true }
local function PreviewStrip(panel, sids, lit, size)
    local step = size + 10
    for i, sid in ipairs(sids) do
        Reminders.BossTimeline.KeepPress(panel, sid, size, lit[sid])
            :SetPoint("BOTTOM", (i - (#sids + 1) / 2) * step, PAD + 24)
    end
end

local function PreviewPick(panel, pick, ability, lead, sids)
    if not pick then
        return PreviewNote(panel, "Nothing on this preset is talented, so there is no defensive to call.")
    end
    local callouts = ns.DB().callouts
    PreviewCallout(panel, { Reminders.Pick.Texture(pick) }, callouts and callouts[pick] or C_Spell.GetSpellName(pick),
        ability, lead)
    PreviewStrip(panel, sids, { [pick] = true }, 28)
end

local function Preview(panel, inst, enc, ability, view)
    local binding = Binding(enc, ability.spellID) or {}
    local lead = binding.leadTime or S.Get("leadTime")
    if not PreviewBase(panel, inst.mapID, ability, binding.text,
        (lead < 0 and TEXT_BEHIND or TEXT_AHEAD):format(math.abs(lead)), binding.mode == "sound") then return end
    local usable, pick = Reminders.Pick.Usable((Reminders.Pick.List(ns.CurrentSpec(),
        Reminders.Timeline.Preset(binding, enc)))), nil
    for _, cast in ipairs(view.forecast) do
        if cast.spellID == ability.spellID and cast.pick and not pick then pick = cast.pick end
    end
    PreviewPick(panel, pick or usable[1], binding.countdownText or C_Spell.GetSpellName(ability.spellID),
        math.abs(lead), usable)
end

local function NewBossTab(slot)
    local tab = CreateFrame("Button", nil, slot)
    tab:SetHeight(HEADER.tabH)
    tab.portrait = tab:CreateTexture(nil, "ARTWORK")
    tab.portrait:SetPoint("BOTTOMLEFT", 0, 2)
    tab.label = ns.Font(tab, 13, nil, T.muted, true)
    tab.label:SetPoint("LEFT", tab.portrait, "RIGHT", 6, 0)
    tab.label:SetPoint("RIGHT", -4, 0)
    tab.label:SetJustifyH("LEFT")
    tab.label:SetWordWrap(false)
    tab.line = ns.Solid(tab, "OVERLAY", T.accent, 1)
    tab.line:SetPoint("BOTTOMLEFT")
    tab.line:SetPoint("BOTTOMRIGHT")
    tab.line:SetHeight(2)
    tab.hover = ns.Solid(tab, "HIGHLIGHT", T.fg, 0.06)
    tab.hover:SetAllPoints()
    tab:SetScript("OnClick", function(self) self.onPick() end)
    return tab
end

-- Tabs take the width of their names while that fits, then an even share with the portraits cropped to the face.
local function BossTabs(slot, inst, boss)
    local tabs, total = {}, 0
    for i, each in ipairs(inst.bosses) do
        local tab = UI.Keep(slot, "boss", NewBossTab)
        tab.label:SetText(each.name)
        tab.want = HEADER.portraitW + math.ceil(tab.label:GetUnboundedStringWidth()) + HEADER.tabRoom
        tab.portrait:SetTexture(each.portrait)
        tab.line:SetShown(each == boss)
        local color = each == boss and T.fg or T.muted
        tab.label:SetTextColor(color.r, color.g, color.b, 1)
        tab.portrait:SetAlpha(each == boss and 1 or 0.6)
        tab.onPick = function()
            selectedBoss[inst.id] = i
            Refresh()
        end
        ns.Tooltip(tab, each.name)
        tabs[i], total = tab, total + tab.want + HEADER.tabGap
    end
    local room = slot:GetWidth()
    local share = total > room and math.floor(room / #tabs) - HEADER.tabGap
    local x = 0
    for _, tab in ipairs(tabs) do
        local w = share or tab.want
        local tight = w < HEADER.tight
        tab.portrait:SetSize(tight and HEADER.portraitH or HEADER.portraitW, HEADER.portraitH)
        tab.portrait:SetTexCoord(tight and 0.25 or 0, tight and 0.75 or 1, 0, 1)
        tab:SetWidth(w)
        tab:SetPoint("BOTTOMLEFT", x, 0)
        x = x + w + HEADER.tabGap
    end
end

local function NewTile(panel)
    local tile = CreateFrame("Button", nil, panel)
    tile:SetSize(TILE_W, TILE_H)
    ns.Solid(tile, "BACKGROUND", T.bg, 1):SetAllPoints()
    tile.art = tile:CreateTexture(nil, "BORDER")
    tile.art:SetAllPoints()
    tile.border = ns.Border(tile)
    tile.label = ns.Font(tile, 14, "OUTLINE", nil, true)
    tile.label:SetPoint("BOTTOMLEFT", 10, 8)
    tile.label:SetPoint("BOTTOMRIGHT", -10, 8)
    tile.label:SetJustifyH("LEFT")
    tile.label:SetWordWrap(false)
    tile.hover = ns.Solid(tile, "HIGHLIGHT", T.fg, 0.1)
    tile.hover:SetAllPoints()
    tile:SetScript("OnClick", function(self) self.onPick() end)
    return tile
end

-- list: { id, name, mapID }, mapID being whose art to show.
local function ShowInstances(anchor, list, current, onPick)
    local rows = math.ceil(#list / 2)
    local dimmer, panel = ns.MakeModal(TILE_W * 2 + TILE_GAP * 3, rows * (TILE_H + TILE_GAP) + TILE_GAP,
        "bossInstances")
    dimmer:EnableMouse(true)
    dimmer:SetScript("OnMouseDown", dimmer.Hide)
    panel:SetScale(anchor:GetEffectiveScale() / UIParent:GetEffectiveScale())
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -8)
    for i, inst in ipairs(list) do
        local tile = UI.Keep(panel, "tile", NewTile)
        local column, row = (i - 1) % 2, math.floor((i - 1) / 2)
        tile:SetPoint("TOPLEFT", TILE_GAP + column * (TILE_W + TILE_GAP), -TILE_GAP - row * (TILE_H + TILE_GAP))
        UI.PaintScene(tile.art, inst.mapID, TILE_W, TILE_H)
        tile.label:SetText(inst.name)
        local color = inst == current and T.accent or T.line
        tile.border:SetColor(color.r, color.g, color.b, 1)
        tile.onPick = function()
            dimmer:Hide()
            onPick(inst)
            Refresh()
        end
    end
    dimmer:Show()
end

local function NewInstanceLink(slot)
    local link = CreateFrame("Button", nil, slot)
    link:SetHeight(20)
    link.text = ns.Font(link, 14, nil, T.accentSoft)
    link.text:SetPoint("LEFT")
    link.arrow = link:CreateTexture(nil, "ARTWORK")
    link.arrow:SetTexture(UI.CHEVRON)
    link.arrow:SetRotation(-math.pi / 2)
    link.arrow:SetSize(11, 11)
    link.arrow:SetPoint("LEFT", link.text, "RIGHT", 5, 0)
    link.arrow:SetVertexColor(T.accentSoft.r, T.accentSoft.g, T.accentSoft.b)
    link:SetScript("OnClick", function(self) self.onOpen() end)
    return link
end

-- The instance under a page's title, which opens the others, and a count of what is switched on beside it.
local function InstanceLink(slot, list, current, count, tip, onPick)
    local link = UI.Keep(slot, "instance", NewInstanceLink)
    link:SetPoint("TOPLEFT", 0, -HEADER.sub + 3)
    link.text:SetText(current.name)
    link:SetWidth(math.ceil(link.text:GetStringWidth()) + 18)
    link.onOpen = function() ShowInstances(link, list, current, onPick) end
    ns.Tooltip(link, tip)
    local label = UI.KeepFont(slot, "count", 13, nil, T.muted)
    label:SetPoint("LEFT", link, "RIGHT", 14, 0)
    label:SetText(count)
end

-- The boss pages' part of the window header: the boss's name, a link to the other dungeons or raids, and its bosses.
function ns.BuildBossesHeader(slot, isRaid)
    local inst, boss = Picked(isRaid)
    if not boss then return end
    UI.SetScene(inst.mapID)
    local enc = boss.encounterID
    local called, lanes = 0, Lanes(boss, inst)
    for _, ability in ipairs(lanes) do
        if ability.on and not ability.blocked then called = called + 1 end
    end
    InstanceLink(slot, Instances(isRaid), inst, BossOn(enc) and TEXT_CALLED:format(called, #lanes)
        or ns.L("Switched off"), isRaid and "Select a Raid" or "Select a Dungeon",
        function(picked) selectedInstance[isRaid] = picked.id end)

    local switch = UI.KeepToggle(slot, "bossOn", function() return BossOn(enc) end, function(v)
        SetBossOn(enc, v)
        Refresh()
    end)
    switch:SetPoint("TOPRIGHT", 0, -10)
    ns.Tooltip(switch, "Call This Boss", "Off means this boss makes no alerts at all until it is back on.")
    local label = UI.KeepFont(slot, "bossOnLabel", 14)
    label:SetPoint("RIGHT", switch, "LEFT", -10, 0)
    label:SetText(ns.L("Call This Boss"))
    BossTabs(slot, inst, boss)
    return boss.name, HEADER.tabs + HEADER.tabH
end

Reminders.Bosses = {
    Journal = function() return Scrape(false) end,
    Abilities = Abilities, AbilityList = AbilityList, PresetChoices = PresetChoices, ActivePreset = ActivePreset,
    InstanceLink = InstanceLink, DetailHead = DetailHead, DetailBody = DetailBody, TextRow = TextRow,
    AbilityIcon = AbilityIcon, PreviewArt = PreviewArt, PreviewNote = PreviewNote,
    PreviewBase = PreviewBase, PreviewCallout = PreviewCallout, PreviewPick = PreviewPick,
    PreviewStrip = PreviewStrip, NewTile = NewTile, Called = Called, Open = Open, AddAbility = AddAbility,
    DETAIL_H = DETAIL_H, DETAIL_TABS_Y = DETAIL_TABS_Y,
}

local function RefreshButton(parent, y)
    local _, h = UI.Widgets:Button(parent, "Refresh From the Adventure Guide", y, function()
        Scrape(true)
        Refresh()
    end)
    return y - h
end

-- A spec with nothing saved, when another has abilities on these bosses, is offered a copy of them.
local function CopyOffer(parent, y, isRaid)
    local W, encSet = UI.Widgets, EncounterSet(isRaid)
    local others = OtherSpecs(nil, encSet)
    if #others == 0 or SpecCounts(nil, encSet)[SpecKey()] then return y end
    local total = 0
    for _, spec in ipairs(others) do total = total + spec.total end
    local _, h = W:Note(parent, ns.L("This profile has %d abilities set up, but none of them on %s. Abilities are "
        .. "saved per spec: copy them across below, or switch to a spec that has them.")
        :format(total, SpecName(SpecKey())), y)
    y = y - h
    _, h = W:Button(parent, isRaid and "Copy All Raids From a Spec" or "Copy All Dungeons From a Spec", y,
        function() ShowCopy(isRaid, nil) end)
    return y - h
end

local function Holder(parent)
    return CreateFrame("Frame", nil, parent)
end

function ns.BuildBossesPage(parent, y, isRaid)
    local W, _, h = UI.Widgets
    local inst, boss = Picked(isRaid)
    if not boss then
        _, h = W:Note(parent, inst and "This instance has no bosses in the journal yet."
            or Scrape(false) and "Nothing found in the Adventure Guide yet."
            or "Close the Adventure Guide and reopen this page.", y)
        return RefreshButton(parent, y - h)
    end
    local enc = boss.encounterID
    y = CopyOffer(parent, y, isRaid)
    if not BossOn(enc) then
        _, h = W:Note(parent, "This boss is switched off, so nothing is called on it. Call This Boss above turns it back "
            .. "on.", y)
        return y - h
    end

    y = y - 4
    local width = parent:GetWidth() - UI.CONTENT_PAD * 2
    local fight = UI.Keep(parent, "fight", Holder)
    fight:SetPoint("TOPLEFT", UI.CONTENT_PAD, y)
    fight:SetWidth(width)
    local selected, view = DrawTimeline(fight, inst, boss, isRaid)
    y = y - fight:GetHeight() - GAP
    if not selected then
        _, h = W:Note(parent, #boss.abilities == 0 and "No abilities listed in the journal for this boss."
            or "No abilities picked for this boss yet. Add Ability lists everything the journal has for the fight, "
                .. "with the known tank hits marked.", y)
        return y - h
    end

    local left = math.floor(width * DETAIL_SHARE)
    local details = UI.Keep(parent, "details", Reminders.BossTimeline.Panel)
    details:SetPoint("TOPLEFT", UI.CONTENT_PAD, y)
    details:SetSize(left, DETAIL_H)
    local preview = UI.Keep(parent, "preview", Reminders.BossTimeline.Panel)
    preview:SetPoint("TOPLEFT", UI.CONTENT_PAD + left + GAP, y)
    preview:SetSize(width - left - GAP, DETAIL_H)
    Details(details, enc, selected, function()
        selected, view = DrawTimeline(fight, inst, boss, isRaid)
        UI.BeginReusableRows(preview)
        Preview(preview, inst, enc, selected, view)
    end)
    Preview(preview, inst, enc, selected, view)
    return y - DETAIL_H
end
