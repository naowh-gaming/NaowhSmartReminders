-- BossesPage.lua: Bosses > Dungeon Bosses and Raid Bosses, the abilities each boss calls a defensive for.
local ns = _G.NaowhSmartReminders

local UI = ns.UI
local T = ns.THEME
local Reminders = ns.Reminders
local S = Reminders.Settings

local JOURNAL = "Blizzard_EncounterJournal"
local MAX_BOSSES, MAX_RAIDS = 40, 20
local SECTION_DEPTH, SECTION_GUARD = 12, 200
local RESCRAPE_DELAY = 2
local LEFT_W, PANE_GAP = 190, 16
local INST_ROW_H = 26
local ABILITY_ROW_H = 62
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

local TEXT_HEALER_TAG = "  |cff6DD09A[" .. ns.L("Healer Reminder") .. "]|r"
local TEXT_SOUND_TAG = "  |cff0091ed[" .. ns.L("Sound Only") .. "]|r"
local TEXT_NO_DESCRIPTION = "|cff9a9ea6" .. ns.L("No description in the journal.") .. "|r"
local TEXT_SWITCH_ON = ns.L("switch Smart Reminders on first.")
local TEXT_TOGGLED_OFF = ns.L("this ability is switched off for this boss, so it will not call out.")
local TEXT_NOTHING_TO_CALL = ns.L("nothing on that preset is talented and ready, so there is nothing to call.")
local TEXT_NO_SOUND = ns.L("this ability is sound only, but has no sound, and Setup's Alert Sound is None.")
local COUNTS = { none = "Off", screen = "On Screen", voice = "Aloud", both = "On Screen and Aloud" }
local COUNT_ORDER = { "none", "screen", "voice", "both" }
local COUNT_LETTERS, TEXT_LETTERS = 40, 80
local TEXT_COPIED = ns.L("copied |cff0091ed%d|r abilities from %s%s.")
local TEXT_LEFT_ALONE = ns.L(", left %d already here alone")

local cache, rescrapeQueued
local optionCache = {}
local selectedInstance, selectedBoss = {}, {}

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
        entry.bosses[#entry.bosses + 1] = { name = bossName, encounterID = encounterID, abilities = abilities }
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
-- healerReminder, sound, text, countdown, countdownText, timer, abilityType, mode }. mode "sound" only plays the sound.
-- countdownText is the short name on every timer.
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

local function Presets()
    local presets = ns.DB().presets
    return presets and presets[SpecKey()]
end

local function PresetChoices()
    local values, order = {}, {}
    for key, preset in pairs(Presets() or {}) do
        values[key] = preset.name or key
        order[#order + 1] = key
    end
    table.sort(order)
    return values, order
end

local function ActivePreset()
    local active = ns.DB().activePreset
    return active and active[SpecKey()]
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

local function BossOn(enc)
    local off = ns.DB().bossOff
    return not (off and off[tostring(enc)])
end

local function SetBossOn(enc, on)
    local db = ns.DB()
    db.bossOff = db.bossOff or {}
    db.bossOff[tostring(enc)] = not on or nil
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

-- Other specs with abilities saved inside encSet, with how many in all and on enc.
local function OtherSpecs(enc, encSet)
    local mine, out = SpecKey(), {}
    for spec, byEnc in pairs(ns.DB().abilityBindings or {}) do
        if spec ~= mine then
            local total, here = 0, 0
            for key, bySpell in pairs(byEnc) do
                if encSet[key] then
                    for _, binding in pairs(bySpell) do
                        if not binding.removed then
                            total = total + 1
                            if key == tostring(enc) then here = here + 1 end
                        end
                    end
                end
            end
            if total > 0 then out[#out + 1] = { key = spec, name = SpecName(spec), total = total, here = here } end
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

local function OwnCount(encSet)
    local n = 0
    for key, bySpell in pairs(((ns.DB().abilityBindings or {})[SpecKey()]) or {}) do
        if encSet[key] then
            for _, binding in pairs(bySpell) do
                if not binding.removed then n = n + 1 end
            end
        end
    end
    return n
end

-- Additive: an ability this spec already has is left as it is. enc limits the copy to one boss.
local function CopyFrom(from, enc, encSet)
    local all = ns.DB().abilityBindings
    local copied, skipped = 0, 0
    for key, bySpell in pairs(all[from] or {}) do
        if encSet[key] and (not enc or key == tostring(enc)) then
            local dst = Bindings(tonumber(key), true)
            for sid, binding in pairs(bySpell) do
                if dst[sid] then
                    skipped = skipped + 1
                else
                    dst[sid] = CopyTable(binding)
                    copied = copied + 1
                end
            end
        end
    end
    return copied, skipped
end

local function SoundChoices(selected)
    local _, names, order = ns.SoundChoices()
    names[DEFAULT] = ns.L("Same as Setup")
    table.insert(order, 1, DEFAULT)
    return UI.KeepMissing(names, order, selected)
end

local function CountChoices()
    local values, order = { [DEFAULT] = ns.L("Same as Setup") }, { DEFAULT }
    for i, mode in ipairs(COUNT_ORDER) do values[mode], order[i + 1] = ns.L(COUNTS[mode]), mode end
    return values, order
end

local function TimerChoices()
    return { [DEFAULT] = ns.L("Same as Setup"), show = ns.L("Always Show"), hide = ns.L("Never Show") },
        { DEFAULT, "show", "hide" }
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
    lead.values[DEFAULT] = ns.L("Same as Setup")
    table.insert(lead.order, 1, DEFAULT)
    local sounds, soundOrder = SoundChoices()
    local counts, countOrder = CountChoices()
    local timers, timerOrder = TimerChoices()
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
            { label = "On the Timers", values = timers, order = timerOrder,
              Set = function(binding, v) binding.timer = v ~= DEFAULT and v or nil end },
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

local function TextRow(panel, key, y, label, tip, letters, text, Set)
    local title = UI.KeepFont(panel, key .. "Label", 14)
    title:SetPoint("TOPLEFT", 40, y - 12)
    title:SetText(ns.L(label))
    local box = UI.Keep(panel, key, ns.NewEditBox)
    box:SetPoint("TOPRIGHT", -40, y - 6)
    box:SetSize(190, 26)
    box:SetMaxLetters(letters)
    box:SetText(text)
    box:SetScript("OnTextChanged", function(self) Set(strtrim(self:GetText())) end)
    ns.Tooltip(box, label, tip)
    return y - 40
end

local function ShowAbilitySettings(enc, ability)
    local W = UI.Widgets
    local binding = Binding(enc, ability.spellID) or {}
    local values, order = PresetChoices()
    local fallbackOn = S.Get("fallbackOn")
    local preset = binding.preset or BossPreset(enc) or ActivePreset() or order[1]
    local lead = binding.leadTime or S.Get("leadTime")
    local healer = binding.healerReminder == true
    local external = binding.external
    if external == nil then external = fallbackOn end
    local sound, soundOnly = binding.sound or DEFAULT, binding.mode == "sound"
    local sounds, soundOrder = SoundChoices(sound)
    local count, countText = binding.countdown or DEFAULT, binding.countdownText or ""
    local text = binding.text or ""
    local counts, countOrder = CountChoices()
    local timer = binding.timer or DEFAULT
    local timers, timerOrder = TimerChoices()
    local kind = binding.abilityType or "auto"
    local kinds, kindOrder = Reminders.AbilityTypeChoices(ability.spellID)

    local dimmer, panel = ns.MakeModal(440, 632, "bossAbilitySettings")
    local head = UI.KeepFont(panel, "head", 14, "OUTLINE")
    head:SetPoint("TOP", 0, -16)
    head:SetText(ability.title)
    local y, h = -46
    _, h = W:DualRow(panel, y,
        { type = "dropdown", text = ns.L("Cooldown Preset"), values = values, order = order,
          tooltip = ns.L("Calls out the highest defensive on this preset still ready when this ability lands."),
          getValue = function() return preset end,
          setValue = function(v) preset = v end })
    y = y - h
    _, h = W:DualRow(panel, y,
        { type = "slider", text = ns.L("Warning Time"), min = LEAD_MIN, max = LEAD_MAX, step = 1,
          tooltip = ns.L("Seconds before the hit lands. Negative waits until that many seconds after it lands "
              .. "instead, for a defensive that only matters once the mechanic is over."),
          getValue = function() return lead end,
          setValue = function(v) lead = v end })
    y = y - h
    _, h = W:DualRow(panel, y,
        { type = "dropdown", text = ns.L("Sound"), values = sounds, order = soundOrder,
          tooltip = ns.L("Plays when the callout is due, even with no defensive ready, in place of the Alert Sound "
              .. "and the voice. Good for a word that names the mechanic, such as Frontal or Soak."),
          getValue = function() return sound end,
          setValue = function(v) sound = v end })
    y = y - h
    _, h = W:DualRow(panel, y,
        { type = "toggle", text = ns.L("Sound Only"),
          tooltip = ns.L("Plays the sound, and its countdown if it has one, but calls no defensive. For a mechanic "
              .. "you want named but do not press anything for. With no sound of its own it plays the Alert Sound."),
          getValue = function() return soundOnly end,
          setValue = function(v) soundOnly = v end })
    y = y - h
    y = TextRow(panel, "ownText", y, "On-Screen Text", "Shows when the callout is due, even with no defensive ready, "
        .. "and stays until the ability lands. %name is your name and {spell:12345} a spell's icon and name. Move it "
        .. "in the HUD Editor and size it in Setup, as the raid reminder message.", TEXT_LETTERS, text,
        function(v) text = v end)
    _, h = W:DualRow(panel, y,
        { type = "dropdown", text = ns.L("Countdown"), values = counts, order = countOrder,
          tooltip = ns.L("Counts the last seconds before it lands. The Ability Countdown card on the Setup page sets "
              .. "where it starts and how it looks."),
          getValue = function() return count end,
          setValue = function(v) count = v end })
    y = y - h
    _, h = W:DualRow(panel, y,
        { type = "dropdown", text = ns.L("On the Timers"), values = timers, order = timerOrder,
          tooltip = ns.L("Whether Boss Timers and Boss Timeline show it. Setup can hide the tank abilities for your "
              .. "role."),
          getValue = function() return timer end,
          setValue = function(v) timer = v end })
    y = y - h
    y = TextRow(panel, "countText", y, "Short Name", "Shown in place of the ability's name on Boss Timers, Boss "
        .. "Timeline and Ability Countdown, such as Frontal or Soak.", COUNT_LETTERS, countText,
        function(v) countText = v end)
    _, h = W:DualRow(panel, y,
        { type = "dropdown", text = ns.L("Color"), values = kinds, order = kindOrder,
          tooltip = ns.L("What the ability counts as for its color. Ability Colors on the Setup page has to be on."),
          getValue = function() return kind end,
          setValue = function(v) kind = v end })
    y = y - h
    _, h = W:DualRow(panel, y,
        { type = "toggle", text = ns.L("Healer Reminder"),
          tooltip = ns.L("Marks this callout for the Healer Reminders switch on the Setup page."),
          getValue = function() return healer end,
          setValue = function(v) healer = v end })
    y = y - h
    W:DualRow(panel, y,
        { type = "toggle", text = ns.L("Call for an External"),
          tooltip = ns.L("When nothing of yours is up. Off keeps this ability silent instead of asking for help "
              .. "on a hit nobody was going to answer. Untouched, it follows the setting on the Cooldown "
              .. "Presets page."),
          getValue = function() return external end,
          setValue = function(v) external = v end })

    UI.KeepButton(panel, "save", "Save", 90, 26, function()
        binding = Binding(enc, ability.spellID) or AddAbility(enc, ability.spellID)
        binding.mode = soundOnly and "sound" or "defensive"
        binding.preset = preset
        binding.leadTime = lead ~= S.Get("leadTime") and lead or nil
        if external == fallbackOn then binding.external = nil else binding.external = external end
        binding.healerReminder = healer or nil
        binding.sound = sound ~= DEFAULT and sound or nil
        binding.countdown = count ~= DEFAULT and count or nil
        Reminders.SetAbilityType(binding, kind)
        binding.text = text ~= "" and text or nil
        binding.timer = timer ~= DEFAULT and timer or nil
        binding.countdownText = countText ~= "" and countText or nil
        dimmer:Hide()
        Changed()
    end):SetPoint("BOTTOM", panel, "BOTTOM", -50, 16)
    UI.KeepButton(panel, "cancel", "Cancel", 90, 26, function() dimmer:Hide() end)
        :SetPoint("BOTTOM", panel, "BOTTOM", 50, 16)
    dimmer:Show()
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

local function NewAbilityRow(pane)
    local row = CreateFrame("Frame", nil, pane)
    row:SetHeight(ABILITY_ROW_H)
    row.toggle = UI.BuildToggleControl(row, nil,
        function()
            if not row.enc then return false end
            if row.binding then return row.binding.enabled == true end
            return not Reminders.SkipsTank(row.ability.spellID)
        end,
        function(v)
            row.binding = row.binding or AddAbility(row.enc, row.ability.spellID)
            row.binding.enabled = v
            Refresh()
        end)
    row.toggle:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -6)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(30, 30)
    row.icon:SetPoint("TOPLEFT", row.toggle, "TOPRIGHT", 8, 6)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    row.settings = ns.Button(row, "...", 30, 26, function() ShowAbilitySettings(row.enc, row.ability) end)
    row.settings:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, -4)
    ns.Tooltip(row.settings, "Settings", "Its preset, warning time, sound, text, timers, color and external call.")
    row.test = ns.Button(row, "Test", 44, 26, function() Test(row.enc, row.ability.spellID) end)
    row.test:SetPoint("TOPRIGHT", row.settings, "TOPLEFT", -4, 0)
    row.remove = ns.Button(row, "X", 26, 26, function()
        ns.Confirm(ns.L("Remove |cff0091ed%s|r from this boss? Its preset and warning time go with it.")
            :format(row.ability.title), function()
                RemoveAbility(row.enc, row.ability.spellID)
                Changed()
            end, nil, "Remove", "Cancel")
    end)
    row.remove:SetPoint("TOPRIGHT", row.test, "TOPLEFT", -4, 0)
    row.remove.label:SetTextColor(REMOVE_RED.r, REMOVE_RED.g, REMOVE_RED.b, 1)
    ns.Tooltip(row.remove, "Remove Ability", "Take this ability off the boss. Its preset and warning time go with it.")

    row.title = ns.Font(row, 13)
    row.title:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, -2)
    row.title:SetPoint("RIGHT", row.remove, "LEFT", -8, 0)
    row.title:SetJustifyH("LEFT")
    row.desc = ns.Font(row, 11, nil, T.muted)
    row.desc:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, -20)
    row.desc:SetPoint("RIGHT", row.remove, "LEFT", -8, 0)
    row.desc:SetHeight(ABILITY_ROW_H - 24)
    row.desc:SetJustifyH("LEFT")
    row.desc:SetJustifyV("TOP")
    row.desc:SetWordWrap(true)
    local line = ns.Solid(row, "ARTWORK", T.line, 1)
    line:SetPoint("BOTTOMLEFT")
    line:SetPoint("BOTTOMRIGHT")
    line:SetHeight(1)
    return row
end

local function AbilityRow(pane, y, enc, ability)
    local row = UI.Keep(pane, "ability", NewAbilityRow)
    row:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, y)
    row:SetPoint("RIGHT", pane, "RIGHT", 0, 0)
    row.enc, row.ability, row.binding = enc, ability, Binding(enc, ability.spellID)
    row.toggle._refreshValue()
    row.icon:SetTexture(ability.icon)
    local roles, rest = RoleTags(ability)
    row.title:SetText(ability.title .. (roles and "  " .. roles or "")
        .. (row.binding and row.binding.healerReminder and TEXT_HEALER_TAG or "")
        .. (row.binding and row.binding.mode == "sound" and TEXT_SOUND_TAG or ""))
    local desc = ability.description and ability.description ~= "" and ability.description or TEXT_NO_DESCRIPTION
    row.desc:SetText((rest and ("|cff9a9ea6[%s]|r  "):format(rest) or "") .. desc)
    return y - ABILITY_ROW_H
end

local function Note(pane, key, y, text)
    local note = UI.KeepFont(pane, key, 12, nil, T.muted)
    note:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, y)
    note:SetPoint("RIGHT", pane, "RIGHT", 0, 0)
    note:SetJustifyH("LEFT")
    note:SetWordWrap(true)
    note:SetText(ns.L(text))
    return y - math.ceil(note:GetStringHeight()) - 10
end

local function Detail(pane, inst, isRaid)
    local W = UI.Widgets
    local boss = inst.bosses[selectedBoss[inst.id] or 1]
    if not boss then return Note(pane, "noBosses", 0, "This instance has no bosses in the journal yet.") end
    local enc = boss.encounterID
    local abilities = Abilities(boss, inst.mapID)
    local names, order = {}, {}
    for i, b in ipairs(inst.bosses) do
        names[i], order[i] = b.name, i
    end
    local y, h = 0
    _, h = W:DualRow(pane, y,
        { type = "dropdown", text = ns.L("Boss"), width = 220, values = names, order = order,
          tooltip = ns.L("Which of this instance's bosses the options below apply to."),
          getValue = function() return selectedBoss[inst.id] or 1 end,
          setValue = function(v)
              selectedBoss[inst.id] = v
              Refresh()
          end },
        { type = "toggle", text = ns.L("Enable This Boss"),
          tooltip = ns.L("Off means this boss makes no alerts at all, and its options below disappear until it "
              .. "is back on."),
          getValue = function() return BossOn(enc) end,
          setValue = function(v)
              SetBossOn(enc, v)
              Refresh()
          end })
    y = y - h
    if not BossOn(enc) then return y end

    local values, presetOrder = PresetChoices()
    if #presetOrder > 0 then
        _, h = W:DualRow(pane, y,
            { type = "dropdown", text = ns.L("Cooldown Preset"), values = values, order = presetOrder,
              tooltip = ns.L("Which of your spec's presets this boss calls its defensives from. An ability's own "
                  .. "settings can pick another."),
              getValue = function() return BossPreset(enc) or ActivePreset() end,
              setValue = function(v)
                  SetBossPreset(enc, v)
                  Refresh()
              end })
        y = y - h
    end

    y = y - 10
    local add = UI.KeepButton(pane, "addAbility", "+ Add Ability", 130, 24, function() ShowAbilityPicker(boss, abilities) end)
    add:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, y)
    local copy = UI.KeepButton(pane, "copyBoss", "Copy From Spec", 130, 24, function() ShowCopy(isRaid, boss) end)
    copy:SetPoint("LEFT", add, "RIGHT", 8, 0)
    ns.Tooltip(copy, "Copy From Spec", "Brings another spec's abilities for this boss over to this one. Abilities are "
        .. "saved per spec, so a spec you have not set up yet starts empty. Anything already set up here is left alone.")
    local several = UI.KeepButton(pane, "editSeveral", "Edit Several", 130, 24,
        function() ShowEditSeveral(isRaid, inst, boss) end)
    several:SetPoint("LEFT", copy, "RIGHT", 8, 0)
    ns.Tooltip(several, "Edit Several", "Makes the same change to many abilities at once, on this boss or on all of "
        .. "them.")
    local Rehearsal = Reminders.Rehearsal
    if Rehearsal.Has(enc) then
        local running = Rehearsal.Boss() == enc
        local rehearse = UI.KeepButton(pane, "rehearse", running and "Stop Rehearsal" or "Rehearse", 130, 24, function()
            if running then return Rehearsal.Stop() end
            if not S.Get("enabled") then return ns.Print(TEXT_SWITCH_ON) end
            Rehearsal.Start(enc, boss.name)
            Refresh()
        end)
        rehearse:SetPoint("LEFT", several, "RIGHT", 8, 0)
        ns.Tooltip(rehearse, "Rehearse", "Plays this boss's abilities out of combat, on the timings of real pulls, "
            .. "with every timer, countdown, sound and callout you have switched on. Raid and dungeon reminders set "
            .. "to the pull run too. The order of an ability's timers is a best guess, and there are no phases.")
    end
    y = y - 30

    local shown, stage = 0
    for _, ability in ipairs(abilities) do
        if OnBoss(enc, ability.spellID) then
            y, stage = StageHeading(pane, y, ability, stage)
            y = AbilityRow(pane, y, enc, ability)
            shown = shown + 1
        end
    end
    if shown == 0 then
        y = Note(pane, "noAbilities", y, #abilities == 0 and "No abilities listed in the journal for this boss."
            or "No abilities picked for this boss yet. Add Ability lists everything the journal has for the fight, "
                .. "with the known tank hits marked.")
    end
    return y
end

local function NewInstanceRow(pane)
    local row = CreateFrame("Button", nil, pane)
    row:SetSize(LEFT_W, INST_ROW_H)
    row.bg = ns.Solid(row, "BACKGROUND", T.accent, 0.16)
    row.bg:SetAllPoints()
    row.label = ns.Font(row, 12)
    row.label:SetPoint("LEFT", row, "LEFT", 6, 0)
    row.label:SetPoint("RIGHT", row, "RIGHT", -6, 0)
    row.label:SetJustifyH("LEFT")
    row:SetScript("OnClick", function(self)
        selectedInstance[self.isRaid] = self.id
        Refresh()
    end)
    return row
end

local function RefreshButton(parent, y)
    local _, h = UI.Widgets:Button(parent, "Refresh From the Adventure Guide", y, function()
        Scrape(true)
        Refresh()
    end)
    return y - h
end

Reminders.Bosses = {
    Journal = function() return Scrape(false) end,
    Abilities = Abilities, AbilityList = AbilityList, PresetChoices = PresetChoices, ActivePreset = ActivePreset,
}

function ns.BuildBossesPage(parent, y, isRaid)
    local W = UI.Widgets
    local data = Scrape(false)
    local list = {}
    for _, inst in ipairs(data or {}) do
        if inst.isRaid == isRaid then list[#list + 1] = inst end
    end
    if #list == 0 then
        local _, h = W:Note(parent, data and "Nothing found in the Adventure Guide yet."
            or "Close the Adventure Guide and reopen this page.", y)
        return RefreshButton(parent, y - h)
    end

    local encSet = EncounterSet(isRaid)
    local others = OtherSpecs(nil, encSet)
    if #others > 0 and OwnCount(encSet) == 0 then
        local total = 0
        for _, spec in ipairs(others) do total = total + spec.total end
        local _, h = W:Note(parent, ns.L("This profile has %d abilities set up, but none of them on %s. Abilities are "
            .. "saved per spec: copy them across below, or switch to a spec that has them.")
            :format(total, SpecName(SpecKey())), y)
        y = y - h
    end
    if #others > 0 then
        local _, h = W:Button(parent, isRaid and "Copy All Raids From a Spec" or "Copy All Dungeons From a Spec", y,
            function() ShowCopy(isRaid, nil) end)
        y = y - h
    end

    local chosen
    for _, inst in ipairs(list) do
        if inst.id == selectedInstance[isRaid] then chosen = inst end
    end
    local left = UI.Keep(parent, "bossesLeft", function(p) return CreateFrame("Frame", nil, p) end)
    left:SetPoint("TOPLEFT", parent, "TOPLEFT", UI.CONTENT_PAD, y)
    left:SetSize(LEFT_W, 1)
    local head = UI.KeepFont(left, "head", 12, nil, T.muted)
    head:SetPoint("TOPLEFT")
    head:SetText(ns.L(isRaid and "Select a Raid" or "Select a Dungeon"))
    local ly = -18
    for _, inst in ipairs(list) do
        local row = UI.Keep(left, "instance", NewInstanceRow)
        row:SetPoint("TOPLEFT", left, "TOPLEFT", 0, ly)
        row.id, row.isRaid = inst.id, isRaid
        row.bg:SetShown(inst == chosen)
        local c = inst == chosen and T.fg or T.muted
        row.label:SetTextColor(c.r, c.g, c.b, 1)
        row.label:SetText(inst.name)
        ly = ly - INST_ROW_H
    end

    local right = UI.Keep(parent, "bossesRight", function(p) return CreateFrame("Frame", nil, p) end)
    right:SetPoint("TOPLEFT", parent, "TOPLEFT", UI.CONTENT_PAD + LEFT_W + PANE_GAP, y)
    right:SetPoint("RIGHT", parent, "RIGHT", -UI.CONTENT_PAD, 0)
    right:SetHeight(1)
    local ry = chosen and Detail(right, chosen, isRaid) or 0
    return y + math.min(ly, ry)
end
