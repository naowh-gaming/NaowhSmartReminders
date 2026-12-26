-- RaidEditor.lua: the raid and dungeon reminder editor: what fires it, who sees it, and how it shows.
local ns = _G.NaowhSmartReminders

local UI = ns.UI
local T = ns.THEME
local Reminders = ns.Reminders

local PANEL_W = 480
local PAD = 20
local FIELD_H = 50
local CELL_W, CELL_H = 140, 24
local GROUP_W = 52
local DEFAULT_LEAD, LEAD_MAX = 3, 15
local LINGER_MIN, LINGER_MAX, DEFAULT_LINGER = 1, 30, 4
local NAME_LETTERS, ID_LETTERS, TEXT_LETTERS, LIST_LETTERS, NUMBER_LETTERS = 40, 12, 120, 200, 8
local SHOWN_GROUPS = 4
local WHITE = { r = 1, g = 1, b = 1, a = 1 }
local DEAD_TRIGGER = "|cffff6060%s|r"

local TRIGGERS = { bwmsg = "BigWigs Message", bwtimer = "BigWigs Bar", pull = "Time After Pull",
    stage = "Phase Start" }
local TRIGGER_ORDER = { "bwmsg", "bwtimer", "pull", "stage" }
local OLD_TRIGGERS = { aura = "Gain or Lose a Buff or Debuff" }
local DISPLAYS = { text = "Message", timer = "Timer", icon = "Icon", bar = "Bar", circle = "Circle",
    chat = "Chat Line", nameplateGlow = "Nameplate Glow", raidframeGlow = "Raid-Frame Glow" }
local DISPLAY_ORDER = { "text", "timer", "icon", "bar", "circle", "chat", "nameplateGlow", "raidframeGlow" }
local ROLES = { { "TANK", "Tank" }, { "HEALER", "Healer" }, { "DAMAGER", "Damage" } }
local TABS = { { "trigger", "Trigger" }, { "target", "Who Sees It" }, { "display", "Display" } }

local TEXT_TRIGGER_TIP = ns.L("Message fires the moment BigWigs announces the ability. Bar waits out BigWigs' bar "
    .. "and fires this many seconds before it ends. Time After Pull and Phase Start fire a set time into the "
    .. "fight or a phase; phases need BigWigs or DBM.")
local TEXT_EARLY_TIP = ns.L("So a Timer, Bar or Circle counts down to the moment instead of starting on it.")
local TEXT_TEXT_TIP = ns.L("%name is your name, %specicon your spec's icon, %time the linger in seconds and "
    .. "{spell:ID} a spell's icon and name.")
local TEXT_GLOW_TIP = ns.L("Nameplate Glow does nothing inside dungeons and raids, where the game keeps friendly "
    .. "nameplates from addons; use Raid-Frame Glow there.")
local TEXT_NEED_SPELL = ns.L("|cffff6060Enter the ability's spell ID.|r")
local TEXT_NEED_DELAY = ns.L("|cffff6060Enter a delay of zero or more seconds.|r")
local TEXT_NEED_PHASE = ns.L("|cffff6060Enter a phase number of 1 or more.|r")
local TEXT_NEED_PLAYER = ns.L("|cffff6060Enter the player to glow.|r")
local TEXT_NEED_TEXT = ns.L("|cffff6060Enter the text to show, or pick a sound.|r")
local TEXT_NO_BIGWIGS, TEXT_NO_BOSS_MOD = ns.L("Needs BigWigs"), ns.L("Needs BigWigs or DBM")

local RaidEditor = {}
Reminders.RaidEditor = RaidEditor

local function SpellName(key)
    return key and key > 0 and C_Spell.GetSpellName(key) or tostring(key)
end

local function Keys(set)
    local out = {}
    for key in pairs(set or {}) do out[#out + 1] = tostring(key) end
    table.sort(out)
    return table.concat(out, ", ")
end

local function Classes()
    local out = {}
    for i = 1, GetNumClasses() do
        local name, token = GetClassInfo(i)
        if token then out[#out + 1] = { token, name } end
    end
    table.sort(out, function(a, b) return a[2] < b[2] end)
    return out
end

local function Who(target)
    if not target or target.all then return ns.L("Everyone") end
    local parts = {}
    for _, role in ipairs(ROLES) do
        if target.roles and target.roles[role[1]] then parts[#parts + 1] = ns.L(role[2]) end
    end
    for _, class in ipairs(Classes()) do
        if target.classes and target.classes[class[1]] then parts[#parts + 1] = class[2] end
    end
    for group in pairs(target.subgroups or {}) do parts[#parts + 1] = ns.L("Group %d"):format(group) end
    for spec in pairs(target.specs or {}) do parts[#parts + 1] = select(2, GetSpecializationInfoByID(spec)) or spec end
    for name in pairs(target.names or {}) do parts[#parts + 1] = name end
    return #parts > 0 and table.concat(parts, ", ") or ns.L("Everyone")
end

function RaidEditor.Describe(entry)
    local t = entry.trigger or {}
    local trigger
    if t.type == "bwmsg" then
        trigger = ns.L("Message: %s"):format(SpellName(t.spellID))
    elseif t.type == "bwtimer" then
        trigger = ns.L("Bar: %s, %ss early"):format(SpellName(t.spellID), t.leadTime or DEFAULT_LEAD)
    elseif t.type == "pull" then
        trigger = ns.L("%ss after the pull"):format(t.delay or 0)
    elseif t.type == "stage" then
        trigger = ns.L("Phase %d, %ss in"):format(t.stage or 1, t.delay or 0)
    else
        trigger = DEAD_TRIGGER:format(ns.L("%s, which this version does not fire"):format(
            ns.L(OLD_TRIGGERS[t.type] or tostring(t.type))))
    end
    if (t.type == "bwmsg" or t.type == "bwtimer") and not _G.BigWigsLoader then
        trigger = trigger .. "  " .. DEAD_TRIGGER:format(TEXT_NO_BIGWIGS)
    elseif t.type == "stage" and not (_G.BigWigsLoader or _G.DBM) then
        trigger = trigger .. "  " .. DEAD_TRIGGER:format(TEXT_NO_BOSS_MOD)
    end
    local d = entry.display or {}
    return ("%s  |cff9a9ea6%s, for %s|r"):format(trigger, ns.L(DISPLAYS[d.type] or tostring(d.type)), Who(entry.target))
end

local function NewState(entry, abilitySpellID)
    local t = entry and entry.trigger or { type = "bwtimer" }
    local target = entry and entry.target or { all = true }
    local d = entry and entry.display or { type = "text" }
    return {
        tab = "trigger",
        name = entry and entry.name or "",
        type = TRIGGERS[t.type] and t.type or "bwtimer",
        spellID = t.spellID and tostring(t.spellID) or "",
        lead = t.type == "bwtimer" and t.leadTime or DEFAULT_LEAD,
        delay = t.delay and tostring(t.delay) or "",
        early = t.type ~= "bwtimer" and t.leadTime and tostring(t.leadTime) or "",
        stage = tostring(t.stage or 1),
        all = target.all == true,
        roles = CopyTable(target.roles or {}),
        classes = CopyTable(target.classes or {}),
        subgroups = CopyTable(target.subgroups or {}),
        specs = Keys(target.specs),
        names = Keys(target.names),
        display = DISPLAYS[d.type] and d.type or "text",
        text = d.text or "",
        icon = d.spellID and tostring(d.spellID) or "",
        color = CopyTable(d.color or WHITE),
        sound = d.sound or "none",
        tts = d.tts == true,
        dur = d.dur or DEFAULT_LINGER,
        hideCast = d.hideAfterCastID and tostring(d.hideAfterCastID) or "",
        glowTarget = d.glowTarget or "",
        enabled = not entry or entry.enabled ~= false,
        healer = entry ~= nil and entry.healerReminder == true,
        abilitySpellID = entry and entry.abilitySpellID or abilitySpellID,
    }
end

local function Set(list)
    return next(list) and CopyTable(list) or nil
end

local function Entry(state)
    local trigger = { type = state.type }
    if state.type == "bwmsg" or state.type == "bwtimer" then
        trigger.spellID = tonumber(state.spellID)
        if not trigger.spellID then return nil, TEXT_NEED_SPELL end
        if state.type == "bwtimer" then trigger.leadTime = state.lead end
    else
        trigger.delay = tonumber(state.delay)
        if not trigger.delay or trigger.delay < 0 then return nil, TEXT_NEED_DELAY end
        trigger.leadTime = tonumber(state.early)
        if state.type == "stage" then
            trigger.stage = tonumber(state.stage)
            if not trigger.stage or trigger.stage < 1 then return nil, TEXT_NEED_PHASE end
        end
    end
    if (state.display == "nameplateGlow" or state.display == "raidframeGlow") and strtrim(state.glowTarget) == "" then
        return nil, TEXT_NEED_PLAYER
    elseif (state.display == "text" or state.display == "chat") and state.sound == "none"
        and strtrim(state.text) == "" then
        return nil, TEXT_NEED_TEXT
    end
    local target = { all = state.all }
    if not state.all then
        target.roles, target.classes, target.subgroups = Set(state.roles), Set(state.classes), Set(state.subgroups)
        local specs, names = {}, {}
        for id in state.specs:gmatch("%d+") do specs[tonumber(id)] = true end
        for name in state.names:gmatch("[^,]+") do
            name = name:match("^%s*(.-)%s*$")
            if name ~= "" then names[name] = true end
        end
        target.specs, target.names = Set(specs), Set(names)
    end
    local icon, hide = tonumber(state.icon), tonumber(state.hideCast)
    return {
        name = state.name ~= "" and state.name or ns.L("Reminder"),
        enabled = state.enabled, healerReminder = state.healer or nil, abilitySpellID = state.abilitySpellID,
        trigger = trigger, target = target,
        display = {
            type = state.display, text = state.text, spellID = icon and icon > 0 and icon or nil,
            color = CopyTable(state.color), dur = state.dur, sound = state.sound ~= "none" and state.sound or nil,
            tts = state.tts or nil, hideAfterCastID = hide and hide > 0 and hide or nil,
            glowTarget = state.glowTarget ~= "" and state.glowTarget or nil,
        },
    }
end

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

local function Heading(panel, key, text, y)
    local head = UI.KeepFont(panel, key, 11, nil, T.muted)
    head:SetPoint("TOPLEFT", PAD, y)
    head:SetText(ns.L(text))
    return y - 18
end

local function NewCell(panel)
    local cell = CreateFrame("Frame", nil, panel)
    cell:SetHeight(CELL_H)
    cell.toggle = UI.BuildToggleControl(cell, nil,
        function() return cell.set ~= nil and cell.set[cell.key] == true end,
        function(v) cell.set[cell.key] = v or nil end)
    cell.toggle:SetPoint("LEFT")
    cell.label = ns.Font(cell, 11)
    cell.label:SetPoint("LEFT", cell.toggle, "RIGHT", 6, 0)
    cell.label:SetPoint("RIGHT")
    cell.label:SetJustifyH("LEFT")
    cell.label:SetWordWrap(false)
    return cell
end

local function Grid(panel, y, items, set, perRow, width)
    for i, item in ipairs(items) do
        local cell = UI.Keep(panel, "cell", NewCell)
        cell:SetWidth(width)
        cell:SetPoint("TOPLEFT", PAD + ((i - 1) % perRow) * width, y - math.floor((i - 1) / perRow) * CELL_H)
        cell.set, cell.key = set, item[1]
        cell.toggle._refreshValue()
        cell.label:SetText(item[2])
        local color = item[3]
        cell.label:SetTextColor(color and color.r or T.fg.r, color and color.g or T.fg.g, color and color.b or T.fg.b, 1)
    end
    return y - math.ceil(#items / perRow) * CELL_H - 8
end

local Render

local function TriggerTab(panel, y, state, ctx)
    local W = UI.Widgets
    y = Box(panel, "name", "Name", state, "name", NAME_LETTERS, y)
    local _, h = W:DualRow(panel, y,
        { type = "dropdown", text = ns.L("Trigger"), values = TRIGGERS, order = TRIGGER_ORDER, tooltip = TEXT_TRIGGER_TIP,
          getValue = function() return state.type end,
          setValue = function(v)
              state.type = v
              Render(state, ctx)
          end })
    y = y - h
    if state.type == "bwmsg" or state.type == "bwtimer" then
        y = Heading(panel, "abilityHead", "Ability", y)
        y = Reminders.Bosses.AbilityList(panel, PAD, y, PANEL_W - PAD * 2 - 14, ctx.inst, ctx.boss, function(ability)
            state.spellID = tostring(ability.spellID)
            if state.name == "" then state.name = ability.title end
            Render(state, ctx)
        end)
        y = Box(panel, "spell", "Spell ID", state, "spellID", ID_LETTERS, y)
        if state.type == "bwtimer" then
            _, h = W:DualRow(panel, y,
                { type = "slider", text = ns.L("Warning Time"), min = 0, max = LEAD_MAX, step = 1,
                  tooltip = ns.L("Seconds before the bar ends."),
                  getValue = function() return state.lead end,
                  setValue = function(v) state.lead = v end })
            y = y - h
        end
    else
        if state.type == "stage" then y = Box(panel, "stage", "Phase", state, "stage", NUMBER_LETTERS, y) end
        y = Box(panel, "delay", state.type == "stage" and "Seconds After the Phase Starts" or "Seconds After the Pull",
            state, "delay", NUMBER_LETTERS, y)
        y = Box(panel, "early", "Show This Many Seconds Early", state, "early", NUMBER_LETTERS, y, TEXT_EARLY_TIP)
    end
    return y
end

local function TargetTab(panel, y, state, ctx)
    local _, h = UI.Widgets:DualRow(panel, y,
        { type = "toggle", text = ns.L("Everyone"),
          tooltip = ns.L("Off, it shows only to the players picked below: a role and a class together means "
              .. "both, two roles means either."),
          getValue = function() return state.all end,
          setValue = function(v)
              state.all = v
              Render(state, ctx)
          end })
    y = y - h
    if state.all then return y end
    y = Heading(panel, "roleHead", "Role", y)
    local roles = {}
    for i, role in ipairs(ROLES) do roles[i] = { role[1], ns.L(role[2]) } end
    y = Grid(panel, y, roles, state.roles, 3, CELL_W)
    y = Heading(panel, "classHead", "Class", y)
    local classes = Classes()
    for _, class in ipairs(classes) do class[3] = C_ClassColor.GetClassColor(class[1]) end
    y = Grid(panel, y, classes, state.classes, 3, CELL_W)
    y = Heading(panel, "groupHead", "Raid Group", y)
    local groups = {}
    for i = 1, 8 do
        if i <= SHOWN_GROUPS or state.subgroups[i] then groups[#groups + 1] = { i, tostring(i) } end
    end
    y = Grid(panel, y, groups, state.subgroups, 8, GROUP_W)
    y = Box(panel, "specs", "Spec IDs (comma separated)", state, "specs", LIST_LETTERS, y)
    return Box(panel, "names", "Player Names (comma separated, exact)", state, "names", LIST_LETTERS, y)
end

local function DisplayTab(panel, y, state, ctx)
    local W = UI.Widgets
    local _, h = W:DualRow(panel, y,
        { type = "dropdown", text = ns.L("Display As"), values = DISPLAYS, order = DISPLAY_ORDER,
          tooltip = ns.L("Message, Timer, Icon, Bar and Circle each have their own spot in the HUD Editor. Chat "
              .. "Line prints instead. The glows light up a player's own frame, named below."),
          getValue = function() return state.display end,
          setValue = function(v)
              state.display = v
              Render(state, ctx)
          end })
    y = y - h
    if state.display == "nameplateGlow" or state.display == "raidframeGlow" then
        y = Box(panel, "glow", "Player to Glow", state, "glowTarget", NAME_LETTERS, y, TEXT_GLOW_TIP)
    end
    y = Box(panel, "text", "Text", state, "text", TEXT_LETTERS, y, TEXT_TEXT_TIP)
    y = Box(panel, "icon", "Icon Spell ID", state, "icon", ID_LETTERS, y)
    local paths, names, order = UI.BuildAlertSoundTables()
    UI.AppendSharedMediaSounds(paths, names, order)
    _, h = W:DualRow(panel, y,
        { type = "colorpicker", text = ns.L("Color"), hasAlpha = false,
          getValue = function() return state.color.r, state.color.g, state.color.b, 1 end,
          setValue = function(r, g, b) state.color = { r = r, g = g, b = b, a = 1 } end },
        { type = "dropdown", text = ns.L("Sound"), values = names, order = order,
          getValue = function() return state.sound end,
          setValue = function(v)
              state.sound = v
              UI.PlaySoundKey(v)
          end })
    y = y - h
    _, h = W:DualRow(panel, y,
        { type = "slider", text = ns.L("Linger"), min = LINGER_MIN, max = LINGER_MAX, step = 1,
          tooltip = ns.L("Seconds it stays up, and how long a Timer, Bar or Circle counts down."),
          getValue = function() return state.dur end,
          setValue = function(v) state.dur = v end },
        { type = "toggle", text = ns.L("Speak the Text"),
          getValue = function() return state.tts end,
          setValue = function(v) state.tts = v end })
    y = y - h
    y = Box(panel, "hideCast", "Hide Once I Cast (spell ID)", state, "hideCast", ID_LETTERS, y)
    _, h = W:DualRow(panel, y,
        { type = "toggle", text = ns.L("Enabled"),
          getValue = function() return state.enabled end,
          setValue = function(v) state.enabled = v end },
        { type = "toggle", text = ns.L("Healer Reminder"),
          tooltip = ns.L("Marks this reminder for the Healer Reminders switch under General."),
          getValue = function() return state.healer end,
          setValue = function(v) state.healer = v end })
    return y - h
end

local TAB_BODY = { trigger = TriggerTab, target = TargetTab, display = DisplayTab }

Render = function(state, ctx)
    local dimmer, panel = ns.MakeModal(PANEL_W, 600, "raidReminderEditor")
    local head = UI.KeepFont(panel, "head", 14, "OUTLINE")
    head:SetPoint("TOP", 0, -16)
    head:SetText(ns.L(ctx.uid and "Edit %s Reminder" or "New %s Reminder"):format(
        ns.L(ctx.inst.isRaid and "Raid" or "Dungeon")))
    for i, tab in ipairs(TABS) do
        local button = UI.KeepButton(panel, "tab", tab[2], 130, 24, function()
            state.tab = tab[1]
            Render(state, ctx)
        end)
        button:SetPoint("TOPLEFT", PAD + (i - 1) * 140, -42)
        local c = state.tab == tab[1] and T.accent or T.fg
        button.label:SetTextColor(c.r, c.g, c.b, 1)
    end
    local y = TAB_BODY[state.tab](panel, -78, state, ctx)
    panel:SetHeight(-y + 60)

    local function Built()
        local entry, err = Entry(state)
        if not entry then ns.Print(err) end
        return entry
    end
    UI.KeepButton(panel, "preview", "Preview", 90, 26, function()
        local entry = Built()
        if entry then Reminders.RaidDisplay.Show(entry, true) end
    end):SetPoint("BOTTOM", panel, "BOTTOM", -100, 16)
    UI.KeepButton(panel, "save", "Save", 90, 26, function()
        local entry = Built()
        if not entry then return end
        local set = Reminders.Raid.Set(ctx.boss.encounterID, true)
        set[ctx.uid or ("rr" .. math.floor(GetTime() * 1000) .. math.random(1, 9999))] = entry
        dimmer:Hide()
        UI:RefreshPage(true)
    end):SetPoint("BOTTOM", panel, "BOTTOM", 0, 16)
    UI.KeepButton(panel, "cancel", "Cancel", 90, 26, function() dimmer:Hide() end)
        :SetPoint("BOTTOM", panel, "BOTTOM", 100, 16)
    dimmer:Show()
end

function RaidEditor.Show(inst, boss, uid)
    local set = Reminders.Raid.Set(boss.encounterID)
    Render(NewState(uid and set and set[uid]), { inst = inst, boss = boss, uid = uid })
end
