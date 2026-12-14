-- Timeline.lua: the boss abilities each encounter's timeline bars are recognised by, from our own PTR recordings.
-- [encounterID] = { [difficultyID] = { { spellID = n, durations = { seconds, ... } }, ... } }; difficulty 0 covers the rest.
local ns = _G.NaowhSmartReminders

ns.Reminders.TIMELINE = {}
