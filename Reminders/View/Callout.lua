-- Callout.lua: the reminder's icon and text on screen, and their mover in the HUD Editor.
local ns = _G.NaowhSmartReminders

local UI = ns.UI
local Parts = ns.Shared.Parts
local Settings = ns.Shared.Settings
local S = ns.Reminders.Settings

local PAGE = "Smart Reminders/Setup"
local CARD = PAGE .. ":display"
local LABEL = "Smart Reminders"
local DEFAULT_Y = 160
-- Until it is moved, the icon sits off center to make room for the text beside it.
local DEFAULT_X = { LEFT = 100, RIGHT = -100 }
local PREVIEW_ICON = "Interface\\Icons\\Spell_Holy_PowerWordShield"
local PREVIEW_TEXT = ns.L("Use Your Defensive")
local PREVIEW_ABILITY = ns.L("Boss Ability")
local PREVIEW_LOOP = 8
local RING, DISC = ns.MEDIA .. "cast_ring.tga", ns.MEDIA .. "circle_mask.tga"
local RING_ICON, NUMBER_SHARE = 0.78, 0.42
local ICON_GAP, CROP = 4, 0.08
local TEXT_GAP = { TOP = 6, BOTTOM = 6, LEFT = 14, RIGHT = 14 }
local SMALL_SIZE, LINE_GAP = 15, 3
local BAR_HEIGHT, BAR_GAP, BAR_MIN_WIDTH = 5, 5, 120
local PAD_X, PAD_Y = 14, 10
local TRACK_ALPHA, PANEL_ALPHA, PANEL_LINE_ALPHA = 0.7, 0.85, 0.5
local HELD_AGO, HELD_LENGTH = 1000, 3000
local EDIT_HEIGHT, EDIT_PANEL_GAP = 420, 8
local GOLD = { r = 1, g = 0.79, b = 0.31 }
local PANEL = { r = 0.02, g = 0.04, b = 0.07 }
local PREVIEWED = { showIcon = true, showText = true, castTargetBoss = true, calloutCountdown = true,
    calloutFramed = true, iconSize = true, textSize = true, textSide = true, fontName = true,
    defensiveTextColorOn = true, defensiveTextColor = true }
local GLOW_COLOR = { 1, 0.82, 0, 1 }
local VIEWERS = { "EssentialCooldownViewer", "UtilityCooldownViewer" }

local Callout = {}
ns.Reminders.Callout = Callout

local frame, editPanel, previewTimer, previewLinger
local unlocked = false
local shown = 0
local glows = {}

local function Place()
    local size = S.Get("iconSize")
    frame:SetSize(size, size)
    local x = S.Get("showIcon") and S.Get("showText") and DEFAULT_X[S.Get("textSide")] or 0
    ns.Reminders.Stage.Place(frame, S.Get("pos") or { point = "CENTER", relPoint = "CENTER", x = x, y = DEFAULT_Y })
end

local function NewIcon(f)
    local icon = CreateFrame("Frame", nil, f)
    icon.track = icon:CreateTexture(nil, "BACKGROUND")
    icon.track:SetAllPoints()
    icon.track:SetTexture(DISC)
    icon.track:SetVertexColor(0, 0, 0, TRACK_ALPHA)
    icon.texture = icon:CreateTexture(nil, "ARTWORK")
    icon.texture:SetPoint("CENTER")
    icon.texture:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP)
    local mask = icon:CreateMaskTexture()
    mask:SetTexture(DISC, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(icon.texture)
    icon.texture:AddMaskTexture(mask)
    icon.ring = CreateFrame("Cooldown", nil, icon)
    icon.ring:SetAllPoints()
    icon.ring:SetDrawEdge(false)
    icon.ring:SetDrawBling(false)
    icon.ring:SetHideCountdownNumbers(true)
    icon.number = icon:CreateFontString(nil, "OVERLAY")
    icon.number:SetPoint("CENTER")
    return icon
end

function Callout.New(parent)
    local f = CreateFrame("Frame", nil, parent)
    f.panel = CreateFrame("Frame", nil, f)
    f.panel.fill = ns.Solid(f, "BACKGROUND", PANEL, PANEL_ALPHA)
    f.panel.fill:SetAllPoints(f.panel)
    ns.Border(f.panel, GOLD, PANEL_LINE_ALPHA)
    f.icons = {}
    f.text = f:CreateFontString(nil, "OVERLAY")
    f.ability = f:CreateFontString(nil, "OVERLAY")
    f.target = f:CreateFontString(nil, "OVERLAY")
    f.bar = Parts.TimerLine(f, BAR_HEIGHT)
    return f
end

-- Where everything goes, from the middle of the first icon. x, y and align are for the top of the text.
local function Measure(icons, width, ability, bar)
    local half, side = S.Get("iconSize") / 2, S.Get("textSide")
    local box = { left = -half, right = half + math.max(icons - 1, 0) * (half * 2 + ICON_GAP), top = half,
        bottom = -half, align = "", x = 0, height = 0 }
    if not S.Get("showText") then
        box.y = box.bottom
        if bar then box.bottom = box.bottom - BAR_GAP - BAR_HEIGHT end
        return box
    end
    local height, gap = S.Get("textSize"), TEXT_GAP[side]
    if ability then height = height + LINE_GAP + SMALL_SIZE end
    if bar then height = height + BAR_GAP + BAR_HEIGHT end
    local left = -width / 2
    box.y, box.height = height / 2, height
    if S.Get("showIcon") then
        if side == "LEFT" then
            box.align, box.x, left = "RIGHT", box.left - gap, box.left - gap - width
        elseif side == "RIGHT" then
            box.align, box.x, left = "LEFT", box.right + gap, box.right + gap
        else
            box.y = side == "TOP" and box.top + gap + height or box.bottom - gap
        end
    end
    if icons == 0 then
        box.left, box.right, box.top, box.bottom = left, left + width, box.y, box.y - height
    else
        box.left, box.right = math.min(box.left, left), math.max(box.right, left + width)
        box.top, box.bottom = math.max(box.top, box.y), math.min(box.bottom, box.y - height)
    end
    return box
end

local function PlaceTarget(f, box)
    local target, pad = f.target, S.Get("calloutFramed") and PAD_Y or 0
    target:SetFont(UI.FontPath(S.Get("fontName")), SMALL_SIZE, "OUTLINE")
    target:ClearAllPoints()
    if S.Get("showText") and S.Get("showIcon") and S.Get("textSide") == "TOP" then
        target:SetPoint("BOTTOM", f, "CENTER", 0, box.top + pad + LINE_GAP)
    else
        local y = (pad > 0 or not S.Get("showText")) and box.bottom - pad or box.y - box.height
        target:SetPoint("TOP" .. box.align, f, "CENTER", box.x, y - LINE_GAP)
    end
end

local function Tick(icon)
    local left = math.max(1, math.ceil(icon.ends - GetTime()))
    if left == icon.left then return end
    icon.left = left
    icon.number:SetText(left)
end

-- The fill is the callout's own so that it stays behind the text.
local function ShowPanel(f, on)
    f.panel:SetShown(on)
    f.panel.fill:SetShown(on)
end

local function StopCount(f)
    for _, icon in ipairs(f.icons) do
        icon.ring:Hide()
        icon.number:Hide()
        icon:SetScript("OnUpdate", nil)
    end
    f.bar:Stop()
    f.bar:Hide()
end

-- held: draws the countdown standing still.
local function Count(f, mode, color, hitIn, held)
    local start, length = GetTime(), hitIn
    if held then start, length = start - HELD_AGO, HELD_LENGTH end
    if mode == "BAR" then
        f.bar:Paint(color)
        f.bar:Run(start, length)
        f.bar:Show()
        return
    end
    for _, icon in ipairs(f.icons) do
        if mode == "RING" then
            icon.ring:SetSwipeTexture(RING, color.r, color.g, color.b, 1)
            icon.ring:SetCooldown(start, length)
            icon.ring:Show()
        elseif mode == "NUMBER" then
            icon.ends, icon.left = GetTime() + hitIn, nil
            Tick(icon)
            icon.number:Show()
            if not held then icon:SetScript("OnUpdate", Tick) end
        end
    end
end

-- Draws a callout from the settings. Returns how far it reaches from the middle of its first icon.
function Callout.Draw(f, textures, text, ability, hitIn, held)
    local mode, size = S.Get("calloutCountdown"), S.Get("iconSize")
    local font = UI.FontPath(S.Get("fontName"))
    local color = S.Get("defensiveTextColorOn") and S.Get("defensiveTextColor") or GOLD
    local art = mode == "RING" and size * RING_ICON or size
    local icons, showText = S.Get("showIcon") and #textures or 0, S.Get("showText")
    hitIn = hitIn and hitIn > 0 and hitIn or nil
    local bar = mode == "BAR" and hitIn ~= nil
    StopCount(f)
    for i = 1, icons do
        local icon = f.icons[i] or NewIcon(f)
        f.icons[i] = icon
        icon:SetSize(size, size)
        icon:SetPoint("CENTER", (i - 1) * (size + ICON_GAP), 0)
        icon.track:SetShown(mode == "RING")
        icon.texture:SetTexture(textures[i])
        icon.texture:SetSize(art, art)
        icon.number:SetFont(font, size * NUMBER_SHARE, "OUTLINE")
        icon:Show()
    end
    for i = icons + 1, #f.icons do f.icons[i]:Hide() end
    f.text:SetFont(font, S.Get("textSize"), "OUTLINE")
    f.text:SetTextColor(color.r, color.g, color.b, 1)
    f.text:SetText(text or "")
    f.text:SetShown(showText)
    f.ability:SetFont(font, SMALL_SIZE, "OUTLINE")
    f.ability:SetText(ability or "")
    f.ability:SetShown(showText and ability ~= nil)
    f.target:Hide()

    local width = math.max(f.text:GetStringWidth(), f.ability:GetStringWidth(), bar and BAR_MIN_WIDTH or 0)
    local box = Measure(icons, width, ability, bar)
    f.text:ClearAllPoints()
    f.text:SetPoint("TOP" .. box.align, f, "CENTER", box.x, box.y)
    f.ability:ClearAllPoints()
    f.ability:SetPoint("TOP" .. box.align, f, "CENTER", box.x, box.y - S.Get("textSize") - LINE_GAP)
    f.bar:ClearAllPoints()
    f.bar:SetPoint("TOP" .. box.align, f, "CENTER", box.x,
        showText and box.y - box.height + BAR_HEIGHT or box.y - BAR_GAP)
    f.bar:SetWidth(showText and width or size)
    PlaceTarget(f, box)
    f.panel:SetPoint("TOPLEFT", f, "CENTER", box.left - PAD_X, box.top + PAD_Y)
    f.panel:SetPoint("BOTTOMRIGHT", f, "CENTER", box.right + PAD_X, box.bottom - PAD_Y)
    ShowPanel(f, S.Get("calloutFramed") and (icons > 0 or showText))
    if hitIn then Count(f, mode, color, hitIn, held) end
    return box
end

local function Clear()
    StopCount(frame)
    for _, icon in ipairs(frame.icons) do icon:Hide() end
    frame.text:Hide()
    frame.ability:Hide()
    frame.target:Hide()
    ShowPanel(frame, false)
end

local function Build()
    if frame then return end
    frame = Callout.New(UIParent)
    frame:SetFrameStrata("HIGH")
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame.mover = UI.AttachMover(frame, LABEL, function(pos) S.Set("pos", pos) end, CARD)
    UI.SetMoverSettings(frame.mover, function() Callout.Edit() end)
    Clear()
    Place()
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

-- textures: one for each defensive to press. ability: what it is for. hitIn: seconds until the boss hit lands, when the
-- trigger knows it.
function Callout.Show(textures, text, ability, hitIn, linger)
    Build()
    shown = shown + 1
    local token = shown
    Callout.Draw(frame, textures, text, ability, hitIn)
    StopGlow()
    if hitIn and hitIn > 0 then
        C_Timer.After(hitIn, function()
            if token == shown then StopCount(frame) end
        end)
    end
    C_Timer.After(linger or S.Get("lingerSec"), function()
        if token == shown then Callout.Hide() end
    end)
end

function Callout.Hide()
    if not frame then return end
    shown = shown + 1
    Clear()
    StopGlow()
end

-- The name and class are secret, so they go straight into the font string and the colour
-- without being read; only whether there is a name to show is plain.
function Callout.ShowTarget(unit)
    if not frame then return end
    local icon = frame.icons[1]
    if not (frame.text:IsShown() or icon and icon:IsShown()) then return end
    if not UnitShouldDisplaySpellTargetName(unit) then return end
    local target = frame.target
    target:SetText(UnitSpellTargetName(unit))
    target:SetTextColor(1, 1, 1, 1)
    pcall(function() target:SetTextColor(C_ClassColor.GetClassColor(UnitSpellTargetClass(unit)):GetRGB()) end)
    target:Show()
end

local function Preview()
    Callout.Show({ PREVIEW_ICON }, PREVIEW_TEXT, PREVIEW_ABILITY, S.Get("leadTime"), previewLinger)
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
    local icon, text = S.Get("showIcon"), S.Get("showText")
    if not (icon or text) then return nil end
    local bar = S.Get("calloutCountdown") == "BAR"
    local width = ns.Reminders.Stage.TextWidth(S.Get("textSize"), #PREVIEW_TEXT)
    local box = Measure(icon and 1 or 0, math.max(width, bar and BAR_MIN_WIDTH or 0), true, bar)
    local framed, line = S.Get("calloutFramed"), S.Get("castTargetBoss") and LINE_GAP + SMALL_SIZE or 0
    local x, y = framed and PAD_X or 0, (framed and PAD_Y or 0) + line
    return x - box.left, x + box.right, y + box.top, y - box.bottom
end

S.OnChange(function(key)
    if frame and key ~= "pos" then Place() end
    if unlocked and PREVIEWED[key] then Preview() end
end)
ns.OnApply(function()
    if frame then Place() end
end)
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
