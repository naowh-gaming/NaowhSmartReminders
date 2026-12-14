-- ProfileDialogs.lua: the Export and Import dialogs of the Profiles page.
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

local TEXT_EXPORT_TITLE, TEXT_IMPORT_TITLE = ns.L("Export Profile"), ns.L("Import")
local TEXT_PROFILE = ns.L("Profile: %s. %s.")
local TEXT_EXPORTED = ns.L("%d characters. Click the text, then Ctrl+A and Ctrl+C.")
local TEXT_CLOSE, TEXT_IMPORT, TEXT_CANCEL = ns.L("Close"), ns.L("Import"), ns.L("Cancel")
local TEXT_PASTE = ns.L("Paste a profile string above.")
local TEXT_SHARED_BY = ns.L("%s, shared by %s on %s. Untick what you don't want.")
local TEXT_A_PROFILE, TEXT_SOMEONE = ns.L("A profile"), ns.L("someone")

local TEXT_NEW_NAME = ns.L("New profile's name")
local TEXT_IMPORTED = ns.L("Imported as %s and switched to it. Reload so every reminder picks it up?")

local export, import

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
    close:SetPoint("BOTTOM", 0, PAD)
    return { dimmer = dimmer, box = box, what = what, status = status }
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
    export.what:SetText(TEXT_PROFILE:format(ns.ActiveProfileName() or UNKNOWN, PartLabels(wanted)))
    local text, why = ns.ExportProfile(wanted)
    if text then
        export.text = text
        export.box:SetText(export.text)
        export.status:SetText(TEXT_EXPORTED:format(#text))
    else
        export.text = ""
        export.box:SetText("")
        export.status:SetText(why or "")
    end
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
