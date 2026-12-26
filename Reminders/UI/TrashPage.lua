-- TrashPage.lua: Trash & Debuffs > Trash: a dungeon's trash abilities, what you would press for each, and the
-- settings of the one that is picked.
local ns = _G.NaowhSmartReminders

local UI = ns.UI
local T = ns.THEME
local Reminders = ns.Reminders
local S = Reminders.Settings
local I = Reminders.Integrations
local Bosses, Alerts, Timeline = Reminders.Bosses, Reminders.TrashAlerts, Reminders.BossTimeline

local PAD, GAP = 16, 14
local LIST_SHARE, COLUMN_H = 0.56, 617
local HEAD_H, ROW_H, ICON = 32, 45, 30
local NAME_X, PRESS_X, WARN_X, CALL_X = 60, 272, 142, 52
local ORBS, ORB_GAP = { { 28, 31 }, { 22, 25 }, { 22, 25 } }, 6
local ROW_FILL, ROW_HOVER, OFF_ALPHA = 0.16, 0.06, 0.4
local TEXT_LETTERS = 80
local SAVED = "saved"
local GOLD = Timeline.GOLD

local TEXT_CALLED = ns.L("%d of %d abilities called")
local TEXT_SECONDS = ns.L("%d s")
local TEXT_AHEAD = ns.L("%d seconds before it is ready")
local TEXT_SPELL = ns.L("Spell %d")
local TEXT_SAVED = ns.L("Saved (not in the list)")
local TEXT_UNTIMED = ns.L("Can't fire: this cast has no timing")
local TEXT_SOME_UNTIMED = ns.L("|cffff6060%d switched-on alerts can't fire, because their casts have no timing. Click the "
    .. "dungeon's name above and pick %s to see them.|r")
local TEXT_REMOVE = ns.L("Remove |cff0091ed%s|r? All of its settings go with it.")
local TEXT_SWITCH_ON = ns.L("switch Smart Reminders on first.")
local TEXT_NOTHING_TO_CALL = ns.L("nothing on that preset is talented and ready, so there is nothing to call.")
local TEXT_NO_SOUND = ns.L("this ability is sound only, but has no sound, and Alert Sound is None on the Sound page.")

local selectedDungeon, selectedAbility = nil, {}
local detailTab = "call"

local function Refresh()
    UI:RefreshPage(true)
end

local function Ability(key, spellID, name, icon, mob, uid, rule)
    local kind, color = Reminders.AbilityType(spellID)
    return { key = key, spellID = spellID, title = name, name = name, icon = icon, mob = mob, uid = uid, rule = rule,
        kind = kind, color = color, on = rule ~= nil and rule.enabled ~= false }
end

-- The dungeons to pick from and the picked one with its abilities. Alerts for spells no dungeon lists get an entry of
-- their own.
local function Dungeons()
    local list, rules = I.Catalogue(), I.Rules(false) or {}
    local savedFor, listed, loose = {}, {}, {}
    for uid, rule in pairs(rules) do
        if I.Valid(rule) and rule.trigger.type == "exboss" then
            local key = rule.trigger.mapID .. ":" .. rule.trigger.spellID
            if not savedFor[key] or uid < savedFor[key] then savedFor[key] = uid end
        end
    end
    for _, dungeon in ipairs(list) do
        dungeon.mapID = dungeon.id
        for _, ability in ipairs(dungeon.abilities) do
            local uid = savedFor[dungeon.id .. ":" .. ability.spellID]
            if uid then listed[uid] = true end
        end
    end
    for uid, rule in pairs(rules) do
        if I.Valid(rule) and rule.trigger.type == "exboss" and not listed[uid] then loose[#loose + 1] = uid end
    end
    if #loose > 0 then
        table.sort(loose)
        list[#list + 1] = { id = SAVED, name = TEXT_SAVED }
    end

    local current = list[1]
    for _, dungeon in ipairs(list) do
        if dungeon.id == selectedDungeon then current = dungeon end
    end
    local abilities = {}
    if current.id == SAVED then
        for i, uid in ipairs(loose) do
            local rule = rules[uid]
            local sid = rule.trigger.spellID
            abilities[i] = Ability(uid, sid, rule.name, C_Spell.GetSpellTexture(sid),
                I.Untimed(rule) and TEXT_UNTIMED or TEXT_SPELL:format(sid), uid, rule)
        end
    else
        for i, a in ipairs(current.abilities) do
            local uid = savedFor[current.id .. ":" .. a.spellID]
            abilities[i] = Ability(a.spellID, a.spellID, a.name, a.icon, a.mob, uid, rules[uid])
        end
    end
    return list, current, abilities
end

local function Selected(dungeon, abilities)
    local first
    for _, ability in ipairs(abilities) do
        if ability.key == selectedAbility[dungeon.id] then return ability end
        if ability.on and not first then first = ability end
    end
    return first or abilities[1]
end

-- An ability gets an alert once something about it is changed, switched off until the player turns it on.
local function Change(ability, rule, Apply)
    if not ability.rule then rule.enabled = false end
    Apply(rule)
    ability.uid, ability.rule = I.Save(ability.uid, rule), rule
end

local function Usable(rule)
    return Reminders.Pick.Usable((Reminders.Pick.List(ns.CurrentSpec(), rule.preset)))
end

local function NewRow(panel)
    local row = CreateFrame("Button", nil, panel)
    row:SetHeight(ROW_H)
    row.fill = ns.Solid(row, "BACKGROUND", T.accent, ROW_FILL)
    row.fill:SetAllPoints()
    row.hover = ns.Solid(row, "HIGHLIGHT", T.fg, ROW_HOVER)
    row.hover:SetAllPoints()
    local line = ns.Solid(row, "BORDER", T.line, 1)
    line:SetPoint("TOPLEFT")
    line:SetPoint("TOPRIGHT")
    ns.Hairline(line, "h")
    row.edge = row:CreateTexture(nil, "ARTWORK", nil, 1)
    row.edge:SetSize(ICON, ICON)
    row.edge:SetPoint("LEFT", PAD, 0)
    row.icon = row:CreateTexture(nil, "ARTWORK", nil, 2)
    row.icon:SetSize(ICON - 3, ICON - 3)
    row.icon:SetPoint("CENTER", row.edge)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.title = ns.Font(row, 14)
    row.title:SetPoint("TOPLEFT", NAME_X, -7)
    row.title:SetPoint("RIGHT", -PRESS_X - 8, 0)
    row.title:SetJustifyH("LEFT")
    row.title:SetWordWrap(false)
    row.mob = ns.Font(row, 11, nil, T.muted)
    row.mob:SetPoint("BOTTOMLEFT", NAME_X, 7)
    row.mob:SetPoint("RIGHT", -PRESS_X - 8, 0)
    row.mob:SetJustifyH("LEFT")
    row.mob:SetWordWrap(false)
    row.says = ns.Font(row, 12, nil, T.muted)
    row.says:SetPoint("LEFT", row, "RIGHT", -PRESS_X, 0)
    row.says:SetPoint("RIGHT", -WARN_X - 8, 0)
    row.says:SetJustifyH("LEFT")
    row.says:SetWordWrap(false)
    row.warn = ns.Font(row, 13)
    row.warn:SetPoint("LEFT", row, "RIGHT", -WARN_X, 0)
    row.toggle = UI.BuildToggleControl(row, nil, function() return row.on end, function(v) row.onToggle(v) end)
    row.toggle:SetPoint("RIGHT", -PAD, 0)
    row:SetScript("OnClick", function(self) self.onSelect() end)
    return row
end

-- What the alert has you press: the first few defensives on its preset, its own text, or only a sound.
local function PaintPress(row, rule)
    local own = rule.mode == "sound" and ns.L("Sound Only") or rule.display.text ~= "" and rule.display.text or nil
    local usable = own and {} or Usable(rule)
    row.says:SetText(own or #usable == 0 and ns.L("None Talented") or "")
    local x = -PRESS_X
    for i, size in ipairs(ORBS) do
        if not usable[i] then break end
        local orb = UI.Keep(row, "orb", Timeline.NewPress)
        orb:EnableMouse(false)
        orb:SetSize(size[1], size[1])
        orb:SetPoint("LEFT", row, "RIGHT", x, 0)
        orb.icon:SetTexture(Reminders.Pick.Texture(usable[i]))
        orb.ring:SetSize(size[2], size[2])
        orb.ring:SetVertexColor(GOLD.r, GOLD.g, GOLD.b)
        x = x + size[1] + ORB_GAP
    end
end

-- The list's column names. The third is over whatever the page puts in row.warn.
local function Heads(panel, name, press, warn, call)
    local function Head(key, text, x, side)
        local label = UI.KeepFont(panel, key, 12, nil, T.muted)
        label:SetPoint("LEFT", panel, side, x, -HEAD_H / 2)
        label:SetText(ns.L(text))
    end
    Head("headName", name, NAME_X, "TOPLEFT")
    Head("headPress", press, -PRESS_X, "TOPRIGHT")
    Head("headWarn", warn, -WARN_X, "TOPRIGHT")
    Head("headCall", call, -CALL_X, "TOPRIGHT")
end

-- A row with its icon, name and switch; the page fills in says and warn, and sets onSelect and onToggle.
local function Row(panel, i, ability, selected)
    local row, on = UI.Keep(panel, "row", NewRow), ability.on
    row:SetPoint("TOPLEFT", 0, -HEAD_H - (i - 1) * ROW_H)
    row:SetPoint("RIGHT")
    row.ability, row.on = ability, on
    row.toggle._refreshValue()
    row.fill:SetShown(ability == selected)
    row.edge:SetColorTexture(ability.color.r, ability.color.g, ability.color.b, 1)
    row.edge:SetAlpha(on and 1 or 0)
    row.icon:SetTexture(ability.icon)
    row.icon:SetDesaturated(not on)
    row.icon:SetAlpha(on and 1 or OFF_ALPHA)
    local color = on and T.fg or T.muted
    row.title:SetTextColor(color.r, color.g, color.b, 1)
    row.title:SetText(ability.title)
    row.mob:SetText(ability.mob)
    row.says:SetText("")
    row.warn:SetText("")
    return row
end

-- The list, preview and details panels, and where the page goes on below them.
local function Columns(parent, y, rows)
    y = y - 4
    local width = parent:GetWidth() - UI.CONTENT_PAD * 2
    local left, listH = math.floor(width * LIST_SHARE), math.max(COLUMN_H, HEAD_H + rows * ROW_H)
    local right, previewH = width - left - GAP, COLUMN_H - Bosses.DETAIL_H - GAP
    local list = UI.Keep(parent, "list", Timeline.Panel)
    list:SetPoint("TOPLEFT", UI.CONTENT_PAD, y)
    list:SetSize(left, listH)
    local preview = UI.Keep(parent, "preview", Timeline.Panel)
    preview:SetPoint("TOPLEFT", list, "TOPRIGHT", GAP, 0)
    preview:SetSize(right, previewH)
    local details = UI.Keep(parent, "details", Timeline.Panel)
    details:SetPoint("TOPLEFT", preview, "BOTTOMLEFT", 0, -GAP)
    details:SetSize(right, Bosses.DETAIL_H)
    return list, preview, details, y - listH - 8
end

Reminders.AlertList = { Heads = Heads, Row = Row, Columns = Columns }

local function DrawList(panel, dungeon, abilities, selected)
    UI.BeginReusableRows(panel)
    Heads(panel, "Ability", "You Press", "Warn Early", "Call")
    for i, ability in ipairs(abilities) do
        local row, rule = Row(panel, i, ability, selected), ability.rule
        if ability.on then
            row.warn:SetText(TEXT_SECONDS:format(rule.trigger.timeleft))
            PaintPress(row, rule)
        end
        row.onSelect = function()
            selectedAbility[dungeon.id] = ability.key
            Refresh()
        end
        row.onToggle = function(v)
            selectedAbility[dungeon.id] = ability.key
            Change(ability, rule or Alerts.New(ability, dungeon.id), function(changed) changed.enabled = v end)
            Refresh()
        end
    end
end

-- Set saves a change and repaints the page. Live leaves the control being typed in or dragged alone.
local ROWS = {
    call = function(body, y, rule, Set, Live)
        local W, _, h = UI.Widgets
        local presets, presetOrder = Alerts.PresetNames()
        local preset = rule.preset or Alerts.ACTIVE_PRESET
        if not presets[preset] then
            presets[preset] = ns.L("Missing Preset: %s"):format(preset)
            presetOrder[#presetOrder + 1] = preset
        end
        local sounds, soundOrder = Alerts.SoundChoices()
        sounds, soundOrder = UI.KeepMissing(sounds, soundOrder, rule.display.sound)
        _, h = W:DualRow(body, y,
            { type = "dropdown", text = ns.L("Cooldown Preset"), values = presets, order = presetOrder,
              tooltip = ns.L("When it fires, this calls the highest defensive on the preset still ready."),
              getValue = function() return preset end,
              setValue = function(v)
                  Set(function(r) r.preset = v ~= Alerts.ACTIVE_PRESET and v or nil end)
              end })
        y = y - h
        _, h = W:DualRow(body, y,
            { type = "slider", text = ns.L("Warning Time"), min = 0, max = 30, step = 1,
              tooltip = ns.L("Seconds before the ability is expected ready again. It predicts readiness, "
                  .. "not a confirmed cast."),
              getValue = function() return rule.trigger.timeleft end,
              setValue = function(v) Live(function(r) r.trigger.timeleft = v end) end })
        y = y - h
        _, h = W:DualRow(body, y,
            { type = "dropdown", text = ns.L("Sound"), values = sounds, order = soundOrder, preview = UI.PlaySoundKey,
              tooltip = ns.L("Plays when the callout is due, even with no defensive ready, in place of the Alert Sound "
                  .. "and the voice. Good for a word that names the mechanic, such as Frontal or Soak."),
              getValue = function() return rule.display.sound or "none" end,
              setValue = function(v) Set(function(r) r.display.sound = v end) end })
        y = y - h
        W:DualRow(body, y,
            { type = "toggle", text = ns.L("Sound Only"),
              tooltip = ns.L("Plays the sound but calls no defensive. For a mechanic you want named but do not press "
                  .. "anything for. With no sound of its own it plays the Alert Sound."),
              getValue = function() return rule.mode == "sound" end,
              setValue = function(v) Set(function(r) r.mode = v and "sound" or nil end) end })
    end,
    text = function(body, y, rule, Set, Live, ability)
        y = Bosses.TextRow(body, "ownText", y, "On-Screen Text", "Shows when the callout is due, even with no "
            .. "defensive ready. %name is your name and {spell:12345} a spell's icon and name. Move it in the HUD "
            .. "Editor and size it under Callouts, as the raid reminder message.", TEXT_LETTERS, rule.text or "",
            function(v) Live(function(r) r.text = v ~= "" and v or nil end) end)
        local kinds, order = Reminders.AbilityTypeChoices(ability.spellID)
        UI.Widgets:DualRow(body, y,
            { type = "dropdown", text = ns.L("Color"), values = kinds, order = order,
              tooltip = ns.L("What the ability counts as for its color. The timers use it when Ability Colors is on "
                  .. "under Callouts."),
              getValue = function() return rule.abilityType or order[1] end,
              setValue = function(v) Set(function(r) Reminders.SetAbilityType(r, v) end) end })
    end,
    more = function(body, y, rule, Set, Live)
        local W, _, h = UI.Widgets
        _, h = W:DualRow(body, y,
            { type = "slider", text = ns.L("Display Duration"), min = 1, max = 15, step = 1,
              tooltip = ns.L("How many seconds its callout and text stay up."),
              getValue = function() return rule.display.dur end,
              setValue = function(v) Live(function(r) r.display.dur = v end) end })
        y = y - h
        _, h = W:DualRow(body, y,
            { type = "toggle", text = ns.L("Speak the Callout"),
              tooltip = ns.L("Says the defensive even with Speak Which Defensive to Use switched off under Sound."),
              getValue = function() return rule.display.tts == true end,
              setValue = function(v) Set(function(r) r.display.tts = v end) end })
        y = y - h
        W:DualRow(body, y,
            { type = "toggle", text = ns.L("Healer Reminder"),
              tooltip = ns.L("Marks this alert for the Healer Reminders switch under General."),
              getValue = function() return rule.healerReminder == true end,
              setValue = function(v) Set(function(r) r.healerReminder = v or nil end) end })
    end,
}

local function NewDetailTabs(panel)
    return ns.Shared.Parts.Tabs(panel, 330, {
        { key = "call", label = "Call" }, { key = "text", label = "Text and Color" }, { key = "more", label = "More" },
    }, function(key)
        detailTab = key
        Refresh()
    end, true, true)
end

local function Test(rule)
    if not S.Get("enabled") then return ns.Print(TEXT_SWITCH_ON) end
    if not I.Preview(rule) then ns.Print(rule.mode == "sound" and TEXT_NO_SOUND or TEXT_NOTHING_TO_CALL) end
end

local function Details(panel, dungeon, ability, Repaint)
    local rule = ability.rule or Alerts.New(ability, dungeon.id)
    Bosses.DetailHead(panel, ability, function() Test(rule) end, ability.rule and function()
        ns.Confirm(TEXT_REMOVE:format(ability.title), function()
            I.Rules(false)[ability.uid] = nil
            I.Refresh()
            Refresh()
        end, nil, "Remove", "Cancel")
    end or nil, "Puts this ability back to how it starts: switched off, with none of your settings.")
    local tabs = UI.Keep(panel, "tabs", NewDetailTabs)
    tabs:SetPoint("TOPLEFT", PAD, Bosses.DETAIL_TABS_Y)
    ns.Shared.Parts.PaintTabs(tabs, detailTab)
    ROWS[detailTab](Bosses.DetailBody(panel), 0, rule, function(Apply)
        Change(ability, rule, Apply)
        Refresh()
    end, function(Apply)
        Change(ability, rule, Apply)
        Repaint()
    end, ability)
end

local function Preview(panel, dungeon, ability)
    UI.BeginReusableRows(panel)
    local rule = ability.rule or Alerts.New(ability, dungeon.id)
    local lead, name = rule.trigger.timeleft, C_Spell.GetSpellName(ability.spellID)
    if not Bosses.PreviewBase(panel, rule.trigger.mapID, ability, rule.text, TEXT_AHEAD:format(lead),
        rule.mode == "sound") then return end
    if rule.display.text ~= "" then
        return Bosses.PreviewCallout(panel, { C_Spell.GetSpellTexture(rule.display.spellID or ability.spellID) },
            rule.display.text, name, lead)
    end
    local usable = Usable(rule)
    Bosses.PreviewPick(panel, usable[1], name, lead, usable)
end

function ns.BuildTrashHeader(slot)
    local list, dungeon, abilities = Dungeons()
    UI.SetScene(dungeon.mapID)
    local called = 0
    for _, ability in ipairs(abilities) do
        if ability.on then called = called + 1 end
    end
    Bosses.InstanceLink(slot, list, dungeon, TEXT_CALLED:format(called, #abilities), "Select a Dungeon",
        function(picked) selectedDungeon = picked.id end)
    local several = UI.KeepButton(slot, "editSeveral", "Edit Several", 104, 28,
        function() Alerts.ShowEditSeveral("exboss", dungeon.id) end)
    several:SetPoint("TOPRIGHT", 0, -10)
    ns.Tooltip(several, "Edit Several", "Makes the same change to many trash alerts at once.")
    if #I.SpecsWithRules("exboss") > 0 then
        local copy = UI.KeepButton(slot, "copySpec", "Copy From Spec", 122, 28,
            function() Alerts.ShowCopy("exboss", ns.L("trash alerts")) end)
        copy:SetPoint("RIGHT", several, "LEFT", -8, 0)
        ns.Tooltip(copy, "Copy From Spec", "Brings another spec's trash alerts over to this one. They are saved per "
            .. "spec, and anything already here is left alone.")
    end
    return ns.L("Trash Abilities")
end

local function StatusText()
    local untimed = 0
    for _, rule in pairs(I.Rules(false) or {}) do
        if I.Valid(rule) and I.On(rule) and I.Untimed(rule) then untimed = untimed + 1 end
    end
    local status = I.trashStatus or ""
    return untimed > 0 and status .. "|n" .. TEXT_SOME_UNTIMED:format(untimed, TEXT_SAVED) or status
end

function ns.BuildTrashPage(parent, y)
    I.Refresh()
    local _, dungeon, abilities = Dungeons()
    local selected = Selected(dungeon, abilities)
    local list, preview, details
    list, preview, details, y = Columns(parent, y, #abilities)
    DrawList(list, dungeon, abilities, selected)
    Preview(preview, dungeon, selected)
    Details(details, dungeon, selected, function()
        DrawList(list, dungeon, abilities, selected)
        Preview(preview, dungeon, selected)
    end)

    local status = UI.KeepFont(parent, "trashStatus", 11, nil, T.muted)
    status:SetPoint("TOPLEFT", parent, "TOPLEFT", UI.CONTENT_PAD, y)
    status:SetPoint("RIGHT", parent, "RIGHT", -UI.CONTENT_PAD, 0)
    status:SetJustifyH("LEFT")
    status:SetText(StatusText())
    I.OnStatusChanged = function() status:SetText(StatusText()) end
    return y - math.max(14, math.ceil(status:GetStringHeight()))
end
