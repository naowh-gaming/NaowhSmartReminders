-- Phases.lua: a bar that counts a boss's health down to its next phase ability.
-- Boss health is secret, so curves turn it into the bar's visibility, value and color unread.
local ns = _G.NaowhSmartReminders

local Reminders = ns.Reminders
local S = Reminders.Settings

local EDGE = 0.001

local stack

local function Label(bar, spellID)
    bar.icon:SetTexture(C_Spell.GetSpellTexture(spellID))
    stack:Label(bar, C_Spell.GetSpellName(spellID))
    bar.fill:SetMinMaxValues(0, S.Get("phaseBarLead"))
end

local function Curve(create)
    local curve = create()
    curve:SetType(Enum.LuaCurveType.Linear)
    return curve
end

local function Fill(bar, boss)
    Label(bar, boss.spellID)
    local lead, far, near = S.Get("phaseBarLead"), S.Get("phaseBarColor"), S.Get("phaseBarNearColor")
    local shown, left = Curve(C_CurveUtil.CreateCurve), Curve(C_CurveUtil.CreateCurve)
    local color = Curve(C_CurveUtil.CreateColorCurve)
    shown:AddPoint(0, 0)
    for _, percent in ipairs(boss.at) do
        local from, to = (percent + lead) / 100, percent / 100
        shown:AddPoint(to - EDGE, 0)
        shown:AddPoint(to, 1)
        shown:AddPoint(from, 1)
        shown:AddPoint(from + EDGE, 0)
        left:AddPoint(to, 0)
        left:AddPoint(from, lead)
        color:AddPoint(to, CreateColor(near.r, near.g, near.b, 1))
        color:AddPoint(from, CreateColor(far.r, far.g, far.b, 1))
    end
    shown:AddPoint(1, 0)
    bar.shown, bar.left, bar.color = shown, left, color
    bar:SetAlpha(0)
end

local function FillPreview(bar, sample)
    Label(bar, sample.spellID)
    local left, color = S.Get("phaseBarLead") / 2, S.Get("phaseBarColor")
    bar.fill:SetValue(left)
    bar.fill:SetStatusBarColor(color.r, color.g, color.b)
    bar.time:SetFormattedText("%.1f%%", left)
    bar:SetAlpha(1)
end

local function Update(bar, unit)
    local left = UnitHealthPercent(unit, true, bar.left)
    bar.fill:SetValue(left)
    bar.fill:SetStatusBarColor(UnitHealthPercent(unit, true, bar.color):GetRGB())
    bar.time:SetFormattedText("%.1f%%", left)
    bar:SetAlpha(UnitHealthPercent(unit, true, bar.shown))
end

local function Engage(encounter)
    local boss = Reminders.PHASES[encounter]
    if not boss then return end
    stack.keys[1] = boss
    stack:Layout()
    stack.listener:RegisterUnitEvent("UNIT_HEALTH", boss.unit)
end

local function OnEvent(event, arg1)
    local engaged = stack.keys[1]
    if event == "UNIT_HEALTH" then
        Update(stack.bars[engaged], arg1)
    elseif event == "ENCOUNTER_START" then
        Engage(arg1)
    elseif engaged then
        stack.listener:UnregisterEvent("UNIT_HEALTH")
        stack:Remove(engaged)
    end
end

stack = Reminders.BarStack({
    prefix = "phaseBar", label = "Phase Warnings",
    pos = { point = "CENTER", relPoint = "CENTER", x = 0, y = 230 },
    events = { "ENCOUNTER_START", "ENCOUNTER_END" },
    samples = { { spellID = 368990 } },
    timeWidth = 3.5, Fill = Fill, FillPreview = FillPreview, OnEvent = OnEvent,
    OnLive = function(live)
        if live and Reminders.Timeline.InEncounter() then Engage(Reminders.Timeline.Encounter()) end
    end,
})
