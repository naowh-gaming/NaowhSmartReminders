-- Countdown.lua: the last seconds before a boss ability lands, on screen, aloud or both.
local ns = _G.NaowhSmartReminders

local GetTime = GetTime

local UI = ns.UI
local Reminders = ns.Reminders
local S = Reminders.Settings

local PAGE = "Smart Reminders/Setup:countdown"
local DEFAULT_POS = { point = "CENTER", relPoint = "CENTER", x = 0, y = 290 }
local SCREEN = { screen = true, both = true }
local VOICE = { voice = true, both = true }
local ANCHOR_WIDTH = 240
local LINE = 1.3
local GAP = 6
local VOICE_GAP = 0.7
local SAMPLES = { { 133, 3, "tank" }, { 116, 5, "move" } }
local SAMPLE_LETTERS = 14

local Countdown = {}
Reminders.Countdown = Countdown

local anchor
local preview = false
local saidAt = 0
-- counts holds every ability with a countdown to come, by bar; showing holds the ones counting now, soonest first.
local counts, showing, spare = {}, {}, {}

local function Get(name) return S.Get("countdown" .. name) end

local function Sooner(a, b) return a.ends < b.ends end

local function NewRow()
    local row = CreateFrame("Frame", nil, anchor)
    row:SetPoint("CENTER")
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.name = row:CreateFontString(nil, "OVERLAY")
    row.name:SetPoint("CENTER")
    row.icon:SetPoint("RIGHT", row.name, "LEFT", -GAP, 0)
    row.number = row:CreateFontString(nil, "OVERLAY")
    row.number:SetPoint("LEFT", row.name, "RIGHT", GAP, 0)
    return row
end

local function Release(count)
    if not count.row then return end
    count.row:Hide()
    spare[#spare + 1] = count.row
    count.row = nil
end

local function Style(row, count)
    local font, size = UI.FontPath(S.Get("fontName")), Get("TextSize")
    local name, number = Reminders.AbilityColor(count.sid, count.kind) or Get("NameColor"), Get("NumberColor")
    row:SetSize(ANCHOR_WIDTH, size)
    row.icon:SetSize(size, size)
    row.icon:SetShown(Get("Icon"))
    row.name:SetFont(font, size, "OUTLINE")
    row.name:SetTextColor(name.r, name.g, name.b)
    row.number:SetFont(font, size, "OUTLINE")
    row.number:SetTextColor(number.r, number.g, number.b)
end

local function Layout()
    local step, at = Get("TextSize") * LINE, 0
    if Get("Grow") ~= "UP" then step = -step end
    for _, count in ipairs(showing) do
        if count.screen and at < Get("Max") then
            local row = count.row or table.remove(spare) or NewRow()
            count.row = row
            Style(row, count)
            row.icon:SetTexture(C_Spell.GetSpellTexture(count.sid))
            row.name:SetText(count.text)
            row.number:SetText(count.number or "")
            row:SetPoint("CENTER", 0, at * step)
            row:Show()
            at = at + 1
        else
            Release(count)
        end
    end
end

-- The number due as the ability's own call plays is left out, and two abilities do not talk over each other.
local function Say(count, number)
    if not count.voice or (count.call and number <= count.call and number > count.call - 1) then return end
    local now = GetTime()
    if now - saidAt < VOICE_GAP then return end
    saidAt = now
    Reminders.Speak(tostring(number))
end

local Sample

local function Tick()
    local now = GetTime()
    for i = #showing, 1, -1 do
        if showing[i].ends <= now then Countdown.Stop(showing[i].key) end
    end
    if not showing[1] then
        if not preview then return anchor:Hide() end
        if not next(counts) then Sample() end
        return
    end
    for _, count in ipairs(showing) do
        local number = math.min(Get("From"), math.ceil(count.ends - now))
        if number ~= count.number then
            count.number = number
            if count.row then count.row.number:SetText(number) end
            Say(count, number)
        end
    end
end

local function Place()
    local pos = Get("Pos") or DEFAULT_POS
    anchor:SetSize(ANCHOR_WIDTH, Get("TextSize"))
    Reminders.Stage.Place(anchor, pos)
end

local function Build()
    if anchor then return end
    anchor = CreateFrame("Frame", nil, UIParent)
    anchor:SetFrameStrata("HIGH")
    anchor:SetMovable(true)
    anchor:SetClampedToScreen(true)
    anchor.mover = UI.AttachMover(anchor, "Ability Countdown", function(pos) S.Set("countdownPos", pos) end, PAGE)
    anchor:SetScript("OnUpdate", Tick)
    Place()
end

local function Begin(count)
    count.timer, count.showing = nil, true
    Build()
    showing[#showing + 1] = count
    table.sort(showing, Sooner)
    Layout()
    anchor:Show()
    Tick()
end

local function Wait(count, length)
    count.ends = GetTime() + length
    counts[count.key] = count
    count.timer = C_Timer.NewTimer(math.max(0, length - Get("From")), function() Begin(count) end)
end

local function Leave(count)
    if count.timer then
        count.timer:Cancel()
        count.timer = nil
    end
    if count.showing then
        count.showing = nil
        tDeleteItem(showing, count)
        Release(count)
        Layout()
    end
end

function Sample()
    for i, sample in ipairs(SAMPLES) do
        Wait({ key = "sample" .. i, sid = sample[1], text = C_Spell.GetSpellName(sample[1]), kind = sample[3],
            screen = true }, sample[2])
    end
end

-- key: the bar it belongs to. lead: how long before the hit the ability's own call comes. Returns whether it counts.
function Countdown.Start(key, sid, binding, length, lead)
    Countdown.Stop(key)
    local mode = binding and binding.countdown or S.Get("countdown")
    if preview or not S.Get("enabled") or not (SCREEN[mode] or VOICE[mode]) then return false end
    local talks = S.Get("soundOn") or S.Get("voiceOn") or (binding and (binding.sound or binding.mode == "sound"))
    Wait({ key = key, sid = sid, text = binding and binding.countdownText or C_Spell.GetSpellName(sid),
        screen = SCREEN[mode], voice = VOICE[mode], call = talks and lead }, length)
    return true
end

function Countdown.Stop(key)
    local count = counts[key]
    if not count then return end
    counts[key] = nil
    Leave(count)
end

function Countdown.StopAll()
    for key in pairs(counts) do Countdown.Stop(key) end
end

function Countdown.Pause(key)
    local count = counts[key]
    if not count or count.left then return end
    count.left = count.ends - GetTime()
    Leave(count)
end

function Countdown.Resume(key)
    local count = counts[key]
    if not (count and count.left) then return end
    local left = count.left
    count.left = nil
    Wait(count, left)
end

-- A boss mod corrected how long the bar has left.
function Countdown.Retime(key, length)
    local count = counts[key]
    if not count then return end
    if count.left then
        count.left = length
    else
        Leave(count)
        Wait(count, length)
    end
end

local function OnScreen()
    if SCREEN[S.Get("countdown")] then return true end
    local bindings = ns.DB().abilityBindings
    for _, boss in pairs(bindings and bindings[tostring(ns.CurrentSpec())] or {}) do
        for _, binding in pairs(boss) do
            if SCREEN[binding.countdown] then return true end
        end
    end
    return false
end

local function On() return S.Get("enabled") and OnScreen() end

local function Unlock(staged)
    if preview or not (staged or On()) then return end
    Countdown.StopAll()
    preview = true
    Build()
    anchor:Show()
    anchor.mover:SetShown(not staged)
    Sample()
end

local function Lock()
    if not preview then return end
    preview = false
    Countdown.StopAll()
    anchor.mover:Hide()
    anchor:Hide()
end

local function Extent()
    local size = Get("TextSize")
    local width, rest = Reminders.Stage.TextWidth(size, SAMPLE_LETTERS) / 2,
        (math.min(#SAMPLES, Get("Max")) - 1) * size * LINE
    local up = Get("Grow") == "UP"
    return width, width, size / 2 + (up and rest or 0), size / 2 + (up and 0 or rest)
end

local function Restyle()
    if not S.Get("enabled") then Countdown.StopAll() end
    if not anchor then return end
    Place()
    Layout()
end

S.OnChange(function(key)
    if key == "enabled" or key == "fontName" or key:find("^countdown") or key:find("^ability") then Restyle() end
end)
ns.OnApply(Restyle)
hooksecurefunc(ns, "ShowUnlockMode", function() Unlock() end)
hooksecurefunc(ns, "HideUnlockMode", Lock)
Reminders.Stage.Add("countdown", { On = On, Show = Unlock, Hide = Lock, Frame = function() return anchor end,
    Extent = Extent })
