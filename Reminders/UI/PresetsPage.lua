-- PresetsPage.lua: Cooldown Presets, the spec's presets, the active one's priority list and what it would call.
local ns = _G.NaowhSmartReminders

local UI = ns.UI
local T = ns.THEME
local Reminders = ns.Reminders
local S = Reminders.Settings
local Pick = Reminders.Pick
local Bosses, Timeline = Reminders.Bosses, Reminders.BossTimeline

local FALLBACK = 0
local PAD, GAP = 16, 14
local LIST_SHARE, COLUMN_H = 0.54, 617
local HEAD_H, ROW_H, FOLD_H, ENTRY_H, CARD_FOOT = 64, 46, 64, 42, 8
local ROW_HOVER = 0.06
local NUMBER_W, ORB, ORB_STEP, ORB_SMALL = 24, 32, 22, 24
local PREVIEW_ORB = 40
local GOLD = Timeline.GOLD
local NAME_LETTERS = 40
local CALLOUT_LETTERS = 60
local REMOVE_RED = { r = 1, g = 0.35, b = 0.35 }
local MODAL_W = 360
local EDITOR_W, EDITOR_H = 400, 240
local FIELD_W = 356
local MAX_SLOTS = 8
local SET_ROW_GAP = 32

local TEXT_DEFAULT = "Default"
local TEXT_PRESET_N = ns.L("Preset %d")
local TEXT_SPELL = ns.L("Spell %d")
local TEXT_NOT_TALENTED = ns.L("  (not talented)")
local TEXT_ADDED_BY_YOU = ns.L(" (added by you)")
local TEXT_SAYS = ns.L("Says \"%s\" instead.")
local TEXT_ID = ns.L("Spell ID %d")
local TEXT_SECONDS = ns.L("%d s")
local TEXT_MINUTES = ns.L("%g min")
local TEXT_ORDER = ns.L("Pressed in this order.")
local TEXT_ORDER_IN_USE = ns.L("In use. Pressed in this order.")
local TEXT_DRAG = ns.L("Drag this onto another ability on the list to change the order it is called in.")
local TEXT_DELETE = ns.L("Delete |cff0091ed%s|r? Its list goes with it.")
local TEXT_FIRST = ns.L("The first one that is ready is the one you are told to press")
local TEXT_DELETE_USED = ns.L("Delete |cff0091ed%s|r? Its list goes with it. You picked it for %d bosses or boss "
    .. "abilities, which will use your active preset instead.")
local TEXT_IN_USE = ns.L("reassign or delete |cff0091ed%s|r before deleting this preset.")
local TEXT_FULL = ns.L("your list is full (%d maximum), remove one first.")
local TEXT_AND = ns.L(" and ")

local dragRows = {}
local showAll = false

local function DB()
    return ns.DB()
end

local function SpecKey()
    return tostring((ns.CurrentSpec()))
end

local function SpellName(sid)
    return C_Spell.GetSpellName(sid) or TEXT_SPELL:format(sid)
end

local function Refresh()
    UI:RefreshPage(true)
end

-- profile.presets[spec][key] = { name, list }, profile.activePreset[spec] = key: the same shape 1.x saved.
local function Presets(create)
    local db, spec = DB(), SpecKey()
    if create then
        db.presets = db.presets or {}
        db.presets[spec] = db.presets[spec] or {}
    end
    return db.presets and db.presets[spec]
end

local function ActiveKey()
    local presets = Presets(false)
    if not presets then return nil end
    local db, spec = DB(), SpecKey()
    local key = db.activePreset and db.activePreset[spec]
    if key and presets[key] then return key end
    key = next(presets)
    if key then
        db.activePreset = db.activePreset or {}
        db.activePreset[spec] = key
    end
    return key
end

local function Select(key)
    local db = DB()
    db.activePreset = db.activePreset or {}
    db.activePreset[SpecKey()] = key
end

local function List()
    local presets = Presets(true)
    local key = ActiveKey()
    if not key then
        key = "p1"
        presets[key] = { name = TEXT_DEFAULT, list = {} }
        Select(key)
    end
    local preset = presets[key]
    preset.list = preset.list or {}
    return preset.list
end

local function SortedPresets()
    local out = {}
    for key, p in pairs(Presets(false) or {}) do
        out[#out + 1] = { key = key, name = p.name or key, list = p.list or {} }
    end
    table.sort(out, function(a, b) return a.key < b.key end)
    return out
end

local function NextName()
    local used = {}
    for _, p in pairs(Presets(false) or {}) do used[p.name or ""] = true end
    local n = 1
    while used[TEXT_PRESET_N:format(n)] do n = n + 1 end
    return TEXT_PRESET_N:format(n)
end

local function AddPreset(name)
    local presets = Presets(true)
    local n = 1
    -- Apart from the keys an update to an imported profile can add.
    local prefix = ns.SettingsRoot().importedText and "own" or "p"
    while presets[prefix .. n] do n = n + 1 end
    presets[prefix .. n] = { name = name, list = {} }
    Select(prefix .. n)
end

-- How many bosses and boss abilities this spec has set to a preset. clear puts them back on the one in use.
local function BossUses(key, clear)
    local db, spec, n = ns.DB(), tostring(ns.CurrentSpec()), 0
    for picked, preset in pairs(db.bossPreset or {}) do
        if preset == key and picked:match("^%d+") == spec then
            n = n + 1
            if clear then db.bossPreset[picked] = nil end
        end
    end
    for _, bySpell in pairs((db.abilityBindings or {})[spec] or {}) do
        for _, binding in pairs(bySpell) do
            if binding.preset == key then
                n = n + 1
                if clear then binding.preset = nil end
            end
        end
    end
    return n
end

-- A reminder pointing at a deleted preset would quietly fall back to the active one.
local function PresetUser(key)
    local db, spec = ns.DB(), ns.CurrentSpec()
    for _, set in pairs(db.customReminders or {}) do
        for _, r in pairs(set) do
            if r.preset == key and (not r.specID or r.specID == spec) then return r.name or ns.L("Reminder") end
        end
    end
    for _, rule in pairs(Reminders.Integrations.Rules(false) or {}) do
        if rule.preset == key then return rule.name or ns.L("Alert") end
    end
end

local function DeletePreset(key)
    local presets = Presets(false)
    if not presets or #SortedPresets() <= 1 then return end
    local user = PresetUser(key)
    if user then return ns.Print(TEXT_IN_USE:format(user)) end
    BossUses(key, true)
    presets[key] = nil
    ActiveKey()
end

local function IndexOf(list, sid)
    for i, v in ipairs(list) do
        if v == sid then return i end
    end
end

local function SetOnList(sid, on)
    local list = List()
    local at = IndexOf(list, sid)
    if on and not at then
        if #list >= MAX_SLOTS then return ns.Print(TEXT_FULL:format(MAX_SLOTS)) end
        list[#list + 1] = sid
    elseif not on and at then
        table.remove(list, at)
    end
end

-- spells: the row's, which a Called Together set moves as one. dest: the list index of the row it lands on.
local function Move(spells, dest)
    local list = List()
    local target, down = list[dest], dest > IndexOf(list, spells[1])
    for _, sid in ipairs(spells) do table.remove(list, IndexOf(list, sid)) end
    local at = IndexOf(list, target) + (down and 1 or 0)
    for i, sid in ipairs(spells) do table.insert(list, at + i - 1, sid) end
end

-- profile.hidden / profile.custom [spec][tostring(spellID)] = true
local function SpecSet(field, create)
    local db, spec = DB(), SpecKey()
    if create then
        db[field] = db[field] or {}
        db[field][spec] = db[field][spec] or {}
    end
    return db[field] and db[field][spec]
end

local function Unset(field, sid)
    local set = SpecSet(field, false)
    if not set then return end
    set[tostring(sid)] = nil
    if next(set) == nil then DB()[field][SpecKey()] = nil end
end

local function Muted(sid)
    local off = DB().audioOff
    return off ~= nil and off[tostring(sid)] == true
end

local function SetMuted(sid, muted)
    local db = DB()
    db.audioOff = db.audioOff or {}
    db.audioOff[tostring(sid)] = muted or nil
end

local function SoundFor(sid)
    local sounds = DB().sounds
    local key = sounds and sounds[tostring(sid)]
    if key ~= "none" then return key end
end

local function SetSound(sid, key)
    local db = DB()
    db.sounds = db.sounds or {}
    db.sounds[tostring(sid)] = key
end

local function CalloutFor(sid)
    local callouts = DB().callouts
    return callouts and callouts[sid] or SpellName(sid)
end

local function CalledName(members)
    local names = {}
    for i, sid in ipairs(members) do names[i] = CalloutFor(sid) end
    return table.concat(names, TEXT_AND)
end

local function SetCallout(sid, text)
    local db = DB()
    db.callouts = db.callouts or {}
    db.callouts[sid] = text ~= "" and text ~= SpellName(sid) and text or nil
end

-- The active preset's Call Together set, in 1.x's shape: preset.together[tostring(spellID)] = true.
local function Together(create)
    local preset = Presets(create)[ActiveKey()]
    if create then preset.together = preset.together or {} end
    return preset.together
end

local function InSet(sid)
    local set = Together(false)
    return set ~= nil and set[tostring(sid)] == true
end

local function SetInSet(sid, on)
    local set = Together(true)
    set[tostring(sid)] = on or nil
    if next(set) == nil then Presets(false)[ActiveKey()].together = nil end
end

local function Known(sid)
    return Pick.Known(sid)
end

-- Externals are flagged big-defensive too but are cast on someone else, so they never belong on this list.
local function External(sid)
    return sid and C_Spell.IsExternalDefensive(sid)
end

local function BigDefensive(sid)
    return sid and sid > 0 and C_UnitAuras.AuraIsBigDefensive(sid) and not External(sid)
end

local function Defensive(info)
    if External(info.spellID) or External(info.overrideSpellID) then return false end
    for _, linked in ipairs(info.linkedSpellIDs) do
        if External(linked) then return false end
    end
    if info.hasAura and info.selfAura == false then return false end
    if BigDefensive(info.spellID) or BigDefensive(info.overrideSpellID) then return true end
    for _, linked in ipairs(info.linkedSpellIDs) do
        if BigDefensive(linked) then return true end
    end
    return false
end

-- Every defensive the player could put on the list: worn on-use trinkets when asked for, then the Cooldown Manager's
-- defensives, or everything on it.
local function Candidates(trinkets, everything)
    local out, seen = {}, {}
    local function Add(sid, name)
        if seen[sid] then return end
        seen[sid] = true
        out[#out + 1] = { id = sid, name = name or SpellName(sid) }
    end
    for _, slot in ipairs(trinkets and { INVSLOT_TRINKET1, INVSLOT_TRINKET2 } or {}) do
        local itemID = GetInventoryItemID("player", slot)
        if itemID then
            local name, sid = C_Item.GetItemSpell(itemID)
            if sid then Add(sid, name) end
        end
    end
    local CV, fromManager = C_CooldownViewer, false
    for _, category in ipairs({ Enum.CooldownViewerCategory.Essential, Enum.CooldownViewerCategory.Utility }) do
        for _, id in ipairs(CV.GetCooldownViewerCategorySet(category, false) or {}) do
            local info = CV.GetCooldownViewerCooldownInfo(id)
            if info and info.isKnown and (everything or Defensive(info)) then
                local sid = info.overrideSpellID
                if not sid or sid == 0 then sid = info.spellID end
                if sid then
                    Add(sid)
                    fromManager = true
                end
            end
        end
    end
    -- The Cooldown Manager lists nothing while it is switched off or still loading; the spellbook stands in.
    if not fromManager then
        for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
            local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
            if info and not info.isGuild and not info.offSpecID then
                for i = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
                    local item = C_SpellBook.GetSpellBookItemInfo(i, Enum.SpellBookSpellBank.Player)
                    if item and item.spellID and not item.isPassive and not item.isOffSpec
                        and BigDefensive(item.spellID) then
                        Add(item.spellID, item.name)
                    end
                end
            end
        end
    end
    return out
end

-- The spec's defensives for a first list, the ones that come back soonest first.
local function Starter()
    local hidden, out = SpecSet("hidden", false) or {}, {}
    for _, candidate in ipairs(Candidates()) do
        if not hidden[tostring(candidate.id)] then
            candidate.cooldown = Reminders.Forecast.Cooldown(candidate.id)
            out[#out + 1] = candidate
        end
    end
    table.sort(out, function(a, b)
        if a.cooldown ~= b.cooldown then return a.cooldown < b.cooldown end
        return a.name < b.name
    end)
    local sids = {}
    for i = 1, math.min(#out, MAX_SLOTS) do sids[i] = out[i].id end
    return sids
end

-- Returns how many it added.
local function AddStarter()
    local list = List()
    local before = #list
    for _, sid in ipairs(Starter()) do
        if #list < MAX_SLOTS and not IndexOf(list, sid) then list[#list + 1] = sid end
    end
    return #list - before
end

local function CloseButton(panel, dimmer, x)
    local close = UI.KeepButton(panel, "cancel", "Close", 90, 26, function() dimmer:Hide() end)
    close:SetPoint("BOTTOM", panel, "BOTTOM", x, 16)
    return close
end

-- Speak typed text, or play a sound instead: a sound saved for the spell is what is heard.
local function ShowCalloutEditor(title, sid, current, onAccept)
    local dimmer, panel = ns.MakeModal(EDITOR_W, EDITOR_H, "calloutEditor")
    local state = { sound = SoundFor(sid) }
    local paths, names, order = ns.SoundChoices()
    state.speaking = state.sound == nil

    local head = UI.KeepFont(panel, "head", 14, "OUTLINE")
    head:SetPoint("TOP", 0, -16)
    head:SetText(title)

    local holder = UI.Keep(panel, "mode", function(p) return CreateFrame("Frame", nil, p) end)
    holder:SetPoint("TOPLEFT", 22, -46)
    holder:SetSize(FIELD_W, 22)
    local fieldLabel = UI.KeepFont(panel, "fieldLabel", 11, nil, T.muted)
    fieldLabel:SetPoint("TOPLEFT", holder, "BOTTOMLEFT", 0, -16)
    local box = UI.Keep(panel, "box", ns.NewEditBox)
    box:SetPoint("TOPLEFT", fieldLabel, "BOTTOMLEFT", 0, -4)
    box:SetSize(FIELD_W, 28)
    box:SetMaxLetters(CALLOUT_LETTERS)
    box:SetText(current or "")
    local dropdown = UI.KeepDropdown(panel, "sound", FIELD_W, names, order,
        function() return state.sound or order[1] end,
        function(v) state.sound = v end)
    dropdown:SetPoint("TOPLEFT", fieldLabel, "BOTTOMLEFT", 0, -4)

    local function Sync()
        box:SetShown(state.speaking)
        dropdown:SetShown(not state.speaking)
        fieldLabel:SetText(ns.L(state.speaking and "Spoken text" or "Sound"))
    end
    local toggle = UI.KeepToggle(holder, "speak", function() return state.speaking end, function(v)
        state.speaking = v
        if not v and not state.sound then state.sound = order[1] end
        Sync()
    end)
    toggle:SetPoint("LEFT", holder, "LEFT", 0, 0)
    local modeLabel = UI.KeepFont(holder, "speakLabel", 12)
    modeLabel:SetPoint("LEFT", toggle, "RIGHT", 10, 0)
    modeLabel:SetText(ns.L("Speak Text"))
    Sync()

    local function Save()
        SetSound(sid, not state.speaking and state.sound or nil)
        dimmer:Hide()
        onAccept(strtrim(box:GetText()))
    end
    local hear = UI.KeepButton(panel, "hear", "Hear It", 96, 26, function()
        if state.speaking then Reminders.Speak(box:GetText()) else UI._PlayLSMSound(paths[state.sound]) end
    end)
    hear:SetPoint("BOTTOM", panel, "BOTTOM", -108, 16)
    UI.KeepButton(panel, "save", "Save", 96, 26, Save):SetPoint("BOTTOM", panel, "BOTTOM", 0, 16)
    UI.KeepButton(panel, "cancel", "Cancel", 96, 26, function() dimmer:Hide() end)
        :SetPoint("BOTTOM", panel, "BOTTOM", 108, 16)
    box:SetScript("OnEnterPressed", Save)
    box:SetScript("OnEscapePressed", function() dimmer:Hide() end)
    dimmer:Show()
    if state.speaking then box:SetFocus() end
end

-- Audio and the spoken line for one ability, behind its row's cog.
local function ShowAbilitySettings(sid)
    local W = UI.Widgets
    local dimmer, panel = ns.MakeModal(MODAL_W, 176, "abilitySettings")
    local name = SpellName(sid)
    local head = UI.KeepFont(panel, "head", 14, "OUTLINE")
    head:SetPoint("TOP", 0, -16)
    head:SetText(name)

    local edit, close
    local function Place()
        edit:SetShown(not Muted(sid))
        close:ClearAllPoints()
        close:SetPoint("BOTTOM", panel, "BOTTOM", edit:IsShown() and 65 or 0, 16)
    end
    local _, h = W:DualRow(panel, -46,
        { type = "toggle", text = ns.L("Audio"),
          tooltip = ns.L("Speaks this one when it is the defensive to press. Switch it off to keep it in your "
              .. "priority order but stay silent for it; the icon and text still show."),
          getValue = function() return not Muted(sid) end,
          setValue = function(v) SetMuted(sid, not v); Place() end })
    W:DualRow(panel, -46 - h,
        { type = "toggle", text = ns.L("Call Together"),
          tooltip = ns.L("Tick this on every cooldown that should be called as a set. When one of them comes up, "
              .. "the rest that are ready are named with it, \"Vampiric Blood and Icebound Fortitude\". Order "
              .. "does not matter, and one on cooldown is left out rather than holding the callout back."),
          getValue = function() return InSet(sid) end,
          setValue = function(v)
              SetInSet(sid, v)
              Refresh()
          end })
    edit = UI.KeepButton(panel, "edit", "Edit Callout", 120, 26, function()
        ShowCalloutEditor(ns.L("Audio callout for %s"):format(name), sid, CalloutFor(sid), function(text)
            SetCallout(sid, text)
            Refresh()
        end)
    end)
    edit:SetPoint("BOTTOM", panel, "BOTTOM", -55, 16)
    close = CloseButton(panel, dimmer, 0)
    Place()
    dimmer:Show()
end

-- A set is drawn as one row, so its cog opens this: one button per member, each to that member's settings.
local function ShowSetSettings(members)
    local dimmer, panel = ns.MakeModal(MODAL_W, 104 + #members * SET_ROW_GAP, "setSettings")
    local head = UI.KeepFont(panel, "head", 14, "OUTLINE")
    head:SetPoint("TOP", 0, -16)
    head:SetText(ns.L("Called Together"))
    for i = 1, MAX_SLOTS do
        local sid = members[i]
        local btn = UI.KeepButton(panel, "member" .. i, sid and CalloutFor(sid) or "", FIELD_W, 26, function()
            dimmer:Hide()
            ShowAbilitySettings(sid)
        end)
        btn:ClearAllPoints()
        btn:SetPoint("TOP", panel, "TOP", 0, -44 - (i - 1) * SET_ROW_GAP)
        btn:SetShown(sid ~= nil)
    end
    CloseButton(panel, dimmer, 0)
    dimmer:Show()
end

-- The last step, used when nothing on the list is up: its audio, chat announcement and line.
local function ShowFallbackSettings()
    local W = UI.Widgets
    local dimmer, panel = ns.MakeModal(MODAL_W, 178, "fallbackSettings")
    local head = UI.KeepFont(panel, "head", 14, "OUTLINE")
    head:SetPoint("TOP", 0, -16)
    head:SetText(ns.L("Call for an External"))

    local function Off() return not S.Get("fallbackOn") end
    local edit, close
    local function Place()
        edit:SetShown(not Off() and not Muted(FALLBACK))
        close:ClearAllPoints()
        close:SetPoint("BOTTOM", panel, "BOTTOM", edit:IsShown() and 65 or 0, 16)
    end
    local _, h = W:DualRow(panel, -46,
        { type = "toggle", text = ns.L("Audio"),
          tooltip = ns.L("Speaks the fallback line when nothing on your list is up. This step is always last "
              .. "and cannot be moved, but it can be silenced."),
          disabled = Off, disabledTooltip = ns.L("Switch the last step back on to use this."),
          getValue = function() return not Off() and not Muted(FALLBACK) end,
          setValue = function(v) SetMuted(FALLBACK, not v); Place() end })
    W:DualRow(panel, -46 - h,
        { type = "toggle", text = ns.L("Announce in Chat"),
          tooltip = ns.L("Sends |cff0091edEXTERNAL!|r to party, raid or instance chat when nothing on your list "
              .. "is up, so whoever is watching for it can react. Group chat only, and at most once every "
              .. "three seconds however many hits land together."),
          disabled = Off, disabledTooltip = ns.L("Switch the last step back on to use this."),
          getValue = function() return S.Get("externalChat") end,
          setValue = function(v) S.Set("externalChat", v) end })
    edit = UI.KeepButton(panel, "edit", "Edit Callout", 120, 26, function()
        ShowCalloutEditor(ns.L("Said and shown when nothing on the list is up"), FALLBACK, S.Get("voiceNone"),
            function(text)
                if text ~= "" then S.Set("voiceNone", text) end
                Refresh()
            end)
    end)
    edit:SetPoint("BOTTOM", panel, "BOTTOM", -55, 16)
    close = CloseButton(panel, dimmer, 0)
    Place()
    dimmer:Show()
end

local function Cross(parent, size)
    local lines = {}
    for i, angle in ipairs({ 45, -45 }) do
        local line = ns.Solid(parent, "OVERLAY", T.muted, 0.85)
        line:SetSize(size, 2)
        line:SetPoint("CENTER")
        line:SetRotation(math.rad(angle))
        lines[i] = line
    end
    return lines
end

local function PaintCross(lines, c, a)
    for _, line in ipairs(lines) do line:SetColorTexture(c.r, c.g, c.b, a) end
end

local function NewCrossButton(parent)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(14, 14)
    btn.cross = Cross(btn, 10)
    btn:SetScript("OnEnter", function(self)
        PaintCross(self.cross, REMOVE_RED, 1)
        UI.ShowWidgetTooltip(self, self.tip)
    end)
    btn:SetScript("OnLeave", function(self)
        PaintCross(self.cross, T.muted, 0.85)
        UI.HideWidgetTooltip()
    end)
    btn:SetScript("OnClick", function(self) self.onClick() end)
    return btn
end

local function NewCog(parent)
    local cog = CreateFrame("Button", nil, parent)
    cog:SetSize(22, 22)
    cog:SetAlpha(0.4)
    local tex = cog:CreateTexture(nil, "OVERLAY")
    tex:SetAllPoints()
    tex:SetTexture(UI.COGS_ICON)
    cog:SetScript("OnEnter", function(self)
        self:SetAlpha(0.7)
        UI.ShowWidgetTooltip(self, self.tip)
    end)
    cog:SetScript("OnLeave", function(self)
        self:SetAlpha(0.4)
        UI.HideWidgetTooltip()
    end)
    cog:SetScript("OnClick", function(self) self.onClick() end)
    return cog
end

local function DropIndex()
    local _, y = GetCursorPosition()
    for _, row in ipairs(dragRows) do
        local scale = row:GetEffectiveScale()
        if y <= row:GetTop() * scale and y >= row:GetBottom() * scale then return row.index end
    end
end

local function NewRow(card)
    local row = CreateFrame("Button", nil, card)
    row:SetHeight(ROW_H)
    ns.Solid(row, "HIGHLIGHT", T.fg, ROW_HOVER):SetAllPoints()
    local line = ns.Solid(row, "BORDER", T.line, 1)
    line:SetPoint("TOPLEFT", PAD, 0)
    line:SetPoint("TOPRIGHT", -PAD, 0)
    ns.Hairline(line, "h")
    row.number = ns.Font(row, 14, nil, GOLD)
    row.number:SetPoint("LEFT", PAD, 0)
    row.name = ns.Font(row, 14)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    row.remove = NewCrossButton(row)
    row.remove:SetPoint("RIGHT", -PAD, 0)
    row.cog = NewCog(row)
    row.cog:SetPoint("RIGHT", row.remove, "LEFT", -8, 0)
    row.action = ns.Button(row, "Move Up", 78, 26)
    row.action:SetPoint("RIGHT", row.cog, "LEFT", -10, 0)
    row:SetScript("OnDragStart", function(self)
        self:SetAlpha(0.5)
    end)
    row:SetScript("OnDragStop", function(self)
        self:SetAlpha(1)
        local dest = DropIndex()
        if dest and dest ~= self.index then
            Move(self.spells, dest)
            Refresh()
        end
    end)
    return row
end

-- A trinket's cooldown is a guess until it has been used once, so it is left out.
local function Length(sid)
    local seconds = Pick.TrinketLength(sid) and 0 or Reminders.Forecast.Cooldown(sid)
    if seconds <= 0 then return "" end
    local text = seconds < 60 and TEXT_SECONDS:format(seconds)
        or TEXT_MINUTES:format(math.floor(seconds / 6 + 0.5) / 10)
    return "  " .. ns.Color("muted", text)
end

local function Row(card, y, spells, name, onList)
    local row = UI.Keep(card, "row", NewRow)
    row:SetPoint("TOPLEFT", 0, y)
    row:SetPoint("RIGHT")
    row:SetAlpha(1)
    row.spells, row.index = spells, nil
    local x = onList and NUMBER_W + PAD or PAD
    for _, sid in ipairs(spells) do
        Timeline.KeepPress(row, sid, ORB, onList and Known(sid)):SetPoint("LEFT", x, 0)
        x = x + ORB_STEP
    end
    local color = onList and Known(spells[1]) and T.fg or T.muted
    row.name:SetTextColor(color.r, color.g, color.b, 1)
    row.name:SetPoint("LEFT", x + ORB - ORB_STEP + 12, 0)
    row.name:SetPoint("RIGHT", row.action, "LEFT", -10, 0)
    row.name:SetText(name)
    row.number:SetText("")
    row.cog:SetShown(onList)
    return row
end

local function Head(card, title, note)
    local head = UI.KeepFont(card, "title", 16)
    head:SetPoint("TOPLEFT", PAD, -14)
    head:SetText(title)
    local sub = UI.KeepFont(card, "note", 12, nil, T.muted)
    sub:SetPoint("TOPLEFT", PAD, -37)
    sub:SetText(note)
end

local function EmptyRow(card, y, text)
    local note = UI.KeepFont(card, "empty", 13, nil, T.muted)
    note:SetPoint("LEFT", card, "TOPLEFT", PAD, y - ROW_H / 2)
    note:SetText(ns.L(text))
end

-- The preset in use, open for editing. Returns its height.
local function OrderCard(card, preset, several)
    local name = preset.name == TEXT_DEFAULT and ns.L(TEXT_DEFAULT) or preset.name
    Head(card, name, several and TEXT_ORDER_IN_USE or TEXT_ORDER)
    local rename = UI.KeepButton(card, "rename", "Rename", 76, 26, function()
        ns.PromptText("Rename Preset", preset.name, NAME_LETTERS, function(text)
            Presets(false)[preset.key].name = text
            Refresh()
        end)
    end)
    rename:SetPoint("TOPRIGHT", -PAD, -PAD)
    if several then
        local delete = UI.KeepButton(card, "delete", "Delete", 72, 26, function()
            local uses = BossUses(preset.key)
            ns.Confirm(uses > 0 and TEXT_DELETE_USED:format(name, uses) or TEXT_DELETE:format(name), function()
                DeletePreset(preset.key)
                Refresh()
            end, nil, "Delete", "Cancel")
        end)
        delete:SetPoint("RIGHT", rename, "LEFT", -8, 0)
        delete.label:SetTextColor(REMOVE_RED.r, REMOVE_RED.g, REMOVE_RED.b, 1)
    end

    wipe(dragRows)
    local list = List()
    -- A Called Together set reads as one row, at its first member. An untalented member can never be called
    -- with the rest, so it keeps its own row; a set of one is an ordinary row.
    local members = {}
    for _, sid in ipairs(list) do
        if InSet(sid) and Known(sid) then members[#members + 1] = sid end
    end
    if #members < 2 then members = {} end

    local y, above = -HEAD_H, nil
    for i, sid in ipairs(list) do
        local set = IndexOf(members, sid) ~= nil
        if not set or members[1] == sid then
            local spells = set and members or { sid }
            local row = Row(card, y, spells, set and CalledName(members) or SpellName(sid)
                .. (Known(sid) and Length(sid) or TEXT_NOT_TALENTED), true)
            y = y - ROW_H
            row.index = i
            dragRows[#dragRows + 1] = row
            row.number:SetText(#dragRows)
            row:RegisterForDrag("LeftButton")
            ns.Tooltip(row, set and ns.L("Called Together") or SpellName(sid), set and TEXT_DRAG
                or TEXT_ID:format(sid) .. "\n\n" .. TEXT_DRAG)
            local dest = above
            above = i
            row.action:SetShown(dest ~= nil)
            ns.SetButtonText(row.action, "Move Up")
            row.action._onClick = function()
                Move(spells, dest)
                Refresh()
            end
            row.cog.tip = set and ns.L("Settings: what each one is called, and leaving the set.")
                or ns.L("Settings: audio, what it is called, and calling it together with others.")
            row.cog.onClick = function()
                if set then ShowSetSettings(members) else ShowAbilitySettings(sid) end
            end
            row.remove.tip = ns.L("Take it off the list.")
            row.remove.onClick = function()
                for _, member in ipairs(spells) do SetOnList(member, false) end
                Refresh()
            end
        end
    end
    if #list == 0 then
        EmptyRow(card, y, "Nothing on this preset yet. Add a defensive below.")
        y = y - ROW_H
    end
    return -y + CARD_FOOT
end

local function NewFoldedCard(left)
    local card = CreateFrame("Button", nil, left)
    ns.Solid(card, "BACKGROUND", T.panel, 1):SetAllPoints()
    ns.Border(card)
    ns.Solid(card, "HIGHLIGHT", T.fg, ROW_HOVER):SetAllPoints()
    card.name = ns.Font(card, 14, nil, T.muted)
    card.name:SetPoint("LEFT", PAD, 0)
    card.name:SetJustifyH("LEFT")
    card.name:SetWordWrap(false)
    card:SetScript("OnClick", function(self)
        Select(self.key)
        Refresh()
    end)
    ns.Tooltip(card, "Use This Preset", "Opens it here and calls from it wherever no other preset is picked.")
    return card
end

local function FoldedCard(card, preset)
    card.key = preset.key
    card.name:SetText(preset.name == TEXT_DEFAULT and ns.L(TEXT_DEFAULT) or preset.name)
    local x = -PAD
    for i = #preset.list, 1, -1 do
        Timeline.KeepPress(card, preset.list[i], ORB_SMALL, Known(preset.list[i])):SetPoint("RIGHT", x, 0)
        x = x - ORB_SMALL - 5
    end
    card.name:SetPoint("RIGHT", x - 8, 0)
end

local function NewSpellEntry(card)
    local entry = CreateFrame("Frame", nil, card)
    entry:SetHeight(ENTRY_H)
    entry.add = ns.Button(entry, "Add", 78, 26)
    entry.add:SetPoint("TOPRIGHT", -PAD, -8)
    local box = ns.NewEditBox(entry)
    box:SetPoint("LEFT", PAD, 0)
    box:SetPoint("RIGHT", entry.add, "LEFT", -10, 0)
    box:SetHeight(26)
    box:SetNumeric(true)
    box:SetMaxLetters(9)
    entry.box = box
    entry.hint = ns.Font(box, 12, nil, T.muted)
    entry.hint:SetPoint("LEFT", box, "LEFT", 8, 0)
    entry.hint:SetText(ns.L("Add an Ability by Spell ID"))
    entry.feedback = ns.Font(entry, 11, nil, T.muted)
    entry.feedback:SetPoint("RIGHT", box, "RIGHT", -8, 0)

    local function Resolve()
        local sid = tonumber(box:GetText())
        return sid and sid > 0 and C_Spell.GetSpellName(sid) and sid
    end
    local function Commit()
        local sid = Resolve()
        if not sid then return end
        SpecSet("custom", true)[tostring(sid)] = true
        Unset("hidden", sid)
        SetOnList(sid, true)
        box:SetText("")
        box:ClearFocus()
        Refresh()
    end
    local function Validate()
        local text = box:GetText()
        entry.hint:SetShown(text == "")
        local sid = Resolve()
        entry.add:SetEnabled(sid ~= nil)
        entry.add:SetAlpha(sid and 1 or 0.35)
        if sid then
            entry.feedback:SetText("|cff6DD09A" .. C_Spell.GetSpellName(sid) .. "|r")
        else
            entry.feedback:SetText(text ~= "" and "|cffff6060" .. ns.L("Not a spell ID") .. "|r" or "")
        end
    end
    entry.add._onClick = Commit
    box:SetScript("OnTextChanged", Validate)
    box:SetScript("OnEnterPressed", Commit)
    box:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    Validate()
    return entry
end

local function Spares()
    local list, hidden = List(), SpecSet("hidden", false) or {}
    local spare, seen = {}, {}
    local function Offer(entry)
        if not hidden[tostring(entry.id)] and not IndexOf(list, entry.id) then spare[#spare + 1] = entry end
    end
    for _, candidate in ipairs(Candidates(true, showAll)) do
        seen[candidate.id] = true
        Offer(candidate)
    end
    for key in pairs(SpecSet("custom", false) or {}) do
        local sid = tonumber(key)
        if sid and not seen[sid] then Offer({ id = sid, name = SpellName(sid), userAdded = true }) end
    end
    table.sort(spare, function(a, b) return a.name < b.name end)
    return spare
end

-- What the player could still add to the preset in use. Returns its height.
local function SpareCard(card)
    Head(card, ns.L("Not on the List"), ns.L("Never called until you add them."))
    if SpecSet("hidden", false) then
        local restore = UI.KeepButton(card, "restore", "Restore Removed", 130, 26, function()
            DB().hidden[SpecKey()] = nil
            Refresh()
        end)
        restore:SetPoint("TOPRIGHT", -PAD, -PAD)
        ns.Tooltip(restore, "Restore Removed", "Brings back everything you removed from the choices for this spec.")
    end
    local y, spare = -HEAD_H, Spares()
    for _, c in ipairs(spare) do
        local name = c.name .. (c.userAdded and TEXT_ADDED_BY_YOU or "") .. Length(c.id)
        local row = Row(card, y, { c.id }, name, false)
        y = y - ROW_H
        row:RegisterForDrag()
        ns.Tooltip(row, c.name, TEXT_ID:format(c.id))
        row.action:Show()
        ns.SetButtonText(row.action, "Add")
        row.action._onClick = function()
            SetOnList(c.id, true)
            Refresh()
        end
        row.remove.tip = c.userAdded and ns.L("Deletes this spell you added.")
            or ns.L("Takes this out of your choices. Restore Removed brings it back.")
        row.remove.onClick = function()
            if c.userAdded then Unset("custom", c.id) else SpecSet("hidden", true)[tostring(c.id)] = true end
            Refresh()
        end
    end
    if #spare == 0 then
        EmptyRow(card, y, "No other major defensives found for this specialization.")
        y = y - ROW_H
    end
    local entry = UI.Keep(card, "entry", NewSpellEntry)
    entry:SetPoint("TOPLEFT", 0, y)
    entry:SetPoint("RIGHT")
    y = y - ENTRY_H
    local all = UI.KeepFont(card, "all", 14)
    all:SetPoint("LEFT", card, "TOPLEFT", PAD, y - ENTRY_H / 2)
    all:SetText(ns.L("Show All Cooldowns"))
    local toggle = UI.KeepToggle(card, "showAll", function() return showAll end, function(v)
        showAll = v
        Refresh()
    end)
    toggle:SetPoint("RIGHT", card, "TOPRIGHT", -PAD, y - ENTRY_H / 2)
    ns.Tooltip(toggle, "Show All Cooldowns", "The choices are what the game marks as a major defensive. Switch this on "
        .. "to see every cooldown on your Cooldown Manager, in case one you want is not marked.")
    return -y + ENTRY_H + CARD_FOOT
end

local function FallbackCard(card)
    local on = S.Get("fallbackOn")
    Head(card, ns.L("If Nothing Is Ready"), on and TEXT_SAYS:format(S.Get("voiceNone"))
        or ns.L("Nothing is said or shown."))
    local toggle = UI.KeepToggle(card, "on", function() return S.Get("fallbackOn") end, function(v)
        S.Set("fallbackOn", v)
        Refresh()
    end)
    toggle:SetPoint("RIGHT", -PAD, 0)
    local cog = UI.Keep(card, "cog", NewCog)
    cog:SetPoint("RIGHT", toggle, "LEFT", -10, 0)
    cog.tip, cog.onClick = ns.L("Settings: audio, chat and what it says."), ShowFallbackSettings
end

-- The callout for the first talented defensive, over the whole order.
local function Preview(panel)
    UI.BeginReusableRows(panel)
    if not Bosses.PreviewBase(panel, UI.Scene(), { on = true }, nil, TEXT_FIRST) then return end
    local usable = Pick.Usable((Pick.List(ns.CurrentSpec())))
    local first = usable[1]
    if not first then return Bosses.PreviewPick(panel) end
    local called, textures, lit = { first }, { Pick.Texture(first) }, { [first] = true }
    for i = 2, InSet(first) and #usable or 0 do
        if InSet(usable[i]) then
            called[#called + 1], textures[#textures + 1] = usable[i], Pick.Texture(usable[i])
            lit[usable[i]] = true
        end
    end
    Bosses.PreviewCallout(panel, textures, CalledName(called), ns.L("Boss Ability"), S.Get("leadTime"))
    Bosses.PreviewStrip(panel, usable, lit, PREVIEW_ORB)
end

Reminders.Presets = { Starter = Starter, AddStarter = AddStarter, Preview = Preview }

function ns.BuildPresetsPage(parent, y)
    List()
    y = y - 4
    local top, active, presets = y, ActiveKey(), SortedPresets()
    local width = parent:GetWidth() - UI.CONTENT_PAD * 2
    local left = math.floor(width * LIST_SHARE)
    local preview = UI.Keep(parent, "preview", Timeline.Panel)
    preview:SetPoint("TOPLEFT", UI.CONTENT_PAD + left + GAP, y)
    preview:SetSize(width - left - GAP, COLUMN_H)
    Preview(preview)

    local function Card(key, create, Draw, ...)
        local card = UI.Keep(parent, key, create)
        card:SetPoint("TOPLEFT", UI.CONTENT_PAD, y)
        card:SetWidth(left)
        local height = Draw(card, ...) or FOLD_H
        card:SetHeight(height)
        y = y - height - GAP
    end
    for _, preset in ipairs(presets) do
        if preset.key == active then
            Card("order", Timeline.Panel, OrderCard, preset, #presets > 1)
        else
            Card("folded", NewFoldedCard, FoldedCard, preset)
        end
    end
    local add = UI.KeepButton(parent, "addPreset", "Add Preset", 110, 28, function()
        ns.PromptText("New Preset", NextName(), NAME_LETTERS, function(name)
            AddPreset(name)
            Refresh()
        end, "Create")
    end)
    add:SetPoint("TOPLEFT", UI.CONTENT_PAD, y)
    y = y - 28 - GAP
    Card("spare", Timeline.Panel, SpareCard)
    Card("fallback", Timeline.Panel, FallbackCard)
    return math.min(y, top - COLUMN_H - GAP)
end
