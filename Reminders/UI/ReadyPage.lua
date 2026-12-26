-- ReadyPage.lua: Get Ready, the quick setup, what is still missing before a pull, and how much of the season is covered.
local ns = _G.NaowhSmartReminders

local UI = ns.UI
local T = ns.THEME
local Reminders = ns.Reminders
local S = Reminders.Settings
local I = Reminders.Integrations
local Bosses, Presets, Timeline = Reminders.Bosses, Reminders.Presets, Reminders.BossTimeline

local PAD, GAP = 16, 14
local LIST_SHARE = 0.56
local HEAD_H, ROW_H, MARK = 60, 52, 10
local BUTTON_W, BUTTON_H = 112, 26
local NOTE_Y = -39
local SETUP = { label = 210, row = 56, orb = 32, foot = 60, toggle = 118 }
local TILE_H, TILE_COLUMNS, TILE_GAP = 84, 4, 8
local GREEN, RED, GOLD = { r = 0.43, g = 0.82, b = 0.6 }, { r = 1, g = 0.38, b = 0.38 }, Timeline.GOLD
local STATE_COLOR = { good = GREEN, bad = RED, warn = GOLD, off = T.muted }
local MODS = { { "bigwigs", "BigWigs", "BigWigsLoader" }, { "dbm", "DBM", "DBM" } }
local NAMES_SHOWN = 3
local PICK_SETTING = { icon = "showIcon", text = "showText", voice = "voiceOn", source = "bossSource" }

local TEXT_FIX = ns.L("%d Things to Fix")
local TEXT_PROFILE = ns.L("%s, on the %s profile")
local TEXT_PACK = ns.L("%s, on the %s profile, made with %s by %s")
local TEXT_READY_TO_CALL = ns.L("%d ready to call: %s")
local TEXT_AND_MORE = ns.L(" and %d more")
local TEXT_UNTALENTED = ns.L(". %d on the list you have not talented.")
local TEXT_MISSING_MOD = ns.L("%s is chosen but not loaded, so the game's own timeline is used.")
local TEXT_MOD_LOADED = ns.L("The game's own timeline. %s knows more bosses.")
local TEXT_BOSSES = ns.L("Abilities called: %d.")
local TEXT_BLOCKED = ns.L("On, but can't be called: %d.")
local TEXT_TRASH = ns.L("Casts called: %d.")
local TEXT_REMINDERS = ns.L("Waiting for a boss mod you do not have loaded: %d.")
local TEXT_ADD = ns.L("Add %d")
local TEXT_TILE = ns.L("%d of %d bosses")
local TEXT_TILE_TRASH = ns.L("%d of %d bosses, %d trash")
local TEXT_SET_UP = ns.L("Set up. Defensives added: %d. Boss abilities: %d. Trash casts: %d.")
local TEXT_GROUP_HITS = ns.L("Abilities that hit the whole group (%d)")
local TEXT_TRASH_HITS = { tank = ns.L("Tank hits in the season's dungeons (%d)"),
    group = ns.L("Casts that hit the whole group in the season's dungeons (%d)") }

local forced = false
-- What the player changed in Quick Setup, until it is used.
local picks = {}

local function Refresh()
    UI:RefreshPage(true)
end

local function Role()
    return select(5, GetSpecializationInfoByID((ns.CurrentSpec())))
end

-- What a personal defensive is for: the tank's own hits, or damage nobody in the group can avoid.
local function Kind()
    return Role() == "TANK" and "tank" or "group"
end

local function LoadedMod()
    for _, mod in ipairs(MODS) do
        if _G[mod[3]] then return mod[1], mod[2] end
    end
end

-- The season's abilities the player has not touched that quick setup would switch on. Our data already has tanks' hits
-- on.
local function BossHits()
    local out = {}
    if Kind() == "tank" then return out end
    local saved = (ns.DB().abilityBindings or {})[tostring((ns.CurrentSpec()))] or {}
    for _, inst in ipairs(Bosses.Journal() or {}) do
        for _, boss in ipairs(inst.bosses) do
            local enc = boss.encounterID
            local mine, seen = saved[tostring(enc)] or {}, {}
            for _, list in pairs(Reminders.TIMELINE[enc] or {}) do
                for _, ability in ipairs(list) do
                    local sid = ability.spellID
                    if not seen[sid] and not mine[sid] and not Reminders.Timeline.Lists(enc, sid)
                        and Reminders.AbilityKind(sid) == "group" then
                        out[#out + 1] = { enc = enc, spellID = sid }
                    end
                    seen[sid] = true
                end
            end
        end
    end
    return out
end

local function TrashHits()
    local out, have, kind = {}, {}, Kind()
    for _, rule in pairs(I.Rules(false) or {}) do
        local trigger = rule.trigger
        if I.Valid(rule) and trigger.type == "exboss" then have[trigger.mapID .. ":" .. trigger.spellID] = true end
    end
    for _, dungeon in ipairs(I.Catalogue()) do
        for _, ability in ipairs(Reminders.TRASH[dungeon.id] and dungeon.abilities or {}) do
            local sid = ability.spellID
            local key = dungeon.id .. ":" .. sid
            if not have[key] and not have["0:" .. sid] and Reminders.AbilityKind(sid) == kind
                and Reminders.Trash.Times(dungeon.id, sid) then
                have[key] = true
                out[#out + 1] = Reminders.TrashAlerts.New(ability, dungeon.id)
            end
        end
    end
    return out
end

local function Usable()
    return Reminders.Pick.Usable((Reminders.Pick.List(ns.CurrentSpec())))
end

local function AddBossHits()
    local hits = BossHits()
    for _, hit in ipairs(hits) do Bosses.AddAbility(hit.enc, hit.spellID) end
    return #hits
end

local function AddTrashHits()
    local hits = TrashHits()
    local rules = I.Rules(true)
    for _, rule in ipairs(hits) do rules[I.NewKey(rules)] = rule end
    I.Refresh()
    return #hits
end

local function Reports()
    return S.Get("showIcon") or S.Get("showText") or S.Get("voiceOn") or S.Get("soundOn")
end

-- Everything on for someone new, and otherwise what they already have.
local function Picked(key)
    if picks[key] ~= nil then return picks[key] end
    local setting = PICK_SETTING[key]
    if not setting then return true end
    local value, first = S.Get(setting), not Reports()
    if key == "source" then return first and value == "timeline" and LoadedMod() or value end
    return first or value
end

local function SetUp()
    local chosen = {}
    for key in pairs(PICK_SETTING) do chosen[key] = Picked(key) end
    for key, setting in pairs(PICK_SETTING) do S.Set(setting, chosen[key]) end
    local defensives = #Usable() == 0 and Presets.AddStarter() or 0
    local bosses, trash = Picked("boss") and AddBossHits() or 0, Picked("trash") and AddTrashHits() or 0
    S.Set("enabled", true)
    ns.Print(TEXT_SET_UP:format(defensives, bosses, trash))
    picks, forced = {}, false
    Refresh()
end

-- A boss's own reminders that are on, and how many of those wait for a boss mod that isn't loaded. Raid reminders take
-- messages and bars from BigWigs only.
local function Reminded(enc)
    local off = ns.DB().bossOff
    if off and off[tostring(enc)] then return 0, 0 end
    local count, stuck = 0, 0
    local function Add(set, On, raid)
        for _, r in pairs(set or {}) do
            if r.trigger and On(r) then
                local mod = _G.BigWigsLoader or (not raid or r.trigger.type == "stage") and _G.DBM
                if mod or r.trigger.type == "pull" then count = count + 1 else stuck = stuck + 1 end
            end
        end
    end
    Add(Reminders.Custom.Set(enc), Reminders.Custom.On)
    Add(Reminders.Raid.Set(enc), Reminders.Raid.On, true)
    return count, stuck
end

local function TrashOn()
    local on, untimed, byMap = 0, 0, {}
    for _, rule in pairs(I.Rules(false) or {}) do
        local map = rule.trigger.mapID
        if rule.trigger.type == "exboss" and I.Valid(rule) and I.On(rule) then
            if I.Untimed(rule) then
                untimed = untimed + 1
            else
                on, byMap[map] = on + 1, (byMap[map] or 0) + 1
            end
        end
    end
    return on, untimed, byMap
end

-- The season's dungeons and raids with how many of their bosses have something to call.
local function Coverage()
    local total = { called = 0, blocked = 0, stuck = 0 }
    local out = {}
    for _, inst in ipairs(Bosses.Journal() or {}) do
        local covered = 0
        for i, boss in ipairs(inst.bosses) do
            local called, blocked = Bosses.Called(boss.encounterID)
            local reminded, stuck = Reminded(boss.encounterID)
            total.called, total.blocked = total.called + called, total.blocked + blocked
            total.stuck = total.stuck + stuck
            if called + reminded > 0 then covered = covered + 1 end
            if blocked > 0 and not total.first then total.first = { inst, i } end
        end
        out[#out + 1] = { inst = inst, covered = covered }
    end
    return out, total
end

local function SetOn(cvar)
    return function()
        C_CVar.SetCVar(cvar, "1")
        Refresh()
    end
end

local function Page(name)
    return function() ns.OpenOptionsWindow(name) end
end

local function DefensiveCheck()
    local list, usable = Reminders.Pick.List(ns.CurrentSpec()), Usable()
    if #list == 0 and #Presets.Starter() > 0 then
        return "bad", ns.L("This spec has none yet, so there is nothing to call."), "Add Mine", function()
            Presets.AddStarter()
            Refresh()
        end
    elseif #usable == 0 then
        return "bad", ns.L("Nothing on this spec's preset is talented, so there is nothing to call."), "Open",
            Page("Cooldown Presets")
    end
    local names = {}
    for i = 1, math.min(#usable, NAMES_SHOWN) do names[i] = C_Spell.GetSpellName(usable[i]) or usable[i] end
    local text = TEXT_READY_TO_CALL:format(#usable, table.concat(names, ", "))
    if #usable > NAMES_SHOWN then text = text .. TEXT_AND_MORE:format(#usable - NAMES_SHOWN) end
    if #list > #usable then text = text .. TEXT_UNTALENTED:format(#list - #usable) end
    return "good", text, "Open", Page("Cooldown Presets")
end

local function TimingCheck()
    local chosen, used = S.Get("bossSource"), Reminders.BossModSource()
    local key, name = LoadedMod()
    for _, mod in ipairs(MODS) do
        if chosen == mod[1] and used then return "good", mod[2] end
        if chosen == mod[1] then return "warn", TEXT_MISSING_MOD:format(mod[2]), "Change", Page("General") end
    end
    if not key then return "good", ns.L("The game's own boss timeline.") end
    return "warn", TEXT_MOD_LOADED:format(name), "Use " .. name, function()
        S.Set("bossSource", key)
        Refresh()
    end
end

local function BossCheck(total)
    local text = TEXT_BOSSES:format(total.called)
    if total.blocked > 0 then
        return "warn", text .. " " .. TEXT_BLOCKED:format(total.blocked), "Show", function()
            Bosses.Open(total.first[1], total.first[2])
        end
    end
    if total.called > 0 then return "good", text, "Open", Page("Dungeon Bosses") end
    local hits = #BossHits()
    return "warn", ns.L("No boss ability is called yet."), hits > 0 and TEXT_ADD:format(hits) or "Open",
        hits > 0 and function()
            AddBossHits()
            Refresh()
        end or Page("Dungeon Bosses")
end

local function TrashCheck(on, untimed)
    if untimed > 0 then
        return "warn", TEXT_TRASH:format(on) .. " " .. TEXT_BLOCKED:format(untimed), "Open", Page("Trash")
    end
    if on > 0 then return "good", TEXT_TRASH:format(on), "Open", Page("Trash") end
    local hits = #TrashHits()
    return "off", ns.L("Nothing is called for trash."), hits > 0 and TEXT_ADD:format(hits) or "Open",
        hits > 0 and function()
            AddTrashHits()
            Refresh()
        end or Page("Trash")
end

-- What a callout needs, in the order it needs it: { title, state, text, button, onClick }.
local function Checks(total, trash, untimed)
    local out = {}
    local function Add(title, ...) out[#out + 1] = { title, ... } end
    if S.Get("enabled") then
        Add("Smart Reminders", "good", ns.L("Switched on."))
    else
        Add("Smart Reminders", "bad", ns.L("Switched off, so nothing is called."), "Turn On", function()
            S.Set("enabled", true)
            Refresh()
        end)
    end
    if Reports() then
        Add("Callouts", "good", ns.L("You will see or hear them."), "Test", function()
            Reminders.Alert.Fire("test")
        end)
    else
        Add("Callouts", "bad", ns.L("Nothing shows and nothing speaks, so you would miss them."), "Show Them", function()
            S.Set("showIcon", true)
            S.Set("showText", true)
            Refresh()
        end)
    end
    if S.Get("voiceOn") or S.Get("soundOn") then
        if not C_CVar.GetCVarBool("Sound_EnableAllSound") then
            Add("Sound", "bad", ns.L("The game's sound is off, so you hear nothing."), "Turn On",
                SetOn("Sound_EnableAllSound"))
        elseif S.Get("voiceOn") and not C_CVar.GetCVarBool("Sound_EnableDialog") then
            Add("Sound", "bad", ns.L("The game's Dialog sound is off, and the voice plays on it."), "Turn On",
                SetOn("Sound_EnableDialog"))
        end
    end
    Add("Your Defensives", DefensiveCheck())
    Add("Boss Timings", TimingCheck())
    Add("Boss Abilities", BossCheck(total))
    Add("Trash", TrashCheck(trash, untimed))
    if total.stuck > 0 then
        Add("Your Own Reminders", "warn", TEXT_REMINDERS:format(total.stuck), "Open", Page("Custom Reminders"))
    end
    return out
end

local function SettingUp()
    return forced or not (S.Get("enabled") or #Usable() > 0)
end

local function Head(panel, title, note)
    local head = UI.KeepFont(panel, "title", 16)
    head:SetPoint("TOPLEFT", PAD, -14)
    head:SetText(ns.L(title))
    local sub = UI.KeepFont(panel, "note", 12, nil, T.muted)
    sub:SetPoint("TOPLEFT", PAD, -37)
    sub:SetText(ns.L(note))
end

local function NewCheck(panel)
    local row = CreateFrame("Frame", nil, panel)
    row:SetHeight(ROW_H)
    local line = ns.Solid(row, "BORDER", T.line, 1)
    line:SetPoint("TOPLEFT", PAD, 0)
    line:SetPoint("TOPRIGHT", -PAD, 0)
    ns.Hairline(line, "h")
    row.mark = ns.Solid(row, "ARTWORK", GREEN, 1)
    row.mark:SetSize(MARK, MARK)
    row.mark:SetPoint("LEFT", PAD, 0)
    row.action = ns.Button(row, "Open", BUTTON_W, BUTTON_H)
    row.action:SetPoint("RIGHT", -PAD, 0)
    row.title = ns.Font(row, 14)
    row.title:SetPoint("TOPLEFT", PAD + MARK + 12, -9)
    row.text = ns.Font(row, 12, nil, T.muted)
    row.text:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -4)
    row.text:SetPoint("RIGHT", row.action, "LEFT", -12, 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    return row
end

local function CheckList(panel, checks)
    Head(panel, "Before You Pull", "What a callout needs, for the spec you are on.")
    local again = UI.KeepButton(panel, "again", "Quick Setup", BUTTON_W, BUTTON_H, function()
        forced = true
        Refresh()
    end)
    again:SetPoint("TOPRIGHT", -PAD, -PAD)
    for i, check in ipairs(checks) do
        local title, state, text, button, onClick = unpack(check)
        local row, color = UI.Keep(panel, "check", NewCheck), STATE_COLOR[state]
        row:SetPoint("TOPLEFT", 0, -HEAD_H - (i - 1) * ROW_H)
        row:SetPoint("RIGHT")
        row.mark:SetColorTexture(color.r, color.g, color.b, 1)
        row.title:SetText(ns.L(title))
        row.text:SetText(text)
        ns.Tooltip(row, title, text)
        row.action:SetShown(button ~= nil)
        ns.SetButtonText(row.action, button or "")
        row.action._onClick = onClick
    end
end

local function SetupLabel(panel, y, text)
    local label = UI.KeepFont(panel, "label", 14)
    label:SetPoint("LEFT", panel, "TOPLEFT", PAD, y - SETUP.row / 2)
    label:SetText(ns.L(text))
    local line = UI.Keep(panel, "line", function(p) return ns.Hairline(ns.Solid(p, "BORDER", T.line, 1), "h") end)
    line:SetPoint("TOPLEFT", PAD, y)
    line:SetPoint("TOPRIGHT", -PAD, y)
end

local function SetupToggle(panel, x, y, key, text)
    local toggle = UI.KeepToggle(panel, "pick" .. key, function() return Picked(key) end,
        function(v) picks[key] = v end)
    toggle:SetPoint("LEFT", panel, "TOPLEFT", x, y - SETUP.row / 2)
    local label = UI.KeepFont(panel, "pickLabel", 13, nil, T.muted)
    label:SetPoint("LEFT", toggle, "RIGHT", 8, 0)
    label:SetText(ns.L(text))
end

local function SetupNote(panel, x, y, text)
    local note = UI.KeepFont(panel, "setupNote", 13, nil, T.muted)
    note:SetPoint("LEFT", panel, "TOPLEFT", x, y - SETUP.row / 2)
    note:SetText(ns.L(text))
end

local function QuickSetup(panel)
    Head(panel, "Quick Setup", "Pick what you want and press Set Up. Nothing you have already set up is changed.")
    local x, y = SETUP.label, -HEAD_H

    SetupLabel(panel, y, "Tell Me With")
    SetupToggle(panel, x, y, "icon", "Icon")
    SetupToggle(panel, x + SETUP.toggle, y, "text", "Text")
    SetupToggle(panel, x + SETUP.toggle * 2, y, "voice", "Voice")
    y = y - SETUP.row

    SetupLabel(panel, y, "Your Defensives")
    local sids = Usable()
    local fresh = #sids == 0
    if fresh then sids = Presets.Starter() end
    for i, sid in ipairs(sids) do
        Timeline.KeepPress(panel, sid, SETUP.orb, true)
            :SetPoint("LEFT", panel, "TOPLEFT", x + (i - 1) * (SETUP.orb + 8), y - SETUP.row / 2)
    end
    SetupNote(panel, #sids > 0 and x + #sids * (SETUP.orb + 8) + 6 or x, y,
        #sids == 0 and "None found for this spec. Add them under Cooldown Presets."
        or fresh and "Shortest cooldown first. Reorder them under Cooldown Presets." or "Already on your preset.")
    y = y - SETUP.row

    SetupLabel(panel, y, "Boss Timings From")
    local values, order = { timeline = ns.L("The Game's Boss Timeline") }, { "timeline" }
    for _, mod in ipairs(MODS) do
        if _G[mod[3]] or Picked("source") == mod[1] then values[mod[1]], order[#order + 1] = mod[2], mod[1] end
    end
    UI.KeepDropdown(panel, "source", 230, values, order, function() return Picked("source") end,
        function(v) picks.source = v end)
        :SetPoint("LEFT", panel, "TOPLEFT", x, y - SETUP.row / 2)
    y = y - SETUP.row

    local bosses, trash, kind = #BossHits(), #TrashHits(), Kind()
    SetupLabel(panel, y, "On Bosses")
    if kind == "tank" then
        SetupNote(panel, x, y, "The tank hits we know are already on.")
    elseif bosses == 0 then
        SetupNote(panel, x, y, "Everything that hits the whole group is already set up.")
    else
        SetupToggle(panel, x, y, "boss", TEXT_GROUP_HITS:format(bosses))
    end
    y = y - SETUP.row
    SetupLabel(panel, y, "On Trash")
    if trash == 0 then
        SetupNote(panel, x, y, "Everything we would add is already set up.")
    else
        SetupToggle(panel, x, y, "trash", TEXT_TRASH_HITS[kind]:format(trash))
    end
    y = y - SETUP.row

    local go = UI.KeepButton(panel, "setUp", "Set Up", 130, 30, SetUp)
    go:SetPoint("LEFT", panel, "TOPLEFT", PAD, y - SETUP.foot / 2)
    ns.PrimaryButton(go)
    if forced then
        UI.KeepButton(panel, "back", "Back", 90, 30, function()
            picks, forced = {}, false
            Refresh()
        end):SetPoint("LEFT", go, "RIGHT", 8, 0)
    end
    return SETUP.foot - y
end

local function NewTile(parent)
    local tile = Bosses.NewTile(parent)
    tile.label:SetPoint("BOTTOMLEFT", 10, 25)
    tile.label:SetPoint("BOTTOMRIGHT", -10, 25)
    tile.count = ns.Font(tile, 12, "OUTLINE")
    tile.count:SetPoint("BOTTOMLEFT", 10, 8)
    return tile
end

local function Season(parent, y, width, coverage, byMap)
    local head = UI.KeepFont(parent, "season", 16)
    head:SetPoint("TOPLEFT", UI.CONTENT_PAD, y)
    head:SetText(ns.L("This Season"))
    y = y - 28
    local here = select(8, GetInstanceInfo())
    local w = math.floor((width - TILE_GAP * (TILE_COLUMNS - 1)) / TILE_COLUMNS)
    for i, each in ipairs(coverage) do
        local inst, tile = each.inst, UI.Keep(parent, "seasonTile", NewTile)
        local column, row = (i - 1) % TILE_COLUMNS, math.floor((i - 1) / TILE_COLUMNS)
        tile:SetSize(w, TILE_H)
        tile:SetPoint("TOPLEFT", UI.CONTENT_PAD + column * (w + TILE_GAP), y - row * (TILE_H + TILE_GAP))
        UI.PaintScene(tile.art, inst.mapID, w, TILE_H)
        tile.art:SetAlpha(each.covered > 0 and 1 or 0.45)
        tile.label:SetText(inst.name)
        tile.count:SetText(inst.isRaid and TEXT_TILE:format(each.covered, #inst.bosses)
            or TEXT_TILE_TRASH:format(each.covered, #inst.bosses, byMap[inst.mapID] or 0))
        local color = each.covered == #inst.bosses and GREEN or each.covered > 0 and GOLD or T.muted
        tile.count:SetTextColor(color.r, color.g, color.b, 1)
        color = inst.mapID == here and T.accent or T.line
        tile.border:SetColor(color.r, color.g, color.b, 1)
        ns.Tooltip(tile, inst.name, "How many bosses have something to call for the spec you are on. Click to open them.")
        tile.onPick = function() Bosses.Open(inst) end
    end
    return y - math.ceil(#coverage / TILE_COLUMNS) * (TILE_H + TILE_GAP)
end

function ns.BuildReadyHeader(slot)
    local here, season = select(8, GetInstanceInfo()), Bosses.Journal()
    UI.SetScene(UI.SCENES[here] and here or season and season[1] and season[1].mapID)
    local spec = select(2, GetSpecializationInfoByID((ns.CurrentSpec()))) or ns.L("No spec")
    local pack = ns.DB().importedPack
    local note = UI.KeepFont(slot, "readyNote", 13, nil, T.muted)
    note:SetPoint("TOPLEFT", 0, NOTE_Y)
    note:SetText(pack and TEXT_PACK:format(spec, ns.ActiveProfileName(), pack.name, pack.author)
        or TEXT_PROFILE:format(spec, ns.ActiveProfileName()))
    if SettingUp() then return ns.L("Get Ready") end
    local _, total = Coverage()
    local trash, untimed = TrashOn()
    local fix = 0
    for _, check in ipairs(Checks(total, trash, untimed)) do
        if check[2] == "bad" then fix = fix + 1 end
    end
    return fix == 0 and ns.L("Ready to Pull") or fix == 1 and ns.L("1 Thing to Fix") or TEXT_FIX:format(fix)
end

function ns.BuildReadyPage(parent, y)
    y = y - 4
    local width = parent:GetWidth() - UI.CONTENT_PAD * 2
    local coverage, total = Coverage()
    local trash, untimed, byMap = TrashOn()
    if SettingUp() then
        local panel = UI.Keep(parent, "setup", Timeline.Panel)
        panel:SetPoint("TOPLEFT", UI.CONTENT_PAD, y)
        UI.BeginReusableRows(panel)
        local height = QuickSetup(panel)
        panel:SetSize(width, height)
        y = y - height - GAP
    else
        local checks = Checks(total, trash, untimed)
        local left, height = math.floor(width * LIST_SHARE), HEAD_H + #checks * ROW_H
        local list = UI.Keep(parent, "checks", Timeline.Panel)
        list:SetPoint("TOPLEFT", UI.CONTENT_PAD, y)
        list:SetSize(left, height)
        UI.BeginReusableRows(list)
        CheckList(list, checks)
        local preview = UI.Keep(parent, "preview", Timeline.Panel)
        preview:SetPoint("TOPLEFT", UI.CONTENT_PAD + left + GAP, y)
        preview:SetSize(width - left - GAP, height)
        Presets.Preview(preview)
        y = y - height - GAP
    end
    if #coverage == 0 then return y end
    return Season(parent, y, width, coverage, byMap)
end
