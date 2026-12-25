-- IntegrationsPage.lua: Trash & Debuffs > Trash and Debuffs, the trash alerts and debuff or buff sounds saved per spec.
local ns = _G.NaowhSmartReminders

local UI = ns.UI
local T = ns.THEME
local Reminders = ns.Reminders
local I = Reminders.Integrations
local Bosses = Reminders.Bosses

local PANEL_W = 480
local PAD = 20
local ROW_H = 44
local FIELD_H = 50
local NAME_LETTERS, ID_LETTERS, TEXT_LETTERS = 40, 12, 80
local DEFAULT_WARN, DEFAULT_LINGER = 5, 3
local REMOVE_RED = { r = 1, g = 0.38, b = 0.38 }
local ACTIVE_PRESET = "none"
local OTHER_INSTANCE = "other"
local EVERYWHERE = "all"
local ELSEWHERE = "saved"
local AURA_EVENTS = { Added = "Applied", ApplicationsIncreased = "Stack Increased", Removed = "Removed" }
local AURA_EVENT_ORDER = { "Added", "ApplicationsIncreased", "Removed" }
local UNITS = { player = "Me", party = "Party Members", boss = "Bosses", enemy = "Any Enemy" }
local UNIT_ORDER = { "player", "party", "boss", "enemy" }
local ON_UNIT = { player = "you", party = "a party member", boss = "a boss", enemy = "an enemy" }
local RACIAL_NAMES = { ["voice:stoneform-ready"] = "Stoneform - Naowh",
    ["voice:shadowmeld-ready"] = "Shadowmeld - Naowh" }

local TEXT_BAD_RULE = ns.L("|cffff6060Check the spell ID, instance and sound. A racial voice needs Unit: Me.|r")
local TEXT_COPIED = ns.L("copied |cff0091ed%d|r %s from %s.")
local TEXT_COPY_SKIPPED = ns.L("copied |cff0091ed%d|r %s from %s, and left %d already here alone.")

local selectedDungeon, selectedAuras

local function Refresh()
    UI:RefreshPage(true)
end

local function NewRow(pane)
    local row = CreateFrame("Frame", nil, pane)
    row:SetHeight(ROW_H)
    row.toggle = UI.BuildToggleControl(row, nil,
        function() return row.rule ~= nil and row.rule.enabled ~= false end,
        function(v) row.onToggle(v) end)
    row.toggle:SetPoint("LEFT", row, "LEFT", 0, 0)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(24, 24)
    row.icon:SetPoint("LEFT", row.toggle, "RIGHT", 10, 0)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.edit = ns.Button(row, "...", 30, 26, function() row.onEdit() end)
    row.edit:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    row.test = ns.Button(row, "Test", 44, 26, function() I.Preview(row.rule) end)
    row.test:SetPoint("RIGHT", row.edit, "LEFT", -4, 0)
    row.remove = ns.Button(row, "X", 26, 26, function()
        ns.Confirm(ns.L("Delete the alert |cff0091ed%s|r?"):format(row.rule.name or ""), function()
            I.Rules(false)[row.uid] = nil
            I.Refresh()
            Refresh()
        end, nil, "Delete", "Cancel")
    end)
    row.remove:SetPoint("RIGHT", row.test, "LEFT", -4, 0)
    row.remove.label:SetTextColor(REMOVE_RED.r, REMOVE_RED.g, REMOVE_RED.b, 1)
    row.title = ns.Font(row, 13)
    row.title:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, 4)
    row.title:SetPoint("RIGHT", row.remove, "LEFT", -8, 0)
    row.title:SetJustifyH("LEFT")
    row.desc = ns.Font(row, 11, nil, T.muted)
    row.desc:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -3)
    row.desc:SetPoint("RIGHT", row.remove, "LEFT", -8, 0)
    row.desc:SetJustifyH("LEFT")
    local line = ns.Solid(row, "ARTWORK", T.line, 1)
    line:SetPoint("BOTTOMLEFT")
    line:SetPoint("BOTTOMRIGHT")
    line:SetHeight(1)
    return row
end

local function Row(pane, py, uid, rule, icon, title, desc)
    local row = UI.Keep(pane, "row", NewRow)
    row:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, py)
    row:SetPoint("RIGHT")
    row.uid, row.rule = uid, rule
    row.toggle._refreshValue()
    row.icon:SetTexture(icon)
    row.title:SetText(title)
    row.desc:SetText(desc)
    row.test:SetShown(rule ~= nil)
    row.remove:SetShown(rule ~= nil)
    row.onToggle = function(v)
        rule.enabled = v
        I.Refresh()
        Refresh()
    end
    return row
end

local function Pane(parent, y)
    local pane = UI.Keep(parent, "integrationPane", function(p) return CreateFrame("Frame", nil, p) end)
    pane:SetPoint("TOPLEFT", parent, "TOPLEFT", UI.CONTENT_PAD, y)
    pane:SetPoint("RIGHT", parent, "RIGHT", -UI.CONTENT_PAD, 0)
    pane:SetHeight(1)
    return pane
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
                out[#out + 1] = { saved = rules, alert = (trash and NewTrashRule or NewAuraRule)(ability, dungeon.id),
                    spellID = ability.spellID }
            end
        end
    end
    return out
end

local function ShowEditSeveral(kind)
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
        fields[5] = Edit.Seconds("Warn Before It Is Ready", 0, 30, function(rule, v) rule.trigger.timeleft = v end)
        fields[6] = Edit.Seconds("Linger", 1, 15, function(rule, v) rule.display.dur = v end)
        fields[7] = { label = "Cooldown Preset", values = presets, order = presetOrder,
            Set = function(rule, v) rule.preset = v ~= ACTIVE_PRESET and v or nil end }
        local kinds, kindOrder = Reminders.AbilityTypeChoices()
        fields[8] = { label = "Color", values = kinds, order = kindOrder, Set = Reminders.SetAbilityType }
        fields[9] = Edit.Text()
    else
        fields[4] = { label = "When", values = AURA_EVENTS, order = AURA_EVENT_ORDER,
            Set = function(rule, v) rule.trigger.auraEvent = v end }
        fields[5] = { label = "Unit", values = UNITS, order = UNIT_ORDER,
            Set = function(rule, v) rule.trigger.target = v end }
    end
    Edit.Show({
        title = trash and "Edit Several Trash Alerts" or "Edit Several Debuff Alerts",
        scopes = scopes, scopeOrder = order,
        scope = trash and scopes[selectedDungeon] and selectedDungeon or scopes[selectedAuras] and not trash
            and selectedAuras or EVERYWHERE,
        which = { "all", "on", "off", "new" }, fields = fields,
        Items = function(scope, which, create) return Several(kind, scope, which, create) end,
        Valid = I.Valid, NewKey = I.NewKey,
        Changed = function()
            I.Refresh()
            Refresh()
        end,
    })
end

local function ToolButtons(parent, y, kind, noun)
    local edit = UI.KeepButton(parent, "editSeveral", "Edit Several", 160, 26, function() ShowEditSeveral(kind) end)
    edit:SetPoint("TOPLEFT", parent, "TOPLEFT", UI.CONTENT_PAD, y)
    ns.Tooltip(edit, "Edit Several", "Makes the same change to many " .. noun .. " at once.")
    if #I.SpecsWithRules(kind) == 0 then return y - 34 end
    local copy = UI.KeepButton(parent, "copySpec", "Copy From Spec", 160, 26, function() ShowCopy(kind, noun) end)
    copy:SetPoint("LEFT", edit, "RIGHT", 8, 0)
    ns.Tooltip(copy, "Copy From Spec", "Brings another spec's " .. noun .. " over to this one. They are saved "
        .. "per spec, and anything already here is left alone.")
    return y - 34
end

-- One editor for both kinds; state holds every field so a re-render keeps what was typed.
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
    local trigger = { type = state.kind, spellID = tonumber(state.spellID) }
    if state.kind == "exboss" then
        trigger.mapID, trigger.timeleft = state.mapID, state.warn
    else
        trigger.mapID = state.mapID == OTHER_INSTANCE and tonumber(state.instanceID) or state.mapID
        trigger.auraEvent, trigger.target = state.auraEvent, state.target
    end
    local d = state.display
    return {
        name = state.name ~= "" and state.name or ns.L("Alert"),
        enabled = state.enabled, healerReminder = state.healer or nil,
        preset = state.kind == "exboss" and state.preset ~= ACTIVE_PRESET and state.preset or nil,
        abilityType = state.abilityType ~= "auto" and state.abilityType or nil,
        text = strtrim(state.text) ~= "" and strtrim(state.text) or nil,
        trigger = trigger,
        display = { type = d.type or "icon", text = d.text or "", sound = state.sound,
            spellID = d.spellID or trigger.spellID, dur = state.kind == "exboss" and state.dur or DEFAULT_LINGER,
            tts = state.kind == "exboss" and state.tts or false, castRepeat = d.castRepeat, castAudio = d.castAudio },
    }
end

local function EditorBody(panel, state, y)
    local W = UI.Widgets
    local h
    y = Box(panel, "name", "Name", state, "name", NAME_LETTERS, y)
    if state.kind == "exboss" then
        y = Box(panel, "text", "On-Screen Text", state, "text", TEXT_LETTERS, y)
        local values, order = PresetNames()
        if not values[state.preset] then
            values[state.preset] = ns.L("Missing Preset: %s"):format(state.preset)
            order[#order + 1] = state.preset
        end
        local kinds, kindOrder = Reminders.AbilityTypeChoices(tonumber(state.spellID))
        _, h = W:DualRow(panel, y,
            { type = "slider", text = ns.L("Warn Before It Is Ready"), min = 0, max = 30, step = 1,
              tooltip = ns.L("Seconds before the ability is expected ready again. It predicts readiness, "
                  .. "not a confirmed cast."),
              getValue = function() return state.warn end,
              setValue = function(v) state.warn = v end },
            { type = "slider", text = ns.L("Linger"), min = 1, max = 15, step = 1,
              getValue = function() return state.dur end,
              setValue = function(v) state.dur = v end })
        y = y - h
        _, h = W:DualRow(panel, y,
            { type = "dropdown", text = ns.L("Cooldown Preset"), values = values, order = order,
              tooltip = ns.L("When it fires, this calls the highest defensive on the preset still ready."),
              getValue = function() return state.preset end,
              setValue = function(v) state.preset = v end },
            { type = "dropdown", text = ns.L("Color"), values = kinds, order = kindOrder,
              tooltip = ns.L("What the ability counts as for its color. Ability Colors on the Setup page has to "
                  .. "be on."),
              getValue = function() return state.abilityType end,
              setValue = function(v) state.abilityType = v end })
        y = y - h
    else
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
    end
    local names, order = SoundChoices(state.kind == "auraSound")
    local sound = { type = "dropdown", text = ns.L("Sound"), values = names, order = order,
        tooltip = state.kind == "auraSound" and ns.L("The Stoneform and Shadowmeld voices need Unit: Me, and stay "
            .. "silent while that racial is on cooldown, unknown or unusable.") or nil,
        getValue = function() return state.sound end,
        setValue = function(v) state.sound = v end }
    if state.kind == "exboss" then
        _, h = W:DualRow(panel, y, sound,
            { type = "toggle", text = ns.L("Speak the Callout"),
              getValue = function() return state.tts end,
              setValue = function(v) state.tts = v end })
    else
        _, h = W:DualRow(panel, y, sound)
    end
    y = y - h
    _, h = W:DualRow(panel, y,
        { type = "toggle", text = ns.L("Enabled"),
          getValue = function() return state.enabled end,
          setValue = function(v) state.enabled = v end },
        { type = "toggle", text = ns.L("Healer Reminder"),
          tooltip = ns.L("Marks this alert for the Healer Reminders switch on the Setup page."),
          getValue = function() return state.healer end,
          setValue = function(v) state.healer = v end })
    return y - h
end

Render = function(state)
    local dimmer, panel = ns.MakeModal(PANEL_W, 600, "integrationEditor")
    local head = UI.KeepFont(panel, "head", 14, "OUTLINE")
    head:SetPoint("TOP", 0, -16)
    head:SetText(ns.L(state.kind == "exboss" and "Trash Alert" or "Debuff Alert"))
    local sub = UI.KeepFont(panel, "sub", 11, nil, T.muted)
    sub:SetPoint("TOP", 0, -36)
    sub:SetText(state.subtitle or "")
    local y = EditorBody(panel, state, -60)
    panel:SetHeight(-y + 60)
    UI.KeepButton(panel, "test", "Test", 90, 26, function()
        local rule = Rule(state)
        if I.Valid(rule) then I.Preview(rule) else ns.Print(TEXT_BAD_RULE) end
    end):SetPoint("BOTTOM", panel, "BOTTOM", -100, 16)
    UI.KeepButton(panel, "save", "Save", 90, 26, function()
        local rule = Rule(state)
        if not I.Valid(rule) then return ns.Print(TEXT_BAD_RULE) end
        I.Save(state.uid, rule)
        if state.kind == "auraSound" then
            selectedAuras = Reminders.AURAS[rule.trigger.mapID] and rule.trigger.mapID or ELSEWHERE
        end
        dimmer:Hide()
        Refresh()
    end):SetPoint("BOTTOM", panel, "BOTTOM", 0, 16)
    UI.KeepButton(panel, "cancel", "Cancel", 90, 26, function() dimmer:Hide() end)
        :SetPoint("BOTTOM", panel, "BOTTOM", 100, 16)
    dimmer:Show()
end

-- rule nil starts a new alert, from the ability or aura listed, or blank.
local function ShowEditor(kind, uid, rule, ability, mapID)
    local t, d = rule and rule.trigger or {}, rule and rule.display or {}
    local _, dungeons = AuraDungeonNames()
    Render({
        kind = kind, uid = uid, display = d,
        subtitle = ability and ("%s  |  %s"):format(ability.mob, ns.L("Spell %d"):format(ability.spellID))
            or ns.L("Saved for this profile and spec."),
        name = rule and rule.name or ability and ability.name or "",
        spellID = tostring(t.spellID or ability and ability.spellID or ""),
        mapID = t.mapID or mapID or selectedAuras ~= ELSEWHERE and selectedAuras or dungeons[1],
        instanceID = tostring(t.mapID or 0),
        warn = t.timeleft or DEFAULT_WARN, dur = d.dur or DEFAULT_LINGER,
        preset = rule and rule.preset or ACTIVE_PRESET, abilityType = rule and rule.abilityType or "auto",
        text = rule and rule.text or "",
        auraEvent = t.auraEvent or "Added", target = t.target or ability and ability.on or "player",
        sound = d.sound or kind == "auraSound" and ability and I.AuraPick(ability.spellID) or "none",
        tts = d.tts == true,
        enabled = not rule or rule.enabled ~= false, healer = rule ~= nil and rule.healerReminder == true,
    })
end

function ns.BuildTrashPage(parent, y)
    local W = UI.Widgets
    I.Refresh()
    local _, h = W:Note(parent, "Calls a defensive a few seconds before a trash ability is ready again. Smart "
        .. "Reminders times the Season 3 dungeons itself, except Iron Docks. ExBoss times that one and any older "
        .. "dungeons. Switch an ability on to start from the defaults. Alerts are saved per spec.", y)
    y = y - h
    local status = UI.KeepFont(parent, "trashStatus", 11, nil, T.muted)
    status:SetPoint("TOPLEFT", parent, "TOPLEFT", UI.CONTENT_PAD, y)
    status:SetText(I.trashStatus or "")
    I.OnStatusChanged = function() status:SetText(I.trashStatus or "") end
    y = y - 22
    y = ToolButtons(parent, y, "exboss", ns.L("trash alerts"))

    local catalogue = I.Catalogue()
    local rules = I.Rules(false) or {}
    local savedFor, claimed = {}, {}
    for uid, r in pairs(rules) do
        if I.Valid(r) and r.trigger.type == "exboss" then
            local key = r.trigger.mapID .. ":" .. r.trigger.spellID
            if not savedFor[key] or uid < savedFor[key] then savedFor[key] = uid end
        end
    end
    for _, dungeon in ipairs(catalogue) do
        for _, ability in ipairs(dungeon.abilities) do
            local uid = savedFor[dungeon.id .. ":" .. ability.spellID]
            if uid then claimed[uid] = true end
        end
    end
    local loose = {}
    for uid, r in pairs(rules) do
        if I.Valid(r) and r.trigger.type == "exboss" and not claimed[uid] then loose[#loose + 1] = uid end
    end
    table.sort(loose)

    local values, order = DungeonNames(catalogue), {}
    for _, dungeon in ipairs(catalogue) do order[#order + 1] = dungeon.id end
    if #loose > 0 then
        values.saved = ns.L("Saved (not in the list)")
        order[#order + 1] = "saved"
    end
    if not values[selectedDungeon] then selectedDungeon = order[1] end
    _, h = W:DualRow(parent, y,
        { type = "dropdown", text = ns.L("Dungeon"), width = 220, values = values, order = order,
          getValue = function() return selectedDungeon end,
          setValue = function(v)
              selectedDungeon = v
              Refresh()
          end })
    y = y - h - 6

    local pane = Pane(parent, y)
    local py = 0
    if selectedDungeon == "saved" then
        for _, uid in ipairs(loose) do
            local rule = rules[uid]
            local row = Row(pane, py, uid, rule, C_Spell.GetSpellTexture(rule.trigger.spellID), rule.name,
                ns.L("Spell %d, %ss before it is ready"):format(rule.trigger.spellID, rule.trigger.timeleft))
            row.onEdit = function() ShowEditor("exboss", uid, rule) end
            py = py - ROW_H
        end
    else
        local dungeon
        for _, d in ipairs(catalogue) do
            if d.id == selectedDungeon then dungeon = d end
        end
        for _, ability in ipairs(dungeon.abilities) do
            local uid = savedFor[dungeon.id .. ":" .. ability.spellID]
            local rule = uid and rules[uid]
            local row = Row(pane, py, uid, rule, ability.icon, ability.name, rule
                and ns.L("%s, %ss before it is ready"):format(ability.mob, rule.trigger.timeleft)
                or ns.L("%s, not set up"):format(ability.mob))
            row.onEdit = function() ShowEditor("exboss", uid, rule, ability, dungeon.id) end
            if not rule then
                row.onToggle = function(v)
                    if not v then return end
                    I.Save(nil, NewTrashRule(ability, dungeon.id))
                    Refresh()
                end
            end
            py = py - ROW_H
        end
    end
    return y + py - 12
end

function ns.BuildDebuffsPage(parent, y)
    local W = UI.Widgets
    I.Refresh()
    local _, h = W:Note(parent, "The game plays a sound when a debuff lands on you or your party, or when a boss or "
        .. "mob gains a buff. Switch one on to start with Naowh's call for it, or add any other by its aura spell "
        .. "ID. Alerts are saved per spec.", y)
    y = y - h
    local status = UI.KeepFont(parent, "auraStatus", 11, nil, T.muted)
    status:SetPoint("TOPLEFT", parent, "TOPLEFT", UI.CONTENT_PAD, y)
    status:SetPoint("RIGHT", parent, "RIGHT", -UI.CONTENT_PAD, 0)
    status:SetJustifyH("LEFT")
    local function StatusText()
        return (I.auraStatus or "") .. (I.racialStatus and ("  " .. I.racialStatus) or "")
    end
    status:SetText(StatusText())
    I.OnStatusChanged = function() status:SetText(StatusText()) end
    y = y - 22
    local add = UI.KeepButton(parent, "add", "+ Add a Debuff Alert", 180, 26, function()
        ShowEditor("auraSound")
    end)
    add:SetPoint("TOPLEFT", parent, "TOPLEFT", UI.CONTENT_PAD, y)
    y = y - 34
    y = ToolButtons(parent, y, "auraSound", ns.L("debuff alerts"))

    local catalogue = I.AuraCatalogue()
    local values, order = DungeonNames(catalogue), {}
    for _, dungeon in ipairs(catalogue) do order[#order + 1] = dungeon.id end
    local rules, uids, elsewhere = I.Rules(false) or {}, {}, false
    for uid, rule in pairs(rules) do
        if I.Valid(rule) and rule.trigger.type == "auraSound" then
            uids[#uids + 1] = uid
            elsewhere = elsewhere or not values[rule.trigger.mapID]
        end
    end
    table.sort(uids)
    if elsewhere then
        values[ELSEWHERE] = ns.L("Saved for Other Instances")
        order[#order + 1] = ELSEWHERE
    end
    if not values[selectedAuras] then selectedAuras = values[ELSEWHERE] and ELSEWHERE or order[1] end
    _, h = W:DualRow(parent, y,
        { type = "dropdown", text = ns.L("Dungeon"), width = 220, values = values, order = order,
          getValue = function() return selectedAuras end,
          setValue = function(v)
              selectedAuras = v
              Refresh()
          end })
    y = y - h - 6

    local pane = Pane(parent, y)
    local py = 0
    local function AuraRow(uid, rule, aura, mapID)
        local t = rule and rule.trigger
        local row = Row(pane, py, uid, rule, C_Spell.GetSpellTexture((aura or t).spellID),
            rule and rule.name or aura.name, rule
            and ns.L("Aura %d on %s, when %s"):format(t.spellID, ns.L(ON_UNIT[t.target]),
                ns.L(AURA_EVENTS[t.auraEvent]):lower())
            or ns.L("%s, on %s, not set up"):format(aura.mob, ns.L(ON_UNIT[aura.on])))
        row.onEdit = function() ShowEditor("auraSound", uid, rule, aura, mapID) end
        if not rule then
            row.onToggle = function(v)
                if not v then return end
                local new = NewAuraRule(aura, mapID)
                if I.Valid(new) then
                    I.Save(nil, new)
                else
                    ShowEditor("auraSound", nil, nil, aura, mapID)
                end
                Refresh()
            end
        end
        py = py - ROW_H
    end

    if selectedAuras ~= ELSEWHERE then
        local claimed = {}
        for _, dungeon in ipairs(catalogue) do
            for _, aura in ipairs(dungeon.id == selectedAuras and dungeon.abilities or {}) do
                local mine
                for _, uid in ipairs(uids) do
                    local t = rules[uid].trigger
                    if not mine and t.spellID == aura.spellID and t.mapID == dungeon.id then mine = uid end
                end
                if mine then claimed[mine] = true end
                AuraRow(mine, rules[mine], aura, dungeon.id)
            end
        end
        for _, uid in ipairs(uids) do
            if rules[uid].trigger.mapID == selectedAuras and not claimed[uid] then AuraRow(uid, rules[uid]) end
        end
        return y + py - 12
    end

    local names = DungeonNames(I.Catalogue())
    local groups, byMap = {}, {}
    for _, uid in ipairs(uids) do
        local mapID = rules[uid].trigger.mapID
        if not Reminders.AURAS[mapID] then
            local group = byMap[mapID]
            if not group then
                group = { mapID = mapID, uids = {}, name = mapID == 0 and ns.L("Every Dungeon or Raid")
                    or names[mapID] or ns.L("Instance %d"):format(mapID) }
                byMap[mapID] = group
                groups[#groups + 1] = group
            end
            group.uids[#group.uids + 1] = uid
        end
    end
    table.sort(groups, function(a, b)
        if (a.mapID == 0) ~= (b.mapID == 0) then return b.mapID == 0 end
        return a.name < b.name
    end)
    for _, group in ipairs(groups) do
        local heading = UI.KeepFont(pane, "group", 13, nil, T.accent)
        heading:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, py - 4)
        heading:SetText(group.name)
        py = py - 26
        for _, uid in ipairs(group.uids) do AuraRow(uid, rules[uid]) end
    end
    return y + py - 12
end
