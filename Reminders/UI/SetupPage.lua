-- SetupPage.lua: the profile's reminder settings, whose cards the General and Your Screen pages share out.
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
local TANK_HIDERS = { { NONE = "Never", DAMAGE = "When I Deal Damage", BOTH = "Unless I Tank" },
    { "NONE", "DAMAGE", "BOTH" } }
local SHAPES = { { RING = "A Ring", BAR = "A Bar" }, { "RING", "BAR" } }
local ICON_SIDES = { { LEFT = "Left", RIGHT = "Right", NONE = "Hidden" }, { "LEFT", "RIGHT", "NONE" } }
local FILLS = { { LEFT = "The Left", RIGHT = "The Right" }, { "LEFT", "RIGHT" } }
local COUNTDOWNS = { { EMPTY = "Empty", FILL = "Fill Up" }, { "EMPTY", "FILL" } }
local TEXT_REMINDERS_FONT = ns.L("Same as the Reminders")
local CALLOUT_COUNTS = { { RING = "A Ring", NUMBER = "A Number", BAR = "A Bar", NONE = "Off" },
    { "RING", "NUMBER", "BAR", "NONE" } }
local COUNTS = { { none = "Off", screen = "On Screen", voice = "Aloud", both = "On Screen and Aloud" },
    { "none", "screen", "voice", "both" } }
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
          help = "Where reminders take boss timings from. BigWigs or DBM is only used while it is installed and "
              .. "has timers for the boss; otherwise the game's own boss timeline is." },
        { key = "leadTime", label = "Warn This Many Seconds Early", slider = { 1, 5, 1 }, unit = SECONDS,
          help = "How long before the hit the reminder fires. Every defensive uses this unless a boss ability "
              .. "sets its own." },
        { key = "coveredSkip", label = "Skip When Already Covered", toggle = true,
          help = "Stays quiet when one of your defensives is already up as the warning fires." },
        { key = "coveredCastWindow", label = "Your Own Cast Covers You For", slider = { 0, 15, 1 },
          unit = SECONDS,
          help = "How long after you press a defensive the reminders stay quiet. 0 warns on every hit." },
        { key = "hideTank", label = "Hide Tank Abilities", choice = TANK_HIDERS,
          help = "Leaves tank hits out of the timers for bosses and trash, and makes no callout or countdown for one "
              .. "unless you switched it on yourself. Follows the role of your spec." },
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
          help = "Writes the defensive's name on screen, or your fallback line when nothing is up, with the ability "
              .. "it is for underneath." },
        { key = "cdmGlow", label = "Glow It on the Cooldown Manager", toggle = true,
          help = "Also glows the defensive on the game's Cooldown Manager, when it is placed there." },
        { key = "lingerSec", label = "Display Duration", slider = { 1, 15, 1 }, unit = SECONDS,
          help = "How long the icon and text stay up." },
        { key = "hideOnCast", label = "Hide After Casting", toggle = true,
          help = "Hides the reminder as soon as you cast the defensive it called." },
        { key = "castTargetBoss", label = "Show Who a Boss Cast Targets", toggle = true,
          help = "While a reminder is up and a boss starts a cast aimed at a player, writes that player's "
              .. "name beside it in their class colour. Only for casts the game names a target for." },
        { key = "calloutCountdown", label = "Countdown", choice = CALLOUT_COUNTS,
          help = "Runs out as the hit lands. The ring and the number are on the icon, so they need Show Icon." },
        { key = "calloutFramed", label = "Framed Background", toggle = true,
          help = "Puts a dark panel with a gold edge behind the callout." },
        Settings.Group("Size"),
        { key = "iconSize", label = "Icon Size", slider = { 32, 128, 1 }, needs = "showIcon" },
        { key = "textSize", label = "Text Size", slider = { 10, 40, 1 }, needs = "showText" },
        { key = "textSide", label = "Text Position", choice = TEXT_SIDES, needs = "showText",
          help = "Which side of the icon the text sits on. Without the icon, the text takes its place." },
        { key = "fontName", label = "Font", font = true, needs = "showText" },
        Settings.Group("Color"),
        { key = "defensiveTextColorOn", label = "Pick My Own Color", toggle = true,
          help = "Colors the defensive's name and the countdown. Off leaves them gold." },
        { key = "defensiveTextColor", label = "Color", colour = true, needs = "defensiveTextColorOn" },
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
        { key = "voicePack", label = "Voice Pack", choice = Reminders.VoicePacks,
          help = "Speaks with recorded lines. Naowh's cover short calls such as Soak, Frontal and External, and "
              .. "come with NaowhUI_Media. Anything without a recording, such as a defensive's name, is said by "
              .. "the voice above. The game plays recordings at its own volume, so Voice Volume does not change "
              .. "them." },
        { label = "Mute Game Sounds", toggle = true, always = true,
          get = Reminders.GameSoundsMuted, set = function(on) Reminders.SetGameSoundsMuted(on) end,
          help = "Mutes every sound the game plays: NPC dialogue, spell effects, music and ambience. Text to "
              .. "speech, pings and sounds that come with addons still play, so the game's Dialog channel can "
              .. "stay on for the voice. Muting and restoring take a while after you change it. For every "
              .. "character and profile." },
    },
})

page:Card({
    id = "countdown", name = "Ability Countdown", order = 32,
    help = "Counts down the last seconds before a boss ability lands, with its name on screen or the numbers said "
        .. "aloud in your Voice Pack. Move it in the HUD Editor.",
    summary = function(store) return ns.L(COUNTS[1][store.Get("countdown")]) end,
    rows = {
        { key = "countdown", label = "Count Down", choice = COUNTS,
          help = "For every boss ability that calls out. An ability's own settings can pick something else for it, "
              .. "and what its countdown says." },
        { key = "countdownFrom", label = "Count From", slider = { 3, 10, 1 }, unit = SECONDS,
          help = "The number that would be said over the ability's own sound or voice is left out." },
        Settings.Group("Layout"),
        { key = "countdownIcon", label = "Show Icon", toggle = true },
        { key = "countdownMax", label = "Most at Once", slider = { 1, 6, 1 } },
        { key = "countdownGrow", label = "Grow", choice = GROW },
        { key = "countdownTextSize", label = "Text Size", slider = { 12, 80, 1 } },
        Settings.Group("Color"),
        { key = "countdownNameColor", label = "Ability Name", colour = true },
        { key = "countdownNumberColor", label = "Number", colour = true },
    },
})

page:Card({
    id = "bossBars", name = "Boss Timers", order = 33, switch = "bossBars",
    help = "Shows a boss's next abilities as a stack of bars that empty as they land, soonest first. Works on every "
        .. "boss the game has a timeline for. Boss Timeline shows the same abilities as sliding icons. Move the stack "
        .. "in the HUD Editor.",
    summary = function(store) return store.Get("bossBars") and TEXT_ON or TEXT_OFF end,
    rows = {
        { key = "bossBarSeconds", label = "Look Ahead", slider = { 5, 60, 1 }, unit = SECONDS,
          help = "An ability gets a bar when it is this close." },
        { key = "bossBarMark", label = "Change Color When This Close", slider = { 0, 15, 1 }, unit = SECONDS },
        { key = "bossBarRoles", label = "Show Role and Danger Icons", toggle = true,
          help = "The game's own icons for who an ability concerns, such as tanks or healers, beside the bar." },
        Settings.Group("Layout"),
        { key = "bossBarMax", label = "Most Bars at Once", slider = { 1, 10, 1 } },
        { key = "bossBarGrow", label = "Grow", choice = GROW },
        { key = "bossBarWidth", label = "Width", slider = { 100, 600, 10 } },
        { key = "bossBarHeight", label = "Height", slider = { 12, 60, 1 } },
        { key = "bossBarTextSize", label = "Text Size", slider = { 8, 32, 1 } },
        Settings.Group("Color"),
        { key = "bossBarColor", label = "Bar", colour = true },
        { key = "bossBarNearColor", label = "About to Land", colour = true },
    },
})

page:Card({
    id = "trashBars", name = "Trash Timers", order = 34, switch = "trashBars",
    help = "Shows a bar for each cast Smart Reminders times on the trash you are fighting, counting down to the "
        .. "next one, soonest first. At zero the bar fills and says Ready until the mob casts. The bars appear once "
        .. "a mob's first casts have told it which mob it is. Season 3 dungeons only. Move the stack in the "
        .. "HUD Editor.",
    summary = function(store) return store.Get("trashBars") and TEXT_ON or TEXT_OFF end,
    rows = {
        { key = "trashBarMarker", label = "Show Raid Markers", toggle = true },
        Settings.Group("Layout"),
        { key = "trashBarMax", label = "Most Bars at Once", slider = { 1, 15, 1 } },
        { key = "trashBarGrow", label = "Grow", choice = GROW },
        { key = "trashBarWidth", label = "Width", slider = { 100, 600, 10 } },
        { key = "trashBarHeight", label = "Height", slider = { 12, 60, 1 } },
        { key = "trashBarTextSize", label = "Text Size", slider = { 8, 32, 1 } },
        Settings.Group("Color"),
        { key = "trashBarColor", label = "Counting Down", colour = true },
        { key = "trashBarReadyColor", label = "Ready", colour = true },
    },
})

page:Card({
    id = "trashIcons", name = "Trash Cooldowns on Nameplates", order = 35, switch = "trashIcons",
    help = "Shows an icon above a trash mob for each cast Smart Reminders times, counting down to the next one. "
        .. "The icons appear once a mob's first casts have told it which mob it is, and get a border when the "
        .. "cast is due. Season 3 dungeons only.",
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

local function Ring() return S.Get("bossCastShape") == "RING" end
local function Bar() return not Ring() end

page:Card({
    id = "bossCast", name = "Boss Cast", order = 40, switch = "bossCast",
    help = "Shows the cast a boss is making right now as a ring around your character or as a bar, in dungeons and "
        .. "raids. A cast fills it, a channel empties it. Move it in the HUD Editor.",
    summary = function(store) return store.Get("bossCast") and TEXT_ON or TEXT_OFF end,
    rows = {
        { key = "bossCastShape", label = "Show It As", choice = SHAPES },
        { key = "bossCastIcon", label = "Show Icon", toggle = true },
        { key = "bossCastName", label = "Show Ability Name", toggle = true },
        { key = "bossCastTime", label = "Show Time Left", toggle = true },
        { key = "bossCastWarn", label = "Warn If Your Own Cast Is Too Slow", toggle = true,
          help = "Changes color while you are casting something that would finish after the boss does, for bosses "
              .. "that interrupt or silence you." },
        Settings.Group("Layout"),
        { key = "bossCastSize", label = "Ring Size", slider = { 40, 500, 5 }, needs = Ring,
          why = "Show It As is set to a bar." },
        { key = "bossCastWidth", label = "Bar Width", slider = { 100, 800, 10 }, needs = Bar,
          why = "Show It As is set to a ring." },
        { key = "bossCastHeight", label = "Bar Height", slider = { 12, 80, 1 }, needs = Bar,
          why = "Show It As is set to a ring." },
        { key = "bossCastTextSize", label = "Text Size", slider = { 8, 40, 1 } },
        Settings.Group("Color"),
        { key = "bossCastColor", label = "Boss Cast", colour = true },
        { key = "bossCastWarnColor", label = "Your Cast Is Too Slow", colour = true, needs = "bossCastWarn" },
    },
})

page:Card({
    id = "onYou", name = "On You", order = 41, switch = "onYou",
    help = "Shows a boss's cast near your character when it is aimed at you, on any boss in dungeons and raids. The "
        .. "game keeps the target hidden from addons, so this cannot play a sound. The game's own boss warnings can, "
        .. "unless you hide them below: turn on Hide When Not Targeted in the game's Gameplay Enhancements options. "
        .. "Move On You in the HUD Editor.",
    summary = function(store) return store.Get("onYou") and TEXT_ON or TEXT_OFF end,
    rows = {
        { key = "onYouName", label = "Show Ability Name", toggle = true },
        { key = "onYouTime", label = "Show Time Left", toggle = true },
        { key = "onYouSize", label = "Icon Size", slider = { 24, 160, 2 } },
        { key = "onYouTextSize", label = "Text Size", slider = { 8, 48, 1 } },
        { key = "onYouColor", label = "Color", colour = true },
    },
})

page:Card({
    id = "abilityColors", name = "Ability Colors", order = 44, switch = "abilityColors",
    help = "Colors each boss and trash ability by what it asks of you, on Boss Timers, Boss Timeline, Trash Timers and "
        .. "Ability Countdown, and on the game's own boss timeline and warnings. The type comes from the game's marks "
        .. "and from the ability's description. You can pick another one in the settings of an ability or a trash "
        .. "alert, or for many with Edit Several.",
    summary = function(store) return store.Get("abilityColors") and TEXT_ON or TEXT_OFF end,
    rows = {
        { key = "abilityTankColor", label = "Tank Hit", colour = true },
        { key = "abilityGroupColor", label = "Group Damage", colour = true },
        { key = "abilityPlayerColor", label = "On a Player", colour = true,
          help = "Aimed at one or more players, such as a mark to carry out or spread with." },
        { key = "abilityMoveColor", label = "Dodge, Move or Soak", colour = true },
        { key = "abilityStopColor", label = "Interrupt or Dispel", colour = true },
        { key = "abilityAddsColor", label = "Adds or Shields", colour = true },
        { key = "abilityOtherColor", label = "Everything Else", colour = true },
    },
})

page:Card({
    id = "gameWarnings", name = "The Game's Boss Timeline and Warnings", order = 45,
    help = "Hides the game's own displays when you use the ones here or a boss mod's. Timers and sounds from Smart "
        .. "Reminders keep working. For every character and profile on this account. A boss mod can hide them too.",
    rows = {
        { label = "Hide the Game's Boss Timeline", toggle = true, get = Reminders.GameTimelineHidden,
          set = function(on) Reminders.SetGameTimelineHidden(on) end,
          help = "The same setting as Enable Boss Abilities in the game's Gameplay Enhancements options." },
        { label = "Hide the Game's Boss Warnings", toggle = true, get = Reminders.GameWarningsHidden,
          set = function(on) Reminders.SetGameWarningsHidden(on) end,
          help = "Hides the game's messages about boss abilities, along with their sound and chat line." },
    },
})

local TEXT_FORGET = ns.L("Forget (%d)")
local TEXT_FORGET_ASK = ns.L("Forget every dialogue option Smart Reminders remembers?")

page:Card({
    id = "dialogue", name = "Dungeon Dialogue", order = 42, switch = "dialogue",
    help = "Picks dialogue options for you at NPCs and objects in dungeons. Hold Shift as you open one to choose "
        .. "yourself. It leaves NPCs with quests alone.",
    summary = function(store) return store.Get("dialogue") and TEXT_ON or TEXT_OFF end,
    rows = {
        { key = "dialogueRemember", label = "Remember What I Pick", toggle = true,
          help = "Pick an option once and it is picked for you from then on, on every character. Picking another "
              .. "one at the same NPC replaces it." },
        { key = "dialogueOnly", label = "Pick the Only Choice", toggle = true,
          help = "Picks the option when there is just one. Some of these start a boss or an event right away." },
        { label = "Remembered Options", always = true,
          button = function()
              if Reminders.Dialogue.Count() == 0 then return end
              ns.Confirm(TEXT_FORGET_ASK, function()
                  Reminders.Dialogue.Forget()
                  ns.UI:RefreshPage(true)
              end, nil, "Forget", "Cancel")
          end,
          buttonText = function() return TEXT_FORGET:format(Reminders.Dialogue.Count()) end },
    },
})

local LOOK_LETTERS = 40
local TEXT_LOOK_TAKEN = ns.L("There is already a look with that name.")
local TEXT_LOOK_DELETE = ns.L("Delete the look |cff0091ed%s|r? Profiles that use it keep it as their own.")

page:Card({
    id = "appearance", name = "Appearance", order = 46,
    help = "Save how everything looks (sizes, colors, fonts and where it sits) under a name and use it in several "
        .. "profiles. Changing it in one of them changes it in all of them.",
    summary = function(store) return Reminders.Appearance.Choices()[store.Get("appearance")] end,
    rows = {
        { key = "appearance", label = "Look", choice = Reminders.Appearance.Choices,
          help = "Which look this profile uses. Give each of your specs its own profile to switch looks with your "
              .. "spec." },
        { label = "Save as a New Look", buttonText = "Save",
          button = function()
              ns.PromptText("Name This Look", "", LOOK_LETTERS, function(name)
                  if Reminders.Appearance.Exists(name) then return ns.Print(TEXT_LOOK_TAKEN) end
                  Reminders.Appearance.Save(name)
              end, "Save")
          end },
        { label = "Delete This Look", buttonText = "Delete",
          needs = function() return Reminders.Appearance.Exists(S.Get("appearance")) end,
          why = "This profile does not use a saved look.",
          button = function()
              local name = S.Get("appearance")
              ns.Confirm(TEXT_LOOK_DELETE:format(name), function() Reminders.Appearance.Delete(name) end, nil,
                  "Delete", "Cancel")
          end },
    },
})

page:Card({
    id = "barStyle", name = "Bar Style", order = 43,
    help = "How every bar looks: Boss Timers, Trash Timers, Enemy Cast Bars, Party Interrupts, Phase Warnings and "
        .. "Boss Cast as a bar. Size and bar colors are in each one's own settings.",
    rows = {
        { key = "barTexture", label = "Texture", texture = "Naowh Gradient" },
        { key = "barFillFrom", label = "Bars Start From", choice = FILLS },
        { key = "barCountdown", label = "Bars That Count Down", choice = COUNTDOWNS,
          help = "For Boss Timers, Trash Timers and Party Interrupts. Cast bars follow the cast." },
        { key = "barIconSide", label = "Icon", choice = ICON_SIDES },
        { key = "barGap", label = "Space Between Bars", slider = { 0, 20, 1 } },
        Settings.Group("Text"),
        { key = "barNameFont", label = "Name Font", font = TEXT_REMINDERS_FONT },
        { key = "barTimeFont", label = "Time Font", font = TEXT_REMINDERS_FONT },
        { key = "barTimeSize", label = "Time Size", slider = { 50, 200, 5 }, unit = PERCENT,
          help = "Compared to the name, whose size is each display's own Text Size." },
        { key = "barOutline", label = "Outline", choice = ns.Shared.Parts.HUD_OUTLINES },
        { key = "barNameColor", label = "Name Color", colour = true },
        { key = "barTimeColor", label = "Time Color", colour = true },
        Settings.Group("Background and Border"),
        { key = "barBackColor", label = "Background", colour = true },
        { key = "barBackOpacity", label = "Background Opacity", slider = { 0, 100, 5 }, unit = PERCENT },
        { key = "barBorder", label = "Border Thickness", slider = { 0, 5, 1 }, help = "0 hides it." },
        { key = "barBorderColor", label = "Border", colour = "alpha" },
    },
})

page:Card({
    id = "raidDisplays", name = "Raid Reminder Displays", order = 50,
    help = "How big each raid and dungeon reminder display is. An ability's On-Screen Text uses the message. Move "
        .. "them in the HUD Editor.",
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
