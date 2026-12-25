-- TrashIcons.lua: the timed casts of a trash mob as cooldown icons above its nameplate.
local ns = _G.NaowhSmartReminders

local GetTime = GetTime

local Reminders = ns.Reminders
local S = Reminders.Settings
local T = ns.THEME

local GAP = 3
local PLATE_GAP = 2

local TrashIcons = {}
Reminders.TrashIcons = TrashIcons

local PLATE_W, PLATE_H, HEALTH_H = 130, 32, 10
local SAMPLE_LOOP = 8
local SAMPLES = { { spellID = 133, first = 1 }, { spellID = 116, first = 2 } }
local HEALTH = { r = 0.75, g = 0.22, b = 0.2 }
local TEXT_ENEMY = ns.L("Enemy")

local rows, spare = {}, {}
local plate, sample, sampleTimer

local function Icon(row, index)
    local icon = row.icons[index]
    if icon then return icon end
    icon = CreateFrame("Frame", nil, row)
    icon.texture = icon:CreateTexture(nil, "ARTWORK")
    icon.texture:SetAllPoints()
    icon.texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon.ready = ns.Solid(icon, "BACKGROUND", T.accent, 1)
    icon.ready:SetPoint("TOPLEFT", -2, 2)
    icon.ready:SetPoint("BOTTOMRIGHT", 2, -2)
    icon.cooldown = CreateFrame("Cooldown", nil, icon, "CooldownFrameTemplate")
    icon.cooldown:SetAllPoints()
    icon.cooldown:SetDrawEdge(false)
    icon.cooldown:SetScript("OnCooldownDone", function() icon.ready:Show() end)
    row.icons[index] = icon
    return icon
end

local function Layout(row)
    local size = S.Get("trashIconSize")
    table.sort(row.spells, function(a, b) return a.first < b.first end)
    row:SetSize(math.max(1, #row.spells * (size + GAP) - GAP), size)
    for i, spell in ipairs(row.spells) do
        local icon, at = Icon(row, i), row.due[spell.spellID]
        icon:SetSize(size, size)
        icon:SetPoint("LEFT", (i - 1) * (size + GAP), 0)
        icon.texture:SetTexture(C_Spell.GetSpellTexture(spell.spellID))
        local left = at - GetTime()
        icon.ready:SetShown(left <= 0)
        if left > 0 then
            icon.cooldown:SetCooldown(row.from[spell.spellID], at - row.from[spell.spellID])
        else
            icon.cooldown:Clear()
        end
        icon:Show()
    end
    for i = #row.spells + 1, #row.icons do row.icons[i]:Hide() end
end

local function NewRow(owner)
    local row = table.remove(spare) or CreateFrame("Frame", nil, UIParent)
    row.icons = row.icons or {}
    row.spells, row.due, row.from = {}, {}, {}
    row:SetParent(owner)
    row:SetPoint("BOTTOM", owner, "TOP", 0, PLATE_GAP)
    row:Show()
    return row
end

function TrashIcons.Enabled()
    return S.Get("enabled") and S.Get("trashIcons")
end

function TrashIcons.Clear(unit)
    local row = rows[unit]
    if not row then return end
    rows[unit] = nil
    row:Hide()
    row:ClearAllPoints()
    row:SetParent(UIParent)
    spare[#spare + 1] = row
end

-- at: when the spell is next expected. A spell cast only once leaves the row when it has been.
function TrashIcons.Set(unit, spell, at)
    if not TrashIcons.Enabled() or Reminders.SkipsTank(spell.spellID) then return end
    local row = rows[unit]
    if not row then
        local owner = C_NamePlate.GetNamePlateForUnit(unit)
        if not owner then return end
        row = NewRow(owner)
        rows[unit] = row
    end
    local id = spell.spellID
    if not row.due[id] then row.spells[#row.spells + 1] = spell end
    row.due[id], row.from[id] = at, GetTime()
    if at <= GetTime() and not spell.cd then
        row.due[id] = nil
        tDeleteItem(row.spells, spell)
    end
    Layout(row)
end

-- A made-up nameplate for the options window's stage: one cast is due, the other is on its way.
local function Sample()
    local now = GetTime()
    sample.due[SAMPLES[1].spellID], sample.from[SAMPLES[1].spellID] = now, now
    sample.due[SAMPLES[2].spellID], sample.from[SAMPLES[2].spellID] = now + SAMPLE_LOOP, now
    Layout(sample)
end

local function BuildPlate()
    plate = CreateFrame("Frame", nil, UIParent)
    plate:SetSize(PLATE_W, PLATE_H)
    local name = ns.Font(plate, 12, "OUTLINE")
    name:SetPoint("TOP", 0, -3)
    name:SetText(TEXT_ENEMY)
    local health = ns.Solid(plate, "ARTWORK", HEALTH, 1)
    health:SetPoint("BOTTOMLEFT")
    health:SetPoint("BOTTOMRIGHT")
    health:SetHeight(HEALTH_H)
    sample = NewRow(plate)
    sample.spells = SAMPLES
end

Reminders.Stage.Add("trashIcons", {
    On = TrashIcons.Enabled,
    Show = function()
        if not plate then BuildPlate() end
        plate:Show()
        Sample()
        sampleTimer = C_Timer.NewTicker(SAMPLE_LOOP, Sample)
    end,
    Hide = function()
        sampleTimer:Cancel()
        plate:Hide()
    end,
    Frame = function() return plate end,
    Extent = function()
        local size = S.Get("trashIconSize")
        local side = math.max(PLATE_W, #SAMPLES * (size + GAP)) / 2
        return side, side, PLATE_H / 2 + PLATE_GAP + size, PLATE_H / 2
    end,
})

S.OnChange(function(key)
    if key == "trashIconSize" then
        if sample then Layout(sample) end
        for _, row in pairs(rows) do Layout(row) end
    elseif not TrashIcons.Enabled() then
        for unit in pairs(rows) do TrashIcons.Clear(unit) end
    end
end)
