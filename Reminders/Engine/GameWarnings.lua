-- GameWarnings.lua: hides the game's own boss timeline and boss warnings.
local ns = _G.NaowhSmartReminders

local Reminders = ns.Reminders

function Reminders.SetGameTimelineHidden(on)
    C_CVar.SetCVar("encounterTimelineEnabled", on and "0" or "1")
end

-- Turning off the encounterWarningsEnabled CVar instead would also silence every sound set with SetEventSound.
local function Hide()
    if not Reminders.GameWarningsHidden() then return end
    C_EncounterWarnings.SetWarningsShown(false)
    C_EncounterWarnings.SetPlayCustomSoundsWhenHidden(true)
end

function Reminders.SetGameWarningsHidden(on)
    ns.AccountSettings().gameWarningsHidden = on and true or nil
    if on then Hide() else C_EncounterWarnings.SetWarningsShown(true) end
end

ns.OnApply(Hide)
