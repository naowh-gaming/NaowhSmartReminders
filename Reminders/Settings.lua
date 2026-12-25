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
    voicePack = "NaowhUI_Media",
    appearance = "",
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
    trashBars = false,
    trashBarMax = 6,
    trashBarGrow = "DOWN",
    trashBarWidth = 220,
    trashBarHeight = 20,
    trashBarTextSize = 12,
    trashBarMarker = true,
    trashBarColor = { r = 0.25, g = 0.5, b = 0.75 },
    trashBarReadyColor = { r = 0.85, g = 0.3, b = 0.2 },
    trashIcons = false,
    trashIconSize = 24,
    bossTrack = false,
    bossTrackSeconds = 20,
    bossTrackDirection = "DOWN",
    bossTrackName = "AFTER",
    bossTrackRoles = true,
    bossTrackMark = 5,
    bossTrackLength = 320,
    bossTrackThickness = 6,
    bossTrackIconSize = 36,
    bossTrackTextSize = 14,
    bossTrackTimeSize = 15,
    bossTrackColor = { r = 0.1, g = 0.1, b = 0.1 },
    bossTrackMarkColor = { r = 1, g = 0.8, b = 0.2 },
    bossCast = false,
    bossCastShape = "RING",
    bossCastIcon = true,
    bossCastName = true,
    bossCastTime = true,
    bossCastSize = 170,
    bossCastWidth = 280,
    bossCastHeight = 28,
    bossCastTextSize = 14,
    bossCastColor = { r = 0.95, g = 0.65, b = 0.15 },
    bossCastWarn = false,
    bossCastWarnColor = { r = 0.9, g = 0.15, b = 0.15 },
    dialogue = false,
    dialogueRemember = true,
    dialogueOnly = false,
    castBars = false,
    castBarWidth = 240,
    castBarHeight = 22,
    castBarTextSize = 12,
    castBarMax = 5,
    castBarGrow = "UP",
    castBarTarget = true,
    castBarAimed = true,
    castBarMarker = true,
    castBarLieutenants = true,
    castBarBosses = true,
    castBarColor = { r = 0.85, g = 0.55, b = 0.15 },
    castBarLockedColor = { r = 0.5, g = 0.5, b = 0.5 },
    castBarKick = true,
    castBarKickColor = { r = 0.35, g = 0.45, b = 0.8 },
    kickBars = false,
    kickBarWidth = 200,
    kickBarHeight = 20,
    kickBarTextSize = 12,
    kickBarMax = 6,
    kickBarGrow = "DOWN",
    kickBarOwn = true,
    kickBarMarker = true,
    phaseBars = false,
    phaseBarLead = 5,
    phaseBarWidth = 240,
    phaseBarHeight = 24,
    phaseBarTextSize = 13,
    phaseBarMax = 1,
    phaseBarMarker = false,
    phaseBarColor = { r = 0.9, g = 0.7, b = 0.15 },
    phaseBarNearColor = { r = 0.85, g = 0.2, b = 0.15 },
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
