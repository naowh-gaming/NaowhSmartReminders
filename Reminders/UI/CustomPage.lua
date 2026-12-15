-- CustomPage.lua: Bosses > Custom Reminders, reminders written per boss and fired by a boss mod's message.
local ns = _G.NaowhSmartReminders

local UI = ns.UI
local T = ns.THEME
local Reminders = ns.Reminders
local S = Reminders.Settings
local Custom = Reminders.Custom
local Bosses = Reminders.Bosses

local PANEL_W = 480
local PAD = 20
local ROW_H = 44
local PICK_ROW_H = 24
local PICK_H = 120
local FIELD_H = 50
local LINGER_MIN, LINGER_MAX = 1, 10
local NAME_LETTERS, KEY_LETTERS, COUNTER_LETTERS, DELAY_LETTERS = 40, 12, 40, 60
local REMOVE_RED = { r = 1, g = 0.38, b = 0.38 }
local DEAD_TRIGGER = "|cffff6060%s|r"

local TRIGGER_NAMES = {
    pull = "Pull", combat = "In Combat", bwtimer = "Timer", aura = "Aura", spell = "Spell",
    caststart = "Boss Cast Starts", castend = "Boss Cast Finishes",
}

local TEXT_SWITCH_ON = ns.L("switch Smart Reminders on first.")
local TEXT_REMINDER_OFF = ns.L("this reminder is switched off or belongs to another spec.")
local TEXT_NOTHING_TO_CALL = ns.L("nothing on that preset is talented and ready, so there is nothing to call.")
local TEXT_BAD_TRIGGER = ns.L("|cffff6060Enter a spell ID or key, and a delay of zero or more seconds.|r")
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
    return key and key > 0 and C_Spell.GetSpellName(key) or tostring(key)
end

local function Describe(r)
    local trigger = r.trigger or {}
    local text
    if trigger.type == "bwmsg" then
        text = ns.L("Message: %s"):format(SpellName(trigger.spellID))
    else
        text = DEAD_TRIGGER:format(ns.L("%s, which this version does not fire"):format(
            ns.L(TRIGGER_NAMES[trigger.type] or tostring(trigger.type))))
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
    for key, set in pairs(ns.DB().customReminders or {}) do
        local enc = tonumber(key)
        if enc and enc > 0 and not known[key] and next(set) then
            saved[#saved + 1] = { name = ns.L("Encounter %d"):format(enc), encounterID = enc, abilities = {} }
        end
    end
    table.sort(saved, function(a, b) return a.encounterID < b.encounterID end)
    if #saved > 0 then list[#list + 1] = { id = "saved", name = ns.L("Saved (not in the journal)"), bosses = saved } end
    return list
end

local function NewPickRow(content)
    local row = CreateFrame("Button", nil, content)
    row:SetHeight(PICK_ROW_H)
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

local function NewPickScroll(panel)
    local scroll = UI.SlimScroll(panel)
    scroll.content = CreateFrame("Frame", nil, scroll)
    scroll:SetScrollChild(scroll.content)
    return scroll
end

local function ShowEditor(inst, boss, uid)
    local W = UI.Widgets
    local enc = boss.encounterID
    local set = Custom.Set(enc)
    local r = uid and set and set[uid]
    local trigger = r and r.trigger or {}
    local values, order = Bosses.PresetChoices()
    local state = {
        preset = r and r.preset or Bosses.ActivePreset() or order[1],
        dur = r and r.dur or S.Get("lingerSec"),
        enabled = not r or r.enabled ~= false,
        healer = r and r.healerReminder == true or false,
    }

    local dimmer, panel = ns.MakeModal(PANEL_W, 600, "customReminderEditor")
    local head = UI.KeepFont(panel, "head", 14, "OUTLINE")
    head:SetPoint("TOP", 0, -16)
    head:SetText(ns.L(r and "Edit Reminder" or "New Reminder"))

    local y = -46
    local function Label(key, text)
        local label = UI.KeepFont(panel, key, 11, nil, T.muted)
        label:SetPoint("TOPLEFT", PAD, y)
        label:SetText(ns.L(text))
        y = y - 16
    end
    local function Field(key, text, value, letters, tip)
        Label(key .. "Label", text)
        local box = UI.Keep(panel, key, ns.NewEditBox)
        box:SetPoint("TOPLEFT", PAD, y)
        box:SetPoint("RIGHT", -PAD, 0)
        box:SetHeight(26)
        box:SetMaxLetters(letters)
        box:SetText(value or "")
        if tip then ns.Tooltip(box, text, tip) end
        y = y - (FIELD_H - 16)
        return box
    end

    local name = Field("name", "Name", r and r.name, NAME_LETTERS)

    Label("pickLabel", "Ability")
    local abilities = Bosses.Abilities(boss, inst.mapID)
    local sorted = {}
    for _, ability in ipairs(abilities) do sorted[#sorted + 1] = ability end
    table.sort(sorted, function(a, b) return a.title < b.title end)
    local scroll = UI.Keep(panel, "scroll", NewPickScroll)
    scroll:SetPoint("TOPLEFT", PAD, y)
    scroll:SetSize(PANEL_W - PAD * 2 - 14, PICK_H)
    local content = scroll.content
    content:SetSize(PANEL_W - PAD * 2 - 14, math.max(1, #sorted * PICK_ROW_H))
    UI.BeginReusableRows(content)
    local key
    for i, ability in ipairs(sorted) do
        local row = UI.Keep(content, "pick", NewPickRow)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * PICK_ROW_H)
        row:SetPoint("RIGHT")
        row.icon:SetTexture(ability.icon)
        row.label:SetText(ability.title)
        row.onPick = function()
            key:SetText(tostring(ability.spellID))
            if name:GetText() == "" then name:SetText(ability.title) end
        end
    end
    local none = UI.KeepFont(content, "none", 11, nil, T.muted)
    none:SetPoint("TOPLEFT")
    none:SetShown(#sorted == 0)
    none:SetText(ns.L("No abilities listed for this boss. Enter a spell ID below."))
    y = y - PICK_H - 10

    key = Field("key", "Message Spell ID / Key", trigger.spellID and tostring(trigger.spellID), KEY_LETTERS)
    local counter = Field("counter", "Counter", trigger.counter, COUNTER_LETTERS, TEXT_COUNTER_TIP)
    local delay = Field("delay", "Show Seconds After the Message", trigger.delay, DELAY_LETTERS, TEXT_DELAY_TIP)

    local h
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
          tooltip = ns.L("Marks this reminder for the Healer Reminders switch on the Setup page."),
          getValue = function() return state.healer end,
          setValue = function(v) state.healer = v end })
    y = y - h
    panel:SetHeight(-y + 60)

    UI.KeepButton(panel, "save", "Save", 90, 26, function()
        local sid = tonumber(key:GetText())
        local delayText, counterText = delay:GetText(), counter:GetText()
        if not sid or sid == 0 or sid ~= math.floor(sid)
            or (delayText ~= "" and not Custom.Delays(delayText)) then
            return ns.Print(TEXT_BAD_TRIGGER)
        end
        local saveTo = Custom.Set(enc, true)
        saveTo[uid or ("r" .. math.floor(GetTime() * 1000) .. math.random(1, 9999))] = {
            name = name:GetText() ~= "" and name:GetText() or ns.L("Reminder"),
            preset = state.preset, dur = state.dur, enabled = state.enabled,
            healerReminder = state.healer or nil, defensive = true, specID = ns.CurrentSpec(),
            trigger = { type = "bwmsg", spellID = sid, counter = counterText ~= "" and counterText or nil,
                delay = delayText ~= "" and delayText or nil },
        }
        dimmer:Hide()
        Refresh()
    end):SetPoint("BOTTOM", panel, "BOTTOM", -50, 16)
    UI.KeepButton(panel, "cancel", "Cancel", 90, 26, function() dimmer:Hide() end)
        :SetPoint("BOTTOM", panel, "BOTTOM", 50, 16)
    dimmer:Show()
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
    row.edit = ns.Button(row, "...", 30, 26, function() ShowEditor(row.inst, row.boss, row.uid) end)
    row.edit:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    ns.Tooltip(row.edit, "Edit", "Its ability, counter, delay and preset.")
    row.test = ns.Button(row, "Test", 44, 26, function() Test(row.uid, row.reminder) end)
    row.test:SetPoint("RIGHT", row.edit, "LEFT", -4, 0)
    row.remove = ns.Button(row, "X", 26, 26, function()
        ns.Confirm(ns.L("Delete the reminder |cff0091ed%s|r?"):format(row.reminder.name or ""), function()
            Custom.Set(row.boss.encounterID)[row.uid] = nil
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

function ns.BuildCustomRemindersPage(parent, y)
    local W = UI.Widgets
    local _, h = W:Note(parent, "Reminders you write for a boss. When BigWigs or DBM sends the message for the "
        .. "ability you pick, the reminder calls the best defensive on its preset that is still ready.", y)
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
    local sorted = {}
    for uid, r in pairs(Custom.Set(boss.encounterID) or {}) do sorted[#sorted + 1] = { uid = uid, r = r } end
    table.sort(sorted, function(a, b) return (a.r.name or "") < (b.r.name or "") end)
    local py = 0
    for _, entry in ipairs(sorted) do
        local row = UI.Keep(pane, "reminder", NewReminderRow)
        row:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, py)
        row:SetPoint("RIGHT")
        row.inst, row.boss, row.uid, row.reminder = inst, boss, entry.uid, entry.r
        row.toggle._refreshValue()
        row.title:SetText(entry.r.name or ns.L("Reminder"))
        row.desc:SetText(Describe(entry.r))
        py = py - ROW_H
    end
    local none = UI.KeepFont(pane, "none", 12, nil, T.muted)
    none:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, py)
    none:SetShown(#sorted == 0)
    none:SetText(ns.L("No reminders for this boss yet."))
    if #sorted == 0 then py = py - 24 end
    py = py - 8
    local add = UI.KeepButton(pane, "add", "+ Add Reminder", 150, 26, function() ShowEditor(inst, boss, nil) end)
    add:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, py)
    return y + py - 34
end
