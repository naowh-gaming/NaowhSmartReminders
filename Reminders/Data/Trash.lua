-- Trash.lua: dungeon trash mobs, their casts and cooldowns, for telling mobs apart when their names are secret.
-- [instanceID] = { mobs = { [npcID] = { level, power, spells } } }. A spell is known by its cast time, by whether it
-- is or turns into a channel, and by whether the game shows whom it is aimed at. first: seconds after the mob's
-- opening cast. cd: seconds from one cast's start to the earliest usual next one, absent if it is cast once.
-- A spell without a name only helps tell mobs apart, or is another look of a named one.
-- opens = false: never the first cast seen of a mob. An npcID with a decimal is that NPC with another set of spells.
-- Cast times and cooldowns come from logged 12.2.0 keystones, levels, power types and aims from keystone recordings.
local ns = _G.NaowhSmartReminders

ns.Reminders.TRASH = {
    [3062] = { name = "Thraegar's Stand", mobs = {
        [265550] = { name = "Protective Taskmaster", level = 90, power = 1, spells = {
            { spellID = 1332768, name = "Roll Out!", cast = 2, aimed = true, first = 0, cd = 7.3 },
        } },
        [265552] = { name = "Excavating Gorgebreaker", level = 91, power = 1, spells = {
            { spellID = 1336033, name = "Demolishing Headbutt", cast = 2.5, aimed = true, first = 0, cd = 28.3 },
            { spellID = 1332775, name = "Pulverizing Fists", cast = 2, aimed = false, first = 10.9, cd = 33.4 },
        } },
        [265557] = { name = "Flingin' Mole", level = 91, power = 1, spells = {
            { spellID = 1335905, name = "Boulder Fling", cast = 3.5, aimed = true, first = 0, cd = 15.7 },
            { spellID = 1326209, name = "Lobbin' Stones", channel = true, aimed = true, first = 8.5, cd = 24.3 },
        } },
        [266924] = { name = "Worldcore Fury", level = 91, power = 1, spells = {
            { spellID = 1335079, name = "Azerite Fissure", cast = 3, aimed = false, first = 0, cd = 23.1 },
            { spellID = 1335086, name = "Rupturing Slam", cast = 4, aimed = true, first = 4.8, cd = 12.1 },
        } },
        [267033] = { name = "Siege Goliath", level = 91, power = 1, spells = {
            { spellID = 1327459, name = "Purging Crash", cast = 3.5, aimed = false, first = 0, cd = 24.3 },
            { spellID = 1335056, name = "Gate Cracker", cast = 4, aimed = true, first = 3.6, cd = 24.3 },
        } },
        [274606] = { name = "Crumbling Watcher", level = 91, power = 1, spells = {
            { spellID = 1325559, name = "Titanic Current", cast = 2, aimed = false, first = 0, cd = 30 },
            { spellID = 1336065, name = "Orb of Purification", cast = 3, aimed = false, first = 4.9, cd = 21.8 },
        } },
        [274610] = { name = "Flameforged Incinerator", level = 91, power = 1, spells = {
            { spellID = 1336131, name = "Purging Flame", cast = 2, channel = true, aimed = true, first = 0, cd = 20.6 },
            { spellID = 1334979, name = "Fire Clap", cast = 3.5, aimed = true, first = 8.5, cd = 24.2 },
        } },
    } },
    [1195] = { name = "Iron Docks", mobs = {
        [83025] = { name = "Grom'kar Battlemaster", level = 91, power = 1, spells = {
            { spellID = 1322687, name = "Brutal Slash", cast = 1, channel = true, aimed = false, first = 0, cd = 20.6 },
            { spellID = 1331323, name = "Bladestorm", channel = true, aimed = false, first = 12.1, cd = 23.5 },
        } },
        [83389] = { name = "Ironwing Flamespitter", level = 91, power = 1, spells = {
            { spellID = 1322860, name = "Lava Spit", cast = 4, aimed = false, first = 0, cd = 30.4 },
            { spellID = 1324627, name = "Flame Breath", cast = 4, channel = true, aimed = false, first = 12.8, cd = 31.6 },
        } },
        [83390] = { name = "Thunderlord Wrangler", level = 91, power = 1, spells = {
            { spellID = 1324135, name = "Bestial Roar", cast = 3, aimed = false, first = 4.6, cd = 29.1 },
            { cast = 1, aimed = false },
            { spellID = 1322855, name = "Numbing Spear", cast = 2, aimed = true, first = 0, cd = 19.4 },
        } },
        [83392] = { name = "Rampaging Clefthoof", level = 91, power = 1, spells = {
            { spellID = 1327305, name = "Gushing Wound", cast = 3, aimed = true, first = 0, cd = 25.5 },
            { spellID = 1327304, name = "Raging Stomp", cast = 3, aimed = false, first = 4.8, cd = 26.7 },
        } },
        [83578] = { name = "Ogron Laborer", level = 91, power = 1, spells = {
            { spellID = 173135, name = "Thundering Stomp", cast = 0.7, aimed = false, first = 0, cd = 15.8 },
            { spellID = 1322844, name = "Ground Pound", cast = 4, aimed = false, first = 1.7, cd = 15.8 },
        } },
        [86809] = { name = "Grom'kar Incinerator", level = 90, power = 1, spells = {
            { cast = 2.5, aimed = true },
            { spellID = 1322758, name = "Explosive Shot", cast = 3.5, aimed = true, first = 0, cd = 21.9 },
        } },
        [277089] = { name = "Fervent Shaman", level = 90, power = 1, spells = {
            { cast = 2.5, aimed = false },
            { spellID = 1336497, name = "Earthen Bulwark", channel = true, aimed = false, first = 0, cd = 20.7 },
        } },
    } },
    [2811] = { name = "Magisters' Terrace", mobs = {
        [234062] = { name = "Arcane Sentry", level = 91, power = 3, spells = {
            { spellID = 1282055, name = "Ethereal Shackles", cast = 2, aimed = true, first = 0, cd = 27.9 },
            { spellID = 1282050, name = "Arcane Beam", cast = 3, aimed = true, first = 4.9, cd = 26.7 },
            { spellID = 1282050, cast = 3, channel = true, aimed = true, first = 4.9, cd = 26.7 },
            { spellID = 473258, name = "Crowd Dispersal", cast = 3, aimed = false, first = 17, cd = 27.9 },
        } },
        [234066] = { name = "Devouring Tyrant", level = 91, power = 1, spells = {
            { spellID = 1264687, name = "Devouring Strike", cast = 3, aimed = true, first = 0, cd = 18.2 },
            { spellID = 1248138, name = "Void Bomb", cast = 2, aimed = true, first = 7.3, cd = 23.5 },
        } },
        [234068] = { name = "Shadowrift Voidcaller", level = 91, power = 3, spells = {
            { spellID = 1255462, name = "Call of the Void", channel = true, aimed = false, first = 0, cd = 14.6 },
            { spellID = 1265977, name = "Consuming Shadows", cast = 3, channel = true, aimed = false, first = 9.7, cd = 32.8 },
        } },
        [240973] = { name = "Runed Spellbreaker", level = 91, power = 0, spells = {
            { spellID = 1244907, name = "Runic Glaive", cast = 3, aimed = true, first = 0, cd = 19.4 },
            { spellID = 1283901, name = "Shield Slam", cast = 3, aimed = true, first = 6.1, cd = 20.7 },
        } },
        [251861] = { name = "Blazing Pyromancer", level = 91, power = 0, spells = {
            { spellID = 1254336, name = "Ignition", cast = 2, aimed = false, first = 0, cd = 23 },
            { spellID = 1254301, name = "Flamestrike", cast = 3.5, aimed = false, first = 6.1, cd = 25.6 },
        } },
    } },
    [2874] = { name = "Maisara Caverns", mobs = {
        [248678] = { name = "Hulking Juggernaut", level = 91, power = 1, spells = {
            { spellID = 1256059, name = "Rending Gore", cast = 2, aimed = true, first = 0, cd = 23.1 },
            { spellID = 1256047, name = "Deafening Roar", cast = 3.5, aimed = false, first = 4.9, cd = 24.9 },
        } },
        [248686] = { name = "Dread Souleater", level = 91, power = 0, spells = {
            { cast = 2, aimed = true },
            { spellID = 1257155, name = "Rain of Toads", cast = 1.5, channel = true, aimed = false, first = 0, cd = 20.7 },
        } },
        [249024] = { name = "Hollow Soulrender", level = 91, power = 0, spells = {
            { cast = 2.5, aimed = true },
            { spellID = 1257666, name = "Decrepify", cast = 1.5, aimed = false, first = 9.8, cd = 24.3 },
            { spellID = 1259677, name = "Rend Souls", channel = true, aimed = true, first = 0, cd = 23.1 },
        } },
        [249025] = { name = "Bound Defender", level = 91, power = 1, spells = {
            { spellID = 1259651, name = "Soulstorms", cast = 3, aimed = false, first = 0, cd = 23.1 },
            { spellID = 1257546, name = "Vigilant Defense", channel = true, aimed = false, first = 9.3, cd = 20.7 },
        } },
        [249030] = { name = "Restless Gnarldin", level = 91, power = 1, spells = {
            { spellID = 1259631, name = "Staggering Blow", cast = 3, aimed = true, first = 0, cd = 25.5 },
            { spellID = 1257895, name = "Ancestral Crush", cast = 3, aimed = false, first = 6.1, cd = 16.2 },
        } },
        [253302] = { name = "Hex Guardian", level = 91, power = 0, spells = {
            { spellID = 1258475, name = "Magma Surge", cast = 3.5, aimed = true, first = 0, cd = 20.6 },
            { spellID = 1258806, name = "Ritual Firebrand", cast = 2.5, aimed = false, first = 7.3, cd = 19.5 },
        } },
        [253683] = { name = "Rokh'zal", level = 91, power = 0, spells = {
            { spellID = 1262241, name = "Invoke Shadow", cast = 2.5, aimed = false, first = 0, cd = 15.8 },
            { spellID = 1259786, name = "Ritual Sacrifice", channel = true, aimed = false, first = 6.1, cd = 30.4 },
        } },
    } },
    [2284] = { name = "Sanguine Depths", mobs = {
        [162038] = { name = "Regal Mistdancer", level = 91, power = 1, spells = {
            { spellID = 320991, name = "Echoing Thrust", cast = 3, aimed = false, first = 0, cd = 13.7 },
            { spellID = 1321974, name = "Sanctified Eruption", cast = 3.5, aimed = false, first = 10.9, cd = 27.9 },
        } },
        [162040] = { name = "Grand Overseer", level = 91, power = 0, spells = {
            { spellID = 1322285, name = "Overseer's Chains", cast = 3.5, channel = true, aimed = false, first = 0, cd = 25.5 },
        } },
        [162047] = { name = "Insatiable Brute", level = 91, power = 1, spells = {
            { spellID = 1322051, name = "Consuming Slam", cast = 2.5, aimed = true, first = 0, cd = 24.2 },
            { spellID = 1322096, name = "Umbral Eruption", cast = 3.5, aimed = false, first = 7.3, cd = 23.1 },
        } },
        [162057] = { name = "Chamber Sentinel", level = 91, power = 1, spells = {
            { spellID = 322429, name = "Severing Slice", cast = 2.5, aimed = true, first = 0, cd = 25.5 },
            { spellID = 328170, name = "Craggy Fracture", cast = 3, aimed = false, first = 5.1, cd = 23.1 },
        } },
        [162133] = { name = "General Kaal", level = -1, power = 3, spells = {
            { spellID = 324103, name = "Gloom Squall", cast = 5, aimed = false, first = 0, cd = 30.3 },
        } },
        [166396] = { name = "Noble Skirmisher", level = 90, power = 1, spells = {
            { spellID = 1331767, name = "Animated Weapon", cast = 1.5, aimed = true, first = 0, cd = 26.5 },
        } },
        [171376] = { name = "Head Custodian Javlin", level = 91, power = 1, spells = {
            { spellID = 334324, name = "Motivational Clubbing", cast = 1.5, aimed = false, first = 0, cd = 12.1 },
            { spellID = 1322961, name = "Bludgeoning Bashes", channel = true, aimed = false, first = 4.9, cd = 23.1 },
            { spellID = 1322506, name = "Dust Sweep", cast = 4.5, aimed = false, first = 15.6, cd = 24.3 },
        } },
    } },
    [725] = { name = "The Stonecore", mobs = {
        [42692] = { name = "Stonecore Bruiser", level = 91, power = 1, spells = {
            { spellID = 1326910, name = "Surging Smash", cast = 4, aimed = false, first = 0, cd = 19.4 },
        } },
        [42810] = { name = "Crystalspawn Giant", level = 91, power = 1, spells = {
            { spellID = 1325439, name = "Quaking Stomp", cast = 3, aimed = false, first = 0, cd = 30.3 },
            { spellID = 1326361, name = "Ground Pound", cast = 4, aimed = false, first = 4.9, cd = 30.3 },
        } },
        [43391] = { name = "Millhouse Manastorm", level = 91, power = 0, spells = {
            { channel = true, aimed = false },
            { spellID = 1326637, name = "Mirror Images", cast = 1.5, aimed = false, first = 0, cd = 22.3 },
            { spellID = 1325304, name = "Arcane Orb", cast = 3, aimed = false, first = 10.9, cd = 22.3 },
        } },
        [43391.1] = { name = "Millhouse Manastorm", level = 91, power = 0, spells = {
            { channel = true, aimed = false, cd = 60 }, -- Blizzard, once before the fight
            { cast = 2.5, aimed = true },
            { spellID = 1326028, name = "Frost Nova", cast = 4, aimed = false, first = 0, cd = 23.2 },
            { spellID = 1326637, cast = 1.5, aimed = false, first = 8.1, cd = 23.5 }, -- Mirror Images, logged as 1326040
            { spellID = 1326032, name = "Cone of Cold", cast = 4, aimed = false, first = 13.1, cd = 23.4 },
        } },
        [43391.2] = { name = "Millhouse Manastorm", level = 91, power = 0, spells = {
            { cast = 2.5, aimed = true },
            { spellID = 1326637, cast = 1.5, aimed = false, first = 0, cd = 18.2 }, -- Mirror Images, logged as 1326040
            { spellID = 1326037, name = "Flamestrike", cast = 4, aimed = false, first = 2.4, cd = 18.2 },
            { spellID = 1326038, name = "Meteor", cast = 2, aimed = false, opens = false, first = 8.5, cd = 18.2 },
        } },
        [43537] = { name = "Stonecore Earthshaper", level = 91, power = 0, spells = {
            { spellID = 1330575, name = "Earthquake", cast = 3, channel = true, aimed = false, first = 0, cd = 23.1 },
        } },
        [278183] = { name = "Avatar of Shadowflame", level = 91, power = 0, spells = {
            { spellID = 1325645, name = "Shadowflame Conflagration", cast = 2, aimed = false, first = 0, cd = 21.8 },
        } },
        [278316] = { name = "Scorching Flamerender", level = 91, power = 1, spells = {
            { spellID = 1330611, name = "Blazing Shadowflame", cast = 3, aimed = false, first = 0, cd = 18.2 },
            { spellID = 1330611, channel = true, aimed = false, first = 0, cd = 18.2 },
        } },
    } },
    [1841] = { name = "The Underrot", mobs = {
        [131436] = { name = "Chosen Blood Matron", level = 91, power = 1, spells = {
            { cast = 2, aimed = true },
            { cast = 3, aimed = false },
        } },
        [133685] = { name = "Befouled Spirit", level = 91, power = 1, spells = {
            { cast = 1, aimed = false },
            { spellID = 265568, name = "Dark Omen", cast = 2, channel = true, aimed = true, first = 0, cd = 8.5 },
        } },
        [133870] = { name = "Diseased Lasher", level = 91, power = 1, spells = {
            { cast = 3, aimed = false },
            { cast = 2, aimed = true },
        } },
        [133912] = { name = "Bloodsworn Defiler", level = 91, power = 0, spells = {
            { spellID = 1328049, name = "Withering Curse", cast = 3, aimed = false, first = 0, cd = 27.9 },
            { spellID = 1331524, name = "Defiled Blood Bomb", cast = 3, aimed = false, first = 6.1, cd = 27 },
        } },
        [134701] = { name = "Blood Effigy", level = 91, power = 0, spells = {
            { cast = 3, aimed = false, cd = 15 },
            { cast = 2.5, aimed = true },
        } },
        [138281] = { name = "Faceless Corruptor", level = 91, power = 1, spells = {
            { spellID = 1328159, name = "Corrupt", cast = 1.75, channel = true, aimed = true, first = 0, cd = 25.5 },
            { spellID = 1328166, name = "Abyssal Reach", cast = 2.2, aimed = false, first = 9.7, cd = 24.7 },
        } },
    } },
    [2451] = { name = "Uldaman: Legacy of Tyr", mobs = {
        [184020] = { name = "Hulking Berserker", level = 91, power = 1, spells = {
            { spellID = 369811, name = "Ground Slam", cast = 3, aimed = false, first = 0, cd = 25.9 },
            { spellID = 1328025, name = "Brutal Clubbing", channel = true, aimed = false, first = 8.5, cd = 24.3 },
        } },
        [184023] = { name = "Vicious Basilisk", level = 90, power = 3, spells = {
            { spellID = 1327920, name = "Calcifying Gaze", channel = true, aimed = false, first = 0, cd = 20.7 },
        } },
        [184107] = { name = "Runic Protector", level = 91, power = 1, spells = {
            { spellID = 369335, name = "Seismic Smash", cast = 3, aimed = true, first = 0, cd = 29.1 },
            { spellID = 369328, name = "Earthquake", channel = true, aimed = true, first = 8.3, cd = 27.2 },
        } },
        [184131] = { name = "Earthen Guardian", level = 91, power = 1, spells = {
            { spellID = 382696, name = "Bulwark Slam", cast = 2.5, aimed = true, first = 0, cd = 20.7 },
            { spellID = 1328720, name = "Blessing of Tyr", cast = 3, aimed = false, first = 6.1, cd = 29.1 },
        } },
        [184132] = { name = "Earthen Warder", level = 90, power = 0, spells = {
            { spellID = 369400, name = "Terra Ward", channel = true, aimed = false, first = 0, cd = 27.5 },
        } },
        [184319] = { name = "Refti Custodian", level = 91, power = 3, spells = {
            { spellID = 1328192, name = "Purging Ejection", cast = 3.5, aimed = false, first = 0, cd = 17 },
            { spellID = 1328156, name = "Unstable Power", cast = 4, aimed = false, first = 10.9 },
        } },
        [184331] = { name = "Infinite Timereaver", level = 91, power = 1, spells = {
            { spellID = 1328785, name = "Epoch Stomps", cast = 3, channel = true, aimed = false, first = 0, cd = 31.6 },
        } },
        [184335] = { name = "Infinite Agent", level = 90, power = 1, spells = {
            { spellID = 377500, name = "Hasten", cast = 3, aimed = false, first = 0, cd = 17 },
            -- It speeds up its own casts, 30% a stack.
            { spellID = 377500, cast = 2.31, aimed = false, first = 0, cd = 17 },
            { spellID = 377500, cast = 1.88, aimed = false, first = 0, cd = 17 },
            { spellID = 377500, cast = 1.58, aimed = false, first = 0, cd = 17 },
            { spellID = 377500, cast = 1.36, aimed = false, first = 0, cd = 17 },
        } },
    } },
}
