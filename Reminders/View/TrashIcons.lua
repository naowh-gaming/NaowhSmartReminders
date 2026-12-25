-- TrashIcons.lua: the timed casts of a trash mob as cooldown icons above its nameplate.
local ns = _G.NaowhSmartReminders

local GetTime = GetTime

local Reminders = ns.Reminders
local S = Reminders.Settings
local T = ns.THEME

local GAP = 3

local TrashIcons = {}
Reminders.TrashIcons = TrashIcons

local rows, spare = {}, {}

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
        local plate = C_NamePlate.GetNamePlateForUnit(unit)
        if not plate then return end
        row = table.remove(spare) or CreateFrame("Frame", nil, UIParent)
        row.icons = row.icons or {}
        row.spells, row.due, row.from = {}, {}, {}
        row:SetParent(plate)
        row:SetPoint("BOTTOM", plate, "TOP", 0, 2)
        row:Show()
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

S.OnChange(function(key)
    if key == "trashIconSize" then
        for _, row in pairs(rows) do Layout(row) end
    elseif not TrashIcons.Enabled() then
        for unit in pairs(rows) do TrashIcons.Clear(unit) end
    end
end)
