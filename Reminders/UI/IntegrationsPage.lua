-- IntegrationsPage.lua: what the Trash and Debuffs pages share: new alerts, copying them from another spec, changing
-- several at once, and the editor for a debuff alert.
local ns = _G.NaowhSmartReminders

local UI = ns.UI
local T = ns.THEME
local Reminders = ns.Reminders
local I = Reminders.Integrations
local Bosses = Reminders.Bosses

local PANEL_W = 480
local PAD = 20
local FIELD_H = 50
local NAME_LETTERS, ID_LETTERS = 40, 12
local DEFAULT_WARN, DEFAULT_LINGER = 5, 3
local ACTIVE_PRESET = "none"
local OTHER_INSTANCE = "other"
local EVERYWHERE = "all"
local AURA_EVENTS = { Added = "Applied", ApplicationsIncreased = "Stack Increased", Removed = "Removed" }
local AURA_EVENT_ORDER = { "Added", "ApplicationsIncreased", "Removed" }
local UNITS = { player = "Me", party = "Party Members", boss = "Bosses", enemy = "Any Enemy" }
local UNIT_ORDER = { "player", "party", "boss", "enemy" }
local RACIAL_NAMES = { ["voice:stoneform-ready"] = "Stoneform - Naowh",
    ["voice:shadowmeld-ready"] = "Shadowmeld - Naowh" }

local TEXT_BAD_RULE = ns.L("|cffff6060Check the spell ID, instance and sound. A racial voice needs Unit: Me.|r")
local TEXT_COPIED = ns.L("copied |cff0091ed%d|r %s from %s.")
local TEXT_COPY_SKIPPED = ns.L("copied |cff0091ed%d|r %s from %s, and left %d already here alone.")

local function Refresh()
    UI:RefreshPage(true)
end

local function ShowCopy(kind, noun)
    local specs = I.SpecsWithRules(kind)
    local dimmer, panel = ns.MakeModal(430, 150, "integrationCopy")
    local head = UI.KeepFont(panel, "head", 14, "OUTLINE")
    head:SetPoint("TOP", 0, -16)
    head:SetText(ns.L(kind == "auraSound" and "Copy Debuff Alerts From" or "Copy Trash Alerts From"))
    local hint = UI.KeepFont(panel, "hint", 11, nil, T.muted)
    hint:SetPoint("TOPLEFT", PAD, -46)
    hint:SetPoint("RIGHT", -PAD, 0)
    hint:SetJustifyH("LEFT")
    hint:SetWordWrap(true)
    hint:SetText(ns.L("Anything this spec already has is left alone. An alert calls one of your own spells, so "
        .. "copying from another class brings alerts for spells this spec cannot cast."))
    local y = -46 - hint:GetStringHeight() - 16
    for _, spec in ipairs(specs) do
        local button = UI.KeepButton(panel, "spec", spec.name, 210, 24, function()
            local copied, skipped = I.CopyFromSpec(spec.key, kind)
            ns.Print(skipped > 0 and TEXT_COPY_SKIPPED:format(copied, noun, spec.name, skipped)
                or TEXT_COPIED:format(copied, noun, spec.name))
            dimmer:Hide()
            Refresh()
        end)
        button:SetPoint("TOPLEFT", PAD, y)
        local count = UI.KeepFont(panel, "count", 11, nil, T.muted)
        count:SetPoint("LEFT", button, "RIGHT", 10, 0)
        count:SetText(ns.L("%d saved"):format(spec.total))
        y = y - 30
    end
    panel:SetHeight(-y + 58)
    UI.KeepButton(panel, "cancel", "Cancel", 90, 26, function() dimmer:Hide() end)
        :SetPoint("BOTTOM", panel, "BOTTOM", 0, 16)
    dimmer:Show()
end

local function NewTrashRule(ability, instanceID)
    return { name = ability.name, enabled = true,
        trigger = { type = "exboss", spellID = ability.spellID, mapID = instanceID, timeleft = DEFAULT_WARN },
        display = { type = "icon", text = "", dur = DEFAULT_LINGER } }
end

local function NewAuraRule(aura, instanceID)
    return { name = aura.name, enabled = true,
        trigger = { type = "auraSound", spellID = aura.spellID, mapID = instanceID, auraEvent = "Added",
            target = aura.on },
        display = { type = "icon", text = "", sound = I.AuraPick(aura.spellID), dur = DEFAULT_LINGER } }
end

local function PresetNames()
    local values, order = Bosses.PresetChoices()
    values[ACTIVE_PRESET] = ns.L("This Spec's Active Preset")
    table.insert(order, 1, ACTIVE_PRESET)
    return values, order
end

local function SoundChoices(racials)
    local paths, names, order = UI.BuildAlertSoundTables()
    UI.AppendSharedMediaSounds(paths, names, order)
    if racials then
        for key, label in pairs(RACIAL_NAMES) do
            names[key] = ns.L(label)
            order[#order + 1] = key
        end
    end
    return names, order
end

local function DungeonNames(catalogue)
    local names = {}
    for _, dungeon in ipairs(catalogue) do names[dungeon.id] = dungeon.name end
    return names
end

-- Every dungeon either page lists; ExBoss can add older ones to the trash list.
local function AuraDungeonNames()
    local names, order = DungeonNames(I.Catalogue()), {}
    for id, name in pairs(DungeonNames(I.AuraCatalogue())) do names[id] = name end
    for id in pairs(names) do order[#order + 1] = id end
    table.sort(order, function(a, b) return names[a] < names[b] end)
    return names, order
end

local function Several(kind, scope, which, create)
    local rules, out, have = I.Rules(create) or {}, {}, {}
    for uid, rule in pairs(rules) do
        if I.Valid(rule) and rule.trigger.type == kind and (scope == EVERYWHERE or rule.trigger.mapID == scope) then
            have[rule.trigger.mapID .. ":" .. rule.trigger.spellID] = true
            if which == "all" or which == "new" or (which == "on") == (rule.enabled ~= false) then
                out[#out + 1] = { saved = rules, key = uid, alert = rule, spellID = rule.trigger.spellID }
            end
        end
    end
    if which ~= "new" then return out end
    local trash = kind == "exboss"
    for _, dungeon in ipairs(trash and I.Catalogue() or I.AuraCatalogue()) do
        for _, ability in ipairs(dungeon.abilities) do
            if (scope == EVERYWHERE or scope == dungeon.id) and not have[dungeon.id .. ":" .. ability.spellID] then
                local rule = (trash and NewTrashRule or NewAuraRule)(ability, dungeon.id)
                rule.enabled = false
                out[#out + 1] = { saved = rules, alert = rule, spellID = ability.spellID }
            end
        end
    end
    return out
end

-- from: the dungeon to start on.
local function ShowEditSeveral(kind, from)
    local Edit = Reminders.EditSeveral
    local trash = kind == "exboss"
    local scopes, order
    if trash then
        scopes, order = DungeonNames(I.Catalogue()), {}
        for _, dungeon in ipairs(I.Catalogue()) do order[#order + 1] = dungeon.id end
    else
        scopes, order = AuraDungeonNames()
    end
    table.insert(order, 1, EVERYWHERE)
    scopes[EVERYWHERE] = ns.L("Everywhere")
    if not trash then
        scopes[0] = ns.L("Every Dungeon or Raid")
        order[#order + 1] = 0
    end
    local names, soundOrder = SoundChoices(not trash)
    local fields = {
        Edit.Switch("Enabled", function(rule, v) rule.enabled = v end),
        Edit.Switch("Healer Reminder", function(rule, v) rule.healerReminder = v or nil end),
        Edit.Sound(names, soundOrder, function(rule, v) rule.display.sound = v end, not trash and I.AuraPick or nil),
    }
    if trash then
        local presets, presetOrder = PresetNames()
        fields[4] = Edit.Switch("Speak the Callout", function(rule, v) rule.display.tts = v end)
        fields[5] = Edit.Seconds("Warning Time", 0, 30, function(rule, v) rule.trigger.timeleft = v end)
        fields[6] = Edit.Seconds("Display Duration", 1, 15, function(rule, v) rule.display.dur = v end)
        fields[7] = { label = "Cooldown Preset", values = presets, order = presetOrder,
            Set = function(rule, v) rule.preset = v ~= ACTIVE_PRESET and v or nil end }
        local kinds, kindOrder = Reminders.AbilityTypeChoices()
        fields[8] = { label = "Color", values = kinds, order = kindOrder, Set = Reminders.SetAbilityType }
        fields[9] = Edit.Text()
        fields[10] = Edit.Switch("Sound Only", function(rule, v) rule.mode = v and "sound" or nil end)
    else
        fields[4] = { label = "When", values = AURA_EVENTS, order = AURA_EVENT_ORDER,
            Set = function(rule, v) rule.trigger.auraEvent = v end }
        fields[5] = { label = "Unit", values = UNITS, order = UNIT_ORDER,
            Set = function(rule, v) rule.trigger.target = v end }
    end
    Edit.Show({
        title = trash and "Edit Several Trash Alerts" or "Edit Several Debuff Alerts",
        scopes = scopes, scopeOrder = order,
        scope = scopes[from] and from or EVERYWHERE,
        which = { "all", "on", "off", "new" }, fields = fields,
        Items = function(scope, which, create) return Several(kind, scope, which, create) end,
        Valid = I.Valid, NewKey = I.NewKey,
        Changed = function()
            I.Refresh()
            Refresh()
        end,
    })
end

-- state holds every field so a re-render keeps what was typed.
local Render
local function Box(panel, key, label, state, field, letters, y)
    local title = UI.KeepFont(panel, key .. "Label", 11, nil, T.muted)
    title:SetPoint("TOPLEFT", PAD, y)
    title:SetText(ns.L(label))
    local box = UI.Keep(panel, key, ns.NewEditBox)
    box:SetPoint("TOPLEFT", PAD, y - 16)
    box:SetPoint("RIGHT", -PAD, 0)
    box:SetHeight(26)
    box:SetMaxLetters(letters)
    box:SetText(state[field])
    box:SetScript("OnTextChanged", function(self) state[field] = self:GetText() end)
    return y - FIELD_H
end

local function Rule(state)
    local spellID, d = tonumber(state.spellID), state.display
    return {
        name = state.name ~= "" and state.name or ns.L("Alert"),
        enabled = state.enabled, healerReminder = state.healer or nil,
        trigger = { type = "auraSound", spellID = spellID,
            mapID = state.mapID == OTHER_INSTANCE and tonumber(state.instanceID) or state.mapID,
            auraEvent = state.auraEvent, target = state.target },
        display = { type = d.type or "icon", text = d.text or "", sound = state.sound, spellID = d.spellID or spellID,
            dur = DEFAULT_LINGER, tts = false, castRepeat = d.castRepeat, castAudio = d.castAudio },
    }
end

local function EditorBody(panel, state, y)
    local W, _, h = UI.Widgets
    y = Box(panel, "name", "Name", state, "name", NAME_LETTERS, y)
    y = Box(panel, "spell", "Aura Spell ID", state, "spellID", ID_LETTERS, y)
    local values, order = AuraDungeonNames()
    if state.mapID ~= OTHER_INSTANCE and not values[state.mapID] then
        values[state.mapID] = state.mapID == 0 and ns.L("Every Dungeon or Raid")
            or ns.L("Instance %d"):format(state.mapID)
        order[#order + 1] = state.mapID
    end
    values[OTHER_INSTANCE] = ns.L("Another Instance (by ID)")
    order[#order + 1] = OTHER_INSTANCE
    _, h = W:DualRow(panel, y,
        { type = "dropdown", text = ns.L("Dungeon"), values = values, order = order,
          tooltip = ns.L("The list is the dungeons that have trash or debuff alerts. Pick Another Instance to type "
              .. "an instance ID; 0 is every dungeon or raid."),
          getValue = function() return state.mapID end,
          setValue = function(v)
              state.mapID = v
              Render(state)
          end })
    y = y - h
    if state.mapID == OTHER_INSTANCE then
        y = Box(panel, "instance", "Instance ID (0 = every dungeon or raid)", state, "instanceID", ID_LETTERS, y)
    end
    _, h = W:DualRow(panel, y,
        { type = "dropdown", text = ns.L("When"), values = AURA_EVENTS, order = AURA_EVENT_ORDER,
          getValue = function() return state.auraEvent end,
          setValue = function(v) state.auraEvent = v end },
        { type = "dropdown", text = ns.L("Unit"), values = UNITS, order = UNIT_ORDER,
          tooltip = ns.L("Any Enemy needs enemy nameplates switched on, and hears a buff on any mob or boss "
              .. "that has one."),
          getValue = function() return state.target end,
          setValue = function(v) state.target = v end })
    y = y - h
    local names, soundOrder = SoundChoices(true)
    _, h = W:DualRow(panel, y,
        { type = "dropdown", text = ns.L("Sound"), values = names, order = soundOrder,
          tooltip = ns.L("The Stoneform and Shadowmeld voices need Unit: Me, and stay "
              .. "silent while that racial is on cooldown, unknown or unusable."),
          getValue = function() return state.sound end,
          setValue = function(v) state.sound = v end })
    y = y - h
    _, h = W:DualRow(panel, y,
        { type = "toggle", text = ns.L("Enabled"),
          getValue = function() return state.enabled end,
          setValue = function(v) state.enabled = v end },
        { type = "toggle", text = ns.L("Healer Reminder"),
          tooltip = ns.L("Marks this alert for the Healer Reminders switch under General."),
          getValue = function() return state.healer end,
          setValue = function(v) state.healer = v end })
    return y - h
end

Render = function(state)
    local dimmer, panel = ns.MakeModal(PANEL_W, 600, "integrationEditor")
    local head = UI.KeepFont(panel, "head", 14, "OUTLINE")
    head:SetPoint("TOP", 0, -16)
    head:SetText(ns.L("Debuff Alert"))
    local sub = UI.KeepFont(panel, "sub", 11, nil, T.muted)
    sub:SetPoint("TOP", 0, -36)
    sub:SetText(ns.L("Saved for this profile and spec."))
    local y = EditorBody(panel, state, -60)
    panel:SetHeight(-y + 60)
    UI.KeepButton(panel, "test", "Test", 90, 26, function()
        local rule = Rule(state)
        if I.Valid(rule) then I.Preview(rule) else ns.Print(TEXT_BAD_RULE) end
    end):SetPoint("BOTTOM", panel, "BOTTOM", -100, 16)
    UI.KeepButton(panel, "save", "Save", 90, 26, function()
        local rule = Rule(state)
        if not I.Valid(rule) then return ns.Print(TEXT_BAD_RULE) end
        local uid = I.Save(state.uid, rule)
        dimmer:Hide()
        state.onSaved(uid, rule)
    end):SetPoint("BOTTOM", panel, "BOTTOM", 0, 16)
    UI.KeepButton(panel, "cancel", "Cancel", 90, 26, function() dimmer:Hide() end)
        :SetPoint("BOTTOM", panel, "BOTTOM", 100, 16)
    dimmer:Show()
end

-- rule nil starts a new alert, for the instance given.
local function ShowEditor(uid, rule, mapID, onSaved)
    local t, d = rule and rule.trigger or {}, rule and rule.display or {}
    local _, dungeons = AuraDungeonNames()
    Render({
        uid = uid, display = d, onSaved = onSaved,
        name = rule and rule.name or "", spellID = tostring(t.spellID or ""),
        mapID = t.mapID or mapID or dungeons[1], instanceID = tostring(t.mapID or 0),
        auraEvent = t.auraEvent or "Added", target = t.target or "player", sound = d.sound or "none",
        enabled = not rule or rule.enabled ~= false, healer = rule ~= nil and rule.healerReminder == true,
    })
end

Reminders.TrashAlerts = { New = NewTrashRule, PresetNames = PresetNames, SoundChoices = SoundChoices,
    ShowCopy = ShowCopy, ShowEditSeveral = ShowEditSeveral, ACTIVE_PRESET = ACTIVE_PRESET }
Reminders.DebuffAlerts = { New = NewAuraRule, SoundChoices = SoundChoices, ShowCopy = ShowCopy,
    ShowEditSeveral = ShowEditSeveral, ShowEditor = ShowEditor, EVENTS = AURA_EVENTS, EVENT_ORDER = AURA_EVENT_ORDER,
    UNITS = UNITS, UNIT_ORDER = UNIT_ORDER }
