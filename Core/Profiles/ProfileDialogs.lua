-- ProfileDialogs.lua: the Export, Import and Merge dialogs of the Profiles page.
local ns = _G.NaowhSmartReminders
local UI = ns.UI
local Profiles = ns.Profiles

local EXPORT_W, EXPORT_H, BOX_H = 560, 360, 180
local IMPORT_W, IMPORT_H, PASTE_H = 600, 544, 110
local PAD, ROW_H, BUTTON_W, BUTTON_H = 14, 24, 120, 26
local BOX_RIGHT = 34
local TITLE_SIZE, TEXT_SIZE, SMALL_SIZE = 14, 12, 11
local WHAT_Y, BOX_Y, STATUS_GAP = 40, 62, 12
local PASTE_Y, PREVIEW_GAP, PREVIEW_TOP_GAP, PREVIEW_MIN_ROOM = 40, 16, 14, 44
local TOGGLE_W, TOGGLE_H, ROW_TEXT_GAP = 32, 16, 10
local NAME_ROW_GAP, NAME_W, NAME_H, NAME_MAX, NAME_GAP = 10, 220, 22, 40, 12
local BUTTON_GAP = 4
local UNKNOWN = "?"
local MERGE_W, MERGE_H = 640, 520
local BODY_Y, INTO_DROP, INTO_H, DROPDOWN_W = 200, 18, 54, 260
local SPEC_COLUMNS, SPEC_W, SPECS_GAP = 3, 200, 8
local SELECT_W, SELECT_H = 96, 20
local MERGE_FOOT = 60

local TEXT_EXPORT_TITLE, TEXT_IMPORT_TITLE = ns.L("Export Profile"), ns.L("Import")
local TEXT_PROFILE = ns.L("Profile: %s. %s.")
local TEXT_EXPORTED = ns.L("%d characters. Click the text, then Ctrl+A and Ctrl+C.")
local TEXT_PACK_WHAT = ns.L("Profile: %s. Its reminders and settings as a pack, the kind naowh.gg releases take.")
local TEXT_AS_PACK, TEXT_AS_PROFILE = ns.L("Make It a Pack"), ns.L("Make It a Profile")
local TEXT_PACK_TIP = ns.L("A pack is what naowh.gg hands out. A profile string also carries your theme and font.")
local TEXT_CLOSE, TEXT_IMPORT, TEXT_CANCEL = ns.L("Close"), ns.L("Import"), ns.L("Cancel")
local TEXT_PASTE = ns.L("Paste a profile string above.")
local TEXT_SHARED_BY = ns.L("%s, shared by %s on %s. Untick what you don't want.")
local TEXT_A_PROFILE, TEXT_SOMEONE = ns.L("A profile"), ns.L("someone")

local TEXT_NEW_NAME = ns.L("New profile's name")
local TEXT_IMPORTED = ns.L("Imported as %s and switched to it. Reload so every reminder picks it up?")

local TEXT_MERGE_TITLE, TEXT_MERGE = ns.L("Merge a Profile Into Yours"), ns.L("Merge")
local TEXT_INTO = ns.L("Merge it into")
local TEXT_WHICH_SPECS, TEXT_NO_SPECS = ns.L("Take which specs"), ns.L("Their string names no specs")
local TEXT_SELECT_ALL, TEXT_DESELECT_ALL = ns.L("Select All"), ns.L("Deselect All")
local TEXT_TAKE_SETTINGS = ns.L("Also take their display, sound and behaviour settings")
local TEXT_TAKE_EXTRAS = ns.L("Also take their raid reminders and callout lines")
local TEXT_EXTRAS_TIP = ns.L("Neither records a spec, so a spec handover leaves them alone. Tick this only when you "
    .. "want theirs in place of yours.")
local TEXT_NO_REMINDERS = ns.L("That string carries no reminders to merge.")
local TEXT_MERGED = ns.L("merged into |cff0091ed%s|r: %d spec sections and %d reminders. Specs you did not tick are "
    .. "exactly as they were.")
local TEXT_FAILED = "|cffff6060%s|r"

local export, import, merge

local function ClearFocus(self) self:ClearFocus() end
local function HighlightText(self) self:HighlightText() end

local function MultilineBox(panel, topOffset, height)
    local scroll = UI.SlimScroll(panel)
    scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, topOffset)
    scroll:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -BOX_RIGHT, topOffset)
    scroll:SetHeight(height)
    ns.Solid(scroll, "BACKGROUND", ns.THEME.bg, 1):SetAllPoints()
    ns.Border(scroll)
    local box = CreateFrame("EditBox", nil, scroll)
    box:SetMultiLine(true)
    box:SetAutoFocus(false)
    box:SetFontObject("GameFontHighlightSmall")
    box:SetWidth(1)
    box:SetHeight(height)
    box:SetScript("OnEscapePressed", ClearFocus)
    scroll:SetScrollChild(box)
    scroll:SetScript("OnSizeChanged", function(_, w) box:SetWidth(w) end)
    scroll:EnableMouse(true)
    scroll:SetScript("OnMouseDown", function() box:SetFocus() end)
    return box
end

local function Title(panel, text)
    local title = ns.Font(panel, TITLE_SIZE, "OUTLINE")
    title:SetPoint("TOP", 0, -PAD)
    title:SetText(text)
end

local function PaintExport()
    local text, why
    if export.asPack then text, why = ns.ExportPack() else text, why = ns.ExportProfile(export.wanted) end
    local name = ns.ActiveProfileName() or UNKNOWN
    export.what:SetText(export.asPack and TEXT_PACK_WHAT:format(name) or TEXT_PROFILE:format(name, export.labels))
    ns.SetButtonText(export.kind, export.asPack and TEXT_AS_PROFILE or TEXT_AS_PACK)
    export.text = text or ""
    export.box:SetText(export.text)
    export.status:SetText(text and TEXT_EXPORTED:format(#text) or why or "")
end

local function BuildExport()
    local dimmer, panel = ns.MakeModal(EXPORT_W, EXPORT_H, "profileExport")
    Title(panel, TEXT_EXPORT_TITLE)
    local what = UI.KeepFont(panel, "what", SMALL_SIZE, nil, ns.THEME.muted)
    what:SetPoint("TOPLEFT", PAD, -WHAT_Y)
    what:SetPoint("RIGHT", -PAD, 0)
    what:SetJustifyH("LEFT")
    local box = MultilineBox(panel, -BOX_Y, BOX_H)
    box:SetScript("OnEditFocusGained", HighlightText)
    box:SetScript("OnTextChanged", function(self, user) if user then self:SetText(export.text or "") end end)
    local status = UI.KeepFont(panel, "status", SMALL_SIZE, nil, ns.THEME.fg)
    status:SetPoint("TOPLEFT", PAD, -(BOX_Y + BOX_H + STATUS_GAP))
    status:SetPoint("RIGHT", -PAD, 0)
    status:SetJustifyH("LEFT")
    local close = ns.Button(panel, TEXT_CLOSE, BUTTON_W, BUTTON_H, function() dimmer:Hide() end)
    close:SetPoint("BOTTOMLEFT", panel, "BOTTOM", BUTTON_GAP, PAD)
    local kind = ns.Button(panel, TEXT_AS_PACK, BUTTON_W, BUTTON_H, function()
        export.asPack = not export.asPack
        PaintExport()
    end)
    kind:SetPoint("BOTTOMRIGHT", panel, "BOTTOM", -BUTTON_GAP, PAD)
    ns.Tooltip(kind, TEXT_AS_PACK, TEXT_PACK_TIP)
    return { dimmer = dimmer, box = box, what = what, status = status, kind = kind }
end

local function PartLabels(wanted)
    local labels = {}
    for _, part in ipairs(Profiles.PARTS) do
        if not wanted or wanted[part.key] then labels[#labels + 1] = part.label end
    end
    return table.concat(labels, ", ")
end

function ns.ShowProfileExport(wanted)
    if not export then export = BuildExport() end
    export.wanted, export.labels, export.asPack = wanted, PartLabels(wanted), false
    PaintExport()
    export.dimmer:Show()
end


local function PartRow(i)
    local row = CreateFrame("Frame", nil, import.panel)
    row:SetHeight(ROW_H)
    row.toggle = UI.BuildToggleControl(row, nil, function() return import.wanted[row.key] end,
        function(on) import.wanted[row.key] = on == true end, TOGGLE_W, TOGGLE_H)
    row.toggle:SetPoint("LEFT", 0, 0)
    row.label = UI.KeepFont(row, "label", TEXT_SIZE, nil, ns.THEME.fg)
    row.label:SetPoint("LEFT", row.toggle, "RIGHT", ROW_TEXT_GAP, 0)
    row.help = UI.KeepFont(row, "help", SMALL_SIZE, nil, ns.THEME.muted)
    row.help:SetPoint("LEFT", row.label, "RIGHT", ROW_TEXT_GAP, 0)
    import.rows[i] = row
    return row
end

local function PlacePart(i, part, y)
    local row = import.rows[i] or PartRow(i)
    row.key = part.key
    if import.wanted[part.key] == nil then import.wanted[part.key] = not part.off end
    row.label:SetText(part.label)
    row.help:SetText(part.detail and (part.help .. " (" .. part.detail .. ")") or part.help)
    row.toggle._refreshValue()
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", PAD, y)
    row:SetPoint("RIGHT", -PAD, 0)
    row:Show()
end

local function ShowPayload(payload)
    import.preview:SetText(TEXT_SHARED_BY:format(tostring(payload.name or TEXT_A_PROFILE),
        tostring(payload.author or TEXT_SOMEONE), tostring(payload.made or UNKNOWN)))
    local y = math.min(-(PASTE_Y + PASTE_H + PREVIEW_MIN_ROOM),
        -(PASTE_Y + PASTE_H + PREVIEW_TOP_GAP + import.preview:GetStringHeight() + PREVIEW_GAP))
    local list = ns.ProfileStringParts(payload)
    for i, part in ipairs(list) do
        PlacePart(i, part, y)
        y = y - ROW_H
    end
    import.nameRow:ClearAllPoints()
    import.nameRow:SetPoint("TOPLEFT", PAD, y - NAME_ROW_GAP)
    import.nameRow:SetPoint("RIGHT", -PAD, 0)
    import.nameBox:SetText(Profiles.FreeName(payload.name))
end

local function PaintImport()
    local text = import.box:GetText()
    for _, row in ipairs(import.rows) do row:Hide() end
    local payload, err = ns.DecodeProfile(text)
    import.payload = payload
    import.nameRow:SetShown(payload ~= nil)
    import.go:SetShown(payload ~= nil)
    if not payload then
        import.preview:SetText(err or TEXT_PASTE)
        return
    end
    ShowPayload(payload)
end

local function Go()
    local payload = import.payload
    if not payload then return end
    local name = ns.ImportProfile(payload, import.wanted, import.nameBox:GetText())
    import.dimmer:Hide()
    if UI.RefreshPage then UI:RefreshPage(true) end
    ns.ConfirmReload(TEXT_IMPORTED:format(name))

end

local function NameRow(panel)
    local nameRow = CreateFrame("Frame", nil, panel)
    nameRow:SetHeight(ROW_H)
    local nameLabel = UI.KeepFont(nameRow, "label", TEXT_SIZE, nil, ns.THEME.fg)
    nameLabel:SetPoint("LEFT", 0, 0)
    nameLabel:SetText(TEXT_NEW_NAME)
    local nameBox = ns.NewEditBox(nameRow)
    nameBox:SetSize(NAME_W, NAME_H)
    nameBox:SetMaxLetters(NAME_MAX)
    nameBox:SetPoint("LEFT", nameLabel, "RIGHT", NAME_GAP, 0)
    nameBox:SetScript("OnEnterPressed", ClearFocus)
    nameBox:SetScript("OnEscapePressed", ClearFocus)
    return nameRow, nameBox
end

local function BuildImport()
    local dimmer, panel = ns.MakeModal(IMPORT_W, IMPORT_H, "profileImport")
    Title(panel, TEXT_IMPORT_TITLE)
    local box = MultilineBox(panel, -PASTE_Y, PASTE_H)
    local preview = UI.KeepFont(panel, "preview", TEXT_SIZE, nil, ns.THEME.fg)
    preview:SetPoint("TOPLEFT", PAD, -(PASTE_Y + PASTE_H + PREVIEW_TOP_GAP))
    preview:SetPoint("RIGHT", -PAD, 0)
    preview:SetJustifyH("LEFT")
    local nameRow, nameBox = NameRow(panel)
    local go = ns.AccentBorder(ns.Button(panel, TEXT_IMPORT, BUTTON_W, BUTTON_H, Go))
    go:SetPoint("BOTTOMRIGHT", panel, "BOTTOM", -BUTTON_GAP, PAD)
    local cancel = ns.Button(panel, TEXT_CANCEL, BUTTON_W, BUTTON_H, function() dimmer:Hide() end)
    cancel:SetPoint("BOTTOMLEFT", panel, "BOTTOM", BUTTON_GAP, PAD)
    box:SetScript("OnTextChanged", function(_, user) if user then PaintImport() end end)
    return { dimmer = dimmer, panel = panel, box = box, preview = preview, nameRow = nameRow,
        nameBox = nameBox, go = go, rows = {}, wanted = {} }
end

function ns.ShowProfileImport(text)
    if not import then import = BuildImport() end
    import.box:SetText(text or "")
    wipe(import.wanted)
    PaintImport()
    import.dimmer:Show()
    import.box:SetFocus()
end

local function ToggleRow(parent, get, set)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(ROW_H)
    row.toggle = UI.BuildToggleControl(row, nil, get, set, TOGGLE_W, TOGGLE_H)
    row.toggle:SetPoint("LEFT", 0, 0)
    row.label = UI.KeepFont(row, "label", TEXT_SIZE, nil, ns.THEME.fg)
    row.label:SetPoint("LEFT", row.toggle, "RIGHT", ROW_TEXT_GAP, 0)
    return row
end

local function SpecRow(i)
    local row = ToggleRow(merge.panel, function() return merge.specs[merge.specKeys[i]] == true end,
        function(on) merge.specs[merge.specKeys[i]] = on or nil end)
    row:SetWidth(SPEC_W)
    merge.specRows[i] = row
    return row
end

local function SpecLabel(spec)
    local _, name, _, _, _, _, className = GetSpecializationInfoByID(tonumber(spec))
    if not name then return spec end
    return className and name .. " " .. className or name
end

local function SetAllSpecs(on)
    for i, row in ipairs(merge.specRows) do
        if row:IsShown() then
            merge.specs[merge.specKeys[i]] = on or nil
            row.toggle._refreshValue()
        end
    end
end

local function Place(frame, y)
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", PAD, y)
    frame:Show()
end

local function PaintMerge()
    local text = merge.box:GetText()
    local payload, err = ns.DecodeProfile(text)
    local src = payload and Profiles.Reminders(payload)
    if payload and not src then err = TEXT_NO_REMINDERS end
    merge.payload = src and payload
    for _, row in ipairs(merge.specRows) do row:Hide() end
    for _, f in ipairs(merge.body) do f:Hide() end
    merge.go:SetShown(src ~= nil)
    if not src then
        merge.preview:SetText(err or TEXT_PASTE)
        merge.panel:SetHeight(MERGE_H)
        return
    end
    merge.preview:SetText(TEXT_SHARED_BY:format(tostring(payload.name or TEXT_A_PROFILE),
        tostring(payload.author or TEXT_SOMEONE), tostring(payload.made or UNKNOWN)))

    if not ns.ProfileExists(merge.target) then merge.target = ns.ActiveProfileName() end
    local names, values = ns.ListProfiles(), {}
    for _, name in ipairs(names) do values[name] = name end
    merge.into._values, merge.into._order = values, names
    merge.into._refreshLabel()
    local y = -BODY_Y
    Place(merge.intoLabel, y)
    Place(merge.into, y - INTO_DROP)
    y = y - INTO_H

    local specs = Profiles.Specs(src)
    if merge.seeded ~= text then
        wipe(merge.specs)
        for _, spec in ipairs(specs) do merge.specs[spec] = true end
        merge.seeded = text
    end
    Place(merge.specsLabel, y)
    merge.specsLabel:SetText(#specs > 0 and TEXT_WHICH_SPECS or TEXT_NO_SPECS)
    merge.deselectAll:ClearAllPoints()
    merge.deselectAll:SetPoint("TOPRIGHT", -PAD, y + 2)
    merge.deselectAll:SetShown(#specs > 0)
    merge.selectAll:SetShown(#specs > 0)
    y = y - ROW_H
    for i, spec in ipairs(specs) do
        merge.specKeys[i] = spec
        local row = merge.specRows[i] or SpecRow(i)
        row.label:SetText(SpecLabel(spec))
        row.toggle._refreshValue()
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", PAD + (i - 1) % SPEC_COLUMNS * SPEC_W, y - math.floor((i - 1) / SPEC_COLUMNS) * ROW_H)
        row:Show()
    end
    y = y - math.max(1, math.ceil(#specs / SPEC_COLUMNS)) * ROW_H - SPECS_GAP
    Place(merge.settingsRow, y)
    merge.settingsRow:SetPoint("RIGHT", -PAD, 0)
    Place(merge.extrasRow, y - ROW_H)
    merge.extrasRow:SetPoint("RIGHT", -PAD, 0)
    merge.panel:SetHeight(math.max(MERGE_H, -(y - ROW_H * 2) + MERGE_FOOT))
end

local function Merge()
    local specs, entries = ns.MergeProfile(merge.payload, merge.target,
        { specs = merge.specs, settings = merge.settings, extras = merge.extras })
    if not specs then return merge.preview:SetText(TEXT_FAILED:format(entries)) end
    ns.Print(TEXT_MERGED:format(merge.target, specs, entries))
    merge.dimmer:Hide()
    if UI.RefreshPage then UI:RefreshPage(true) end
end

local function BuildMerge()
    local dimmer, panel = ns.MakeModal(MERGE_W, MERGE_H, "profileMerge")
    merge = { dimmer = dimmer, panel = panel, specs = {}, specRows = {}, specKeys = {} }
    Title(panel, TEXT_MERGE_TITLE)
    merge.box = MultilineBox(panel, -PASTE_Y, PASTE_H)
    merge.box:SetScript("OnTextChanged", function(_, user) if user then PaintMerge() end end)
    merge.preview = UI.KeepFont(panel, "preview", TEXT_SIZE, nil, ns.THEME.fg)
    merge.preview:SetPoint("TOPLEFT", PAD, -(PASTE_Y + PASTE_H + PREVIEW_TOP_GAP))
    merge.preview:SetPoint("RIGHT", -PAD, 0)
    merge.preview:SetJustifyH("LEFT")

    merge.intoLabel = UI.KeepFont(panel, "intoLabel", TEXT_SIZE, nil, ns.THEME.muted)
    merge.intoLabel:SetText(TEXT_INTO)
    merge.into = UI.BuildDropdownControl(panel, DROPDOWN_W, panel:GetFrameLevel() + 10, {}, {},
        function() return merge.target end, function(v) merge.target = v end)
    merge.specsLabel = UI.KeepFont(panel, "specsLabel", TEXT_SIZE, nil, ns.THEME.muted)
    merge.deselectAll = ns.Button(panel, TEXT_DESELECT_ALL, SELECT_W, SELECT_H, function() SetAllSpecs(false) end)
    merge.selectAll = ns.Button(panel, TEXT_SELECT_ALL, SELECT_W, SELECT_H, function() SetAllSpecs(true) end)
    merge.selectAll:SetPoint("TOPRIGHT", merge.deselectAll, "TOPLEFT", -BUTTON_GAP, 0)
    merge.settingsRow = ToggleRow(panel, function() return merge.settings end, function(on) merge.settings = on end)
    merge.settingsRow.label:SetText(TEXT_TAKE_SETTINGS)
    merge.extrasRow = ToggleRow(panel, function() return merge.extras end, function(on) merge.extras = on end)
    merge.extrasRow.label:SetText(TEXT_TAKE_EXTRAS)
    ns.Tooltip(merge.extrasRow, TEXT_TAKE_EXTRAS, TEXT_EXTRAS_TIP)
    merge.body = { merge.intoLabel, merge.into, merge.specsLabel, merge.deselectAll, merge.selectAll,
        merge.settingsRow, merge.extrasRow }

    merge.go = ns.AccentBorder(ns.Button(panel, TEXT_MERGE, BUTTON_W, BUTTON_H, Merge))
    merge.go:SetPoint("BOTTOMRIGHT", panel, "BOTTOM", -BUTTON_GAP, PAD)
    ns.Button(panel, TEXT_CANCEL, BUTTON_W, BUTTON_H, function() dimmer:Hide() end)
        :SetPoint("BOTTOMLEFT", panel, "BOTTOM", BUTTON_GAP, PAD)
end

function ns.ShowProfileMerge(text)
    if not merge then BuildMerge() end
    merge.box:SetText(text or "")
    merge.settings, merge.extras, merge.seeded = false, false, nil
    PaintMerge()
    merge.dimmer:Show()
    merge.box:SetFocus()
end
