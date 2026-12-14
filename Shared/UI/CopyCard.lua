-- CopyCard.lua: the copy card for one line, such as a link (ns.ShowCopyLine).
local ns = _G.NaowhSmartReminders

local T = ns.THEME

local CARD_W = 500
local ACCENT_H = 2
local PAD = 18
local ICON_SIZE, ICON_Y = 40, -20
local ICON_CROP = ns.Shared.Style.ICON_CROP
local DEFAULT_ICON = "Interface\\Icons\\INV_Misc_Book_09"
local TEXT_X = 70
local KICKER_SIZE, KICKER_Y = 10, -20
local NAME_SIZE, NAME_Y, NAME_RIGHT = 16, -38, -44
local CLOSE_SIZE, CLOSE_INSET = 24, 10
local BOX_W, BOX_H, BOX_INSET = 464, 36, 10
local HINT_SIZE, HINT_BELOW = 12, 49
local LINE_CARD_H, LINE_BOX_Y = 150, -76
local TEXT_IN_COMBAT = ns.L("Copy cards are available outside combat.")
local TEXT_HINT = ns.L("Text selected. Press Ctrl+C to copy.")
local TEXT_LINE_KICKER = "NAOWH  /  COPY"

local function NewAccent(p)
    return ns.Solid(p, "OVERLAY", T.accent, 1)
end

local function NewIcon(p)
    return p:CreateTexture(nil, "ARTWORK")
end

local function NewBox(p)
    local edit = ns.NewEditBox(p, { inset = BOX_INSET, border = T.line, hover = false, sunken = false })
    edit:SetMultiLine(false)
    return edit
end

local function CardHead(panel, texture, kickerText, title)
    local UI = ns.UI
    local accent = UI.Keep(panel, "accent", NewAccent)
    accent:SetPoint("TOPLEFT"); accent:SetPoint("TOPRIGHT"); accent:SetHeight(ACCENT_H)
    local icon = UI.Keep(panel, "icon", NewIcon)
    icon:SetSize(ICON_SIZE, ICON_SIZE); icon:SetPoint("TOPLEFT", PAD, ICON_Y)
    icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
    icon:SetTexture(texture or DEFAULT_ICON)
    local kicker = UI.KeepFont(panel, "kicker", KICKER_SIZE, "OUTLINE", T.accent)
    kicker:SetPoint("TOPLEFT", TEXT_X, KICKER_Y); kicker:SetText(ns.L(kickerText))
    local name = UI.KeepFont(panel, "name", NAME_SIZE, "OUTLINE")
    name:SetPoint("TOPLEFT", TEXT_X, NAME_Y); name:SetPoint("RIGHT", NAME_RIGHT, 0)
    name:SetJustifyH("LEFT"); name:SetWordWrap(false); name:SetText(title)
end

local function Card(key, height, texture, kickerText, title, boxY)
    local UI = ns.UI
    local dimmer, panel = ns.MakeModal(CARD_W, height, key)
    CardHead(panel, texture, kickerText, title)
    UI.KeepButton(panel, "close", "X", CLOSE_SIZE, CLOSE_SIZE, function() dimmer:Hide() end)
        :SetPoint("TOPRIGHT", -CLOSE_INSET, -CLOSE_INSET)
    local box = UI.Keep(panel, "value", NewBox)
    box:SetPoint("TOPLEFT", PAD, boxY); box:SetSize(BOX_W, BOX_H)
    box:SetScript("OnEscapePressed", function() box:ClearFocus(); dimmer:Hide() end)
    local hint = UI.KeepFont(panel, "hint", HINT_SIZE, nil, T.muted)
    hint:SetPoint("TOPLEFT", PAD, boxY - HINT_BELOW); hint:SetText(TEXT_HINT)
    return dimmer, panel, box
end

function ns.ShowCopyLine(title, text, texture)
    if InCombatLockdown() then ns.Print(TEXT_IN_COMBAT); return end
    local dimmer, _, box = Card("copyLine", LINE_CARD_H, texture, TEXT_LINE_KICKER, title, LINE_BOX_Y)
    box:SetText(text)
    dimmer.onClose = function() box:ClearFocus() end
    dimmer:Show()
    box:SetFocus(); box:HighlightText()
end
