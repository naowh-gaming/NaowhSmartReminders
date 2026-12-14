-- SettingsPage.lua: the options window's Settings page: minimap icon, scale, font and colors.
local ns = _G.NaowhSmartReminders
local UI = ns.UI

local DEFAULT_SCALE = 100
local SCALE_VALUES = { [200] = "200%", [190] = "190%", [180] = "180%", [170] = "170%",
    [160] = "160%", [150] = "150%", [140] = "140%", [130] = "130%",
    [120] = "120%", [110] = "110%", [100] = "100%  (default)", [90] = "90%",
    [80] = "80%", [70] = "70%", [60] = "60%", [50] = "50%" }
local SCALE_ORDER = { 200, 190, 180, 170, 160, 150, 140, 130, 120, 110, 100, 90, 80, 70, 60, 50 }
local CUSTOM = "custom"
local DEFAULT_START = "default"
local MINIMAP_NAME = "NaowhSmartReminders"
local SWATCHES = { { "bg", "Background", "panel", "Panels" }, { "line", ns.L("Borders & Lines"), "fg", "Text" },
    { "muted", ns.L("Secondary Text"), "accent", "Accent" } }
local TEXT_NAOWH_DEFAULT = ns.L("Naowh (default)")
local TEXT_BLIZZARD_DEFAULT = ns.L("Blizzard Default")
local TEXT_CUSTOM = ns.L("Custom")
local TEXT_CHOOSE = ns.L("Choose a theme...")
local TEXT_REPLACE = ns.L("Replace your custom colors with %s?")
local TEXT_COLORS_RELOAD = ns.L("Reload UI to apply your color changes.")
local TEXT_FADE_TIP = "The color and its opacity. Lower the opacity to see through the addon's windows."

local colorsPending = false

local function Empty() return { type = "label", text = "" } end


local function ShowIcon(name, shown)
    local icon = LibStub("LibDBIcon-1.0")
    if shown then icon:Show(name) else icon:Hide(name) end
end

local function MinimapShown()
    local mm = ns.AccountSettings().minimap
    return not (type(mm) == "table" and mm.hide)
end

local function SetMinimapShown(v)
    ns.AccountSettings().minimap.hide = not v
    ShowIcon(MINIMAP_NAME, v)
end

local function MinimapSection(W, parent, y)
    local _, h = W:SectionHeader(parent, "MINIMAP", y); y = y - h
    _, h = W:DualRow(parent, y,
        { type = "toggle", text = "Minimap Button",
          tooltip = "The Naowh Smart Reminders button on the minimap. The addon compartment entry "
          .. "and /nsr open this window either way.",
          getValue = MinimapShown,
          setValue = SetMinimapShown },
        Empty())
    return y - h
end

local function WindowSection(W, parent, y)
    local _, h = W:SectionHeader(parent, "OPTIONS WINDOW", y); y = y - h
    _, h = W:DualRow(parent, y,
        { type = "dropdown", text = "Window Scale", values = SCALE_VALUES, order = SCALE_ORDER,
          tooltip = "Size of this options window and the editors it opens, as a percentage. "
          .. "This window never grows past your screen, so above that size a higher setting "
          .. "only enlarges the editors.|n|nSaved for this computer instead of in the profile, so switching "
          .. "profile leaves it alone.",
          getValue = function() return tonumber(ns.AccountSettings().windowScale) or DEFAULT_SCALE end,
          setValue = function(v) ns.SetWindowScale(v) end },
        Empty()
    )
    return y - h
end

local function AddonFontChoices()
    local uiFonts, uiFontOrder = UI.FontChoices(ns.AccountSettings().uiFont)
    uiFonts[""] = TEXT_NAOWH_DEFAULT
    uiFonts[ns.BLIZZARD_FONT] = TEXT_BLIZZARD_DEFAULT
    table.insert(uiFontOrder, 2, ns.BLIZZARD_FONT)
    return uiFonts, uiFontOrder
end

local function FontSection(W, parent, y)
    local _, h = W:SectionHeader(parent, "FONT", y); y = y - h
    local uiFonts, uiFontOrder = AddonFontChoices()
    _, h = W:DualRow(parent, y,
        { type = "dropdown", text = "Addon Font", values = uiFonts, order = uiFontOrder,
          tooltip = "The font for this addon's windows and HUD. Font settings on a feature "
          .. "use it unless they pick their own. Saved for this computer.|n|nTakes effect "
          .. "after a /reload.",
          getValue = function() return ns.AccountSettings().uiFont or "" end,
          setValue = function(v)
              ns.AccountSettings().uiFont = v ~= "" and v or nil
          end },
        Empty()
    )
    return y - h
end

local function ThemeChoices()
    local themes, themeOrder = { [""] = TEXT_NAOWH_DEFAULT }, { "" }
    for _, key in ipairs(ns.THEME_PRESET_ORDER) do
        themes[key] = ns.THEME_PRESETS[key].name
        themeOrder[#themeOrder + 1] = key
    end
    themes.custom = TEXT_CUSTOM
    themeOrder[#themeOrder + 1] = CUSTOM
    return themes, themeOrder
end

local function StartChoices()
    local starts, startOrder = { [""] = TEXT_CHOOSE, default = TEXT_NAOWH_DEFAULT }, { "", DEFAULT_START }
    for _, key in ipairs(ns.THEME_PRESET_ORDER) do
        starts[key] = ns.THEME_PRESETS[key].name
        startOrder[#startOrder + 1] = key
    end
    return starts, startOrder
end

local function ColorsChanged()
    colorsPending = true
    ns.MarkReloadRequired(TEXT_COLORS_RELOAD)
    UI:RefreshPage(true)
end

local function MarkColorsPending()
    if colorsPending then return end
    ColorsChanged()
end

local function Swatch(key, text)
    local fades = ns.THEME_FADES[key] or false
    return { type = "colorpicker", text = text, hasAlpha = fades,
        tooltip = fades and TEXT_FADE_TIP or nil,
        getValue = function() return ns.ThemeSwatchColor(key) end,
        setValue = function(r, g, b, a)
            local account = ns.AccountSettings()
            if type(account.themeColors) ~= "table" then account.themeColors = {} end
            account.themeColors[key] = { r = r, g = g, b = b, a = fades and a < 1 and a or nil }
            MarkColorsPending()
        end }
end

local function StartFrom(starts, v)
    if v == "" then return end
    ns.Confirm(TEXT_REPLACE:format(starts[v]), function()
        ns.CopyThemeToCustom(v ~= DEFAULT_START and v or "")
        ColorsChanged()
    end)
end

local function CustomRows(W, parent, y)
    local starts, startOrder = StartChoices()
    local _, h = W:DualRow(parent, y,
        { type = "dropdown", text = "Start From", values = starts, order = startOrder,
          tooltip = "Replace your custom colors with the colors of a theme, then adjust "
          .. "them below. Picking Naowh (default) is a reset.",
          getValue = function() return "" end,
          setValue = function(v) StartFrom(starts, v) end },
        Empty()
    ); y = y - h
    for _, pair in ipairs(SWATCHES) do
        _, h = W:DualRow(parent, y, Swatch(pair[1], pair[2]), Swatch(pair[3], pair[4])); y = y - h
    end
    return y
end

local function ThemeRow(themes, themeOrder)
    return { type = "dropdown", text = "Theme", values = themes, order = themeOrder,
        tooltip = "Theme presets for the addon's windows and HUD frames, plus a Custom "
        .. "option for your own colors. If text gets hard to read, pick Naowh (default). "
        .. "Saved for this computer.|n|nTakes effect after a /reload.",
        getValue = ns.ThemePresetKey,
        palette = function()
            local colors = ns.ThemePalette(ns.ThemePresetKey())
            return { colors[1], colors[math.floor(#colors / 2) + 1], colors[#colors] }
        end,
        setValue = function(v)
            ns.SetThemePreset(v)
            ColorsChanged()
        end }
end

local function ColorsSection(W, parent, y)
    local _, h = W:SectionHeader(parent, "COLORS", y); y = y - h
    _, h = W:DualRow(parent, y, ThemeRow(ThemeChoices()), Empty()); y = y - h
    if ns.ThemePresetKey() == CUSTOM then y = CustomRows(W, parent, y) end
    if colorsPending then
        _, h = W:Note(parent, TEXT_COLORS_RELOAD, y); y = y - h
    end
    return y
end

local function Sections(W, parent, y)
    y = MinimapSection(W, parent, y)
    y = WindowSection(W, parent, y)
    y = FontSection(W, parent, y)
    return ColorsSection(W, parent, y)
end

function ns.BuildSettingsPage(parent, y)
    local W = UI.Widgets
    y = Sections(W, parent, y)
    local _, h = W:ReloadButton(parent, y)
    return y - h
end

local Terms = {}
Terms.__index = Terms

function Terms:SectionHeader(_, text)
    self.section = text
    return nil, 0
end

Terms.FoldHeader = Terms.SectionHeader
Terms.GroupHeader = Terms.SectionHeader

function Terms:SwitchFold(_, text, _, cfg)
    self.section = text
    self:Take({ text = text, tooltip = cfg.tooltip })
    return nil, 0
end

function Terms:EndFold()
    return nil, 0
end

function Terms:Take(row)
    if row.text == "" or row.type == "label" then return end
    self.add(row.text, row.tooltip, self.section)

end

function Terms:DualRow(_, _, left, right)
    self:Take(left)
    if right then self:Take(right) end
    return nil, 0
end

function Terms:Note()
    return nil, 0
end

function ns.SettingsSearchTerms(add)
    Sections(setmetatable({ add = add }, Terms), nil, 0)
end
