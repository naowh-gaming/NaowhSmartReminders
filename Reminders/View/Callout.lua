-- Callout.lua: the reminder's icon and text on screen, and their mover in the HUD Editor.
local ns = _G.NaowhSmartReminders

local UI = ns.UI
local Parts = ns.Shared.Parts
local Settings = ns.Shared.Settings
local S = ns.Reminders.Settings

local PAGE = "Smart Reminders/Setup"
local CARD = PAGE .. ":display"
local LABEL = "Smart Reminders"
local DEFAULT_POS = { point = "CENTER", relPoint = "CENTER", x = 0, y = 160 }
local PREVIEW_ICON = "Interface\\Icons\\Spell_Holy_PowerWordShield"
local PREVIEW_TEXT = ns.L("Use Your Defensive")
local PREVIEW_LOOP = 8
local TEXT_GAP = 6
local TARGET_SIZE = 15
local TARGET_GAP = 2
local BAR_HEIGHT, BAR_GAP, BAR_MIN_WIDTH = 8, 4, 120
local ICON_GAP = 4
local EDIT_HEIGHT, EDIT_PANEL_GAP = 420, 8
local WHITE = { r = 1, g = 1, b = 1, a = 1 }
local GLOW_COLOR = { 1, 0.82, 0, 1 }
local VIEWERS = { "EssentialCooldownViewer", "UtilityCooldownViewer" }

local Callout = {}
ns.Reminders.Callout = Callout

local frame, editPanel, previewTimer, previewLinger
local unlocked = false
local shown = 0
local glows = {}

local function Place()
    local pos = S.Get("pos") or DEFAULT_POS
    ns.Reminders.Stage.Place(frame, pos)
end

-- The target line sits one line further out than the callout text.
local TARGET_POINTS = {
    TOP = { "BOTTOM", "TOP", 0, TARGET_GAP },
    BOTTOM = { "TOP", "BOTTOM", 0, -TARGET_GAP },
    LEFT = { "TOPRIGHT", "BOTTOMRIGHT", 0, -TARGET_GAP },
    RIGHT = { "TOPLEFT", "BOTTOMLEFT", 0, -TARGET_GAP },
}

local TEXT_POINTS = {
    TOP = { "BOTTOM", "TOP", 0, TEXT_GAP },
    BOTTOM = { "TOP", "BOTTOM", 0, -TEXT_GAP },
    LEFT = { "RIGHT", "LEFT", -TEXT_GAP, 0 },
    RIGHT = { "LEFT", "RIGHT", TEXT_GAP, 0 },
}

local function Restyle()
    if not frame then return end
    local size = S.Get("iconSize")
    frame:SetSize(size, size)
    frame.icon:SetSize(size, size)
    for _, icon in ipairs(frame.extra) do icon:SetSize(size, size) end
    local text = frame.text
    text:SetFont(UI.FontPath(S.Get("fontName")), S.Get("textSize"), "OUTLINE")
    local c = S.Get("defensiveTextColorOn") and S.Get("defensiveTextColor") or WHITE
    text:SetTextColor(c.r, c.g, c.b, c.a or 1)
    local side = S.Get("textSide")
    local p = TEXT_POINTS[side] or TEXT_POINTS.BOTTOM
    local below = p == TEXT_POINTS.BOTTOM and S.Get("hitBar")
    text:ClearAllPoints()
    text:SetPoint(p[1], frame, p[2], p[3], below and p[4] - BAR_GAP - BAR_HEIGHT or p[4])
    local target = frame.target
    target:SetFont(UI.FontPath(S.Get("fontName")), TARGET_SIZE, "OUTLINE")
    p = TARGET_POINTS[side] or TARGET_POINTS.BOTTOM
    target:ClearAllPoints()
    target:SetPoint(p[1], text, p[2], p[3], p[4])
    frame.bar:SetWidth(math.max(S.Get("iconSize") * 2, BAR_MIN_WIDTH))
    Place()
end

local function Build()
    if frame then return end
    frame = CreateFrame("Frame", nil, UIParent)
    frame:SetFrameStrata("HIGH")
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame.icon = Parts.ItemIcon(frame, S.Get("iconSize"))
    frame.icon:SetPoint("CENTER")
    frame.icon:Hide()
    frame.extra = {}
    frame.text = frame:CreateFontString(nil, "OVERLAY")
    frame.text:Hide()
    frame.target = frame:CreateFontString(nil, "OVERLAY")
    frame.target:Hide()
    frame.bar = Parts.TimerLine(frame, BAR_HEIGHT)
    frame.bar:SetPoint("TOP", frame, "BOTTOM", 0, -BAR_GAP)
    frame.bar:Hide()
    frame.mover = UI.AttachMover(frame, LABEL, function(pos) S.Set("pos", pos) end, CARD)
    UI.SetMoverSettings(frame.mover, function() Callout.Edit() end)
    Restyle()
end

local function StopBar()
    frame.bar:Stop()
    frame.bar:Hide()
end

-- Called Together members beyond the first sit to its right.
local function ShowExtra(textures)
    local size, last = S.Get("iconSize"), frame.icon
    for i = 2, #textures do
        local icon = frame.extra[i - 1]
        if not icon then
            icon = Parts.ItemIcon(frame, size)
            frame.extra[i - 1] = icon
        end
        icon:ClearAllPoints()
        icon:SetPoint("LEFT", last, "RIGHT", ICON_GAP, 0)
        icon.texture:SetTexture(textures[i])
        icon:SetShown(S.Get("showIcon"))
        last = icon
    end
    for i = math.max(#textures, 1), #frame.extra do frame.extra[i]:Hide() end
end

local function ManagerButton(sid)
    for _, name in ipairs(VIEWERS) do
        local viewer = _G[name]
        if viewer then
            for _, item in ipairs(viewer:GetItemFrames()) do
                local info = item:GetCooldownInfo()
                if info and (info.spellID == sid or info.overrideSpellID == sid) then return item end
            end
        end
    end
end

local function StopGlow()
    for _, w in ipairs(glows) do
        LibStub("LibCustomGlow-1.0").PixelGlow_Stop(w)
        w:Hide()
    end
end

-- The glow sits on an overlay of our own over the Cooldown Manager button; Blizzard's frame is only anchored to.
function Callout.Glow(spellIDs)
    local n = 0
    for _, sid in ipairs(spellIDs) do
        local button = ManagerButton(sid)
        if button then
            n = n + 1
            local w = glows[n]
            if not w then
                w = CreateFrame("Frame", nil, UIParent)
                w:SetFrameStrata("HIGH")
                glows[n] = w
            end
            w:ClearAllPoints()
            w:SetAllPoints(button)
            w:Show()
            LibStub("LibCustomGlow-1.0").PixelGlow_Start(w, GLOW_COLOR)
        end
    end
end

-- texture: one texture, or a list for a Called Together set. hitIn: seconds until the boss hit lands, when the
-- trigger knows it.
function Callout.Show(texture, text, hitIn, linger)
    Build()
    shown = shown + 1
    local token = shown
    local textures = type(texture) == "table" and texture or { texture }
    frame.icon.texture:SetTexture(textures[1])
    frame.icon:SetShown(S.Get("showIcon") and textures[1] ~= nil)
    ShowExtra(textures)
    frame.text:SetText(text or "")
    frame.text:SetShown(S.Get("showText") and text ~= nil)
    frame.target:Hide()
    StopGlow()
    if hitIn and hitIn > 0 and S.Get("hitBar") then
        frame.bar:Run(GetTime(), hitIn)
        frame.bar:Show()
        C_Timer.After(hitIn, function()
            if token == shown then StopBar() end
        end)
    else
        StopBar()
    end
    C_Timer.After(linger or S.Get("lingerSec"), function()
        if token == shown then Callout.Hide() end
    end)
end

function Callout.Hide()
    if not frame then return end
    shown = shown + 1
    frame.icon:Hide()
    for _, icon in ipairs(frame.extra) do icon:Hide() end
    frame.text:Hide()
    frame.target:Hide()
    StopBar()
    StopGlow()
end

-- The name and class are secret, so they go straight into the font string and the colour
-- without being read; only whether there is a name to show is plain.
function Callout.ShowTarget(unit)
    if not (frame and (frame.icon:IsShown() or frame.text:IsShown())) then return end
    if not UnitShouldDisplaySpellTargetName(unit) then return end
    local target = frame.target
    target:SetText(UnitSpellTargetName(unit))
    target:SetTextColor(1, 1, 1, 1)
    pcall(function() target:SetTextColor(C_ClassColor.GetClassColor(UnitSpellTargetClass(unit)):GetRGB()) end)
    target:Show()
end

local function Preview()
    Callout.Show(PREVIEW_ICON, PREVIEW_TEXT, S.Get("leadTime"), previewLinger)
    if S.Get("castTargetBoss") then
        frame.target:SetText(UnitName("player"))
        frame.target:SetTextColor(C_ClassColor.GetClassColor(UnitClassBase("player")):GetRGB())
        frame.target:Show()
    end
end

local function EditView(scroll)
    local holder = CreateFrame("Frame", nil, scroll)
    holder:SetHeight(1)
    return holder
end

local function Opaque()
    return 1
end

local function Span(f)
    local left, right, scale = f:GetLeft(), f:GetRight(), f:GetEffectiveScale()
    if left and right then return left * scale, right * scale end
end

local function PlaceEdit()
    editPanel:ClearAllPoints()
    local scale = editPanel:GetEffectiveScale()
    local anchorLeft, anchorRight = Span(frame)
    if not anchorLeft then
        editPanel:SetPoint("TOPLEFT", frame, "TOPRIGHT", EDIT_PANEL_GAP, 0)
        return
    end
    local left, right = anchorLeft, anchorRight
    local tag = UI.MoverTag(frame.mover)
    if tag then
        local tagLeft, tagRight = Span(tag)
        if tagLeft then left, right = math.min(left, tagLeft), math.max(right, tagRight) end
    end
    local gap, width = EDIT_PANEL_GAP * scale, editPanel:GetWidth() * scale
    local screen = UIParent:GetRight() * UIParent:GetEffectiveScale()
    if right + gap + width <= screen or left - gap - width < 0 then
        editPanel:SetPoint("TOPLEFT", frame, "TOPRIGHT", (right - anchorRight + gap) / scale, 0)
    else
        editPanel:SetPoint("TOPRIGHT", frame, "TOPLEFT", (left - anchorLeft - gap) / scale, 0)
    end
end

function Callout.Edit()
    if not editPanel then
        editPanel = Parts.SidePanel({}, EditView, Opaque)
        editPanel:SetFrameStrata("FULLSCREEN_DIALOG")
        editPanel.title:SetText(ns.L(LABEL))
        editPanel:Hide()
    end
    if editPanel:IsShown() then return editPanel:Hide() end
    local holder = editPanel.view
    local only = { all = {}, cards = { [CARD] = true } }
    holder:SetHeight(Settings.Render(holder, PAGE, function(h) holder:SetHeight(h + UI.CONTENT_PAD) end, only))
    editPanel:SetHeight(EDIT_HEIGHT)
    PlaceEdit()
    editPanel:Show()
end

local function Unlock(staged)
    if unlocked then return end
    Build()
    unlocked, previewLinger = true, staged and PREVIEW_LOOP or nil
    frame.mover:SetShown(not staged)
    Preview()
    previewTimer = C_Timer.NewTicker(PREVIEW_LOOP, Preview)
end

local function Lock()
    if not unlocked then return end
    unlocked = false
    previewTimer:Cancel()
    frame.mover:Hide()
    if editPanel then editPanel:Hide() end
    Callout.Hide()
end

local function On() return S.Get("enabled") and (S.Get("showIcon") or S.Get("showText")) end

local function Extent()
    if not (S.Get("showIcon") or S.Get("showText")) then return nil end
    local icon, size, side = S.Get("iconSize") / 2, S.Get("textSize"), S.Get("textSide")
    local bar = S.Get("hitBar") and BAR_GAP + BAR_HEIGHT or 0
    local line = S.Get("castTargetBoss") and TARGET_GAP + TARGET_SIZE or 0
    local width = S.Get("showText") and ns.Reminders.Stage.TextWidth(size, #PREVIEW_TEXT) or 0
    local wide = math.max(icon, bar > 0 and math.max(icon * 2, BAR_MIN_WIDTH / 2) or 0)
    if side == "LEFT" or side == "RIGHT" then
        local text, left = icon + TEXT_GAP + width, side == "LEFT"
        return left and text or wide, left and wide or text, icon, math.max(icon + bar, size / 2 + line)
    end
    wide = math.max(wide, width / 2)
    local text = icon + TEXT_GAP + size + line
    if side == "TOP" then return wide, wide, text, icon + bar end
    return wide, wide, icon, text + bar
end

S.OnChange(function(key)
    if key ~= "pos" then Restyle() end
    if unlocked and (key == "showIcon" or key == "showText" or key == "castTargetBoss" or key == "hitBar") then Preview() end
end)
ns.OnApply(Restyle)
hooksecurefunc(ns, "ShowUnlockMode", function() Unlock() end)
hooksecurefunc(ns, "HideUnlockMode", Lock)
ns.Reminders.Stage.Add("callout", { On = On, Show = Unlock, Hide = Lock, Frame = function() return frame end,
    Extent = Extent })

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    Build()
end)
