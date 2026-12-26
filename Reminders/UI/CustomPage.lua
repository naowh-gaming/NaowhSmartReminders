-- CustomPage.lua: Bosses > Custom Reminders, reminders written per boss and fired by a boss mod's message or bar, or the pull.
local ns = _G.NaowhSmartReminders

local UI = ns.UI
local T = ns.THEME
local Reminders = ns.Reminders
local S = Reminders.Settings
local Custom = Reminders.Custom
local Bosses = Reminders.Bosses
local Raid = Reminders.Raid

local PANEL_W = 480
local PAD = 20
local ROW_H = 44
local FIELD_H = 50
local LINGER_MIN, LINGER_MAX = 1, 10
local NAME_LETTERS, KEY_LETTERS, COUNTER_LETTERS, DELAY_LETTERS, TIMELEFT_LETTERS = 40, 40, 40, 60, 6
local DEFAULT_TIMELEFT = 5
local REMOVE_RED = { r = 1, g = 0.38, b = 0.38 }
local DEAD_TRIGGER = "|cffff6060%s|r"

local TRIGGERS = { bwmsg = "Boss Mod Message", bwtimer = "Boss Mod Bar", pull = "Pull" }
local TRIGGER_ORDER = { "bwmsg", "bwtimer", "pull" }
local DELAY_LABEL = { bwmsg = "Show Seconds After the Message", bwtimer = "Show Seconds After That",
    pull = "Show Seconds After the Pull" }
local TRIGGER_NAMES = {
    combat = "In Combat", aura = "Aura", spell = "Spell",
    caststart = "Boss Cast Starts", castend = "Boss Cast Finishes",
}

local TEXT_SWITCH_ON = ns.L("switch Smart Reminders on first.")
local TEXT_REMINDER_OFF = ns.L("this reminder is switched off or belongs to another spec.")
local TEXT_NOTHING_TO_CALL = ns.L("nothing on that preset is talented and ready, so there is nothing to call.")
local TEXT_BAD_TRIGGER = ns.L("|cffff6060Enter a spell ID or key, and a delay of zero or more seconds.|r")
local TEXT_BAD_TIMELEFT = ns.L("|cffff6060Enter how many seconds before the bar ends, zero or more.|r")
local TEXT_BAD_COUNTER = ns.L("|cffff6060Enter a counter such as 2, >3 or >3,+<7, or leave it blank.|r")
local TEXT_NO_BOSS_MOD = ns.L("Needs BigWigs or DBM")
local TEXT_TRIGGER_TIP = ns.L("Message fires when your boss mod announces the ability. Bar fires a set time before "
    .. "the ability's bar ends. Pull fires as the fight starts. Blank delays fire straight away.")
local TEXT_COUNTER_TIP = ns.L("Blank fires every time. Match a count with >N, >=N, <N, <=N, !N (not N) or a bare "
    .. "number (exactly N). Separate conditions with a comma to match any of them, or add a leading + on the "
    .. "second one to require both: >3,+<7 fires on the 4th to 6th.")
local TEXT_DELAY_TIP = ns.L("Seconds after the message. Blank fires straight away; a comma list fires once for "
    .. "each. The ability's message has to be switched on in your boss mod, or it never sends one.")

local selectedInstance, selectedBoss = 1, {}

local function Refresh()
    UI:RefreshPage(true)
end

local function SpellName(key)
    return type(key) == "number" and key > 0 and C_Spell.GetSpellName(key) or tostring(key)
end

local function Describe(r)
    local trigger = r.trigger or {}
    local text
    if trigger.type == "bwmsg" then
        text = ns.L("Message: %s"):format(SpellName(trigger.spellID))
    elseif trigger.type == "bwtimer" then
        text = ns.L("Timer: %s, %ss before it ends"):format(SpellName(trigger.spellID), tostring(trigger.timeleft))
    elseif trigger.type == "pull" then
        text = ns.L("Pull")
    else
        text = DEAD_TRIGGER:format(ns.L("%s, which this version does not fire"):format(
            ns.L(TRIGGER_NAMES[trigger.type] or tostring(trigger.type))))
    end
    if (trigger.type == "bwmsg" or trigger.type == "bwtimer") and not (_G.BigWigsLoader or _G.DBM) then
        text = text .. "  " .. DEAD_TRIGGER:format(TEXT_NO_BOSS_MOD)
    end
    if r.specID and r.specID ~= ns.CurrentSpec() then
        local _, spec = GetSpecializationInfoByID(r.specID)
        text = text .. "  |cff9a9ea6(" .. (spec or r.specID) .. ")|r"
    end
    return text
end

local function Test(uid, r)
    if not S.Get("enabled") then return ns.Print(TEXT_SWITCH_ON) end
    if not Custom.On(r) then return ns.Print(TEXT_REMINDER_OFF) end
    if not Custom.Fire(uid, r) then ns.Print(TEXT_NOTHING_TO_CALL) end
end

-- The journal's instances, then any boss with reminders saved that the journal no longer lists.
local function Instances(data)
    local list, known, saved = {}, {}, {}
    for _, inst in ipairs(data) do
        list[#list + 1] = inst
        for _, boss in ipairs(inst.bosses) do known[tostring(boss.encounterID)] = true end
    end
    local db = ns.DB()
    for _, field in ipairs({ "customReminders", "raidReminders" }) do
        for key, set in pairs(db[field] or {}) do
            local enc = tonumber(key)
            if enc and enc > 0 and not known[key] and next(set) then
                known[key] = true
                saved[#saved + 1] = { name = ns.L("Encounter %d"):format(enc), encounterID = enc, abilities = {} }
            end
        end
    end
    table.sort(saved, function(a, b) return a.encounterID < b.encounterID end)
    if #saved > 0 then list[#list + 1] = { id = "saved", name = ns.L("Saved (not in the journal)"), bosses = saved } end
    return list
end

-- BigWigs keys an option by spell ID, a negative journal section ID or a name.
local function Key(text)
    text = text:match("^%s*(.-)%s*$")
    local n = tonumber(text)
    if n then return n ~= 0 and n == math.floor(n) and n or nil end
    return text ~= "" and text or nil
end

local Render

local function Box(panel, key, label, state, field, letters, y, tip)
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
    if tip then ns.Tooltip(box, label, tip) end
    return y - FIELD_H
end

local function Save(state, ctx)
    local r = ctx.r
    local delayText = state.delay:match("^%s*(.-)%s*$")
    local trigger = r and r.trigger and r.trigger.type == state.type and CopyTable(r.trigger) or {}
    trigger.type = state.type
    trigger.delay = delayText ~= "" and delayText or nil
    if delayText ~= "" and not Custom.Delays(delayText) then return ns.Print(TEXT_BAD_TRIGGER) end
    if state.type ~= "pull" then
        trigger.spellID = Key(state.key)
        local counter = strtrim(state.counter)
        if not Custom.ValidCounter(counter) then return ns.Print(TEXT_BAD_COUNTER) end
        trigger.counter = counter ~= "" and counter or nil
        if not trigger.spellID then return ns.Print(TEXT_BAD_TRIGGER) end
    end
    if state.type == "bwtimer" then
        trigger.timeleft = tonumber(state.timeleft)
        if not trigger.timeleft or trigger.timeleft < 0 then return ns.Print(TEXT_BAD_TIMELEFT) end
    end
    local saved = r and CopyTable(r) or { defensive = true, specID = ns.CurrentSpec() }
    saved.name = state.name ~= "" and state.name or ns.L("Reminder")
    saved.preset, saved.dur, saved.enabled = state.preset, state.dur, state.enabled
    saved.healerReminder = state.healer or nil
    saved.trigger = trigger
    Custom.Set(ctx.enc, true)[ctx.uid or ("r" .. math.floor(GetTime() * 1000) .. math.random(1, 9999))] = saved
    return true
end

Render = function(state, ctx)
    local W = UI.Widgets
    local dimmer, panel = ns.MakeModal(PANEL_W, 600, "customReminderEditor")
    local head = UI.KeepFont(panel, "head", 14, "OUTLINE")
    head:SetPoint("TOP", 0, -16)
    head:SetText(ns.L(ctx.r and "Edit Reminder" or "New Reminder"))

    local y = Box(panel, "name", "Name", state, "name", NAME_LETTERS, -46)
    local _, h = W:DualRow(panel, y,
        { type = "dropdown", text = ns.L("Trigger"), values = TRIGGERS, order = TRIGGER_ORDER, tooltip = TEXT_TRIGGER_TIP,
          getValue = function() return state.type end,
          setValue = function(v)
              state.type = v
              Render(state, ctx)
          end })
    y = y - h
    if state.type ~= "pull" then
        local label = UI.KeepFont(panel, "pickLabel", 11, nil, T.muted)
        label:SetPoint("TOPLEFT", PAD, y)
        label:SetText(ns.L("Ability"))
        y = Bosses.AbilityList(panel, PAD, y - 16, PANEL_W - PAD * 2 - 14, ctx.inst, ctx.boss, function(ability)
            state.key = tostring(ability.spellID)
            if state.name == "" then state.name = ability.title end
            Render(state, ctx)
        end)
        y = Box(panel, "key", "Spell ID / Key", state, "key", KEY_LETTERS, y)
        if state.type == "bwtimer" then
            y = Box(panel, "timeleft", "Seconds Before the Bar Ends", state, "timeleft", TIMELEFT_LETTERS, y)
        end
        y = Box(panel, "counter", "Counter", state, "counter", COUNTER_LETTERS, y, TEXT_COUNTER_TIP)
    end
    y = Box(panel, "delay", DELAY_LABEL[state.type], state, "delay", DELAY_LETTERS, y,
        state.type == "bwmsg" and TEXT_DELAY_TIP or nil)

    local values, order = Bosses.PresetChoices(ctx.r and ctx.r.specID)
    if #order > 0 then
        _, h = W:DualRow(panel, y,
            { type = "dropdown", text = ns.L("Cooldown Preset"), values = values, order = order,
              tooltip = ns.L("When it fires, this calls the highest defensive on the preset still ready."),
              getValue = function() return state.preset end,
              setValue = function(v) state.preset = v end })
        y = y - h
    end
    _, h = W:DualRow(panel, y,
        { type = "slider", text = ns.L("Linger"), min = LINGER_MIN, max = LINGER_MAX, step = 1,
          tooltip = ns.L("Seconds the reminder stays on screen."),
          getValue = function() return state.dur end,
          setValue = function(v) state.dur = v end })
    y = y - h
    _, h = W:DualRow(panel, y,
        { type = "toggle", text = ns.L("Enabled"),
          getValue = function() return state.enabled end,
          setValue = function(v) state.enabled = v end },
        { type = "toggle", text = ns.L("Healer Reminder"),
          tooltip = ns.L("Marks this reminder for the Healer Reminders switch under General."),
          getValue = function() return state.healer end,
          setValue = function(v) state.healer = v end })
    y = y - h
    panel:SetHeight(-y + 60)

    UI.KeepButton(panel, "save", "Save", 90, 26, function()
        if not Save(state, ctx) then return end
        dimmer:Hide()
        Refresh()
    end):SetPoint("BOTTOM", panel, "BOTTOM", -50, 16)
    UI.KeepButton(panel, "cancel", "Cancel", 90, 26, function() dimmer:Hide() end)
        :SetPoint("BOTTOM", panel, "BOTTOM", 50, 16)
    dimmer:Show()
end

local function ShowEditor(inst, boss, uid)
    local set = Custom.Set(boss.encounterID)
    local r = uid and set and set[uid]
    local trigger = r and r.trigger or {}
    local spec = r and r.specID
    local _, order = Bosses.PresetChoices(spec)
    Render({
        name = r and r.name or "",
        type = TRIGGERS[trigger.type] and trigger.type or "bwmsg",
        key = trigger.spellID and tostring(trigger.spellID) or "",
        timeleft = tostring(trigger.timeleft or DEFAULT_TIMELEFT),
        counter = trigger.counter or "",
        delay = trigger.delay and tostring(trigger.delay) or "",
        preset = r and r.preset or Bosses.ActivePreset(spec) or order[1],
        dur = r and r.dur or S.Get("lingerSec"),
        enabled = not r or r.enabled ~= false,
        healer = r and r.healerReminder == true or false,
    }, { inst = inst, boss = boss, enc = boss.encounterID, uid = uid, r = r })
end

local function NewReminderRow(pane)
    local row = CreateFrame("Frame", nil, pane)
    row:SetHeight(ROW_H)
    row.toggle = UI.BuildToggleControl(row, nil,
        function() return row.reminder ~= nil and row.reminder.enabled ~= false end,
        function(v)
            row.reminder.enabled = v
            Refresh()
        end)
    row.toggle:SetPoint("LEFT", row, "LEFT", 0, 0)
    row.edit = ns.Button(row, "...", 30, 26, function() row.onEdit() end)
    row.edit:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    row.test = ns.Button(row, "Test", 44, 26, function() row.onTest() end)
    row.test:SetPoint("RIGHT", row.edit, "LEFT", -4, 0)
    row.remove = ns.Button(row, "X", 26, 26, function()
        ns.Confirm(ns.L("Delete the reminder |cff0091ed%s|r?"):format(row.reminder.name or ""), function()
            row.onDelete()
            Refresh()
        end, nil, "Delete", "Cancel")
    end)
    row.remove:SetPoint("RIGHT", row.test, "LEFT", -4, 0)
    row.remove.label:SetTextColor(REMOVE_RED.r, REMOVE_RED.g, REMOVE_RED.b, 1)
    row.title = ns.Font(row, 13)
    row.title:SetPoint("TOPLEFT", row.toggle, "TOPRIGHT", 10, 2)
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

local function Sorted(set)
    local list = {}
    for uid, r in pairs(set or {}) do list[#list + 1] = { uid = uid, r = r } end
    table.sort(list, function(a, b) return (a.r.name or "") < (b.r.name or "") end)
    return list
end

-- One titled list of reminder rows and its add button; returns the pane offset below it.
local function Section(pane, key, py, heading, list, fill, addText, onAdd)
    local title = UI.KeepFont(pane, key .. "Heading", 14)
    title:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, py)
    title:SetText(heading)
    py = py - 24
    for _, entry in ipairs(list) do
        local row = UI.Keep(pane, key, NewReminderRow)
        row:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, py)
        row:SetPoint("RIGHT")
        row.reminder = entry.r
        fill(row, entry.uid, entry.r)
        row.toggle._refreshValue()
        row.title:SetText(entry.r.name or ns.L("Reminder"))
        py = py - ROW_H
    end
    local none = UI.KeepFont(pane, key .. "None", 12, nil, T.muted)
    none:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, py)
    none:SetShown(#list == 0)
    none:SetText(ns.L("No reminders for this boss yet."))
    if #list == 0 then py = py - 24 end
    py = py - 8
    local add = UI.KeepButton(pane, key .. "Add", addText, 200, 26, onAdd)
    add:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, py)
    return py - 46
end

function ns.BuildCustomRemindersPage(parent, y)
    local W = UI.Widgets
    local _, h = W:Note(parent, "Reminders you write for a boss. Raid reminders show your text, timer or glow to "
        .. "the players you pick when a BigWigs message, bar, the pull or a new phase triggers them. Defensive "
        .. "reminders call the best defensive on their preset that is still ready when BigWigs or DBM sends the "
        .. "message for the ability you pick.", y)
    y = y - h
    local data = Bosses.Journal()
    if not data then
        _, h = W:Note(parent, "Close the Adventure Guide and reopen this page.", y)
        return y - h
    end
    local list = Instances(data)
    if #list == 0 then
        _, h = W:Note(parent, "Nothing found in the Adventure Guide yet.", y)
        return y - h
    end

    if not list[selectedInstance] then selectedInstance = 1 end
    local inst = list[selectedInstance]
    local bossIndex = selectedBoss[inst.id] or 1
    if not inst.bosses[bossIndex] then bossIndex = 1 end
    local boss = inst.bosses[bossIndex]
    local instNames, instOrder, bossNames, bossOrder = {}, {}, {}, {}
    for i, entry in ipairs(list) do instNames[i], instOrder[i] = entry.name, i end
    for i, entry in ipairs(inst.bosses) do bossNames[i], bossOrder[i] = entry.name, i end
    _, h = W:DualRow(parent, y,
        { type = "dropdown", text = ns.L("Instance"), width = 220, values = instNames, order = instOrder,
          getValue = function() return selectedInstance end,
          setValue = function(v)
              selectedInstance = v
              Refresh()
          end },
        { type = "dropdown", text = ns.L("Boss"), width = 220, values = bossNames, order = bossOrder,
          getValue = function() return bossIndex end,
          setValue = function(v)
              selectedBoss[inst.id] = v
              Refresh()
          end })
    y = y - h - 6
    if not boss then return y end

    local pane = UI.Keep(parent, "customPane", function(p) return CreateFrame("Frame", nil, p) end)
    pane:SetPoint("TOPLEFT", parent, "TOPLEFT", UI.CONTENT_PAD, y)
    pane:SetPoint("RIGHT", parent, "RIGHT", -UI.CONTENT_PAD, 0)
    pane:SetHeight(1)
    local enc = boss.encounterID
    local RaidEditor, RaidDisplay = Reminders.RaidEditor, Reminders.RaidDisplay
    local py = Section(pane, "raidReminder", 0,
        inst.isRaid and ns.L("Raid Reminders") or ns.L("Dungeon Reminders"), Sorted(Raid.Set(enc)),
        function(row, uid, entry)
            row.desc:SetText(RaidEditor.Describe(entry))
            row.onEdit = function() RaidEditor.Show(inst, boss, uid) end
            row.onTest = function() RaidDisplay.Show(entry, true) end
            row.onDelete = function() Raid.Set(enc)[uid] = nil end
        end,
        inst.isRaid and ns.L("+ Add a Raid Reminder") or ns.L("+ Add a Dungeon Reminder"),
        function() RaidEditor.Show(inst, boss, nil) end)
    py = Section(pane, "reminder", py, ns.L("Defensive Reminders"), Sorted(Custom.Set(enc)),
        function(row, uid, r)
            row.desc:SetText(Describe(r))
            row.onEdit = function() ShowEditor(inst, boss, uid) end
            row.onTest = function() Test(uid, r) end
            row.onDelete = function() Custom.Set(enc)[uid] = nil end
        end,
        ns.L("+ Add a Defensive Reminder"), function() ShowEditor(inst, boss, nil) end)
    return y + py + 12
end
