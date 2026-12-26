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
    iconSize = 72,
    textSize = 24,
    textSide = "RIGHT",
    bossSource = "timeline",
    hideOnCast = false,
    castTargetBoss = false,
    calloutCountdown = "RING",
    calloutFramed = false,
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
    barTexture = "",
    barFillFrom = "LEFT",
    barCountdown = "EMPTY",
    barIconSide = "LEFT",
    barGap = 3,
    barBorder = 1,
    barNameFont = "",
    barTimeFont = "",
    barTimeSize = 100,
    barOutline = "OUTLINE",
    barNameColor = { r = 1, g = 1, b = 1 },
    barTimeColor = { r = 1, g = 1, b = 1 },
    barBackColor = ns.THEME.bg,
    barBackOpacity = 80,
    barBorderColor = ns.THEME.line,
    hideTank = "DAMAGE",
    abilityColors = false,
    abilityTankColor = { r = 0.96, g = 0.45, b = 0.2 },
    abilityGroupColor = { r = 0.3, g = 0.75, b = 0.45 },
    abilityPlayerColor = { r = 0.9, g = 0.3, b = 0.3 },
    abilityMoveColor = { r = 0.3, g = 0.6, b = 0.95 },
    abilityStopColor = { r = 0.7, g = 0.4, b = 0.95 },
    abilityAddsColor = { r = 0.85, g = 0.45, b = 0.7 },
    abilityOtherColor = { r = 0.55, g = 0.58, b = 0.62 },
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
    onYou = false,
    onYouSize = 56,
    onYouTextSize = 20,
    onYouName = true,
    onYouTime = true,
    onYouColor = { r = 1, g = 0.3, b = 0.2 },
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
    countdown = "none",
    countdownFrom = 5,
    countdownIcon = true,
    countdownTextSize = 32,
    countdownMax = 3,
    countdownGrow = "UP",
    countdownNameColor = { r = 1, g = 1, b = 1 },
    countdownNumberColor = { r = 1, g = 0.8, b = 0.2 },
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

function Reminders.GameTimelineHidden()
    return not C_CVar.GetCVarBool("encounterTimelineEnabled")
end

function Reminders.GameWarningsHidden()
    return ns.AccountSettings().gameWarningsHidden == true
end

function Reminders.GameSoundsMuted()
    return ns.AccountSettings().muteNpcDialogue == true
end

function Reminders.SetGameSoundsMuted(on)
    ns.AccountSettings().muteNpcDialogue = on and true or nil
end
