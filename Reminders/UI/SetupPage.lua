-- SetupPage.lua: Reminders > Setup, the profile's reminder settings.
local ns = _G.NaowhSmartReminders

local Settings = ns.Shared.Settings
local Reminders = ns.Reminders
local S = Reminders.Settings

local SECONDS = "s"
local PERCENT = "%"
local TEXT_SIDES = { { TOP = "Above the Icon", BOTTOM = "Below the Icon", LEFT = "Left of the Icon",
    RIGHT = "Right of the Icon" }, { "TOP", "BOTTOM", "LEFT", "RIGHT" } }
local BOSS_SOURCES = { { timeline = "The Game's Boss Timeline", bigwigs = "BigWigs", dbm = "DBM" },
    { "timeline", "bigwigs", "dbm" } }
local GROW = { { UP = "Up", DOWN = "Down" }, { "UP", "DOWN" } }
local MOVES = { { DOWN = "Down", UP = "Up", LEFT = "Left", RIGHT = "Right" }, { "DOWN", "UP", "LEFT", "RIGHT" } }
local NAME_SIDES = { { AFTER = "Right or Below", BEFORE = "Left or Above", NONE = "Hidden" },
    { "AFTER", "BEFORE", "NONE" } }
local TEXT_ON = ns.L("On")
local TEXT_OFF = ns.L("Off")
local TEXT_SHOWN = ns.L("%s, %s")
local TEXT_ICON = ns.L("Icon")
local TEXT_TEXT = ns.L("Text")
local TEXT_NOTHING = ns.L("Nothing shown")
local TEXT_SOUND = ns.L("Sound")
local TEXT_VOICE = ns.L("Voice")
local TEXT_SILENT = ns.L("Silent")

local function DisplaySummary(store)
    local icon, text = store.Get("showIcon"), store.Get("showText")
    if icon and text then return TEXT_SHOWN:format(TEXT_ICON, TEXT_TEXT) end
    if icon then return TEXT_ICON end
    if text then return TEXT_TEXT end
    return TEXT_NOTHING
end

local function SoundSummary(store)
    local sound, voice = store.Get("soundOn") or store.Get("tankHitSound"), store.Get("voiceOn")
    if sound and voice then return TEXT_SHOWN:format(TEXT_SOUND, TEXT_VOICE) end
    if sound then return TEXT_SOUND end
    if voice then return TEXT_VOICE end
    return TEXT_SILENT
end

local page = Settings.Page("Smart Reminders/Setup", S)

page:Card({
    id = "reminders", name = "Smart Reminders", order = 10, switch = "enabled",
    help = "Shows which defensive to press when a boss ability is about to land: the highest one on your "
        .. "list that you have talented and off cooldown. Saved with this profile.",
    summary = function(store) return store.Get("enabled") and TEXT_ON or TEXT_OFF end,
    rows = {
        { key = "bossSource", label = "Boss Timers From", choice = BOSS_SOURCES,
          help = "Where reminders take boss timings from. BigWigs or DBM is only used while it is installed; "
              .. "otherwise the game's own boss timeline is." },
        { key = "leadTime", label = "Warn This Many Seconds Early", slider = { 1, 5, 1 }, unit = SECONDS,
          help = "How long before the hit the reminder fires. Every defensive uses this unless a boss ability "
              .. "sets its own." },
        { key = "coveredSkip", label = "Skip When Already Covered", toggle = true,
          help = "Stays quiet when one of your defensives is already up as the warning fires." },
        { key = "coveredCastWindow", label = "Your Own Cast Covers You For", slider = { 0, 15, 1 },
          unit = SECONDS,
          help = "How long after you press a defensive the reminders stay quiet. 0 warns on every hit." },
        { label = "Healer Reminders", toggle = true, always = true,
          get = Reminders.HealerRemindersEnabled, set = function(on) Reminders.SetHealerRemindersEnabled(on) end,
          help = "Shows reminders marked Healer Reminder. For every character and profile; imports leave it "
              .. "alone." },
    },
})

page:Card({
    id = "display", name = "Icon and Text", order = 20,
    help = "What the reminder shows on screen, how big, and for how long.",
    summary = DisplaySummary,
    rows = {
        { key = "showIcon", label = "Show Icon", toggle = true, help = "The icon of the defensive to press." },
        { key = "showText", label = "Show Text Call Out", toggle = true,
          help = "Writes the defensive's name on screen, or your fallback line when nothing is up." },
        { key = "cdmGlow", label = "Glow It on the Cooldown Manager", toggle = true,
          help = "Also glows the defensive on the game's Cooldown Manager, when it is placed there." },
        { key = "lingerSec", label = "Display Duration", slider = { 1, 15, 1 }, unit = SECONDS,
          help = "How long the icon and text stay up." },
        { key = "hideOnCast", label = "Hide After Casting", toggle = true,
          help = "Hides the reminder as soon as you cast the defensive it called." },
        { key = "castTargetBoss", label = "Show Who a Boss Cast Targets", toggle = true,
          help = "While a reminder is up and a boss starts a cast aimed at a player, writes that player's "
              .. "name beside it in their class colour. Only for casts the game names a target for." },
        { key = "hitBar", label = "Show Countdown Bar", toggle = true,
          help = "Shows a bar under the icon that runs out as the boss hit lands." },
        Settings.Group("Size"),
        { key = "iconSize", label = "Icon Size", slider = { 32, 128, 1 }, needs = "showIcon" },
        { key = "textSize", label = "Text Size", slider = { 10, 40, 1 }, needs = "showText" },
        { key = "textSide", label = "Text Position", choice = TEXT_SIDES, needs = "showText",
          help = "Which side of the icon the text sits on." },
        { key = "fontName", label = "Font", font = true, needs = "showText" },
        Settings.Group("Text Color"),
        { key = "defensiveTextColorOn", label = "Color the Text", toggle = true, needs = "showText",
          help = "Colors the defensive's name. Off leaves it white." },
        { key = "defensiveTextColor", label = "Text Color", colour = true, needs = "defensiveTextColorOn" },
    },
})

page:Card({
    id = "sound", name = "Sounds and Voice", order = 30,
    help = "A sound when a boss ability is coming, and a voice that says which defensive to press.",
    summary = SoundSummary,
    rows = {
        { key = "soundOn", label = "Play a Sound", toggle = true,
          help = "Plays a sound when a boss ability is coming." },
        { key = "tankHitSound", label = "Play a Sound on Every Tank Hit", toggle = true,
          help = "The game plays the Alert Sound as any tank hit comes up on its boss timeline, including "
              .. "abilities you have not added. It plays at most once per boss fight, and sound files only: "
              .. "built-in game sounds cannot be used.",
          needs = function() return Reminders.BossModSource() == nil end,
          why = "Tank hit sounds follow the game's own boss timeline, and Boss Timers From is set to a boss mod." },
        { key = "soundKey", label = "Alert Sound", sound = true,
          needs = function() return S.Get("soundOn") or S.Get("tankHitSound") end,
          why = "Turn on Play a Sound or Play a Sound on Every Tank Hit first." },
        { key = "voiceOn", label = "Speak Which Defensive to Use", toggle = true,
          help = "Says the defensive it picked, or your fallback line when nothing is up." },
        { key = "voiceVol", label = "Voice Volume", slider = { 0, 100, 5 }, unit = PERCENT, needs = "voiceOn" },
        { key = "ttsVoiceID", label = "Voice", choice = ns.TTSVoiceChoices, needs = "voiceOn",
          help = "Game Default follows the game's Text to Speech options; any other voice is for these "
              .. "reminders only." },
        { label = "Mute Game Sounds", toggle = true, always = true,
          get = Reminders.GameSoundsMuted, set = function(on) Reminders.SetGameSoundsMuted(on) end,
          help = "Mutes every sound the game plays: NPC dialogue, spell effects, music and ambience. Text to "
              .. "speech, pings and sounds that come with addons still play, so the game's Dialog channel can "
              .. "stay on for the voice. Muting and restoring take a while after you change it. For every "
              .. "character and profile." },
    },
})

page:Card({
    id = "trashIcons", name = "Trash Cooldowns on Nameplates", order = 35, switch = "trashIcons",
    help = "Shows an icon above a trash mob for each cast Smart Reminders times, counting down to the next one. "
        .. "The icons appear once a mob's first casts have told it which mob it is, and get a border when the "
        .. "cast is due. Season 3 dungeons except Iron Docks.",
    summary = function(store) return store.Get("trashIcons") and TEXT_ON or TEXT_OFF end,
    rows = {
        { key = "trashIconSize", label = "Icon Size", slider = { 12, 64, 1 } },
    },
})

local TEXT_SIZES = { 8, 48, 1 }

page:Card({
    id = "bossTrack", name = "Boss Timeline", order = 36, switch = "bossTrack",
    help = "Shows a boss's next abilities as icons that slide along a track and reach the end as they land. "
        .. "Works on every boss the game has a timeline for. The game's own timeline has its own switch in the "
        .. "game's Options. Move the track in the HUD Editor.",
    summary = function(store) return store.Get("bossTrack") and TEXT_ON or TEXT_OFF end,
    rows = {
        { key = "bossTrackSeconds", label = "Look Ahead", slider = { 5, 60, 1 }, unit = SECONDS,
          help = "An ability joins the track when it is this close." },
        { key = "bossTrackRoles", label = "Show Role and Danger Icons", toggle = true,
          help = "The game's own icons for who an ability concerns, such as tanks or healers." },
        { key = "bossTrackMark", label = "Line This Far From the End", slider = { 0, 15, 1 }, unit = SECONDS,
          help = "Countdowns past the line change color. 0 turns it off." },
        Settings.Group("Layout"),
        { key = "bossTrackDirection", label = "Icons Move", choice = MOVES },
        { key = "bossTrackName", label = "Ability Name", choice = NAME_SIDES,
          help = "Beside the icon on a track that runs up or down, above or below it on one that runs sideways." },
        { key = "bossTrackLength", label = "Track Length", slider = { 100, 1000, 10 } },
        { key = "bossTrackThickness", label = "Track Thickness", slider = { 1, 40, 1 } },
        { key = "bossTrackIconSize", label = "Icon Size", slider = { 16, 80, 1 } },
        { key = "bossTrackTextSize", label = "Name Size", slider = { 8, 32, 1 } },
        { key = "bossTrackTimeSize", label = "Countdown Size", slider = { 8, 32, 1 } },
        Settings.Group("Color"),
        { key = "bossTrackColor", label = "Track", colour = true },
        { key = "bossTrackMarkColor", label = "Line", colour = true },
    },
})

page:Card({
    id = "castBars", name = "Enemy Cast Bars", order = 37, switch = "castBars",
    help = "Shows a bar for every enemy casting near you in a dungeon, in one stack. A cast needs its mob's "
        .. "nameplate on screen. Move the stack in the HUD Editor.",
    summary = function(store) return store.Get("castBars") and TEXT_ON or TEXT_OFF end,
    rows = {
        { key = "castBarTarget", label = "Show Who a Cast Targets", toggle = true,
          help = "Writes the targeted player's name in their class colour. Only for casts the game names a "
              .. "target for." },
        { key = "castBarAimed", label = "Outline Casts Aimed at You", toggle = true },
        { key = "castBarMarker", label = "Show Raid Markers", toggle = true },
        { key = "castBarLieutenants", label = "Show Miniboss Casts", toggle = true },
        { key = "castBarBosses", label = "Show Boss Casts", toggle = true },
        Settings.Group("Layout"),
        { key = "castBarMax", label = "Most Bars at Once", slider = { 1, 10, 1 } },
        { key = "castBarGrow", label = "Grow", choice = GROW },
        { key = "castBarWidth", label = "Width", slider = { 100, 600, 10 } },
        { key = "castBarHeight", label = "Height", slider = { 12, 60, 1 } },
        { key = "castBarTextSize", label = "Text Size", slider = { 8, 32, 1 } },
        Settings.Group("Color"),
        { key = "castBarColor", label = "Can Be Interrupted", colour = true },
        { key = "castBarLockedColor", label = "Cannot Be Interrupted", colour = true },
        { key = "castBarKick", label = "Show When Your Interrupt Is Down", toggle = true,
          help = "Colors the casts you could interrupt differently while your own interrupt is on cooldown." },
        { key = "castBarKickColor", label = "Your Interrupt Is Down", colour = true, needs = "castBarKick" },
    },
})

page:Card({
    id = "kickBars", name = "Party Interrupts", order = 38, switch = "kickBars",
    help = "Shows who just interrupted what in a dungeon, for 15 seconds each, with your own interrupt's "
        .. "cooldown on top. The game does not say when a group member's interrupt is ready, or that one "
        .. "missed. Move the stack in the HUD Editor.",
    summary = function(store) return store.Get("kickBars") and TEXT_ON or TEXT_OFF end,
    rows = {
        { key = "kickBarOwn", label = "Show Your Own Interrupt", toggle = true,
          help = "Keeps a bar for your interrupt that is full when it is ready." },
        { key = "kickBarMarker", label = "Show Raid Markers", toggle = true,
          help = "The marker of the mob that was interrupted." },
        Settings.Group("Layout"),
        { key = "kickBarMax", label = "Most Bars at Once", slider = { 1, 10, 1 } },
        { key = "kickBarGrow", label = "Grow", choice = GROW },
        { key = "kickBarWidth", label = "Width", slider = { 100, 600, 10 } },
        { key = "kickBarHeight", label = "Height", slider = { 12, 60, 1 } },
        { key = "kickBarTextSize", label = "Text Size", slider = { 8, 32, 1 } },
    },
})

page:Card({
    id = "phaseBars", name = "Phase Warnings", order = 39, switch = "phaseBars",
    help = "Counts a dungeon boss's health down to its next phase ability, for the bosses that have one: "
        .. "Emberon, Gemellus and Fleshrender Nok'gar. The game hides boss health from addons, so this can "
        .. "be shown but cannot play a sound. Move the bar in the HUD Editor.",
    summary = function(store) return store.Get("phaseBars") and TEXT_ON or TEXT_OFF end,
    rows = {
        { key = "phaseBarLead", label = "Show This Much Health Early", slider = { 2, 15, 1 }, unit = PERCENT,
          help = "How much health the boss still has to lose before the phase when the bar appears." },
        Settings.Group("Layout"),
        { key = "phaseBarWidth", label = "Width", slider = { 100, 600, 10 } },
        { key = "phaseBarHeight", label = "Height", slider = { 12, 60, 1 } },
        { key = "phaseBarTextSize", label = "Text Size", slider = { 8, 32, 1 } },
        Settings.Group("Color"),
        { key = "phaseBarColor", label = "When It Appears", colour = true },
        { key = "phaseBarNearColor", label = "When the Phase Starts", colour = true },
    },
})

page:Card({
    id = "raidDisplays", name = "Raid Reminder Displays", order = 40,
    help = "How big each raid and dungeon reminder display is. Move them in the HUD Editor.",
    rows = {
        Settings.Group("Message"),
        { key = "raidReminderTextWidth", label = "Width", slider = { 60, 800, 10 } },
        { key = "raidReminderTextFontSize", label = "Text Size", slider = TEXT_SIZES },
        Settings.Group("Timer"),
        { key = "raidReminderTimerTextSize", label = "Caption Size", slider = TEXT_SIZES },
        { key = "raidReminderTimerNumberSize", label = "Number Size", slider = { 12, 96, 1 } },
        Settings.Group("Icon"),
        { key = "raidReminderIconSize", label = "Size", slider = { 16, 200, 1 } },
        { key = "raidReminderIconTextSize", label = "Text Size", slider = TEXT_SIZES },
        Settings.Group("Bar"),
        { key = "raidReminderBarWidth", label = "Width", slider = { 60, 600, 10 } },
        { key = "raidReminderBarHeight", label = "Height", slider = { 6, 60, 1 } },
        { key = "raidReminderBarTextSize", label = "Text Size", slider = TEXT_SIZES },
        Settings.Group("Circle"),
        { key = "raidReminderCircleSize", label = "Size", slider = { 20, 200, 1 } },
        { key = "raidReminderCircleThickness", label = "Thickness", slider = { 2, 40, 1 } },
        { key = "raidReminderCircleTextSize", label = "Text Size", slider = TEXT_SIZES },
    },
})
