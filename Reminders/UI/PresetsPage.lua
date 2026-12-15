-- PresetsPage.lua: Reminders > Cooldown Presets, the spec's presets and the active one's priority list.
local ns = _G.NaowhSmartReminders

local UI = ns.UI
local T = ns.THEME
local S = ns.Reminders.Settings

local FALLBACK = 0
local PRESET_ROW_H = 34
local LEFT_W = 190
local PANE_GAP = 16
local NAME_LETTERS = 40
local CALLOUT_LETTERS = 60
local REMOVE_RED = { r = 1, g = 0.35, b = 0.35 }
local INDENT = "      "
local MODAL_W = 360
local EDITOR_W, EDITOR_H = 400, 240
local FIELD_W = 356
local MAX_SLOTS = 8
local SET_ROW_GAP = 32

local TEXT_DEFAULT = "Default"
local TEXT_PRESET_N = ns.L("Preset %d")
local TEXT_SPELL = ns.L("Spell %d")
local TEXT_ROW = INDENT .. "%d.  %s"
local TEXT_NOT_TALENTED = ns.L("  (not talented)")
local TEXT_SPARE = INDENT .. "|cff9a9ea6%s%s|r"
local TEXT_ADDED_BY_YOU = ns.L(" (added by you)")
local TEXT_LAST = INDENT .. "|cff0091ed" .. ns.L("Last:  %s") .. "|r"
local TEXT_IN_USE = ns.L("reassign or delete |cff0091ed%s|r before deleting this preset.")
local TEXT_FULL = ns.L("your list is full (%d maximum), remove one first.")
local TEXT_AND = ns.L(" and ")

local dragRows, dragging = {}, nil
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
        out[#out + 1] = { key = key, name = p.name or key }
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
    while presets["p" .. n] do n = n + 1 end
    presets["p" .. n] = { name = name, list = {} }
    Select("p" .. n)
end

-- A reminder pointing at a deleted preset would quietly fall back to the active one.
local function PresetUser(key)
    local db, spec = ns.DB(), ns.CurrentSpec()
    for _, set in pairs(db.customReminders or {}) do
        for _, r in pairs(set) do
            if r.preset == key and (not r.specID or r.specID == spec) then return r.name or ns.L("Reminder") end
        end
    end
    for _, rule in pairs(ns.Reminders.Integrations.Rules(false) or {}) do
        if rule.preset == key then return rule.name or ns.L("Alert") end
    end
end

local function DeletePreset(key)
    local presets = Presets(false)
    if not presets or #SortedPresets() <= 1 then return end
    local user = PresetUser(key)
    if user then return ns.Print(TEXT_IN_USE:format(user)) end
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

local function Move(sid, dest)
    local list = List()
    local at = IndexOf(list, sid)
    if not at then return end
    table.remove(list, at)
    table.insert(list, math.max(1, math.min(dest, #list + 1)), sid)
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
    return ns.Reminders.Pick.Known(sid)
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

-- Every defensive the player could put on the list: worn on-use trinkets, then the Cooldown Manager's defensives,
-- or everything on it with Show All Cooldowns.
local function Candidates()
    local out, seen = {}, {}
    local function Add(sid, name)
        if seen[sid] then return end
        seen[sid] = true
        out[#out + 1] = { id = sid, name = name or SpellName(sid) }
    end
    for _, slot in ipairs({ INVSLOT_TRINKET1, INVSLOT_TRINKET2 }) do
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
            if info and info.isKnown and (showAll or Defensive(info)) then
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

local function Speak(text)
    C_VoiceChat.SpeakText(ns.TTSVoiceID(), text, C_TTSSettings.GetSpeechRate(), S.Get("voiceVol"), true)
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
        if state.speaking then Speak(box:GetText()) else UI._PlayLSMSound(paths[state.sound]) end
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

-- A small x left of the row's label: takes the ability out of the choices, not just off the list.
local function Remove(row, tip, onClick)
    local btn = row.srRemove
    if not btn then
        btn = NewCrossButton(row)
        btn:SetPoint("LEFT", row, "LEFT", 22, 0)
        row.srRemove = btn
    end
    btn:SetFrameLevel(row:GetFrameLevel() + 6)
    btn.tip, btn.onClick = tip, function() onClick(); Refresh() end
    btn:Show()
end

local function DropIndex()
    local _, y = GetCursorPosition()
    for _, entry in ipairs(dragRows) do
        local f = entry.frame
        local scale = f:GetEffectiveScale()
        local top, bottom = f:GetTop(), f:GetBottom()
        if f:IsShown() and top and bottom and y <= top * scale and y >= bottom * scale then return entry.index end
    end
end

local function NewGrabber(row)
    local grab = CreateFrame("Button", nil, row)
    grab:SetSize(14, 22)
    grab:SetPoint("LEFT", row, "LEFT", 4, 0)
    for c = 0, 1 do
        for r = 0, 2 do
            local dot = ns.Solid(grab, "OVERLAY", T.muted, 0.85)
            dot:SetSize(3, 3)
            dot:SetPoint("TOPLEFT", grab, "TOPLEFT", 3 + c * 5, -(4 + r * 6))
        end
    end
    grab:RegisterForDrag("LeftButton")
    grab:SetScript("OnDragStart", function(self)
        dragging = { sid = self.sid, from = self.index }
        row:SetAlpha(0.5)
    end)
    grab:SetScript("OnDragStop", function()
        row:SetAlpha(1)
        local d = dragging
        dragging = nil
        local dest = d and DropIndex()
        if dest and dest ~= d.from then
            Move(d.sid, dest)
            Refresh()
        end
    end)
    ns.Tooltip(grab, "Drag to reorder", "Drag this onto another ability on the list to change the order it is called in.")
    return grab
end

local function Grabber(row, sid, index)
    local grab = row.srGrab or NewGrabber(row)
    row.srGrab = grab
    grab:SetFrameLevel(row:GetFrameLevel() + 6)
    grab.sid, grab.index = sid, index
    grab:Show()
    dragRows[#dragRows + 1] = { frame = row, index = index }
end

-- The settings cog, left of the row's own control.
local function Cog(row, tip, onClick)
    local region = row._leftRegion
    local cog = row.srCog
    if not cog then
        cog = CreateFrame("Button", nil, region)
        cog:SetSize(26, 26)
        cog:SetPoint("RIGHT", region._lastInline or region._control or region, "LEFT", -8, 0)
        region._lastInline = cog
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
        row.srCog = cog
    end
    cog:SetFrameLevel(region:GetFrameLevel() + 5)
    cog.tip, cog.onClick = tip, onClick
    cog:Show()
end

local function NewPresetRow(pane)
    local row = CreateFrame("Button", nil, pane)
    row:SetSize(LEFT_W, PRESET_ROW_H)
    row.bg = ns.Solid(row, "BACKGROUND", T.grey, 0.55)
    row.bg:SetAllPoints()
    row.label = ns.Font(row, 13)
    row.label:SetPoint("LEFT", row, "LEFT", 8, 0)
    row.label:SetJustifyH("LEFT")
    row.label:SetWordWrap(false)
    row:SetScript("OnClick", function(self)
        Select(self.key)
        Refresh()
    end)

    row.edit = CreateFrame("Button", nil, row)
    row.edit:SetSize(28, PRESET_ROW_H)
    row.edit.text = ns.Font(row.edit, 11, nil, T.muted)
    row.edit.text:SetPoint("CENTER")
    row.edit.text:SetText(ns.L("Edit"))
    row.edit:SetScript("OnEnter", function(self)
        self.text:SetTextColor(T.accent.r, T.accent.g, T.accent.b, 1)
        UI.ShowWidgetTooltip(self, ns.L("Rename this preset."))
    end)
    row.edit:SetScript("OnLeave", function(self)
        self.text:SetTextColor(T.muted.r, T.muted.g, T.muted.b, 1)
        UI.HideWidgetTooltip()
    end)
    row.edit:SetScript("OnClick", function()
        ns.PromptText("Rename Preset", row.name, NAME_LETTERS, function(name)
            Presets(false)[row.key].name = name
            Refresh()
        end)
    end)

    row.delete = NewCrossButton(row)
    row.delete:SetPoint("RIGHT", row, "RIGHT", -6, 0)
    row.delete.tip = "|cff0091ed" .. ns.L("Delete Preset") .. "|r\n"
        .. ns.L("Removes this preset and its list. Cannot be undone.")
    row.delete.onClick = function()
        DeletePreset(row.key)
        Refresh()
    end
    return row
end

local function PresetRow(pane, y, preset, active, canDelete)
    local row = UI.Keep(pane, "preset", NewPresetRow)
    row:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, y)
    row.key, row.name = preset.key, preset.name
    row.bg:SetShown(active)
    local c = active and T.accent or T.muted
    row.label:SetTextColor(c.r, c.g, c.b, 1)
    row.label:SetText(preset.name == TEXT_DEFAULT and ns.L(TEXT_DEFAULT) or preset.name)
    row.label:SetPoint("RIGHT", row, "RIGHT", canDelete and -56 or -34, 0)
    row.edit:ClearAllPoints()
    row.edit:SetPoint("RIGHT", row, "RIGHT", canDelete and -26 or -6, 0)
    row.delete:SetShown(canDelete)
end

local function NewAddRow(pane)
    local row = CreateFrame("Button", nil, pane)
    row:SetSize(LEFT_W, PRESET_ROW_H)
    row.label = ns.Font(row, 13, nil, T.muted)
    row.label:SetPoint("LEFT", row, "LEFT", 8, 0)
    row.label:SetText(ns.L("+ Add Preset"))
    row:SetScript("OnEnter", function(self) self.label:SetTextColor(T.fg.r, T.fg.g, T.fg.b, 1) end)
    row:SetScript("OnLeave", function(self) self.label:SetTextColor(T.muted.r, T.muted.g, T.muted.b, 1) end)
    row:SetScript("OnClick", function()
        ns.PromptText("New Preset", NextName(), NAME_LETTERS, function(name)
            AddPreset(name)
            Refresh()
        end, "Create")
    end)
    return row
end

local function PresetColumn(pane)
    local presets = SortedPresets()
    local active = ActiveKey()
    local y = 0
    for _, preset in ipairs(presets) do
        PresetRow(pane, y, preset, preset.key == active, #presets > 1)
        y = y - PRESET_ROW_H
    end
    UI.Keep(pane, "add", NewAddRow):SetPoint("TOPLEFT", pane, "TOPLEFT", 0, y)
    return y - PRESET_ROW_H
end

local function NewSpellEntry(region)
    local entry = CreateFrame("Frame", nil, region)
    entry:SetAllPoints()
    entry.add = ns.Button(entry, "Add", 54, 22)
    entry.add:SetPoint("RIGHT", entry, "RIGHT", -14, 0)
    local box = ns.NewEditBox(entry)
    box:SetPoint("LEFT", entry, "LEFT", 6, 0)
    box:SetPoint("RIGHT", entry.add, "LEFT", -8, 0)
    box:SetHeight(24)
    box:SetNumeric(true)
    box:SetMaxLetters(9)
    entry.box = box
    entry.hint = ns.Font(box, 12, nil, T.muted)
    entry.hint:SetPoint("LEFT", box, "LEFT", 8, 0)
    entry.hint:SetText(ns.L("Enter SpellID"))
    entry.feedback = ns.Font(entry, 10, nil, T.muted)
    entry.feedback:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 2, -1)
    entry.feedback:SetPoint("RIGHT", entry.add, "LEFT", -8, 0)
    entry.feedback:SetJustifyH("LEFT")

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

local function ListColumn(pane)
    local W = UI.Widgets
    wipe(dragRows)
    local list = List()
    local hidden = SpecSet("hidden", false)
    local function Hidden(sid) return hidden ~= nil and hidden[tostring(sid)] == true end

    -- A Called Together set reads as one row, at its first member. An untalented member can never be called
    -- with the rest, so it keeps its own row; a set of one is an ordinary row.
    local members = {}
    for _, sid in ipairs(list) do
        if InSet(sid) and Known(sid) then members[#members + 1] = sid end
    end
    if #members < 2 then members = {} end
    local function Member(sid) return IndexOf(members, sid) ~= nil end

    local y = 0
    local row, h
    for i, sid in ipairs(list) do
        local set = Member(sid)
        if not set or members[1] == sid then
            local label
            if set then
                local names = {}
                for m, member in ipairs(members) do names[m] = CalloutFor(member) end
                label = TEXT_ROW:format(i, table.concat(names, TEXT_AND))
            else
                label = TEXT_ROW:format(i, SpellName(sid))
                if not Known(sid) then label = label .. TEXT_NOT_TALENTED end
            end
            local leaving = set and members or { sid }
            row, h = W:DualRow(pane, y,
                { type = "toggle", text = label,
                  tooltip = set and ns.L("Called as one. Open the cog to rename one or take it out of the set.")
                      or ns.L("Spell ID %d. Untick to take it off the list."):format(sid),
                  getValue = function() return true end,
                  setValue = function()
                      for _, member in ipairs(leaving) do SetOnList(member, false) end
                      Refresh()
                  end })
            y = y - h
            Grabber(row, sid, i)
            Remove(row, ns.L("Takes this out of your choices. Restore them with the button at the bottom."), function()
                for _, member in ipairs(leaving) do
                    SetOnList(member, false)
                    SpecSet("hidden", true)[tostring(member)] = true
                end
            end)
            if set then
                Cog(row, ns.L("Settings: what each one is called, and leaving the set."),
                    function() ShowSetSettings(members) end)
            else
                Cog(row, ns.L("Settings: audio, what it is called, and calling it together with others."),
                    function() ShowAbilitySettings(sid) end)
            end
        end
    end

    local spare, seen = {}, {}
    for _, c in ipairs(Candidates()) do
        seen[c.id] = true
        if not Hidden(c.id) and not IndexOf(list, c.id) then spare[#spare + 1] = c end
    end
    for key in pairs(SpecSet("custom", false) or {}) do
        local sid = tonumber(key)
        if sid and not seen[sid] and not Hidden(sid) and not IndexOf(list, sid) then
            spare[#spare + 1] = { id = sid, name = SpellName(sid), userAdded = true }
        end
    end
    table.sort(spare, function(a, b) return a.name < b.name end)
    for _, c in ipairs(spare) do
        row, h = W:DualRow(pane, y,
            { type = "toggle", text = TEXT_SPARE:format(c.name, c.userAdded and TEXT_ADDED_BY_YOU or ""),
              tooltip = ns.L("Spell ID %d. Tick to put it into your priority order."):format(c.id),
              getValue = function() return false end,
              setValue = function()
                  SetOnList(c.id, true)
                  Refresh()
              end })
        y = y - h
        Remove(row, c.userAdded and ns.L("Deletes this spell you added.")
            or ns.L("Takes this out of your choices. Restore them with the button at the bottom."), function()
            if c.userAdded then Unset("custom", c.id) else SpecSet("hidden", true)[tostring(c.id)] = true end
        end)
    end

    if #list == 0 and #spare == 0 then
        _, h = W:DualRow(pane, y,
            { type = "label", text = INDENT .. ns.L("No major defensives found for this specialization.") })
        y = y - h
    end

    _, h = W:DualRow(pane, y,
        { type = "toggle", text = INDENT .. ns.L("Show All Cooldowns"),
          tooltip = ns.L("The choices are what the game marks as a major defensive. Switch this on to see every "
              .. "cooldown on your Cooldown Manager, in case one you want is not marked."),
          getValue = function() return showAll end,
          setValue = function(v)
              showAll = v
              Refresh()
          end })
    y = y - h

    if hidden and next(hidden) then
        _, h = W:DualRow(pane, y,
            { type = "toggle", text = INDENT .. ns.L("Restore Removed Abilities"),
              tooltip = ns.L("Brings back everything you removed from the choices for this spec."),
              getValue = function() return false end,
              setValue = function()
                  DB().hidden[SpecKey()] = nil
                  Refresh()
              end })
        y = y - h
    end

    row, h = W:DualRow(pane, y,
        { type = "toggle", text = TEXT_LAST:format(S.Get("voiceNone")),
          tooltip = ns.L("The final step, used when nothing on your list is up. Switch it off to say and show "
              .. "nothing at all in that case."),
          getValue = function() return S.Get("fallbackOn") end,
          setValue = function(v)
              S.Set("fallbackOn", v)
              Refresh()
          end })
    y = y - h
    Cog(row, ns.L("Settings: audio, chat and what it says."), ShowFallbackSettings)

    row, h = W:DualRow(pane, y,
        { type = "label", text = INDENT .. ns.L("Add an Ability by Spell ID") },
        { type = "label", text = "" })
    y = y - h
    row.srEntry = row.srEntry or NewSpellEntry(row._rightRegion)
    return y
end

function ns.BuildPresetsPage(parent, y)
    local width = parent:GetWidth() - UI.CONTENT_PAD * 2
    local left = UI.Keep(parent, "presetsLeft", function(p) return CreateFrame("Frame", nil, p) end)
    left:SetSize(LEFT_W, 10)
    left:SetPoint("TOPLEFT", parent, "TOPLEFT", UI.CONTENT_PAD, y)
    local right = UI.Keep(parent, "presetsRight", function(p) return CreateFrame("Frame", nil, p) end)
    right:SetSize(width - LEFT_W - PANE_GAP, 10)
    right:SetPoint("TOPLEFT", parent, "TOPLEFT", UI.CONTENT_PAD + LEFT_W + PANE_GAP, y)
    List()
    local ly = PresetColumn(left)
    local ry = ListColumn(right)
    return y + math.min(ly, ry)
end
