-- BossTrack.lua: the game's boss timeline as icons that slide along a track until each ability lands.
-- An event's name, icon and role icons are secret and go straight into the display; its time left is not.
local ns = _G.NaowhSmartReminders

local GetTime = GetTime

local UI = ns.UI
local T = ns.THEME
local Reminders = ns.Reminders
local S = Reminders.Settings

local PAGE = "Smart Reminders/Setup:bossTrack"
local DEFAULT_POS = { point = "CENTER", relPoint = "CENTER", x = 420, y = 40 }
local STATE = Enum.EncounterTimelineEventState
local EVENTS = { "ENCOUNTER_TIMELINE_EVENT_ADDED", "ENCOUNTER_TIMELINE_EVENT_STATE_CHANGED",
    "ENCOUNTER_TIMELINE_EVENT_BLOCK_STATE_CHANGED", "ENCOUNTER_TIMELINE_EVENT_COLOR_CHANGED" }
local GAP = 4
local LINE = 2
local TICK = 0.1
local EASE = 10
local HELD_ALPHA = 0.5
local ROLES = 2
local NAME_LETTERS = 12
local SAMPLE_LOOP = 24
local SAMPLES = { { spellID = 116, time = 6, kind = "move" }, { spellID = 133, time = 12, kind = "tank" },
    { spellID = 2061, time = 12.5, kind = "group" }, { spellID = 6552, time = 19, kind = "stop" } }
local WHITE = { r = 1, g = 1, b = 1 }

-- The end of the track an icon lands on, and the way back from it.
local DIRECTIONS = {
    DOWN = { point = "BOTTOM", x = 0, y = 1 },
    UP = { point = "TOP", x = 0, y = -1 },
    LEFT = { point = "LEFT", x = 1, y = 0 },
    RIGHT = { point = "RIGHT", x = -1, y = 0 },
}

local listener = CreateFrame("Frame")
local anchor, view
local icons, spare = {}, {}
local live, preview = false, false

local function Get(name) return S.Get("bossTrack" .. name) end

local function StyleIcon(icon)
    local size, font = view.size, UI.FontPath(S.Get("fontName"))
    local vertical, before = view.way.x == 0, Get("Name") == "BEFORE"
    icon:SetSize(size, size)
    icon.time:SetFont(font, Get("TimeSize"), "OUTLINE")
    local name = icon.name
    name:SetFont(font, Get("TextSize"), "OUTLINE")
    name:SetShown(Get("Name") ~= "NONE")
    name:ClearAllPoints()
    if vertical then
        name:SetPoint(before and "RIGHT" or "LEFT", icon, before and "LEFT" or "RIGHT", before and -GAP or GAP, 0)
    else
        name:SetPoint(before and "BOTTOM" or "TOP", icon, before and "TOP" or "BOTTOM", 0, before and GAP or -GAP)
    end
    name:SetWidth(vertical and 0 or view.step)
    for i, role in ipairs(icon.roles) do
        local along = (i - 1) * size / ROLES
        role:SetSize(size / ROLES, size / ROLES)
        role:SetShown(Get("Roles") and not preview)
        role:ClearAllPoints()
        if vertical then
            role:SetPoint(before and "TOPLEFT" or "TOPRIGHT", icon, before and "TOPRIGHT" or "TOPLEFT",
                before and GAP or -GAP, -along)
        else
            role:SetPoint(before and "TOPLEFT" or "BOTTOMLEFT", icon, before and "BOTTOMLEFT" or "TOPLEFT", along,
                before and -GAP or GAP)
        end
    end
end

local function NewIcon()
    local icon = CreateFrame("Frame", nil, anchor)
    icon.texture = icon:CreateTexture(nil, "ARTWORK")
    icon.texture:SetAllPoints()
    icon.texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon.border = ns.Border(icon)
    local over = CreateFrame("Frame", nil, icon)
    over:SetAllPoints()
    over:SetFrameLevel(icon:GetFrameLevel() + 2)
    icon.time = over:CreateFontString(nil, "OVERLAY")
    icon.time:SetPoint("CENTER")
    icon.name = over:CreateFontString(nil, "OVERLAY")
    icon.name:SetMaxLines(2)
    icon.roles = {}
    for i = 1, ROLES do icon.roles[i] = over:CreateTexture(nil, "OVERLAY") end
    return icon
end

local function Hold(icon, paused, blocked)
    icon.paused = paused
    icon:SetAlpha((paused or blocked) and HELD_ALPHA or 1)
end

local function Tint(icon, color)
    local edge, name = color or T.line, color or WHITE
    icon.border:SetColor(edge.r, edge.g, edge.b)
    icon.border:SetPixels(color and 2 or 1)
    icon.name:SetTextColor(name.r, name.g, name.b)
end

local function NewEntry(texture, name)
    local icon = table.remove(spare) or NewIcon()
    icons[#icons + 1] = icon
    icon.at, icon.id, icon.ends, icon.info, icon.sid, icon.hidden = nil, nil, nil, nil, nil, nil
    StyleIcon(icon)
    icon.texture:SetTexture(texture)
    icon.name:SetText(name)
    Hold(icon, false, false)
    icon:Hide()
    anchor:Show()
    return icon
end

local function Drop(icon)
    tDeleteItem(icons, icon)
    icon:Hide()
    spare[#spare + 1] = icon
    anchor:SetShown(#icons > 0)
end

local function Clear()
    for i = #icons, 1, -1 do Drop(icons[i]) end
end

local function Refresh(icon)
    local state = C_EncounterTimeline.GetEventState(icon.id)
    if state == STATE.Finished or state == STATE.Canceled then return Drop(icon) end
    Hold(icon, state == STATE.Paused, C_EncounterTimeline.IsEventBlocked(icon.id))
    Tint(icon, Reminders.EventColor(icon.id))
end

local function Add(info)
    if not Reminders.IsBossEvent(info) then return end
    local icon = NewEntry(info.iconFileID, info.spellName)
    icon.id, icon.info = info.id, info
    C_EncounterTimeline.SetEventIconTextures(info.id, Constants.EncounterTimelineIconMasks.EncounterTimelineAllIcons,
        icon.roles)
    Refresh(icon)
end

local function Left(icon)
    if icon.id then return C_EncounterTimeline.GetEventTimeRemaining(icon.id) end
    local left = icon.ends - GetTime()
    if left < 0 then icon.ends = icon.ends + SAMPLE_LOOP end
    return left
end

local function Sooner(a, b) return a.left < b.left end

local function WriteTime(icon)
    local soon, color = icon.left <= view.mark, view.markColor
    icon.time:SetFormattedText(soon and "%.1f" or "%.0f", icon.left)
    if soon then icon.time:SetTextColor(color.r, color.g, color.b) else icon.time:SetTextColor(1, 1, 1) end
end

-- Icons that would overlap queue up behind the one that lands first. A paused one holds nothing up.
local function Slide(_, elapsed)
    view.wait = view.wait - elapsed
    local write = view.wait <= 0
    if write then view.wait = TICK end
    for i = #icons, 1, -1 do
        local left = Left(icons[i])
        if left then icons[i].left = math.max(0, left) else Drop(icons[i]) end
    end
    table.sort(icons, Sooner)
    local free, way = 0, view.way
    for _, icon in ipairs(icons) do
        if icon.info and (write or icon.hidden == nil) and Reminders.Timeline.Resolve(icon) then
            icon.name:SetText(icon.label)
        end
        local shown = icon.left <= view.seconds and not icon.hidden
        if shown then
            local at = icon.left * view.perSecond
            if not icon.paused then
                at = math.max(at, free)
                free = at + view.step
            end
            icon.at = icon.at and icon.at + (at - icon.at) * math.min(1, elapsed * EASE) or at
            icon:SetPoint("CENTER", anchor, way.point, way.x * icon.at, way.y * icon.at)
            if write or not icon:IsShown() then WriteTime(icon) end
        else
            icon.at = nil
        end
        icon:SetShown(shown)
    end
end

local function PlaceLine(line, at, color)
    local way = view.way
    line:SetColorTexture(color.r, color.g, color.b, 1)
    line:SetSize(way.x == 0 and view.size or LINE, way.x == 0 and LINE or view.size)
    line:ClearAllPoints()
    line:SetPoint("CENTER", anchor, way.point, way.x * at, way.y * at)
end

local function Style()
    if not anchor then return end
    local way, length, size, seconds = DIRECTIONS[Get("Direction")], Get("Length"), Get("IconSize"), Get("Seconds")
    local vertical, pos = way.x == 0, Get("Pos") or DEFAULT_POS
    view = { way = way, size = size, seconds = seconds, perSecond = length / seconds, mark = Get("Mark"),
        markColor = Get("MarkColor"), wait = 0 }
    view.step = vertical and size + GAP or size * 1.5
    anchor:SetSize(vertical and size or length, vertical and length or size)
    Reminders.Stage.Place(anchor, pos)
    local color, thickness = Get("Color"), Get("Thickness")
    anchor.track:SetColorTexture(color.r, color.g, color.b, 0.8)
    anchor.track:SetSize(vertical and thickness or length, vertical and length or thickness)
    PlaceLine(anchor.finish, 0, T.accent)
    PlaceLine(anchor.mark, view.mark * view.perSecond, view.markColor)
    anchor.mark:SetShown(view.mark > 0 and view.mark <= seconds)
    for _, icon in ipairs(icons) do StyleIcon(icon) end
end

local function Build()
    if anchor then return end
    anchor = CreateFrame("Frame", nil, UIParent)
    anchor:SetFrameStrata("HIGH")
    anchor:SetMovable(true)
    anchor:SetClampedToScreen(true)
    anchor.track = anchor:CreateTexture(nil, "BACKGROUND")
    anchor.track:SetPoint("CENTER")
    anchor.mark = anchor:CreateTexture(nil, "BORDER")
    anchor.finish = anchor:CreateTexture(nil, "BORDER")
    anchor.mover = UI.AttachMover(anchor, "Boss Timeline", function(pos) S.Set("bossTrackPos", pos) end, PAGE)
    anchor:SetScript("OnUpdate", Slide)
    anchor:Hide()
    Style()
end

local function On() return S.Get("enabled") and S.Get("bossTrack") end

local function Update()
    local want = On() and not preview or false
    if want == live then return end
    live = want
    if not live then
        listener:UnregisterAllEvents()
        return Clear()
    end
    Build()
    for _, event in ipairs(EVENTS) do listener:RegisterEvent(event) end
    for _, id in ipairs(C_EncounterTimeline.GetEventList()) do Add(C_EncounterTimeline.GetEventInfo(id)) end
end

listener:SetScript("OnEvent", function(_, event, arg1)
    if event == "ENCOUNTER_TIMELINE_EVENT_ADDED" then return Add(arg1) end
    for _, icon in ipairs(icons) do
        if icon.id == arg1 then return Refresh(icon) end
    end
end)

local function Unlock(staged)
    if preview or not (staged or On()) then return end
    preview = true
    Update()
    Build()
    for _, sample in ipairs(SAMPLES) do
        local icon = NewEntry(C_Spell.GetSpellTexture(sample.spellID), C_Spell.GetSpellName(sample.spellID))
        icon.ends = GetTime() + sample.time
        Tint(icon, Reminders.AbilityColor(sample.spellID, sample.kind))
    end
    anchor.mover:SetShown(not staged)
end

local function Lock()
    if not preview then return end
    preview = false
    anchor.mover:Hide()
    Clear()
    Update()
end

local function Extent()
    local side, length, name = Get("IconSize") / 2, Get("Length") / 2, Get("Name")
    local before, after = name == "BEFORE", name == "AFTER"
    if DIRECTIONS[Get("Direction")].x == 0 then
        local room = GAP + Reminders.Stage.TextWidth(Get("TextSize"), NAME_LETTERS)
        return side + (before and room or 0), side + (after and room or 0), length + side, length + side
    end
    local room = GAP + Get("TextSize") * 2
    return length + side, length + side, side + (before and room or 0), side + (after and room or 0)
end

local function Restyle()
    Update()
    Style()
end

S.OnChange(function(key)
    if key == "enabled" or key == "fontName" or key:find("^bossTrack") then Restyle() end
end)
ns.OnApply(Restyle)
hooksecurefunc(ns, "ShowUnlockMode", function() Unlock() end)
hooksecurefunc(ns, "HideUnlockMode", Lock)
Reminders.Stage.Add("bossTrack", { On = On, Show = Unlock, Hide = Lock, Frame = function() return anchor end,
    Extent = Extent })
