-- Phases.lua: boss abilities that start at a share of the boss's health.
-- [encounterID] = { spellID = n, unit = boss unit, at = { health percent, lowest first } }
local ns = _G.NaowhSmartReminders

ns.Reminders.PHASES = {
    [2558] = { spellID = 368990, unit = "boss1", at = { 33, 67 } }, -- Emberon: Purging Flames
    [3073] = { spellID = 1223847, unit = "boss1", at = { 50 } }, -- Gemellus: Triplicate
    [1749] = { spellID = 175755, unit = "boss2", at = { 60 } }, -- Fleshrender Nok'gar: Dismount
}
