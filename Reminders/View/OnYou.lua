-- OnYou.lua: tells you when a boss aims its cast at you.
-- Whether it does is secret, so every aimed cast gets a frame in the same place and the game reveals only yours.
local ns = _G.NaowhSmartReminders

local GetTime = GetTime

local UI = ns.UI
local Reminders = ns.Reminders
local S = Reminders.Settings

local PAGE = "Smart Reminders/Setup:onYou"
local DEFAULT_POS = { point = "CENTER", relPoint = "CENTER", x = 0, y = -170 }
local BOSSES = { "boss1", "boss2", "boss3", "boss4", "boss5" }
local EVENTS = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START",
    "UNIT_SPELLCAST_CHANNEL_UPDATE" }
local GAP = 4
local TICK = 0.1
local SAMPLE_SPELL, SAMPLE_TIME = 133, 4
local TEXT_ON_YOU = ns.L("ON YOU")

local encounters, bosses = CreateFrame("Frame"), CreateFrame("Frame")
local anchor
local alerts = {}
local live, preview = false, nil

local function Get(name) return S.Get("onYou" .. name) end

local function StyleAlert(alert)
    local size, color = Get("Size"), Get("Color")
    alert:SetSize(size, size)
    alert.border:SetColor(color.r, color.g, color.b)
    for _, text in ipairs({ alert.label, alert.name, alert.time }) do
        text:SetFont(UI.FontPath(S.Get("fontName")), Get("TextSize"), "OUTLINE")
    end
    alert.label:SetTextColor(color.r, color.g, color.b)
    alert.name:SetShown(Get("Name"))
    alert.time:SetShown(Get("Time"))
end

local function NewAlert()
    local alert = CreateFrame("Frame", nil, anchor)
    alert:SetPoint("CENTER")
    alert.icon = alert:CreateTexture(nil, "ARTWORK")
    alert.icon:SetAllPoints()
    alert.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    alert.border = ns.Border(alert)
    alert.border:SetPixels(2)
    alert.label = alert:CreateFontString(nil, "OVERLAY")
    alert.label:SetPoint("BOTTOM", alert, "TOP", 0, GAP)
    alert.name = alert:CreateFontString(nil, "OVERLAY")
    alert.name:SetPoint("TOP", alert, "BOTTOM", 0, -GAP)
    alert.time = alert:CreateFontString(nil, "OVERLAY")
    alert.time:SetPoint("CENTER")
    StyleAlert(alert)
    alert.label:SetText(TEXT_ON_YOU)
    return alert
end

local function Show(unit, cast, mine)
    local alert = alerts[unit] or NewAlert()
    alerts[unit] = alert
    alert.icon:SetTexture(cast.icon)
    alert.name:SetText(cast.name)
    alert.time:SetFormattedText("%.1f", cast.duration:GetRemainingDuration())
    alert:SetAlphaFromBoolean(mine, 1, 0)
    alert:Show()
    anchor:Show()
end

local function Update(unit)
    local cast = UnitShouldDisplaySpellTargetName(unit) and Reminders.ReadCast(unit)
    if cast then return Show(unit, cast, PlayerIsSpellTarget(unit)) end
    if alerts[unit] then alerts[unit]:Hide() end
end

local function Sample()
    preview = { name = C_Spell.GetSpellName(SAMPLE_SPELL), icon = C_Spell.GetSpellTexture(SAMPLE_SPELL),
        duration = Reminders.Span(GetTime(), SAMPLE_TIME), ends = GetTime() + SAMPLE_TIME }
end

local function Tick(_, elapsed)
    anchor.wait = (anchor.wait or 0) - elapsed
    if anchor.wait > 0 then return end
    anchor.wait = TICK
    if preview then
        if GetTime() >= preview.ends then Sample() end
        return Show("preview", preview, true)
    end
    local any = false
    for unit, alert in pairs(alerts) do
        if alert:IsShown() then
            Update(unit)
            any = true
        end
    end
    if not any then anchor:Hide() end
end

local function Style()
    if not anchor then return end
    local pos = Get("Pos") or DEFAULT_POS
    anchor:SetSize(Get("Size"), Get("Size"))
    Reminders.Stage.Place(anchor, pos)
    for _, alert in pairs(alerts) do StyleAlert(alert) end
end

local function Build()
    if anchor then return end
    anchor = CreateFrame("Frame", nil, UIParent)
    anchor:SetFrameStrata("HIGH")
    anchor:SetMovable(true)
    anchor:SetClampedToScreen(true)
    anchor.mover = UI.AttachMover(anchor, "On You", function(pos) S.Set("onYouPos", pos) end, PAGE)
    anchor:SetScript("OnUpdate", Tick)
    anchor:Hide()
    Style()
end

local function Clear()
    if not anchor then return end
    for _, alert in pairs(alerts) do alert:Hide() end
    anchor:Hide()
end

local function Engage()
    Build()
    for _, event in ipairs(EVENTS) do bosses:RegisterUnitEvent(event, unpack(BOSSES)) end
    for _, unit in ipairs(BOSSES) do Update(unit) end
end

local function Disengage()
    bosses:UnregisterAllEvents()
    Clear()
end

local function On() return S.Get("enabled") and S.Get("onYou") end

local function Refresh()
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
bosses:SetScript("OnEvent", function(_, _, unit) Update(unit) end)

local function Unlock(staged)
    if preview or not (staged or On()) then return end
    Sample()
    Refresh()
    Build()
    Show("preview", preview, true)
    anchor.mover:SetShown(not staged)
end

local function Lock()
    if not preview then return end
    preview = nil
    anchor.mover:Hide()
    Clear()
    Refresh()
end

local function Extent()
    local size, line = Get("Size") / 2, Get("TextSize") + GAP
    local side = math.max(size, Reminders.Stage.TextWidth(Get("TextSize"), #TEXT_ON_YOU) / 2)
    return side, side, size + line, size + line
end

local function Restyle()
    Refresh()
    Style()
end

S.OnChange(function(key)
    if key == "enabled" or key == "fontName" or key:find("^onYou") then Restyle() end
end)
ns.OnApply(Restyle)
hooksecurefunc(ns, "ShowUnlockMode", function() Unlock() end)
hooksecurefunc(ns, "HideUnlockMode", Lock)
Reminders.Stage.Add("onYou", { On = On, Show = Unlock, Hide = Lock, Frame = function() return anchor end,
    Extent = Extent })
