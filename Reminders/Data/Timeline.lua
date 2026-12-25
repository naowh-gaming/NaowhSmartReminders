-- Timeline.lua: the boss abilities each encounter's timeline bars are recognised by, from our own PTR recordings
-- and BigWigs' timeline modules.
-- [encounterID] = { [difficultyID] = { { spellID = n, durations = { seconds, ... } }, ... } }; difficulty 0 covers the rest.
-- round = n matches a length rounded to n decimals.
-- listed = false only recognises the bar; the ability fires when switched on.
-- requeue = false ignores the bar added for the ability's next cast in the frame one lands.
-- Written by Tools/probe/build_timeline.py from Tools/probe/names.json; edit that, not this file.
local ns = _G.NaowhSmartReminders

ns.Reminders.TIMELINE = {
    [1056] = { -- Corborus
        [0] = { -- Any
            { spellID = 1228449, durations = { 5, 38 }, round = 0, listed = false },
            { spellID = 1326174, durations = { 15, 23 }, round = 0, listed = false },
            { spellID = 1229316, durations = { 25 }, round = 0, listed = false },
            { spellID = 1229342, durations = { 58 }, round = 0, listed = false },
        },
        [8] = { -- Mythic Keystone
            { spellID = 1228462, durations = { 5, 38 }, listed = false }, -- Rock Blast
            { spellID = 1326174, durations = { 15, 23 }, listed = false }, -- Tail Swipe
            { spellID = 1326174, durations = { 15, 23 }, round = 0, listed = false },
            { spellID = 1229316, durations = { 25 }, listed = false }, -- Burrow
            { spellID = 1229316, durations = { 25 }, round = 0, listed = false },
            { spellID = 1229342, durations = { 58 }, listed = false }, -- Quake
            { spellID = 1229342, durations = { 58 }, round = 0, listed = false },
        },
    },
    [1057] = { -- High Priestess Azil
        [0] = { -- Any
            { spellID = 1323532, durations = { 12 }, round = 0, listed = false },
            { spellID = 1323323, durations = { 40 }, round = 0, listed = false },
            { spellID = 1323704, durations = { 60 }, round = 0, listed = false },
        },
        [8] = { -- Mythic Keystone
            { spellID = 1323573, durations = { 8, 15, 18 }, listed = false }, -- Searing Curse
            { spellID = 1323532, durations = { 12 }, round = 0, listed = false },
            { spellID = 1323323, durations = { 40 }, listed = false }, -- Molten Meteor
            { spellID = 1323323, durations = { 40 }, round = 0, listed = false },
            { spellID = 1323704, durations = { 60 }, listed = false }, -- Flames of Ascension
            { spellID = 1323704, durations = { 60 }, round = 0, listed = false },
        },
    },
    [1058] = { -- Ozruk
        [0] = { -- Any
            { spellID = 1230565, durations = { 5 }, round = 0, listed = false },
            { spellID = 1323957, durations = { 10, 14 }, round = 0, listed = false },
            { spellID = 1324942, durations = { 20 }, round = 0, listed = false },
            { spellID = 1323840, durations = { 32 }, round = 0, listed = false },
        },
        [8] = { -- Mythic Keystone
            { spellID = 1230565, durations = { 5 }, listed = false }, -- Petrifying Aura
            { spellID = 1230565, durations = { 5 }, round = 0, listed = false },
            { spellID = 1323957, durations = { 10, 14 }, listed = false }, -- Tectonic Stomp
            { spellID = 1323957, durations = { 10, 14 }, round = 0, listed = false },
            { spellID = 1324942, durations = { 20 }, listed = false }, -- Shattering Slam
            { spellID = 1324942, durations = { 20 }, round = 0, listed = false },
            { spellID = 1323840, durations = { 32 }, listed = false }, -- Elementium Bulwark
            { spellID = 1323840, durations = { 32 }, round = 0, listed = false },
        },
    },
    [1059] = { -- Slabhide
        [0] = { -- Any
            { spellID = 1323140, durations = { 5 }, round = 0, listed = false },
            { spellID = 1324993, durations = { 10 }, round = 0, listed = false },
            { spellID = 1329822, durations = { 18 }, round = 0, listed = false },
            { spellID = 1326268, durations = { 25 }, round = 0, listed = false },
        },
        [8] = { -- Mythic Keystone
            { spellID = 1324988, durations = { 5 }, listed = false }, -- Erupting Roar
            { spellID = 1324993, durations = { 10 }, listed = false }, -- Crystalline Fracture
            { spellID = 1324993, durations = { 10 }, round = 0, listed = false },
            { spellID = 1329823, durations = { 18 }, listed = false }, -- Stone Breath
            { spellID = 1326268, durations = { 25 }, listed = false }, -- Wings of Ruin
            { spellID = 1326268, durations = { 25 }, round = 0, listed = false },
        },
    },
    [1698] = { -- Ranjit
        [0] = { -- Any
            { spellID = 1252690, durations = { 5 }, round = 0, listed = false },
            { spellID = 1258152, durations = { 10, 18 }, round = 0, listed = false },
            { spellID = 153757, durations = { 12, 20 }, round = 0, listed = false },
            { spellID = 156793, durations = { 35 }, round = 0, listed = false }, -- Four Winds
        },
    },
    [1699] = { -- Araknath
        [0] = { -- Any
            { spellID = 154110, durations = { 5, 10, 15 }, round = 0, listed = false }, -- Smash
            { spellID = 154162, durations = { 6, 24 }, round = 0, listed = false },
            { spellID = 154135, durations = { 50 }, round = 0, listed = false }, -- Burst
        },
    },
    [1700] = { -- Rukhran
        [0] = { -- Any
            { spellID = 159382, durations = { 38 }, round = 0, listed = false }, -- Quills
        },
    },
    [1701] = { -- High Sage Viryx
        [0] = { -- Any
            { spellID = 1253538, durations = { 5, 10 }, round = 0, listed = false },
            { spellID = 1253840, durations = { 30 }, round = 0, listed = false },
        },
    },
    [1748] = { -- Grimrail Enforcers
        [0] = { -- Any
            { spellID = 1321957, durations = { 5 }, round = 0, listed = false },
            { spellID = 1322002, durations = { 6, 14, 24 }, round = 0, listed = false },
            { spellID = 1321947, durations = { 12, 18 }, round = 0, listed = false },
            { spellID = 1327301, durations = { 15, 16, 34 }, round = 0, listed = false },
        },
        [8] = { -- Mythic Keystone
            { spellID = 1321957, durations = { 5 }, listed = false }, -- Flaming Slash
            { spellID = 1321957, durations = { 5 }, round = 0, listed = false },
            { spellID = 1322002, durations = { 6, 14, 24 }, listed = false }, -- Bombsquad
            { spellID = 1322002, durations = { 6, 14, 24 }, round = 0, listed = false },
            { spellID = 1321947, durations = { 12, 18 }, listed = false }, -- Burning Blade
            { spellID = 1321947, durations = { 12, 18 }, round = 0, listed = false },
            { spellID = 1327301, durations = { 15, 16, 34 }, round = 0, listed = false },
            { spellID = 1327301, durations = { 34 }, listed = false }, -- Blood Teleport
        },
    },
    [1749] = { -- Fleshrender Nok'gar
        [0] = { -- Any
            { spellID = 164635, durations = { 5 }, round = 0, listed = false },
            { spellID = 1321898, durations = { 8 }, round = 0, listed = false },
            { spellID = 1321891, durations = { 15 }, round = 0, listed = false },
            { spellID = 1321893, durations = { 18 }, round = 0, listed = false },
        },
        [8] = { -- Mythic
            { spellID = 164635, durations = { 5, 7, 11 }, listed = false }, -- Burning Arrows
            { spellID = 164635, durations = { 5 }, round = 0, listed = false },
            { spellID = 1321898, durations = { 8, 12 }, listed = false }, -- Ferocious Howl
            { spellID = 1321898, durations = { 8 }, round = 0, listed = false },
            { spellID = 1321875, durations = { 9 }, listed = false }, -- Massive Cleave
            { spellID = 1321891, durations = { 15, 35 }, listed = false }, -- Vicious Swing
            { spellID = 1321891, durations = { 15 }, round = 0, listed = false },
            { spellID = 1321893, durations = { 18, 22 }, listed = false }, -- Savage Leap
            { spellID = 1321893, durations = { 18 }, round = 0, listed = false },
        },
    },
    [1750] = { -- Oshir
        [0] = { -- Any
            { spellID = 1322330, durations = { 24 }, round = 0, listed = false },
            { spellID = 1322377, durations = { 53 }, round = 0, listed = false },
        },
        [8] = { -- Mythic Keystone
            { spellID = 1327315, durations = { 5 }, listed = false }, -- Rupturing Pounce
            { spellID = 1327307, durations = { 12 }, listed = false }, -- Erupting Stomp
            { spellID = 1322330, durations = { 24 }, listed = false }, -- Deafening Roar
            { spellID = 1322330, durations = { 24 }, round = 0, listed = false },
            { spellID = 1322377, durations = { 53 }, listed = false }, -- Breakout
            { spellID = 1322377, durations = { 53 }, round = 0, listed = false },
        },
    },
    [1754] = { -- Skulloc
        [0] = { -- Any
            { spellID = 1322566, durations = { 4, 33 }, round = 0, listed = false },
            { spellID = 1327396, durations = { 8, 23, 44 }, round = 0, listed = false },
            { spellID = 168927, durations = { 68 }, round = 0, listed = false },
        },
        [8] = { -- Mythic Keystone
            { spellID = 1322566, durations = { 4, 33 }, listed = false }, -- Rive
            { spellID = 1322566, durations = { 4, 33 }, round = 0, listed = false },
            { spellID = 1327396, durations = { 8, 23, 44 }, listed = false }, -- Crushing Slam
            { spellID = 1327396, durations = { 8, 23, 44 }, round = 0, listed = false },
            { spellID = 168927, durations = { 68 }, listed = false }, -- Cannon Barrage
            { spellID = 168927, durations = { 68 }, round = 0, listed = false },
        },
    },
    [2066] = { -- Saprish
        [0] = { -- Any
            { spellID = 245742, durations = { 4, 12 }, round = 0, listed = false },
            { spellID = 1248219, durations = { 6, 10 }, round = 0, listed = false },
            { spellID = 1280065, durations = { 20 }, round = 0, listed = false },
            { spellID = 1263523, durations = { 32 }, round = 0, listed = false },
        },
    },
    [2067] = { -- Viceroy Nezhar
        [0] = { -- Any
            { spellID = 1263538, durations = { 26 }, round = 0, listed = false },
            { spellID = 1263528, durations = { 45 }, round = 0, listed = false },
        },
    },
    [2068] = { -- L'ura
        [0] = { -- Any
            { spellID = 1264196, durations = { 5, 12 }, round = 1, listed = false },
            { spellID = 1265463, durations = { 17, 24 }, round = 1, listed = false },
            { spellID = 1265999, durations = { 20 }, round = 1, listed = false },
            { spellID = 1265689, durations = { 28, 35 }, round = 1, listed = false },
        },
    },
    [2111] = { -- Elder Leaxa
        [0] = { -- Any
            { spellID = 1328533, durations = { 5, 23 }, round = 0, listed = false },
            { spellID = 264747, durations = { 15, 20 }, round = 0, listed = false },
        },
        [8] = { -- Mythic Keystone
            { spellID = 1328533, durations = { 5, 23 }, listed = false }, -- Taint of G'huun
            { spellID = 1328533, durations = { 5, 23 }, round = 0, listed = false },
            { spellID = 264603, durations = { 15 }, listed = false }, -- Blood Mirror
            { spellID = 264747, durations = { 20 }, listed = false }, -- Sanguine Feast
            { spellID = 264747, durations = { 20 }, round = 0, listed = false },
        },
    },
    [2112] = { -- Sporecaller Zancha
        [8] = { -- Mythic Keystone
            { spellID = 272457, durations = { 10 }, listed = false }, -- Shockwave
            { spellID = 273271, durations = { 13, 16 }, listed = false }, -- Volatile Pods
            { spellID = 259717, durations = { 14 }, listed = false }, -- Upheaval
            { spellID = 259732, durations = { 46 }, listed = false }, -- Festering Harvest
        },
    },
    [2118] = { -- Cragmaw the Infested
        [0] = { -- Any
            { spellID = 260290, durations = { 8, 22 }, round = 0, listed = false },
            { spellID = 260793, durations = { 18 }, round = 0, listed = false }, -- Indigestion
            { spellID = 260333, durations = { 46 }, round = 0, listed = false }, -- Tantrum
        },
        [8] = { -- Mythic Keystone
            { spellID = 260290, durations = { 8, 22 }, listed = false }, -- Charge
            { spellID = 260290, durations = { 8, 22 }, round = 0, listed = false },
            { spellID = 260793, durations = { 18 }, listed = false }, -- Indigestion
            { spellID = 260793, durations = { 18 }, round = 0, listed = false }, -- Indigestion
            { spellID = 260333, durations = { 46 }, listed = false }, -- Tantrum
            { spellID = 260333, durations = { 46 }, round = 0, listed = false }, -- Tantrum
        },
    },
    [2123] = { -- Unbound Abomination
        [8] = { -- Mythic Keystone
            { spellID = 1331874, durations = { 7, 24 }, listed = false }, -- Cleansing Light
            { spellID = 269842, durations = { 9 }, listed = false }, -- Vile Expulsion
            { spellID = 1331889, durations = { 19 }, listed = false }, -- Wave of Decay
        },
    },
    [2125] = { -- Merektha
        [0] = { -- Any
            { spellID = 1290797, durations = { 5 }, round = 0 },
        },
        [8] = { -- Mythic+
            { spellID = 1290797, durations = { 5 }, round = 0 },
            { spellID = 1290029, durations = { 13 }, round = 0, listed = false },
        },
        [23] = { -- Mythic
            { spellID = 1290797, durations = { 5 }, round = 0 },
            { spellID = 1290029, durations = { 13 }, round = 0, listed = false },
        },
    },
    [2127] = { -- Avatar of Sethraliss
        [0] = { -- Any
            { spellID = 1301202, durations = { 15 }, round = 1, listed = false },
            { spellID = 1273408, durations = { 32.5 }, round = 1, listed = false },
        },
    },
    [2139] = { -- The Golden Serpent
        [0] = { -- Any
            { spellID = 265781, durations = { 14, 28 }, round = 0, listed = false }, -- Serpentine Gust
            { spellID = 265923, durations = { 54 }, round = 0, listed = false }, -- Lucre's Call
        },
    },
    [2140] = { -- The Council of Tribes
        [0] = { -- Any
            { spellID = 1305810, durations = { 2, 7 }, round = 1, listed = false },
            { spellID = 266206, durations = { 8, 14.8 }, round = 1, listed = false }, -- Whirling Axes
            { spellID = 267273, durations = { 10, 24, 24.4, 24.7, 25.2 }, round = 1, listed = false }, -- Poison Nova
            { spellID = 266237, durations = { 14, 22 }, round = 1 }, -- Debilitating Backhand
            { spellID = 266231, durations = { 15, 16.5 }, round = 1, listed = false }, -- Severing Axe
            { spellID = 267060, durations = { 20, 52.5 }, round = 1, listed = false }, -- Call of the Elements
        },
    },
    [2142] = { -- Mchimba the Embalmer
        [0] = { -- Any
            { spellID = 267702, durations = { 60 }, round = 0, listed = false }, -- Entomb
        },
    },
    [2143] = { -- Dazar, The First King
        [0] = { -- Any
            { spellID = 1303327, durations = { 9 }, round = 0, listed = false },
            { spellID = 1303115, durations = { 15 }, round = 0, listed = false },
            { spellID = 268586, durations = { 23, 38 }, round = 0 }, -- Blade Combo
            { spellID = 1303488, durations = { 36 }, round = 0, listed = false },
        },
    },
    [2360] = { -- Kryxis the Voracious
        [0] = { -- Any
            { spellID = 319685, durations = { 8, 36 }, round = 1, listed = false }, -- Severing Smash
            { spellID = 319650, durations = { 14, 18.5, 24.5 }, round = 1, listed = false }, -- Vicious Headbutt
            { spellID = 1320573, durations = { 22, 51 }, round = 1, listed = false },
            { spellID = 1320391, durations = { 24 }, round = 1, listed = false },
        },
        [8] = { -- Mythic Keystone
            { spellID = 319685, durations = { 8, 36 }, listed = false }, -- Severing Smash
            { spellID = 319685, durations = { 8, 36 }, round = 1, listed = false }, -- Severing Smash
            { spellID = 319650, durations = { 14, 18.5, 24.5 }, listed = false }, -- Vicious Headbutt
            { spellID = 319650, durations = { 14, 18.5, 24.5 }, round = 1, listed = false }, -- Vicious Headbutt
            { spellID = 1320573, durations = { 22, 51 }, listed = false }, -- Devour Essence
            { spellID = 1320573, durations = { 22, 51 }, round = 1, listed = false },
            { spellID = 1320391, durations = { 24 }, listed = false }, -- Juggernaut Shockwave
            { spellID = 1320391, durations = { 24 }, round = 1, listed = false },
        },
    },
    [2361] = { -- Executor Tarvold
        [8] = { -- Mythic Keystone
            { spellID = 1321786, durations = { 6, 30 }, listed = false }, -- Castigate
            { spellID = 1331437, durations = { 18 }, listed = false }, -- Coalesce Manifestation
        },
    },
    [2362] = { -- Grand Proctor Beryllia
        [0] = { -- Any
            { spellID = 328593, durations = { 20, 28, 33 }, round = 0, listed = false },
            { spellID = 325791, durations = { 39, 64 }, round = 0, listed = false },
        },
        [8] = { -- Mythic Keystone
            { spellID = 325254, durations = { 5, 20 }, listed = false }, -- Iron Spikes
            { spellID = 326039, durations = { 14, 29 }, listed = false }, -- Endless Torment
            { spellID = 328593, durations = { 28, 43 }, listed = false }, -- Agonize
            { spellID = 328593, durations = { 28, 33 }, round = 0, listed = false },
            { spellID = 325791, durations = { 36, 51 }, listed = false }, -- Rite of Supremacy
            { spellID = 325791, durations = { 39, 64 }, round = 0, listed = false },
        },
    },
    [2363] = { -- General Kaal
        [0] = { -- Any
            { spellID = 1321573, durations = { 7, 14 }, round = 0, listed = false },
            { spellID = 323821, durations = { 17, 25 }, round = 0, listed = false }, -- Piercing Blur
            { spellID = 322895, durations = { 33, 42 }, round = 0, listed = false },
        },
        [8] = { -- Mythic Keystone
            { spellID = 1321573, durations = { 7, 14, 16.5 }, listed = false }, -- Wicked Rush
            { spellID = 1321573, durations = { 7, 14 }, round = 0, listed = false },
            { spellID = 323821, durations = { 17, 25 }, listed = false }, -- Piercing Blur
            { spellID = 323821, durations = { 25 }, round = 0, listed = false }, -- Piercing Blur
            { spellID = 322895, durations = { 33, 42 }, listed = false }, -- Gloom Squall
            { spellID = 322895, durations = { 33, 42 }, round = 0, listed = false },
        },
    },
    [2556] = { -- Bromach
        [0] = { -- Any
            { spellID = 369703, durations = { 9, 22 }, round = 0, listed = false }, -- Thundering Slam
        },
        [8] = { -- Mythic Keystone
            { spellID = 369703, durations = { 9, 22 }, listed = false }, -- Quaking Slam
            { spellID = 369703, durations = { 9, 22 }, round = 0, listed = false }, -- Thundering Slam
            { spellID = 369605, durations = { 19.999 }, listed = false }, -- Chieftain's Call
            { spellID = 382306, durations = { 50 }, listed = false }, -- Shocking Relic
        },
    },
    [2557] = { -- Sentinel Talondras
        [0] = { -- Any
            { spellID = 1329833, durations = { 13, 37 }, round = 0, listed = false },
            { spellID = 372701, durations = { 20, 27 }, round = 0, listed = false }, -- Crushing Stomp
            { spellID = 1329758, durations = { 23, 57 }, round = 0, listed = false },
        },
        [8] = { -- Mythic Keystone
            { spellID = 372701, durations = { 3.485, 5.219, 25, 27 }, listed = false }, -- Crushing Stomp
            { spellID = 372623, durations = { 6, 13.485, 15.219, 35 }, listed = false }, -- Resonating Orbs
            { spellID = 1329833, durations = { 13, 20.485, 22.219, 42 }, listed = false }, -- Radiant Ejection
            { spellID = 1329758, durations = { 23, 40.485, 42.219, 62 }, listed = false }, -- Unstable Dynamo
            { spellID = 1329758, durations = { 23, 57 }, round = 0, listed = false },
            { spellID = 372701, durations = { 27 }, round = 0, listed = false }, -- Crushing Stomp
            { spellID = 1329833, durations = { 37 }, round = 0, listed = false },
        },
    },
    [2558] = { -- Emberon
        [0] = { -- Any
            { spellID = 369061, durations = { 8, 13 }, round = 0, listed = false }, -- Searing Clap
            { spellID = 1330252, durations = { 18, 23 }, round = 0, listed = false },
        },
        [8] = { -- Mythic Keystone
            { spellID = 1330252, durations = { 6.808, 18, 22.461, 23 }, listed = false }, -- Scorching Embers
            { spellID = 369061, durations = { 8, 12.461, 13 }, listed = false }, -- Searing Clap
            { spellID = 369061, durations = { 8, 13 }, round = 0, listed = false }, -- Searing Clap
            { spellID = 1330252, durations = { 18, 23 }, round = 0, listed = false },
        },
    },
    [2559] = { -- Chrono-Lord Deios
        [0] = { -- Any
            { spellID = 376292, durations = { 6, 7, 46 }, round = 0, listed = false },
            { spellID = 377405, durations = { 20, 34 }, round = 0, listed = false }, -- Time Sink
            { spellID = 376049, durations = { 22 }, round = 0, listed = false }, -- Wing Buffet
            { spellID = 1330606, durations = { 30, 60 }, round = 0, listed = false },
            { spellID = 376208, durations = { 40, 70 }, round = 0, listed = false }, -- Rewind Timeflow
        },
        [8] = { -- Mythic Keystone
            { spellID = 376292, durations = { 6, 7, 46 }, listed = false }, -- Eternity Orbs
            { spellID = 376292, durations = { 6, 7, 46 }, round = 0, listed = false },
            { spellID = 377405, durations = { 20, 34 }, listed = false }, -- Temporal Implosion
            { spellID = 377405, durations = { 20, 34 }, round = 0, listed = false }, -- Time Sink
            { spellID = 376049, durations = { 22 }, round = 0, listed = false }, -- Wing Buffet
            { spellID = 376049, durations = { 25.5 }, listed = false }, -- Wing Buffet
            { spellID = 1330606, durations = { 30, 60 }, listed = false }, -- Sand Breath
            { spellID = 1330606, durations = { 30, 60 }, round = 0, listed = false },
            { spellID = 376208, durations = { 40, 70 }, listed = false }, -- Rewind Timeflow
            { spellID = 376208, durations = { 40, 70 }, round = 0, listed = false }, -- Rewind Timeflow
        },
    },
    [2562] = { -- Vexamus
        [0] = { -- Any
            { spellID = 388537, durations = { 40 }, round = 0, listed = false }, -- Arcane Fissure
        },
    },
    [2563] = { -- Overgrown Ancient
        [0] = { -- Any
            { spellID = 388544, durations = { 9, 28, 29 }, round = 0, listed = false }, -- Barkbreaker
            { spellID = 388796, durations = { 18, 33 }, round = 0, listed = false }, -- Germinate
            { spellID = 388923, durations = { 54, 55 }, round = 0, listed = false }, -- Burst Forth
        },
    },
    [2564] = { -- Crawth
        [0] = { -- Any
            { spellID = 376997, durations = { 5 }, round = 0, listed = false }, -- Savage Peck
            { spellID = 377004, durations = { 14 }, round = 0, listed = false }, -- Deafening Screech
            { spellID = 377034, durations = { 20 }, round = 0, listed = false }, -- Overpowering Gust
        },
    },
    [2565] = { -- Echo of Doragosa
        [0] = { -- Any
            { spellID = 1282251, durations = { 6.5, 9, 12 }, round = 1, listed = false },
            { spellID = 373326, durations = { 7, 10 }, round = 1, listed = false },
            { spellID = 374343, durations = { 14 }, round = 1, listed = false },
            { spellID = 388822, durations = { 28 }, round = 1, listed = false }, -- Power Vacuum
        },
    },
    [2606] = { -- Kokia Blazehoof
        [0] = { -- Any
            { spellID = 372110, durations = { 19, 20 }, round = 0, listed = false },
        },
    },
    [2609] = { -- Melidrussa Chillworn
        [0] = { -- Any
            { spellID = 373686, durations = { 12 }, round = 0, listed = false },
        },
    },
    [2623] = { -- Kyrakka and Erkhart Stormvein
        [0] = { -- Any
            { spellID = 381517, durations = { 10, 21.5 }, round = 1, listed = false }, -- Winds of Change (Winds)
            { spellID = 381516, durations = { 21, 25 }, round = 1, listed = false }, -- Interrupting Cloudburst
        },
    },
    [3057] = { -- Derelict Duo
        [0] = { -- Any
            { spellID = 472745, durations = { 8, 27.33 }, round = 2, listed = false }, -- Splattering Spew
            { spellID = 472888, durations = { 17.33 }, round = 2 }, -- Bone Hack
            { spellID = 474105, durations = { 22.67 }, round = 2, listed = false }, -- Curse of Darkness
            { spellID = 472736, durations = { 48 }, round = 2, listed = false }, -- Debilitating Shriek
        },
    },
    [3059] = { -- Restless Heart
        [0] = { -- Any
            { spellID = 472556, durations = { 9, 11 }, round = 1, listed = false }, -- Arrow Rain
            { spellID = 472662, durations = { 21 }, round = 1 }, -- Tempest Slash
            { spellID = 1253986, durations = { 23.5 }, round = 1, listed = false }, -- Gust Shot
            { spellID = 468429, durations = { 24, 53 }, round = 1, listed = false }, -- Bullseye Windblast
            { spellID = 474528, durations = { 39 }, round = 1, listed = false }, -- Bolt Gale
        },
    },
    [3071] = { -- Arcanotron Custos
        [0] = { -- Any
            { spellID = 474496, durations = { 5, 22.5 }, round = 1 }, -- Repulsing Slam
            { spellID = 1214081, durations = { 15, 23 }, round = 1, listed = false }, -- Arcane Expulsion
            { spellID = 1214032, durations = { 22 }, round = 1, listed = false }, -- Ethereal Shackles
            { spellID = 474345, durations = { 45, 48 }, round = 1, listed = false }, -- Refueling Protocol
        },
        [8] = { -- Mythic Keystone
            { spellID = 474496, durations = { 5, 22.5 } }, -- Repulsing Slam
            { spellID = 474496, durations = { 5, 22.5 }, round = 1 }, -- Repulsing Slam
            { spellID = 1214081, durations = { 15, 23 }, listed = false }, -- Arcane Expulsion
            { spellID = 1214081, durations = { 15, 23 }, round = 1, listed = false }, -- Arcane Expulsion
            { spellID = 1214032, durations = { 22 }, listed = false }, -- Ethereal Shackles
            { spellID = 1214032, durations = { 22 }, round = 1, listed = false }, -- Ethereal Shackles
            { spellID = 474345, durations = { 45, 48 }, listed = false }, -- Refueling Protocol
            { spellID = 474345, durations = { 45, 48 }, round = 1, listed = false }, -- Refueling Protocol
        },
    },
    [3072] = { -- Seranel Sunlash
        [0] = { -- Any
            { spellID = 1224903, durations = { 17 }, round = 0, listed = false }, -- Suppression Zone
            { spellID = 1248689, durations = { 26 }, round = 0, listed = false }, -- Hastening Ward
            { spellID = 1225193, durations = { 51 }, round = 0, listed = false }, -- Wave of Silence
        },
        [8] = { -- Mythic Keystone
            { spellID = 1225787, durations = { 7, 29 }, listed = false }, -- Runic Mark
            { spellID = 1224903, durations = { 17 }, listed = false }, -- Suppression Zone
            { spellID = 1224903, durations = { 17 }, round = 0, listed = false }, -- Suppression Zone
            { spellID = 1248689, durations = { 26 }, listed = false }, -- Hastening Ward
            { spellID = 1248689, durations = { 26 }, round = 0, listed = false }, -- Hastening Ward
            { spellID = 1225193, durations = { 51 }, listed = false }, -- Wave of Silence
            { spellID = 1225193, durations = { 51 }, round = 0, listed = false }, -- Wave of Silence
        },
    },
    [3073] = { -- Gemellus
        [0] = { -- Any
            { spellID = 1253709, durations = { 16 }, round = 1, listed = false }, -- Neural Link
            { spellID = 1224299, durations = { 29 }, round = 1, listed = false }, -- Astral Grasp
        },
        [8] = { -- Mythic Keystone
            { spellID = 1253709, durations = { 16 }, listed = false }, -- Neural Link
            { spellID = 1253709, durations = { 16 }, round = 1, listed = false }, -- Neural Link
            { spellID = 1224299, durations = { 29 }, listed = false }, -- Astral Grasp
            { spellID = 1224299, durations = { 29 }, round = 1, listed = false }, -- Astral Grasp
        },
    },
    [3074] = { -- Degentrius
        [0] = { -- Any
            { spellID = 1215067, durations = { 3, 16, 24, 31 }, round = 0, listed = false }, -- Unstable Void Essence
            { spellID = 1332555, durations = { 6, 28 }, round = 0, listed = false }, -- Void Ray
            { spellID = 1280106, durations = { 7, 14, 18, 23 }, round = 0, listed = false }, -- Hulking Fragment
            { spellID = 1215893, durations = { 13, 20 }, round = 0, listed = false }, -- Devouring Entropy
        },
        [8] = { -- Mythic Keystone
            { spellID = 1215067, durations = { 3, 16, 24 }, listed = false }, -- Unstable Void Essence
            { spellID = 1215067, durations = { 3, 16, 24, 31 }, round = 0, listed = false }, -- Unstable Void Essence
            { spellID = 1332555, durations = { 6, 15, 28 }, listed = false }, -- Void Ray
            { spellID = 1332555, durations = { 6, 15, 28 }, round = 0, listed = false }, -- Void Ray
            { spellID = 1280106, durations = { 7, 14, 18, 23 }, round = 0, listed = false }, -- Hulking Fragment
            { spellID = 1215893, durations = { 13, 20 }, round = 0, listed = false }, -- Devouring Entropy
            { spellID = 1280106, durations = { 14, 18, 23 } }, -- Hulking Fragment
        },
    },
    [3102] = { -- Zaen Bladesorrow
        [0] = { -- Any
            { spellID = 474478, durations = { 8 }, round = 0, listed = false }, -- Killing Spree
            { spellID = 474765, durations = { 12, 16 }, round = 0, listed = false }, -- Same-Day Delivery
            { spellID = 1214357, durations = { 18 }, round = 0, listed = false }, -- Fire Bomb
            { spellID = 1222795, durations = { 26 }, round = 0 }, -- Envenom
            { spellID = 1218347, durations = { 36 }, round = 0, listed = false }, -- Murder in a Row
        },
    },
    [3103] = { -- Xathuux the Annihilator
        [0] = { -- Any
            { spellID = 473898, durations = { 6, 27 }, round = 0 }, -- Legion Strike
            { spellID = 1214637, durations = { 15 }, round = 0, listed = false }, -- Axe Toss
            { spellID = 474197, durations = { 35 }, round = 0, listed = false }, -- Demonic Rage
        },
    },
    [3105] = { -- Lithiel Cinderfury
        [0] = { -- Any
            { spellID = 474408, durations = { 10, 57 }, round = 0, listed = false }, -- Summon Vilefiend
            { spellID = 1218203, durations = { 15, 55 }, round = 0, listed = false }, -- Fingers of Gul'dan
            { spellID = 1224478, durations = { 24, 59 }, round = 0, listed = false }, -- Malefic Wave
        },
    },
    [3159] = { -- Rotmire
        [0] = { -- Any
            { spellID = 1221787, durations = { 8, 21 }, round = 0, listed = false }, -- Bursting Pustules
            { spellID = 1221781, durations = { 12, 24 }, round = 0 }, -- Putrid Fist
            { spellID = 1222088, durations = { 41 }, round = 0, listed = false }, -- Festering Vines
            { spellID = 1221637, durations = { 114 }, round = 0, listed = false }, -- Fungal Bloom
        },
    },
    [3176] = { -- Imperator Averzian
        [14] = { -- Normal
            { spellID = 1249251, durations = { 4, 36 }, round = 0, listed = false }, -- Dark Upheaval
            { spellID = 1251361, durations = { 12, 84 }, round = 0, listed = false }, -- Shadow's Advance
            { spellID = 1260712, durations = { 18, 48 }, round = 0, listed = false }, -- Oblivion's Wrath
            { spellID = 1249262, durations = { 20 }, round = 0, listed = false }, -- Umbral Collapse
            { spellID = 1258883, durations = { 125 }, round = 0, listed = false }, -- Void Fall
        },
        [15] = { -- Heroic
            { spellID = 1249251, durations = { 4, 36 }, round = 0, listed = false }, -- Dark Upheaval
            { spellID = 1251361, durations = { 12, 84 }, round = 0, listed = false }, -- Shadow's Advance
            { spellID = 1260712, durations = { 18, 48 }, round = 0, listed = false }, -- Oblivion's Wrath
            { spellID = 1249262, durations = { 20 }, round = 0, listed = false }, -- Umbral Collapse
            { spellID = 1258883, durations = { 125 }, round = 0, listed = false }, -- Void Fall
        },
        [16] = { -- Mythic
            { spellID = 1249251, durations = { 4, 36, 48 }, round = 0, listed = false }, -- Dark Upheaval
            { spellID = 1251361, durations = { 14, 94 }, round = 0, listed = false }, -- Shadow's Advance
            { spellID = 1260712, durations = { 18, 60 }, round = 0, listed = false }, -- Oblivion's Wrath
            { spellID = 1280015, durations = { 20 }, round = 0, listed = false }, -- Void Marked
            { spellID = 1249262, durations = { 32 }, round = 0, listed = false }, -- Umbral Collapse
            { spellID = 1258883, durations = { 160 }, round = 0, listed = false }, -- Void Fall
        },
        [17] = { -- LFR
            { spellID = 1249251, durations = { 4, 36 }, round = 0, listed = false }, -- Dark Upheaval
            { spellID = 1251361, durations = { 12, 84 }, round = 0, listed = false }, -- Shadow's Advance
            { spellID = 1260712, durations = { 18, 48 }, round = 0, listed = false }, -- Oblivion's Wrath
            { spellID = 1249262, durations = { 20 }, round = 0, listed = false }, -- Umbral Collapse
            { spellID = 1258883, durations = { 125 }, round = 0, listed = false }, -- Void Fall
        },
    },
    [3177] = { -- Vorasius
        [0] = { -- Any
            { spellID = 1260052, durations = { 6, 120 }, round = 0, listed = false }, -- Primordial Roar
            { spellID = 1241692, durations = { 16, 136, 240 }, round = 0 }, -- Shadowclaw Slam
            { spellID = 1254199, durations = { 57, 123 }, round = 0, listed = false }, -- Parasite Expulsion
        },
    },
    [3178] = { -- Vaelgor & Ezzorak
        [14] = { -- Normal
            { spellID = 1245645, durations = { 15 }, round = 0 }, -- Rakfang
            { spellID = 1244917, durations = { 16, 25, 32 }, round = 0, listed = false }, -- Void Howl
            { spellID = 1280458, durations = { 19 }, round = 0 }, -- Grappling Maw
            { spellID = 1244221, durations = { 28, 65 }, round = 0, listed = false }, -- Dread Breath
            { spellID = 1262623, durations = { 47 }, round = 0 }, -- Nullbeam
            { spellID = 1245391, durations = { 50, 53 }, round = 0, listed = false }, -- Gloom
        },
        [15] = { -- Heroic
            { spellID = 1262623, durations = { 13, 45 }, round = 0 }, -- Nullbeam
            { spellID = 1280458, durations = { 18 }, round = 0 }, -- Grappling Maw
            { spellID = 1244917, durations = { 25 }, round = 0, listed = false }, -- Void Howl
            { spellID = 1244221, durations = { 27, 65 }, round = 0, listed = false }, -- Dread Breath
            { spellID = 1245391, durations = { 50 }, round = 0, listed = false }, -- Gloom
        },
        [16] = { -- Mythic
            { spellID = 1265131, durations = { 6, 19, 21 }, round = 0 }, -- Vaelwing
            { spellID = 1244221, durations = { 7, 32 }, round = 0, listed = false }, -- Dread Breath
            { spellID = 1244917, durations = { 8, 35, 40, 43 }, round = 0, listed = false }, -- Void Howl
            { spellID = 1245391, durations = { 10, 25, 48 }, round = 0, listed = false }, -- Gloom
            { spellID = 1245645, durations = { 12, 27 }, round = 0 }, -- Rakfang
            { spellID = 1262623, durations = { 18, 30, 45 }, round = 0 }, -- Nullbeam
        },
        [17] = { -- LFR
            { spellID = 1245645, durations = { 15 }, round = 0 }, -- Rakfang
            { spellID = 1244917, durations = { 16, 25, 32 }, round = 0, listed = false }, -- Void Howl
            { spellID = 1280458, durations = { 19 }, round = 0 }, -- Grappling Maw
            { spellID = 1244221, durations = { 28, 65 }, round = 0, listed = false }, -- Dread Breath
            { spellID = 1262623, durations = { 47 }, round = 0 }, -- Nullbeam
            { spellID = 1245391, durations = { 50, 53 }, round = 0, listed = false }, -- Gloom
        },
    },
    [3179] = { -- Fallen-King Salhadaar
        [14] = { -- Normal
            { spellID = 1247738, durations = { 11 }, round = 0, listed = false }, -- Void Convergence
            { spellID = 1250686, durations = { 15 }, round = 0, listed = false }, -- Twisting Obscurity
            { spellID = 1254081, durations = { 18 }, round = 0, listed = false }, -- Fractured Projection
            { spellID = 1248697, durations = { 27 }, round = 0, listed = false }, -- Despotic Command
            { spellID = 1250803, durations = { 34, 35, 36, 42 }, round = 0 }, -- Shattering Twilight
            { spellID = 1246175, durations = { 100 }, round = 0, listed = false }, -- Entropic Unraveling
        },
        [15] = { -- Heroic
            { spellID = 1247738, durations = { 11 }, round = 0, listed = false }, -- Void Convergence
            { spellID = 1250686, durations = { 15 }, round = 0, listed = false }, -- Twisting Obscurity
            { spellID = 1254081, durations = { 18 }, round = 0, listed = false }, -- Fractured Projection
            { spellID = 1248697, durations = { 27 }, round = 0, listed = false }, -- Despotic Command
            { spellID = 1250803, durations = { 34, 35, 36, 42 }, round = 0 }, -- Shattering Twilight
            { spellID = 1246175, durations = { 100 }, round = 0, listed = false }, -- Entropic Unraveling
        },
        [16] = { -- Mythic
            { spellID = 1247738, durations = { 11 }, round = 0, listed = false }, -- Void Convergence
            { spellID = 1250686, durations = { 15 }, round = 0, listed = false }, -- Twisting Obscurity
            { spellID = 1248697, durations = { 22 }, round = 0, listed = false }, -- Despotic Command
            { spellID = 1254081, durations = { 27 }, round = 0, listed = false }, -- Fractured Projection
            { spellID = 1250803, durations = { 34, 35, 36, 44 }, round = 0 }, -- Shattering Twilight
            { spellID = 1246175, durations = { 100 }, round = 0, listed = false }, -- Entropic Unraveling
        },
        [17] = { -- LFR
            { spellID = 1247738, durations = { 11 }, round = 0, listed = false }, -- Void Convergence
            { spellID = 1250686, durations = { 15 }, round = 0, listed = false }, -- Twisting Obscurity
            { spellID = 1254081, durations = { 18 }, round = 0, listed = false }, -- Fractured Projection
            { spellID = 1248697, durations = { 27 }, round = 0, listed = false }, -- Despotic Command
            { spellID = 1250803, durations = { 34, 35, 36, 42 }, round = 0 }, -- Shattering Twilight
            { spellID = 1246175, durations = { 100 }, round = 0, listed = false }, -- Entropic Unraveling
        },
    },
    [3180] = { -- Lightblinded Vanguard
        [14] = { -- Normal
            { spellID = 1246485, durations = { 10 }, round = 0, listed = false }, -- Avenger's Shield
            { spellID = 1248674, durations = { 17 }, round = 0, listed = false }, -- Sacred Shield
            { spellID = 1246749, durations = { 23 }, round = 0, listed = false }, -- Sacred Toll
            { spellID = 1251857, durations = { 26 }, round = 0 }, -- Judgement (Blue)
            { spellID = 1246162, durations = { 35 }, round = 0, listed = false }, -- Aura of Devotion
            { spellID = 1248644, durations = { 38 }, round = 0, listed = false }, -- Divine Toll
            { spellID = 1248449, durations = { 83 }, round = 0, listed = false }, -- Aura of Wrath
            { spellID = 1248983, durations = { 86 }, round = 0, listed = false }, -- Execution Sentence
            { spellID = 1248451, durations = { 131 }, round = 0, listed = false }, -- Aura of Peace
        },
        [15] = { -- Heroic
            { spellID = 1246749, durations = { 10 }, round = 0, listed = false }, -- Sacred Toll
            { spellID = 1246485, durations = { 15 }, round = 0, listed = false }, -- Avenger's Shield
            { spellID = 1248674, durations = { 17 }, round = 0, listed = false }, -- Sacred Shield
            { spellID = 1246765, durations = { 18 }, round = 0, listed = false }, -- Divine Storm
            { spellID = 1251857, durations = { 26 }, round = 0 }, -- Judgement (Blue)
            { spellID = 1246162, durations = { 35 }, round = 0, listed = false }, -- Aura of Devotion
            { spellID = 1248644, durations = { 38 }, round = 0, listed = false }, -- Divine Toll
            { spellID = 1255738, durations = { 47 }, round = 0, listed = false }, -- Searing Radiance
            { spellID = 1248449, durations = { 83 }, round = 0, listed = false }, -- Aura of Wrath
            { spellID = 1248983, durations = { 86 }, round = 0, listed = false }, -- Execution Sentence
            { spellID = 1248451, durations = { 131 }, round = 0, listed = false }, -- Aura of Peace
        },
        [16] = { -- Mythic
            { spellID = 1276243, durations = { 4, 57, 110 }, round = 2, listed = false }, -- Zealous Spirit
            { spellID = 1255738, durations = { 7, 59 }, round = 2, listed = false }, -- Searing Radiance
            { spellID = 1246485, durations = { 12, 66 }, round = 2, listed = false }, -- Avenger's Shield
            { spellID = 1246765, durations = { 15, 123 }, round = 2, listed = false }, -- Divine Storm
            { spellID = 1246749, durations = { 18, 20 }, round = 2, listed = false }, -- Sacred Toll
            { spellID = 1246162, durations = { 26 }, round = 2, listed = false }, -- Aura of Devotion
            { spellID = 1248644, durations = { 29 }, round = 2, listed = false }, -- Divine Toll
            { spellID = 1248674, durations = { 30 }, round = 2, listed = false }, -- Sacred Shield
            { spellID = 1251857, durations = { 36, 58 }, round = 2 }, -- Judgement (Blue)
            { spellID = 1246736, durations = { 62 }, round = 2 }, -- Judgement (Red)
            { spellID = 1248449, durations = { 79 }, round = 2, listed = false }, -- Aura of Wrath
            { spellID = 1248983, durations = { 82 }, round = 2, listed = false }, -- Execution Sentence
            { spellID = 1248451, durations = { 132 }, round = 2, listed = false }, -- Aura of Peace
            { spellID = 1248710, durations = { 135 }, round = 2, listed = false }, -- Tyr's Wrath
        },
        [17] = { -- LFR
            { spellID = 1246485, durations = { 10 }, round = 0, listed = false }, -- Avenger's Shield
            { spellID = 1248674, durations = { 17 }, round = 0, listed = false }, -- Sacred Shield
            { spellID = 1246749, durations = { 23 }, round = 0, listed = false }, -- Sacred Toll
            { spellID = 1251857, durations = { 26 }, round = 0 }, -- Judgement (Blue)
            { spellID = 1246162, durations = { 35 }, round = 0, listed = false }, -- Aura of Devotion
            { spellID = 1248644, durations = { 38 }, round = 0, listed = false }, -- Divine Toll
            { spellID = 1248449, durations = { 83 }, round = 0, listed = false }, -- Aura of Wrath
            { spellID = 1248983, durations = { 86 }, round = 0, listed = false }, -- Execution Sentence
            { spellID = 1248451, durations = { 131 }, round = 0, listed = false }, -- Aura of Peace
        },
    },
    [3181] = { -- Crown of the Cosmos
        [14] = { -- Normal
            { spellID = 1243982, durations = { 1.5, 3, 6, 9.5 }, round = 1, listed = false }, -- Silverstrike Barrage
            { spellID = 1233865, durations = { 2, 13, 29, 30, 46.5 }, round = 1, listed = false }, -- Null Corona
            { spellID = 1232467, durations = { 7, 28, 31.5, 32 }, round = 1, listed = false }, -- Grasp of Emptiness
            { spellID = 1239080, durations = { 9 }, round = 1, listed = false }, -- Aspect of the End
            { spellID = 1246461, durations = { 12 }, round = 1 }, -- Rift Slash
            { spellID = 1237038, durations = { 15 }, round = 1, listed = false }, -- Voidstalker's Sting
            { spellID = 1255368, durations = { 16, 59.5 }, round = 1, listed = false }, -- Void Expulsion
            { spellID = 1243753, durations = { 19.5 }, round = 1, listed = false }, -- Ravenous Abyss [Vorelus]
            { spellID = 1246918, durations = { 22 }, round = 1, listed = false }, -- Cosmic Barrier
            { spellID = 1233602, durations = { 23, 23.5 }, round = 1, listed = false }, -- Silverstrike Arrow
            { spellID = 1238843, durations = { 59 }, round = 1, listed = false }, -- Devouring Cosmos
        },
        [15] = { -- Heroic
            { spellID = 1243982, durations = { 1.5, 3, 6, 9.5 }, round = 1, listed = false }, -- Silverstrike Barrage
            { spellID = 1233865, durations = { 2, 13, 29, 30, 46.5 }, round = 1, listed = false }, -- Null Corona
            { spellID = 1232467, durations = { 7, 17, 28, 31.5, 32 }, round = 1, listed = false }, -- Grasp of Emptiness
            { spellID = 1239080, durations = { 9 }, round = 1, listed = false }, -- Aspect of the End
            { spellID = 1255368, durations = { 11.5, 16 }, round = 1, listed = false }, -- Void Expulsion
            { spellID = 1237038, durations = { 15 }, round = 1, listed = false }, -- Voidstalker's Sting
            { spellID = 1243753, durations = { 19.5 }, round = 1, listed = false }, -- Ravenous Abyss [Vorelus]
            { spellID = 1246918, durations = { 22 }, round = 1, listed = false }, -- Cosmic Barrier
            { spellID = 1233602, durations = { 23, 23.5 }, round = 1, listed = false }, -- Silverstrike Arrow
            { spellID = 1233787, durations = { 26 }, round = 1 }, -- Dark Hand [Morium]
            { spellID = 1238843, durations = { 59, 60 }, round = 1, listed = false }, -- Devouring Cosmos
        },
        [16] = { -- Mythic
            { spellID = 1233865, durations = { 1.2, 1.3, 1.7, 22.5, 37.1 }, round = 1, listed = false }, -- Null Corona
            { spellID = 1232467, durations = { 3.8, 4.2, 23.3, 26.2, 26.3, 26.7, 103.3, 103.8 }, round = 1, listed = false }, -- Grasp of Emptiness
            { spellID = 1255368, durations = { 9.6, 10, 32.5 }, round = 1, listed = false }, -- Void Expulsion
            { spellID = 1237038, durations = { 15.5 }, round = 1, listed = false }, -- Voidstalker's Sting
            { spellID = 1233602, durations = { 17.5, 19.2, 19.6 }, round = 1, listed = false }, -- Silverstrike Arrow
            { spellID = 1243753, durations = { 19.5 }, round = 1, listed = false }, -- Ravenous Abyss [Vorelus]
            { spellID = 1233787, durations = { 26 }, round = 1 }, -- Dark Hand [Morium]
        },
        [17] = { -- LFR
            { spellID = 1243982, durations = { 1.5, 3, 6, 9.5 }, round = 1, listed = false }, -- Silverstrike Barrage
            { spellID = 1233865, durations = { 2, 13, 29, 30, 46.5 }, round = 1, listed = false }, -- Null Corona
            { spellID = 1232467, durations = { 7, 28, 31.5, 32 }, round = 1, listed = false }, -- Grasp of Emptiness
            { spellID = 1239080, durations = { 9 }, round = 1, listed = false }, -- Aspect of the End
            { spellID = 1246461, durations = { 12 }, round = 1 }, -- Rift Slash
            { spellID = 1237038, durations = { 15 }, round = 1, listed = false }, -- Voidstalker's Sting
            { spellID = 1255368, durations = { 16, 59.5 }, round = 1, listed = false }, -- Void Expulsion
            { spellID = 1243753, durations = { 19.5 }, round = 1, listed = false }, -- Ravenous Abyss [Vorelus]
            { spellID = 1246918, durations = { 22 }, round = 1, listed = false }, -- Cosmic Barrier
            { spellID = 1233602, durations = { 23, 23.5 }, round = 1, listed = false }, -- Silverstrike Arrow
            { spellID = 1238843, durations = { 59 }, round = 1, listed = false }, -- Devouring Cosmos
        },
    },
    [3182] = { -- Belo'ren, Child of Al'ar
        [14] = { -- Normal
            { spellID = 1260763, durations = { 18, 20 }, round = 0 }, -- Guardian's Edict
            { spellID = 1242260, durations = { 21 }, round = 0, listed = false }, -- Infused Quills
            { spellID = 1244344, durations = { 34 }, round = 0, listed = false }, -- Eternal Burns
            { spellID = 1242515, durations = { 50 }, round = 0, listed = false }, -- Voidlight Convergence
        },
        [15] = { -- Heroic
            { spellID = 1260763, durations = { 18, 20 }, round = 0 }, -- Guardian's Edict
            { spellID = 1242260, durations = { 21 }, round = 0, listed = false }, -- Infused Quills
            { spellID = 1244344, durations = { 34 }, round = 0, listed = false }, -- Eternal Burns
            { spellID = 1242515, durations = { 50 }, round = 0, listed = false }, -- Voidlight Convergence
        },
        [16] = { -- Mythic
            { spellID = 1241292, durations = { 8 }, round = 0, listed = false }, -- Light/Void Dive
            { spellID = 1242260, durations = { 10, 19 }, round = 0, listed = false }, -- Infused Quills
            { spellID = 1260763, durations = { 16, 20 }, round = 0 }, -- Guardian's Edict
            { spellID = 1244344, durations = { 30 }, round = 0, listed = false }, -- Eternal Burns
            { spellID = 1242515, durations = { 50 }, round = 0, listed = false }, -- Voidlight Convergence
        },
        [17] = { -- LFR
            { spellID = 1260763, durations = { 18, 20 }, round = 0 }, -- Guardian's Edict
            { spellID = 1242260, durations = { 21 }, round = 0, listed = false }, -- Infused Quills
            { spellID = 1244344, durations = { 34 }, round = 0, listed = false }, -- Eternal Burns
            { spellID = 1242515, durations = { 50 }, round = 0, listed = false }, -- Voidlight Convergence
        },
    },
    [3183] = { -- Midnight Falls
        [14] = { -- Normal
            { spellID = 1266388, durations = { 6, 26 }, round = 0, listed = false }, -- Dark Constellation
            { spellID = 1249620, durations = { 10 }, round = 0, listed = false }, -- Death's Dirge
            { spellID = 1250898, durations = { 14 }, round = 0, listed = false }, -- The Dark Archangel
            { spellID = 1267049, durations = { 20, 23 }, round = 0 }, -- Heaven's Lance
            { spellID = 1266897, durations = { 31 }, round = 0, listed = false }, -- Light Siphon
            { spellID = 1253915, durations = { 35 }, round = 0, listed = false }, -- Heaven's Glaives
            { spellID = 1279420, durations = { 40 }, round = 0, listed = false }, -- Dark Quasar [Stage 1 Only]
            { spellID = 1282469, durations = { 45 }, round = 0, listed = false }, -- Dark Quasar [Intermission Only]
            { spellID = 1251386, durations = { 55 }, round = 0, listed = false }, -- Safeguard Prism
            { spellID = 1281194, durations = { 97 }, round = 0, listed = false }, -- Dark Meltdown
        },
        [15] = { -- Heroic
            { spellID = 1266388, durations = { 6, 26 }, round = 0, listed = false }, -- Dark Constellation
            { spellID = 1249620, durations = { 10 }, round = 0, listed = false }, -- Death's Dirge
            { spellID = 1250898, durations = { 14 }, round = 0, listed = false }, -- The Dark Archangel
            { spellID = 1267049, durations = { 20, 23 }, round = 0 }, -- Heaven's Lance
            { spellID = 1266897, durations = { 31 }, round = 0, listed = false }, -- Light Siphon
            { spellID = 1253915, durations = { 35 }, round = 0, listed = false }, -- Heaven's Glaives
            { spellID = 1279420, durations = { 40 }, round = 0, listed = false }, -- Dark Quasar [Stage 1 Only]
            { spellID = 1282469, durations = { 45 }, round = 0, listed = false }, -- Dark Quasar [Intermission Only]
            { spellID = 1251386, durations = { 55 }, round = 0, listed = false }, -- Safeguard Prism
            { spellID = 1281194, durations = { 97 }, round = 0, listed = false }, -- Dark Meltdown
        },
        [16] = { -- Mythic
            { spellID = 1284931, durations = { 3 }, round = 0, listed = false }, -- Termination Prism
            { spellID = 1267049, durations = { 20, 30, 40 }, round = 0 }, -- Heaven's Lance
            { spellID = 1253915, durations = { 26 }, round = 0, listed = false }, -- Heaven's Glaives
            { spellID = 1284980, durations = { 31 }, round = 0, listed = false }, -- Grim Symphony
            { spellID = 1282412, durations = { 33 }, round = 0, listed = false }, -- Core Harvest
            { spellID = 1282469, durations = { 45 }, round = 0, listed = false }, -- Dark Quasar [Intermission Only]
            { spellID = 1250898, durations = { 55 }, round = 0, listed = false }, -- The Dark Archangel
            { spellID = 1281194, durations = { 97 }, round = 0, listed = false }, -- Dark Meltdown
        },
        [17] = { -- LFR
            { spellID = 1266388, durations = { 6, 26 }, round = 0, listed = false }, -- Dark Constellation
            { spellID = 1249620, durations = { 10 }, round = 0, listed = false }, -- Death's Dirge
            { spellID = 1250898, durations = { 14 }, round = 0, listed = false }, -- The Dark Archangel
            { spellID = 1267049, durations = { 20, 23 }, round = 0 }, -- Heaven's Lance
            { spellID = 1266897, durations = { 31 }, round = 0, listed = false }, -- Light Siphon
            { spellID = 1253915, durations = { 35 }, round = 0, listed = false }, -- Heaven's Glaives
            { spellID = 1279420, durations = { 40 }, round = 0, listed = false }, -- Dark Quasar [Stage 1 Only]
            { spellID = 1282469, durations = { 45 }, round = 0, listed = false }, -- Dark Quasar [Intermission Only]
            { spellID = 1251386, durations = { 55 }, round = 0, listed = false }, -- Safeguard Prism
            { spellID = 1281194, durations = { 97 }, round = 0, listed = false }, -- Dark Meltdown
        },
    },
    [3199] = { -- Lightblossom Trinity
        [0] = { -- Any
            { spellID = 1235640, durations = { 4, 10 }, round = 0, listed = false }, -- Thornblade
        },
    },
    [3200] = { -- Ikuzz the Light Hunter
        [0] = { -- Any
            { spellID = 1236746, durations = { 6, 29 }, round = 0, listed = false }, -- Verdant Stomp
            { spellID = 1236709, durations = { 20, 22 }, round = 0, listed = false }, -- Thorncaller Roar
            { spellID = 1237090, durations = { 40, 50 }, round = 0, listed = false }, -- Bloodthirsty Gaze
        },
    },
    [3201] = { -- Lightwarden Ruia
        [0] = { -- Any
            { spellID = 1239882, durations = { 0.5 }, round = 1, listed = false }, -- Shapeshift: Moonkin
            { spellID = 1239883, durations = { 2.5 }, round = 1, listed = false }, -- Shapeshift: Haranir
        },
    },
    [3207] = { -- The Hoardmonger
        [0] = { -- Any
            { spellID = 1235118, durations = { 6 }, round = 0, listed = false }, -- Ravenous Bellow
            { spellID = 1253268, durations = { 16 }, round = 0, listed = false }, -- Earthshatter Slam
        },
    },
    [3209] = { -- Nalorakk Den
        [0] = { -- Any
            { spellID = 1242860, durations = { 5, 10 }, round = 0, listed = false }, -- Echoing Maul
            { spellID = 1243569, durations = { 13 }, round = 0 }, -- Overwhelming Onslaught
            { spellID = 1243011, durations = { 54 }, round = 0, listed = false }, -- Fury of the War God
        },
    },
    [3212] = { -- Muro'jin and Nekraxx
        [8] = { -- Mythic Keystone
            { spellID = 1266480, durations = { 5 } }, -- Flanking Spear
            { spellID = 1246666, durations = { 12 }, listed = false }, -- Infected Pinions
            { spellID = 1260731, durations = { 20 }, listed = false }, -- Freezing Trap
            { spellID = 1243900, durations = { 28 }, listed = false }, -- Fetid Quillstorm
            { spellID = 1260643, durations = { 35 }, listed = false }, -- Barrage
            { spellID = 1249479, durations = { 41 }, listed = false }, -- Carrion Swoop
        },
    },
    [3213] = { -- Vordaza
        [0] = { -- Any
            { spellID = 1250708, durations = { 70 }, round = 2, listed = false }, -- Necrotic Convergence
        },
        [8] = { -- Mythic Keystone
            { spellID = 1251554, durations = { 3 } }, -- Drain Soul
            { spellID = 1251204, durations = { 14.166 }, listed = false }, -- Wrest Phantoms
            { spellID = 1252054, durations = { 25.333 }, listed = false }, -- Unmake
            { spellID = 1250708, durations = { 70 }, round = 2, listed = false }, -- Necrotic Convergence
        },
    },
    [3214] = { -- Rak'tul, Vessel of Souls
        [0] = { -- Any
            { spellID = 1253788, durations = { 70 }, round = 1, listed = false }, -- Soulrending Roar
        },
        [8] = { -- Mythic Keystone
            { spellID = 1251023, durations = { 4 } }, -- Spiritbreaker
            { spellID = 1252676, durations = { 17.2 }, listed = false }, -- Crush Souls
            { spellID = 1253788, durations = { 70 }, listed = false }, -- Soulrending Roar
            { spellID = 1253788, durations = { 70 }, round = 1, listed = false }, -- Soulrending Roar
        },
    },
    [3285] = { -- Taz'Rah
        [0] = { -- Any
            { spellID = 1222098, durations = { 6 }, round = 0, listed = false }, -- Nether Dash
            { spellID = 1296963, durations = { 16 }, round = 0, listed = false }, -- Umbral Rupture
            { spellID = 1297017, durations = { 25 }, round = 0 }, -- Void Blast
            { spellID = 1300259, durations = { 31 }, round = 0, listed = false }, -- Dark Bloom
        },
    },
    [3286] = { -- Atroxus
        [0] = { -- Any
            { spellID = 1262497, durations = { 35 }, round = 0, listed = false }, -- Monstrous Roar
        },
    },
    [3287] = { -- Charonus
        [0] = { -- Any
            { spellID = 1282770, durations = { 5 }, round = 0, listed = false }, -- Unstable Singularity
            { spellID = 1227264, durations = { 17 }, round = 0, listed = false }, -- Cosmic Crash
            { spellID = 1263982, durations = { 28 }, round = 0, listed = false }, -- Gravitic Orbs
            { spellID = 1311923, durations = { 34 }, round = 0 }, -- Dark Waves
            { spellID = 1222755, durations = { 43 }, round = 0, listed = false }, -- Void Cascade (Mythic)
        },
    },
    [3306] = { -- Chimaerus the Undreamt God
        [14] = { -- Normal
            { spellID = 1245406, durations = { 1, 30 }, round = 0, listed = false }, -- Ravenous Dive
            { spellID = 1245486, durations = { 2, 8 }, round = 0, listed = false }, -- Corrupted Devastation
            { spellID = 1246621, durations = { 3, 18 }, round = 0, listed = false }, -- Caustic Phlegm
            { spellID = 1258610, durations = { 7, 82 }, round = 0, listed = false }, -- Rift Emergence
            { spellID = 1262289, durations = { 16, 81 }, round = 0, listed = false }, -- Alndust Upheaval
            { spellID = 1257085, durations = { 23, 29 }, round = 0, listed = false }, -- Consuming Miasma
            { spellID = 1272726, durations = { 40 }, round = 0, listed = false }, -- Rending Tear
            { spellID = 1245396, durations = { 72 }, round = 0, listed = false }, -- Consume
        },
        [15] = { -- Heroic
            { spellID = 1245406, durations = { 1, 30 }, round = 0, listed = false }, -- Ravenous Dive
            { spellID = 1245486, durations = { 2, 8 }, round = 0, listed = false }, -- Corrupted Devastation
            { spellID = 1246621, durations = { 3, 18 }, round = 0, listed = false }, -- Caustic Phlegm
            { spellID = 1258610, durations = { 6 }, round = 0, listed = false }, -- Rift Emergence
            { spellID = 1262289, durations = { 14 }, round = 0, listed = false }, -- Alndust Upheaval
            { spellID = 1257085, durations = { 23, 29 }, round = 0, listed = false }, -- Consuming Miasma
            { spellID = 1257087, durations = { 32, 35, 50 }, round = 0, listed = false }, -- Consuming Miasma
            { spellID = 1272726, durations = { 36 }, round = 0, listed = false }, -- Rending Tear
            { spellID = 1245396, durations = { 65 }, round = 0, listed = false }, -- Consume
        },
        [16] = { -- Mythic
            { spellID = 1245406, durations = { 1, 20 }, round = 0, listed = false }, -- Ravenous Dive
            { spellID = 1245486, durations = { 2, 8 }, round = 0, listed = false }, -- Corrupted Devastation
            { spellID = 1258610, durations = { 6, 75 }, round = 0, listed = false }, -- Rift Emergence
            { spellID = 1246621, durations = { 9, 18 }, round = 0, listed = false }, -- Caustic Phlegm
            { spellID = 1257085, durations = { 23, 29 }, round = 0, listed = false }, -- Consuming Miasma
            { spellID = 1246653, durations = { 24, 26, 48 }, round = 0, listed = false }, -- Caustic Phlegm
            { spellID = 1257087, durations = { 32, 37, 51 }, round = 0, listed = false }, -- Consuming Miasma
            { spellID = 1272726, durations = { 36 }, round = 0, listed = false }, -- Rending Tear
            { spellID = 1264756, durations = { 39 }, round = 0, listed = false }, -- Rift Madness
            { spellID = 1245396, durations = { 65, 72 }, round = 0, listed = false }, -- Consume
        },
        [17] = { -- LFR
            { spellID = 1245406, durations = { 1, 30 }, round = 0, listed = false }, -- Ravenous Dive
            { spellID = 1245486, durations = { 2, 8 }, round = 0, listed = false }, -- Corrupted Devastation
            { spellID = 1246621, durations = { 3, 18 }, round = 0, listed = false }, -- Caustic Phlegm
            { spellID = 1258610, durations = { 7, 82 }, round = 0, listed = false }, -- Rift Emergence
            { spellID = 1262289, durations = { 16, 81 }, round = 0, listed = false }, -- Alndust Upheaval
            { spellID = 1257085, durations = { 23, 29 }, round = 0, listed = false }, -- Consuming Miasma
            { spellID = 1272726, durations = { 40 }, round = 0, listed = false }, -- Rending Tear
            { spellID = 1245396, durations = { 72 }, round = 0, listed = false }, -- Consume
        },
    },
    [3328] = { -- Chief Corewright Kasreth
        [0] = { -- Any
            { spellID = 1251579, durations = { 1, 11 }, round = 0, listed = false }, -- Leyline Array
            { spellID = 1251772, durations = { 5, 12 }, round = 0, listed = false }, -- Reflux Charge
            { spellID = 1264048, durations = { 10, 13 }, round = 0, listed = false }, -- Flux Collapse
            { spellID = 1257509, durations = { 38 }, round = 0, listed = false }, -- Corespark Detonation
        },
    },
    [3333] = { -- Lothraxion
        [0] = { -- Any
            { spellID = 1253950, durations = { 2, 26 }, round = 0 }, -- Searing Rend
            { spellID = 1255531, durations = { 10, 24 }, round = 0, listed = false }, -- Flicker
            { spellID = 1253855, durations = { 11, 25 }, round = 0, listed = false }, -- Brilliant Dispersion
            { spellID = 1257595, durations = { 52 }, round = 0, listed = false }, -- Divine Guile
        },
    },
    [3372] = { -- Nullaeus
        [0] = { -- Any
            { spellID = 1280086, durations = { 7, 21, 21.3, 21.8, 36 }, round = 1, listed = false }, -- Emptiness of the Void
            { spellID = 1280087, durations = { 12, 15.5, 15.8, 16.1 }, round = 1, listed = false }, -- Imploding Strike
            { spellID = 1280088, durations = { 16, 18.5, 18.8, 19.1 }, round = 1, listed = false }, -- Devouring Essence
        },
    },
    [3379] = { -- Nymrissa Wavecaller
        [0] = { -- Any
            { spellID = 1276710, durations = { 7, 25 }, round = 0, listed = false }, -- Alluring Bubble
            { spellID = 1260837, durations = { 8, 23, 33 }, round = 0, listed = false }, -- Abyssal Rain
            { spellID = 1313393, durations = { 17, 35 }, round = 0, listed = false }, -- Chilling Frost
            { spellID = 1257717, durations = { 18 }, round = 0, listed = false }, -- Alluring Bubble
            { spellID = 1258668, durations = { 89, 107 }, round = 0, listed = false }, -- Swirling Whirlpools
        },
    },
    [3420] = { -- Sszorak
        [0] = { -- Any
            { spellID = 1277025, durations = { 5, 6 }, round = 0 }, -- Apex Predator
            { spellID = 1305959, durations = { 29, 32, 36 }, round = 0, listed = false }, -- Venomous Surge
            { spellID = 1285425, durations = { 39, 43, 49 }, round = 0, listed = false }, -- Raging Crosswinds
            { spellID = 1285732, durations = { 100, 111, 125 }, round = 0, listed = false }, -- Howling Maelstrom
        },
    },
    [3421] = { -- The Twin Fangs
        [14] = { -- Normal
            { spellID = 1289192, durations = { 10 }, round = 0, listed = false }, -- Caustic Deluge
            { spellID = 1288538, durations = { 22, 23 }, round = 0 }, -- Stone Breaker
            { spellID = 1291404, durations = { 41 }, round = 0, listed = false }, -- Venomous Emergence
            { spellID = 1290809, durations = { 50 }, round = 0, listed = false }, -- Coiling Ichor
            { spellID = 1290956, durations = { 59 }, round = 0, listed = false }, -- Stir the Depths
            { spellID = 1290516, durations = { 71 }, round = 0, listed = false }, -- Ravenous Feast
            { spellID = 1308556, durations = { 163 }, round = 0, listed = false }, -- Submerge
        },
        [15] = { -- Heroic
            { spellID = 1289192, durations = { 9 }, round = 0, listed = false }, -- Caustic Deluge
            { spellID = 1288538, durations = { 20, 22 }, round = 0 }, -- Stone Breaker
            { spellID = 1291404, durations = { 37 }, round = 0, listed = false }, -- Venomous Emergence
            { spellID = 1290809, durations = { 44 }, round = 0, listed = false }, -- Coiling Ichor
            { spellID = 1290956, durations = { 52 }, round = 0, listed = false }, -- Stir the Depths
            { spellID = 1290516, durations = { 63 }, round = 0, listed = false }, -- Ravenous Feast
            { spellID = 1308556, durations = { 144 }, round = 0, listed = false }, -- Submerge
        },
        [16] = { -- Mythic
            { spellID = 1288538, durations = { 18 }, round = 0 }, -- Stone Breaker
            { spellID = 1290809, durations = { 40 }, round = 0, listed = false }, -- Coiling Ichor
            { spellID = 1290956, durations = { 47 }, round = 0, listed = false }, -- Stir the Depths
            { spellID = 1290516, durations = { 57 }, round = 0, listed = false }, -- Ravenous Feast
            { spellID = 1308556, durations = { 130 }, round = 0, listed = false }, -- Submerge
        },
        [17] = { -- LFR
            { spellID = 1289192, durations = { 10 }, round = 0, listed = false }, -- Caustic Deluge
            { spellID = 1288538, durations = { 22, 23 }, round = 0 }, -- Stone Breaker
            { spellID = 1291404, durations = { 41 }, round = 0, listed = false }, -- Venomous Emergence
            { spellID = 1290809, durations = { 50 }, round = 0, listed = false }, -- Coiling Ichor
            { spellID = 1290956, durations = { 59 }, round = 0, listed = false }, -- Stir the Depths
            { spellID = 1290516, durations = { 71 }, round = 0, listed = false }, -- Ravenous Feast
            { spellID = 1308556, durations = { 163 }, round = 0, listed = false }, -- Submerge
        },
    },
    [3429] = { -- The Coiled Altar
        [16] = { -- Mythic
            { spellID = 1299960, durations = { 2, 41, 60 }, round = 0, listed = false }, -- Toxic Deluge
            { spellID = 1289900, durations = { 6, 48, 55, 104 }, round = 0, listed = false }, -- Dreadmarch
            { spellID = 1283832, durations = { 12 }, round = 0, listed = false }, -- Axegrinder
            { spellID = 1286441, durations = { 13, 62, 90 }, round = 0, listed = false }, -- Spiritcackle
            { spellID = 1286895, durations = { 18, 24, 44, 63 }, round = 0, listed = false }, -- Gloombomb
            { spellID = 1299680, durations = { 20 }, round = 0 }, -- Sever
            { spellID = 1282281, durations = { 28, 35 }, round = 0, listed = false }, -- Venomfang
            { spellID = 1307279, durations = { 32 }, round = 0 }, -- Blighted Sever
            { spellID = 1299266, durations = { 56, 64, 100 }, round = 0, listed = false }, -- Grim Guillotine
            { spellID = 1286918, durations = { 70 }, round = 0, listed = false }, -- Eternal Nightfall
            { spellID = 1282487, durations = { 85 }, round = 0, listed = false }, -- Fangs of the Coiled Altar
            { spellID = 1298381, durations = { 101, 102 }, round = 0, listed = false }, -- Defilement of the Coiled Altar
        },
    },
    [3430] = { -- Nullaeus
        [0] = { -- Any
            { spellID = 1280086, durations = { 7, 21, 21.3, 21.8, 36 }, round = 1, listed = false }, -- Emptiness of the Void
            { spellID = 1280087, durations = { 12, 15.5, 15.8, 16.1 }, round = 1, listed = false }, -- Imploding Strike
            { spellID = 1280088, durations = { 16, 18.5, 18.8, 19.1 }, round = 1, listed = false }, -- Devouring Essence
        },
    },
    [3455] = { -- Vashnik the Malignant
        [14] = { -- Normal
            { spellID = 1280935, durations = { 2, 30, 33 }, round = 0 }, -- Dripping Fangs
            { spellID = 1282525, durations = { 6, 39 }, round = 0, listed = false }, -- Malignant Catalyst
            { spellID = 1281907, durations = { 10, 13, 17, 26, 36 }, round = 0, listed = false }, -- Plague Froth
            { spellID = 1283164, durations = { 20, 80 }, round = 0, listed = false }, -- Imbibe ,"CASTBAR", "CASTBAR_COUNTDOWN"}
            { spellID = 1282117, durations = { 32 }, round = 0, listed = false }, -- Adaptive Infection
        },
        [15] = { -- Heroic
            { spellID = 1282525, durations = { 6, 39 }, round = 0, listed = false }, -- Malignant Catalyst
            { spellID = 1280935, durations = { 8, 27, 28 }, round = 0 }, -- Dripping Fangs
            { spellID = 1282117, durations = { 18, 52 }, round = 0, listed = false }, -- Adaptive Infection
            { spellID = 1283164, durations = { 20, 80 }, round = 0, listed = false }, -- Imbibe ,"CASTBAR", "CASTBAR_COUNTDOWN"}
            { spellID = 1281907, durations = { 30, 33 }, round = 0, listed = false }, -- Plague Froth
        },
        [16] = { -- Mythic
            { spellID = 1282525, durations = { 6, 39 }, round = 0, listed = false }, -- Malignant Catalyst
            { spellID = 1280935, durations = { 8, 27, 28 }, round = 0 }, -- Dripping Fangs
            { spellID = 1282117, durations = { 18, 52 }, round = 0, listed = false }, -- Adaptive Infection
            { spellID = 1283164, durations = { 20, 80 }, round = 0, listed = false }, -- Imbibe ,"CASTBAR", "CASTBAR_COUNTDOWN"}
            { spellID = 1281907, durations = { 30, 33 }, round = 0, listed = false }, -- Plague Froth
        },
        [17] = { -- LFR
            { spellID = 1280935, durations = { 2, 30, 33 }, round = 0 }, -- Dripping Fangs
            { spellID = 1282525, durations = { 6, 39 }, round = 0, listed = false }, -- Malignant Catalyst
            { spellID = 1281907, durations = { 10, 13, 17, 26, 36 }, round = 0, listed = false }, -- Plague Froth
            { spellID = 1283164, durations = { 20, 80 }, round = 0, listed = false }, -- Imbibe ,"CASTBAR", "CASTBAR_COUNTDOWN"}
            { spellID = 1282117, durations = { 32 }, round = 0, listed = false }, -- Adaptive Infection
        },
    },
    [3456] = { -- Rav'i
        [0] = { -- Any
            { spellID = 1296220, durations = { 8, 24 }, round = 0, listed = false }, -- Triple Shot
            { spellID = 1296050, durations = { 13 }, round = 0, listed = false }, -- Regurgitate
            { spellID = 1307894, durations = { 23 }, round = 0, listed = false }, -- Ravenous Stomp
            { spellID = 1296216, durations = { 25, 45 }, round = 0, listed = false }, -- Ssscavenging
        },
    },
    [3457] = { -- The Writhing Coil
        [0] = { -- Any
            { spellID = 1298949, durations = { 7, 16 }, round = 0 }, -- Tail Scythe
            { spellID = 1310357, durations = { 14, 23 }, round = 0, listed = false }, -- Preparing Toxin
            { spellID = 1300686, durations = { 25 }, round = 0, listed = false }, -- Assimilation
            { spellID = 1299940, durations = { 30, 39 }, round = 0, listed = false }, -- Vindictive Onslaught
            { spellID = 1299053, durations = { 44, 53 }, round = 0, listed = false }, -- Death Rattle
        },
    },
    [3458] = { -- Zul'jan
        [0] = { -- Any
            { spellID = 1300876, durations = { 3, 65 }, round = 0, listed = false }, -- Ritual of the Fang
            { spellID = 1301413, durations = { 16, 36 }, round = 0, listed = false }, -- Boneslicer
            { spellID = 1301111, durations = { 18 }, round = 0, listed = false }, -- Axegrinder
        },
    },
    [3470] = { -- Nek'zali the Soulcoiler
        [0] = { -- Any
            { spellID = 1299673, durations = { 8, 48 }, round = 0, listed = false }, -- Invoke
            { spellID = 1305421, durations = { 11 }, round = 0, listed = false }, -- Hungering Pyre
            { spellID = 1287426, durations = { 15, 50 }, round = 0, listed = false }, -- Essence Rend
            { spellID = 1295397, durations = { 20 }, round = 0, listed = false }, -- Restless Amani
            { spellID = 1292036, durations = { 28, 36 }, round = 0 }, -- Possession Barrage
        },
        [14] = { -- Normal
            { spellID = 1299673, durations = { 8, 48 }, round = 0, listed = false }, -- Invoke
            { spellID = 1305421, durations = { 11 }, round = 0, listed = false }, -- Hungering Pyre
            { spellID = 1287426, durations = { 15, 50 }, round = 0, listed = false }, -- Essence Rend
            { spellID = 1295397, durations = { 20, 30 }, round = 0, listed = false }, -- Restless Amani
            { spellID = 1292036, durations = { 28, 36 }, round = 0 }, -- Possession Barrage
        },
        [15] = { -- Heroic
            { spellID = 1299673, durations = { 8, 48 }, round = 0, listed = false }, -- Invoke
            { spellID = 1305421, durations = { 11 }, round = 0, listed = false }, -- Hungering Pyre
            { spellID = 1287426, durations = { 15, 50 }, round = 0, listed = false }, -- Essence Rend
            { spellID = 1295397, durations = { 20, 30 }, round = 0, listed = false }, -- Restless Amani
            { spellID = 1292036, durations = { 28, 36 }, round = 0 }, -- Possession Barrage
        },
        [16] = { -- Mythic
            { spellID = 1299673, durations = { 8, 48 }, round = 0, listed = false }, -- Invoke
            { spellID = 1305421, durations = { 11 }, round = 0, listed = false }, -- Hungering Pyre
            { spellID = 1287426, durations = { 15, 50 }, round = 0, listed = false }, -- Essence Rend
            { spellID = 1295397, durations = { 20, 25 }, round = 0, listed = false }, -- Restless Amani
            { spellID = 1292036, durations = { 28, 36 }, round = 0 }, -- Possession Barrage
        },
        [17] = { -- LFR
            { spellID = 1299673, durations = { 8, 48 }, round = 0, listed = false }, -- Invoke
            { spellID = 1305421, durations = { 11 }, round = 0, listed = false }, -- Hungering Pyre
            { spellID = 1287426, durations = { 15, 50 }, round = 0, listed = false }, -- Essence Rend
            { spellID = 1295397, durations = { 20, 30 }, round = 0, listed = false }, -- Restless Amani
            { spellID = 1292036, durations = { 28, 36 }, round = 0 }, -- Possession Barrage
        },
    },
    [3492] = { -- Ula'tek
        [14] = { -- Normal
            { spellID = 1300530, durations = { 20, 84 }, round = 0, listed = false }, -- Spectral Coils (1287265)
            { spellID = 1295905, durations = { 25, 61 }, round = 0, listed = false }, -- Serpent's Bite
            { spellID = 1292188, durations = { 42 }, round = 0, listed = false }, -- Caustic Waves
            { spellID = 1301510, durations = { 47 }, round = 0, listed = false }, -- Circling Prey
            { spellID = 1298367, durations = { 62, 86 }, round = 0 }, -- Mother's Wrath
            { spellID = 1300751, durations = { 63 }, round = 0, listed = false }, -- Call of the Serpent
            { spellID = 1286860, durations = { 118, 130, 200 }, round = 0, listed = false }, -- Rage of the Shackled,
            { spellID = 1286905, durations = { 230 }, round = 0, listed = false }, -- Fury Unleashed
        },
        [15] = { -- Heroic
            { spellID = 1300530, durations = { 20, 94, 95 }, round = 0, listed = false }, -- Spectral Coils (1287265)
            { spellID = 1295905, durations = { 25, 71 }, round = 0, listed = false }, -- Serpent's Bite
            { spellID = 1302982, durations = { 40 }, round = 0, listed = false }, -- [[,1301117, 1290779, 1301213 ]] },
            { spellID = 1292188, durations = { 42 }, round = 0, listed = false }, -- Caustic Waves
            { spellID = 1300751, durations = { 45 }, round = 0, listed = false }, -- Call of the Serpent
            { spellID = 1292999, durations = { 62 }, round = 0, listed = false }, -- Submerge (P1)
            { spellID = 1298367, durations = { 67, 75, 76 }, round = 0 }, -- Mother's Wrath
            { spellID = 1298559, durations = { 70 }, round = 0, listed = false }, -- Gore Rattle
            { spellID = 1286860, durations = { 118, 129, 205 }, round = 0, listed = false }, -- Rage of the Shackled,
            { spellID = 1286905, durations = { 235 }, round = 0, listed = false }, -- Fury Unleashed
        },
        [16] = { -- Mythic
            { spellID = 1298559, durations = { 20, 90 }, round = 0, listed = false }, -- Gore Rattle
            { spellID = 1298367, durations = { 22, 68, 85 }, round = 0 }, -- Mother's Wrath
            { spellID = 1295905, durations = { 25, 64, 104 }, round = 0, listed = false }, -- Serpent's Bite
            { spellID = 1302982, durations = { 30, 40 }, round = 0, listed = false }, -- [[,1301117, 1290779, 1301213 ]] },
            { spellID = 1300530, durations = { 33, 94 }, round = 0, listed = false }, -- Spectral Coils (1287265)
            { spellID = 1292188, durations = { 50 }, round = 0, listed = false }, -- Caustic Waves
            { spellID = 1292999, durations = { 77 }, round = 0, listed = false }, -- Submerge (P1)
            { spellID = 1286860, durations = { 118, 139, 205 }, round = 0, listed = false }, -- Rage of the Shackled,
            { spellID = 1286905, durations = { 235 }, round = 0, listed = false }, -- Fury Unleashed
        },
        [17] = { -- LFR
            { spellID = 1300530, durations = { 20, 84 }, round = 0, listed = false }, -- Spectral Coils (1287265)
            { spellID = 1295905, durations = { 25, 61 }, round = 0, listed = false }, -- Serpent's Bite
            { spellID = 1292188, durations = { 42 }, round = 0, listed = false }, -- Caustic Waves
            { spellID = 1301510, durations = { 47 }, round = 0, listed = false }, -- Circling Prey
            { spellID = 1298367, durations = { 62, 86 }, round = 0 }, -- Mother's Wrath
            { spellID = 1300751, durations = { 63 }, round = 0, listed = false }, -- Call of the Serpent
            { spellID = 1286860, durations = { 118, 130, 200 }, round = 0, listed = false }, -- Rage of the Shackled,
            { spellID = 1286905, durations = { 230 }, round = 0, listed = false }, -- Fury Unleashed
        },
    },
    [3508] = { -- Azta'rec
        [0] = { -- Any
            { spellID = 1293824, durations = { 10, 21.25, 21.375, 21.5, 21.65, 21.815 }, round = 3, listed = false }, -- Void Toxin
            { spellID = 1309418, durations = { 23, 26, 28.5, 28.65, 28.815, 31.5, 31.65 }, round = 3, listed = false }, -- Venom Storm
        },
    },
    [3513] = { -- Kith'ix
        [14] = { -- Normal
            { spellID = 1308873, durations = { 3 }, round = 0, listed = false }, -- Null Gate
            { spellID = 1301511, durations = { 5 }, round = 0, listed = false }, -- Voidswarm
            { spellID = 1304930, durations = { 20, 22, 77 }, round = 0, listed = false }, -- Dark Devastation
            { spellID = 1303681, durations = { 21, 34 }, round = 0, listed = false }, -- Twisted Appendage
            { spellID = 1303406, durations = { 30, 67, 89 }, round = 0, listed = false }, -- Abyssal Grasp
            { spellID = 1304424, durations = { 31, 62 }, round = 0, listed = false }, -- Extinguish
            { spellID = 1304045, durations = { 37, 40, 82 }, round = 0, listed = false }, -- Unspeakable Horrors
            { spellID = 1301479, durations = { 61, 121 }, round = 0, listed = false }, -- Eightfold Eclipse
        },
        [15] = { -- Heroic
            { spellID = 1308873, durations = { 3 }, round = 0, listed = false }, -- Null Gate
            { spellID = 1301511, durations = { 5 }, round = 0, listed = false }, -- Voidswarm
            { spellID = 1303681, durations = { 12, 18, 32 }, round = 0, listed = false }, -- Twisted Appendage
            { spellID = 1304930, durations = { 20, 22, 69 }, round = 0, listed = false }, -- Dark Devastation
            { spellID = 1303406, durations = { 27, 62, 82 }, round = 0, listed = false }, -- Abyssal Grasp
            { spellID = 1304045, durations = { 33, 37, 76 }, round = 0, listed = false }, -- Unspeakable Horrors
            { spellID = 1303169, durations = { 40 }, round = 0, listed = false }, -- Divine Radiance
            { spellID = 1304424, durations = { 57 }, round = 0, listed = false }, -- Extinguish
            { spellID = 1301479, durations = { 61 }, round = 0, listed = false }, -- Eightfold Eclipse
        },
        [16] = { -- Mythic
            { spellID = 1308873, durations = { 1 }, round = 0, listed = false }, -- Null Gate
            { spellID = 1301511, durations = { 5 }, round = 0, listed = false }, -- Voidswarm
            { spellID = 1303681, durations = { 12, 15, 18 }, round = 0, listed = false }, -- Twisted Appendage
            { spellID = 1304930, durations = { 19, 20, 23, 66 }, round = 0, listed = false }, -- Dark Devastation
            { spellID = 1303406, durations = { 27, 82 }, round = 0, listed = false }, -- Abyssal Grasp
            { spellID = 1304045, durations = { 37, 47 }, round = 0, listed = false }, -- Unspeakable Horrors
            { spellID = 1303169, durations = { 40 }, round = 0, listed = false }, -- Divine Radiance
            { spellID = 1304424, durations = { 42, 67 }, round = 0, listed = false }, -- Extinguish
            { spellID = 1302951, durations = { 52 }, round = 0, listed = false }, -- Intermission
            { spellID = 1301479, durations = { 61 }, round = 0, listed = false }, -- Eightfold Eclipse
        },
        [17] = { -- LFR
            { spellID = 1308873, durations = { 3 }, round = 0, listed = false }, -- Null Gate
            { spellID = 1301511, durations = { 5 }, round = 0, listed = false }, -- Voidswarm
            { spellID = 1304930, durations = { 20, 22, 77 }, round = 0, listed = false }, -- Dark Devastation
            { spellID = 1303681, durations = { 21, 34 }, round = 0, listed = false }, -- Twisted Appendage
            { spellID = 1303406, durations = { 30, 67, 89 }, round = 0, listed = false }, -- Abyssal Grasp
            { spellID = 1304424, durations = { 31, 62 }, round = 0, listed = false }, -- Extinguish
            { spellID = 1304045, durations = { 37, 40, 82 }, round = 0, listed = false }, -- Unspeakable Horrors
            { spellID = 1301479, durations = { 61, 121 }, round = 0, listed = false }, -- Eightfold Eclipse
        },
    },
    [3525] = { -- Azta'rec
        [0] = { -- Any
            { spellID = 1293824, durations = { 10, 21.25, 21.375, 21.5, 21.65, 21.815 }, round = 3, listed = false }, -- Void Toxin
            { spellID = 1309418, durations = { 23, 26, 28.5, 28.65, 28.815, 31.5, 31.65 }, round = 3, listed = false }, -- Venom Storm
        },
    },
    [3540] = { -- Azhemoth
        [15] = { -- Heroic
            { spellID = 1313406, durations = { 3 }, round = 0, listed = false }, -- Bonecrumble Slam
            { spellID = 1310265, durations = { 9, 10 }, round = 0, listed = false }, -- Earthfracture Stomp
            { spellID = 1308551, durations = { 16 }, round = 0, listed = false }, -- Crystalline Sling
            { spellID = 1327518, durations = { 21, 121 }, round = 0, listed = false }, -- Radiant Deluge
            { spellID = 1310958, durations = { 25, 26 }, round = 0, listed = false }, -- Rupturing Spikes
            { spellID = 1308615, durations = { 96 }, round = 0, listed = false }, -- Crystalline Rebound
            { spellID = 1309209, durations = { 109 }, round = 0, listed = false }, -- Resonant Bond
        },
    },
    [3541] = { -- Keth'rezar, Oblivion's Grasp
        [15] = { -- Heroic
            { spellID = 1306631, durations = { 12, 40 }, round = 0, listed = false }, -- Abyssal Domain
            { spellID = 1308191, durations = { 82, 100 }, round = 0, listed = false }, -- Phantasmal Echoes
        },
    },
    [3542] = { -- Forgewatcher Eccutus
        [15] = { -- Heroic
            { spellID = 1318610, durations = { 3, 157 }, round = 0, listed = false }, -- Celestial Static
            { spellID = 1323408, durations = { 10, 147 }, round = 0, listed = false }, -- Titanic Matrices
            { spellID = 1319247, durations = { 30, 40 }, round = 0, listed = false }, -- Hammer of Conviction
        },
    },
    [3543] = { -- Vixilath
        [15] = { -- Heroic
            { spellID = 1307616, durations = { 4, 5 }, round = 0, listed = false }, -- Unstable Energy
            { spellID = 1307463, durations = { 8, 19 }, round = 0, listed = false }, -- Voidclaw Slam
            { spellID = 1308158, durations = { 20, 42 }, round = 0, listed = false }, -- Cosmic Collision
            { spellID = 1308392, durations = { 38, 39, 169 }, round = 0, listed = false }, -- Omega Beam
        },
    },
    [3553] = { -- Deepskar Foremen
        [8] = { -- Mythic Keystone
            { spellID = 1310995, durations = { 5, 10, 19, 21 }, listed = false }, -- Fracturing Wrecking Ball
            { spellID = 1324932, durations = { 12 }, listed = false }, -- Digging for Treasure
            { spellID = 1319664, durations = { 44 }, listed = false }, -- Stone Storm
            { spellID = 1320215, durations = { 59.999 } }, -- Shiny Shakedown
        },
    },
    [3554] = { -- Monokk
        [8] = { -- Mythic Keystone
            { spellID = 1323499, durations = { 5, 11, 23 }, listed = false }, -- Reverberating Smash
            { spellID = 1323219, durations = { 10 }, listed = false }, -- Rupture Spires
            { spellID = 1323664, durations = { 17, 18 }, requeue = false }, -- Charged Quake
            { spellID = 1330206, durations = { 30 }, listed = false }, -- Shape Azerite
        },
    },
    [3555] = { -- Stenvarg
        [8] = { -- Mythic Keystone
            { spellID = 1321321, durations = { 8, 31 }, listed = false }, -- Impale
            { spellID = 1321589, durations = { 21, 42 }, listed = false }, -- Massacre
            { spellID = 1331567, durations = { 27 }, listed = false }, -- Titan Caltrops
            { spellID = 1321866, durations = { 34 }, listed = false }, -- Titanic Bola
        },
    },
}
