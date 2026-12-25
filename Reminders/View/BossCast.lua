-- BossCast.lua: the cast a boss is making, as a ring or a bar.
-- Its name, icon and time are secret, so they go straight into the display unread.
local ns = _G.NaowhSmartReminders

local GetTime = GetTime

local UI = ns.UI
local Reminders = ns.Reminders
local S = Reminders.Settings

local PAGE = "Smart Reminders/Setup:bossCast"
local MEDIA = "Interface\\AddOns\\NaowhSmartReminders\\Core\\Media\\"
local RING = MEDIA .. "cast_ring.tga"
local DEFAULT_POS = { point = "CENTER", relPoint = "CENTER", x = 0, y = 0 }
local BOSSES = { "boss1", "boss2", "boss3", "boss4", "boss5" }
local BOSS_EVENTS = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START",
    "UNIT_SPELLCAST_CHANNEL_UPDATE" }
local PLAYER_EVENTS = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_STOP" }
local GAP = 4
local ICON_SHARE = 0.2
local TICK = 0.1
local TOO_CLOSE = 0.1
local SAMPLE_SPELL, SAMPLE_TIME = 133, 4

local encounters, bosses, player = CreateFrame("Frame"), CreateFrame("Frame"), CreateFrame("Frame")
local anchor
local forms = {}
local shown
local live, preview = false, false

local function Get(name) return S.Get("bossCast" .. name) end

function Reminders.ReadCast(unit)
    local name, _, icon = UnitCastingInfo(unit)
    if type(name) ~= "nil" then
        return { unit = unit, name = name, icon = icon, duration = UnitCastingDuration(unit) }
    end
    name, _, icon = UnitChannelInfo(unit)
    if type(name) ~= "nil" then
        return { unit = unit, name = name, icon = icon, duration = UnitChannelDuration(unit), channel = true }
    end
end

local function Sample()
    return { name = C_Spell.GetSpellName(SAMPLE_SPELL), icon = C_Spell.GetSpellTexture(SAMPLE_SPELL),
        duration = Reminders.Span(GetTime(), SAMPLE_TIME), ends = GetTime() + SAMPLE_TIME }
end

local function Texts(form, parent)
    form.icon = parent:CreateTexture(nil, "ARTWORK")
    form.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    form.name = parent:CreateFontString(nil, "OVERLAY")
    form.time = parent:CreateFontString(nil, "OVERLAY")
    return form
end

-- A Cooldown swipe with a ring for its texture: reversed it fills as time passes, otherwise it empties.
local BUILD = {
    RING = function(form)
        local back = form:CreateTexture(nil, "BACKGROUND")
        back:SetAllPoints()
        back:SetTexture(RING)
        back:SetVertexColor(0, 0, 0, 0.5)
        local swipe = CreateFrame("Cooldown", nil, form)
        swipe:SetAllPoints()
        swipe:SetSwipeTexture(RING)
        swipe:SetDrawEdge(false)
        swipe:SetDrawBling(false)
        swipe:SetHideCountdownNumbers(true)
        form.swipe = swipe
        Texts(form, form)
        form.icon:SetPoint("BOTTOM", form, "TOP", 0, GAP)
        form.name:SetPoint("TOP", form, "BOTTOM", 0, -GAP)
        form.time:SetPoint("TOP", form.name, "BOTTOM", 0, -GAP)
    end,
    BAR = function(form)
        local fill = CreateFrame("StatusBar", nil, form)
        form.back = fill:CreateTexture(nil, "BACKGROUND")
        form.back:SetAllPoints()
        form.fill = fill
        Texts(form, fill)
        form.time:SetPoint("RIGHT", fill, "RIGHT", -GAP, 0)
        form.time:SetJustifyH("RIGHT")
        form.name:SetPoint("LEFT", fill, "LEFT", GAP, 0)
        form.name:SetPoint("RIGHT", form.time, "LEFT", -GAP, 0)
        form.name:SetJustifyH("LEFT")
        form.name:SetWordWrap(false)
        form.border = ns.Border(form)
    end,
}

local STYLE = {
    RING = function(form)
        local size = Get("Size")
        form:SetSize(size, size)
        form.icon:SetSize(size * ICON_SHARE, size * ICON_SHARE)
    end,
    BAR = function(form)
        local height = Get("Height")
        form:SetSize(Get("Width"), height)
        local _, timeSize = Reminders.StyleBar(form, height, Get("TextSize"), Get("Icon"))
        form.time:SetWidth(Get("Time") and timeSize * 3 or 1)
    end,
}

local START = {
    RING = function(form, cast)
        form.swipe:SetReverse(not cast.channel)
        form.swipe:SetCooldownFromDurationObject(cast.duration, true)
    end,
    BAR = function(form, cast)
        local way = Enum.StatusBarTimerDirection
        form.fill:SetTimerDuration(cast.duration, Enum.StatusBarInterpolation.Immediate,
            cast.channel and way.RemainingTime or way.ElapsedTime)
    end,
}

-- The curve turns the boss's hidden time left into one of two colors. Both casts run down together, so the
-- answer only changes when one of them does.
local function Paint()
    local r, g, b = Get("Color").r, Get("Color").g, Get("Color").b
    local ends = not (preview or shown.channel) and Get("Warn") and select(5, UnitCastingInfo("player"))
    if ends then
        local warn, curve = Get("WarnColor"), C_CurveUtil.CreateColorCurve()
        curve:SetType(Enum.LuaCurveType.Step)
        curve:AddPoint(0, CreateColor(warn.r, warn.g, warn.b, 1))
        curve:AddPoint(math.max(0, ends / 1000 - GetTime()) + TOO_CLOSE, CreateColor(r, g, b, 1))
        r, g, b = shown.duration:EvaluateRemainingDuration(curve):GetRGB()
    end
    local form = shown.form
    if form.swipe then form.swipe:SetSwipeColor(r, g, b, 1) else form.fill:SetStatusBarColor(r, g, b) end
end

local function Show(cast)
    if shown then shown.form:Hide() end
    shown = cast
    anchor:SetShown(cast ~= nil or preview)
    if not cast then return end
    local shape = Get("Shape")
    cast.form = forms[shape]
    cast.form.icon:SetTexture(cast.icon)
    cast.form.name:SetText(cast.name)
    cast.form.time:SetFormattedText("%.1f", cast.duration:GetRemainingDuration())
    cast.form:Show()
    START[shape](cast.form, cast)
    Paint()
end

local function Next()
    for _, unit in ipairs(BOSSES) do
        local cast = Reminders.ReadCast(unit)
        if cast then return Show(cast) end
    end
    Show(nil)
end

local function Tick(_, elapsed)
    anchor.wait = (anchor.wait or 0) - elapsed
    if not shown or anchor.wait > 0 then return end
    anchor.wait = TICK
    if preview then
        if GetTime() >= shown.ends then return Show(Sample()) end
    elseif not Reminders.ReadCast(shown.unit) then
        return Next()
    end
    shown.form.time:SetFormattedText("%.1f", shown.duration:GetRemainingDuration())
end

local function Style()
    if not anchor then return end
    local shape, pos = Get("Shape"), Get("Pos") or DEFAULT_POS
    local form = forms[shape]
    if not form then
        form = CreateFrame("Frame", nil, anchor)
        form:SetPoint("CENTER")
        form:Hide()
        BUILD[shape](form)
        forms[shape] = form
    end
    local font, size = UI.FontPath(S.Get("fontName")), Get("TextSize")
    form.name:SetFont(font, size, "OUTLINE")
    form.time:SetFont(font, size, "OUTLINE")
    for _, part in ipairs({ "Icon", "Name", "Time" }) do form[part:lower()]:SetShown(Get(part)) end
    STYLE[shape](form)
    anchor:SetSize(form:GetSize())
    Reminders.Stage.Place(anchor, pos)
    if shown then Show(shown) end
end

local function Build()
    if anchor then return end
    anchor = CreateFrame("Frame", nil, UIParent)
    anchor:SetFrameStrata("HIGH")
    anchor:SetMovable(true)
    anchor:SetClampedToScreen(true)
    anchor.mover = UI.AttachMover(anchor, "Boss Cast", function(pos) S.Set("bossCastPos", pos) end, PAGE)
    anchor:SetScript("OnUpdate", Tick)
    anchor:Hide()
    Style()
end

local function WatchPlayer(on)
    if not on then return player:UnregisterAllEvents() end
    for _, event in ipairs(PLAYER_EVENTS) do player:RegisterUnitEvent(event, "player") end
end

local function Engage()
    Build()
    for _, event in ipairs(BOSS_EVENTS) do bosses:RegisterUnitEvent(event, unpack(BOSSES)) end
    WatchPlayer(Get("Warn"))
    Next()
end

local function Disengage()
    bosses:UnregisterAllEvents()
    WatchPlayer(false)
    if anchor then Show(nil) end
end

local function On() return S.Get("enabled") and S.Get("bossCast") end

local function Update()
    local want = On() and not preview or false
    if want == live then return end
    live = want
    if not live then
        encounters:UnregisterAllEvents()
        return Disengage()
    end
    encounters:RegisterEvent("ENCOUNTER_START")
    encounters:RegisterEvent("ENCOUNTER_END")
    if Reminders.Timeline.InEncounter() then Engage() end
end

encounters:SetScript("OnEvent", function(_, event)
    if event == "ENCOUNTER_START" then Engage() else Disengage() end
end)
bosses:SetScript("OnEvent", function(_, _, unit) Show(Reminders.ReadCast(unit)) end)
player:SetScript("OnEvent", function() if shown then Paint() end end)

local function Unlock(staged)
    if preview or not (staged or On()) then return end
    preview = true
    Update()
    Build()
    Show(Sample())
    anchor.mover:SetShown(not staged)
end

local function Lock()
    if not preview then return end
    preview = false
    anchor.mover:Hide()
    Show(nil)
    Update()
end

local function Extent()
    if Get("Shape") == "BAR" then
        local width, height = Get("Width") / 2, Get("Height") / 2
        return width, width, height, height
    end
    local size, line = Get("Size") / 2, Get("TextSize") + GAP
    return size, size, size + (Get("Icon") and Get("Size") * ICON_SHARE + GAP or 0), size + line * 2
end

local function Restyle(key)
    Update()
    if key == "bossCastWarn" and bosses:IsEventRegistered(BOSS_EVENTS[1]) then WatchPlayer(Get("Warn")) end
    Style()
end

S.OnChange(function(key)
    if key == "enabled" or key == "fontName" or key:find("^bar%u") or key:find("^bossCast") then Restyle(key) end
end)
ns.OnApply(Restyle)
hooksecurefunc(ns, "ShowUnlockMode", function() Unlock() end)
hooksecurefunc(ns, "HideUnlockMode", Lock)
Reminders.Stage.Add("bossCast", { On = On, Show = Unlock, Hide = Lock, Frame = function() return anchor end,
    Extent = Extent })
