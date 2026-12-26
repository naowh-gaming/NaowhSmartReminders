-- DebuffsPage.lua: Trash & Debuffs > Debuffs: a dungeon's debuffs and enemy buffs, the sound each one plays, and the
-- settings of the one that is picked.
local ns = _G.NaowhSmartReminders

local UI = ns.UI
local T = ns.THEME
local Reminders = ns.Reminders
local S = Reminders.Settings
local I = Reminders.Integrations
local Bosses, List, Alerts = Reminders.Bosses, Reminders.AlertList, Reminders.DebuffAlerts

local PAD = 16
local SAVED = "saved"
local BIG_ICON = 64
local GOLD = Reminders.BossTimeline.GOLD
local WHO = { player = "You", party = "Party", boss = "Boss", enemy = "Enemy" }
local ON_UNIT = { player = "you", party = "a party member", boss = "a boss", enemy = "an enemy" }
local WHEN = { Added = ns.L("Plays when it lands on %s"), ApplicationsIncreased = ns.L("Plays when it stacks up on %s"),
    Removed = ns.L("Plays when it leaves %s") }

local TEXT_ON = ns.L("%d of %d sounds on")
local TEXT_REMOVE = ns.L("Remove |cff0091ed%s|r? All of its settings go with it.")
local TEXT_NO_SOUND = ns.L("pick a sound for it first. The Stoneform and Shadowmeld voices need Unit: Me.")

local selectedDungeon, selectedAura = nil, {}

local function Refresh()
    UI:RefreshPage(true)
end

-- What an alert for another instance is listed under.
local function Where(mapID, names)
    return mapID == 0 and ns.L("Every Dungeon or Raid") or names[mapID] or ns.L("Instance %d"):format(mapID)
end

local function Aura(key, spellID, name, mob, unit, uid, rule)
    local kind, color = Reminders.AbilityType(spellID)
    return { key = key, spellID = spellID, title = rule and rule.name or name, name = name, mob = mob, unit = unit,
        icon = C_Spell.GetSpellTexture(spellID), uid = uid, rule = rule, kind = kind, color = color,
        on = rule ~= nil and rule.enabled ~= false }
end

-- The dungeons to pick from and the picked one with its auras. Alerts for any other instance get an entry of their own.
local function Dungeons()
    local list, rules = I.AuraCatalogue(), I.Rules(false) or {}
    local uids, loose = {}, {}
    for uid, rule in pairs(rules) do
        if I.Valid(rule) and rule.trigger.type == "auraSound" then
            local group = Reminders.AURAS[rule.trigger.mapID] and uids or loose
            group[#group + 1] = uid
        end
    end
    table.sort(uids)
    for _, dungeon in ipairs(list) do dungeon.mapID = dungeon.id end
    if #loose > 0 then list[#list + 1] = { id = SAVED, name = ns.L("Saved for Other Instances") } end

    local current = list[1]
    for _, dungeon in ipairs(list) do
        if dungeon.id == selectedDungeon then current = dungeon end
    end
    local auras = {}
    local function Extra(uid, mob)
        local rule = rules[uid]
        auras[#auras + 1] = Aura(uid, rule.trigger.spellID, rule.name, mob, rule.trigger.target, uid, rule)
    end
    if current.id == SAVED then
        local names = {}
        for _, dungeon in ipairs(I.Catalogue()) do names[dungeon.id] = dungeon.name end
        for _, uid in ipairs(loose) do Extra(uid, Where(rules[uid].trigger.mapID, names)) end
        table.sort(auras, function(a, b)
            if a.mob ~= b.mob then return a.mob < b.mob end
            return a.key < b.key
        end)
        return list, current, auras
    end
    local claimed = {}
    for _, aura in ipairs(current.abilities) do
        local mine
        for _, uid in ipairs(uids) do
            local t = rules[uid].trigger
            if not mine and t.spellID == aura.spellID and t.mapID == current.id then mine = uid end
        end
        if mine then claimed[mine] = true end
        auras[#auras + 1] = Aura(aura.spellID, aura.spellID, aura.name, aura.mob, aura.on, mine, rules[mine])
    end
    for _, uid in ipairs(uids) do
        if rules[uid].trigger.mapID == current.id and not claimed[uid] then
            Extra(uid, C_Spell.GetSpellName(rules[uid].trigger.spellID))
        end
    end
    return list, current, auras
end

local function Selected(dungeon, auras)
    local first
    for _, aura in ipairs(auras) do
        if aura.key == selectedAura[dungeon.id] then return aura end
        if aura.on and not first then first = aura end
    end
    return first or auras[1]
end

local function RuleFor(dungeon, aura)
    return aura.rule or Alerts.New({ spellID = aura.spellID, name = aura.name, on = aura.unit }, dungeon.id)
end

-- An aura gets an alert once something about it is changed, switched off until the player turns it on.
local function Change(dungeon, aura, Apply)
    local rule = CopyTable(RuleFor(dungeon, aura))
    if not aura.rule then rule.enabled = false end
    Apply(rule)
    selectedAura[dungeon.id] = aura.key
    if I.Valid(rule) then I.Save(aura.uid, rule) else ns.Print(TEXT_NO_SOUND) end
    Refresh()
end

-- After the editor: shows the alert it saved.
local function Show(uid, rule)
    selectedDungeon = Reminders.AURAS[rule.trigger.mapID] and rule.trigger.mapID or SAVED
    local _, dungeon, auras = Dungeons()
    for _, aura in ipairs(auras) do
        if aura.uid == uid then selectedAura[dungeon.id] = aura.key end
    end
    Refresh()
end

local function DrawList(panel, dungeon, auras, selected, sounds)
    UI.BeginReusableRows(panel)
    List.Heads(panel, "Debuff or Buff", "You Hear", "Who", "Play")
    for i, aura in ipairs(auras) do
        local row = List.Row(panel, i, aura, selected)
        if aura.on then
            row.says:SetText(sounds[aura.rule.display.sound] or aura.rule.display.sound)
            row.warn:SetText(ns.L(WHO[aura.rule.trigger.target]))
        end
        row.onSelect = function()
            selectedAura[dungeon.id] = aura.key
            Refresh()
        end
        row.onToggle = function(v) Change(dungeon, aura, function(rule) rule.enabled = v end) end
    end
end

local function Preview(panel, dungeon, aura, sounds)
    UI.BeginReusableRows(panel)
    local rule = RuleFor(dungeon, aura)
    Bosses.PreviewArt(panel, rule.trigger.mapID, "What You Hear")
    if not S.Get("enabled") then
        return Bosses.PreviewNote(panel, "Smart Reminders is switched off. Turn it on under General.")
    end
    if not aura.on then
        return Bosses.PreviewNote(panel, "This alert is switched off, so nothing plays for it.")
    end
    local icon = UI.Keep(panel, "icon", Bosses.AbilityIcon)
    icon:SetSize(BIG_ICON, BIG_ICON)
    icon:SetPoint("CENTER", 0, 34)
    icon.edge:SetColorTexture(aura.color.r, aura.color.g, aura.color.b, 1)
    icon.texture:SetTexture(aura.icon)
    local sound = UI.KeepFont(panel, "sound", 22, "OUTLINE", GOLD)
    sound:SetPoint("TOP", icon, "BOTTOM", 0, -14)
    sound:SetText(sounds[rule.display.sound] or rule.display.sound)
    local when = UI.KeepFont(panel, "when", 13)
    when:SetPoint("TOP", sound, "BOTTOM", 0, -6)
    when:SetText(WHEN[rule.trigger.auraEvent]:format(ns.L(ON_UNIT[rule.trigger.target])))
end

local function Details(panel, dungeon, aura, sounds, order)
    local W, _, h = UI.Widgets
    UI.BeginReusableRows(panel)
    local rule = RuleFor(dungeon, aura)
    Bosses.DetailHead(panel, aura, function()
        if rule.display.sound then I.Preview(rule) else ns.Print(TEXT_NO_SOUND) end
    end, aura.rule and function()
        ns.Confirm(TEXT_REMOVE:format(aura.title), function()
            I.Rules(false)[aura.uid] = nil
            I.Refresh()
            Refresh()
        end, nil, "Remove", "Cancel")
    end or nil, "Takes this alert and its settings away.", "Hear It")

    local body = UI.Keep(panel, "body", function(p) return CreateFrame("Frame", nil, p) end)
    body:SetPoint("TOPLEFT", 0, Bosses.DETAIL_TABS_Y)
    body:SetPoint("BOTTOMRIGHT")
    local function Set(Apply) Change(dungeon, aura, Apply) end
    sounds, order = UI.KeepMissing(sounds, order, rule.display.sound)
    _, h = W:DualRow(body, 0,
        { type = "dropdown", text = ns.L("Sound"), values = sounds, order = order, preview = UI.PlaySoundKey,
          tooltip = ns.L("The Stoneform and Shadowmeld voices need Unit: Me, and stay "
              .. "silent while that racial is on cooldown, unknown or unusable."),
          getValue = function() return rule.display.sound or "none" end,
          setValue = function(v) Set(function(r) r.display.sound = v end) end })
    local y = -h
    _, h = W:DualRow(body, y,
        { type = "dropdown", text = ns.L("When"), values = Alerts.EVENTS, order = Alerts.EVENT_ORDER,
          getValue = function() return rule.trigger.auraEvent end,
          setValue = function(v) Set(function(r) r.trigger.auraEvent = v end) end })
    y = y - h
    _, h = W:DualRow(body, y,
        { type = "dropdown", text = ns.L("Unit"), values = Alerts.UNITS, order = Alerts.UNIT_ORDER,
          tooltip = ns.L("Any Enemy needs enemy nameplates switched on, and hears a buff on any mob or boss "
              .. "that has one."),
          getValue = function() return rule.trigger.target end,
          setValue = function(v) Set(function(r) r.trigger.target = v end) end })
    y = y - h
    W:DualRow(body, y,
        { type = "toggle", text = ns.L("Healer Reminder"),
          tooltip = ns.L("Marks this alert for the Healer Reminders switch under General."),
          getValue = function() return rule.healerReminder == true end,
          setValue = function(v) Set(function(r) r.healerReminder = v or nil end) end })
    if not aura.rule then return end
    local edit = UI.KeepButton(panel, "edit", "Edit Name and Spell", 150, 26,
        function() Alerts.ShowEditor(aura.uid, aura.rule, dungeon.mapID, Show) end)
    edit:SetPoint("BOTTOMLEFT", PAD, PAD)
end

function ns.BuildDebuffsHeader(slot)
    local list, dungeon, auras = Dungeons()
    UI.SetScene(dungeon.mapID)
    local on = 0
    for _, aura in ipairs(auras) do
        if aura.on then on = on + 1 end
    end
    Bosses.InstanceLink(slot, list, dungeon, TEXT_ON:format(on, #auras), "Select a Dungeon",
        function(picked) selectedDungeon = picked.id end)
    local add = UI.KeepButton(slot, "add", "Add an Alert", 104, 28,
        function() Alerts.ShowEditor(nil, nil, dungeon.mapID, Show) end)
    add:SetPoint("TOPRIGHT", 0, -10)
    ns.Tooltip(add, "Add an Alert", "Plays a sound for any other debuff or buff, by its aura spell ID.")
    local several = UI.KeepButton(slot, "editSeveral", "Edit Several", 104, 28,
        function() Alerts.ShowEditSeveral("auraSound", dungeon.id) end)
    several:SetPoint("RIGHT", add, "LEFT", -8, 0)
    ns.Tooltip(several, "Edit Several", "Makes the same change to many debuff alerts at once.")
    if #I.SpecsWithRules("auraSound") > 0 then
        local copy = UI.KeepButton(slot, "copySpec", "Copy From Spec", 122, 28,
            function() Alerts.ShowCopy("auraSound", ns.L("debuff alerts")) end)
        copy:SetPoint("RIGHT", several, "LEFT", -8, 0)
        ns.Tooltip(copy, "Copy From Spec", "Brings another spec's debuff alerts over to this one. They are saved per "
            .. "spec, and anything already here is left alone.")
    end
    return ns.L("Debuffs and Buffs")
end

function ns.BuildDebuffsPage(parent, y)
    I.Refresh()
    local _, dungeon, auras = Dungeons()
    local selected, sounds, order = Selected(dungeon, auras), Alerts.SoundChoices(true)
    local list, preview, details
    list, preview, details, y = List.Columns(parent, y, #auras)
    DrawList(list, dungeon, auras, selected, sounds)
    Preview(preview, dungeon, selected, sounds)
    Details(details, dungeon, selected, sounds, order)

    local status = UI.KeepFont(parent, "auraStatus", 11, nil, T.muted)
    status:SetPoint("TOPLEFT", parent, "TOPLEFT", UI.CONTENT_PAD, y)
    I.OnStatusChanged = function()
        status:SetText((I.auraStatus or "") .. (I.racialStatus and ("  " .. I.racialStatus) or ""))
    end
    I.OnStatusChanged()
    return y - 14
end
