-- Settings.lua: the reminders' profile settings (profiles[name].tankReminder) and their defaults.
local ns = _G.NaowhSmartReminders

local DEFAULTS = {
    enabled = false,
    showIcon = false,
    showText = false,
    soundOn = false,
    soundKey = "none",
    tankHitSound = false,
    fallbackOn = false,
    coveredSkip = true,
    coveredCastWindow = 6,
    leadTime = 3,
    lingerSec = 3,
    cdmGlow = false,
    voiceOn = false,
    voiceNone = "Call for external",
    externalChat = false,
    voiceVol = 100,
    iconSize = 64,
    textSize = 21,
    textSide = "BOTTOM",
    bossSource = "timeline",
    hideOnCast = false,
    castTargetBoss = false,
    hitBar = false,
    fontName = "",
    ttsVoiceID = "",
    defensiveTextColorOn = false,
    defensiveTextColor = { r = 1, g = 1, b = 1, a = 1 },
    raidReminderTextWidth = 320,
    raidReminderTextFontSize = 16,
    raidReminderTimerTextSize = 11,
    raidReminderTimerNumberSize = 26,
    raidReminderIconSize = 48,
    raidReminderIconTextSize = 12,
    raidReminderBarWidth = 240,
    raidReminderBarHeight = 16,
    raidReminderBarTextSize = 12,
    raidReminderCircleSize = 56,
    raidReminderCircleThickness = 10,
    raidReminderCircleTextSize = 12,
    trashIcons = false,
    trashIconSize = 24,
}

local Reminders = {}
ns.Reminders = Reminders

Reminders.DEFAULTS = DEFAULTS
Reminders.Settings = ns.UI.ModuleSettings("tankReminder", DEFAULTS)

function Reminders.HealerRemindersEnabled()
    return ns.AccountSettings().healerRemindersEnabled ~= false
end

function Reminders.SetHealerRemindersEnabled(on)
    ns.AccountSettings().healerRemindersEnabled = on and true or false
end

function Reminders.GameSoundsMuted()
    return ns.AccountSettings().muteNpcDialogue == true
end

function Reminders.SetGameSoundsMuted(on)
    ns.AccountSettings().muteNpcDialogue = on and true or nil
end
