-- Sounds.lua: the call of Naowh's that fits each Season 3 ability, offered as Naowh's Picks in Edit Several.
-- Chosen from the ability's own description. An ability whose text does not say what to do has none.
-- AoE: the whole group takes damage. Avoid: around the caster. Dodge: on the ground. Out: a wide hit on one player.
-- Spread: hits on several players. Soak: shared damage. TankHit: the current target only.
local ns = _G.NaowhSmartReminders

ns.Reminders.SOUNDS = {
    -- Thraegar's Stand: trash
    [1332768] = "Charge", -- Roll Out!
    [1336033] = "TankHit", -- Demolishing Headbutt
    [1332775] = "AoE", -- Pulverizing Fists
    [1335905] = "Out", -- Boulder Fling
    [1326209] = "Dodge", -- Lobbin' Stones
    [1335079] = "AoE", -- Azerite Fissure
    [1335086] = "Frontal", -- Rupturing Slam
    [1327459] = "Avoid", -- Purging Crash
    [1335056] = "Soak", -- Gate Cracker
    [1325559] = "AoE", -- Titanic Current
    [1336065] = "Orb", -- Orb of Purification
    [1336131] = "Debuff", -- Purging Flame
    [1334979] = "Frontal", -- Fire Clap
    -- Magisters' Terrace: trash
    [1282055] = "Dispell", -- Ethereal Shackles
    [1282050] = "Beam", -- Arcane Beam
    [473258] = "Knock", -- Crowd Dispersal
    [1264687] = "TankHit", -- Devouring Strike
    [1248138] = "Bomb", -- Void Bomb
    [1255462] = "Adds", -- Call of the Void
    [1265977] = "LoS", -- Consuming Shadows
    [1244907] = "Debuff", -- Runic Glaive
    [1283901] = "Frontal", -- Shield Slam
    [1254336] = "AoE", -- Ignition
    [1254301] = "Dodge", -- Flamestrike
    -- Maisara Caverns: trash
    [1256059] = "TankHit", -- Rending Gore
    [1256047] = "Stop Cast", -- Deafening Roar
    [1257155] = "Dodge", -- Rain of Toads
    [1257666] = "Spread", -- Decrepify
    [1259677] = "Dodge", -- Rend Souls
    [1259651] = "Dodge", -- Soulstorms
    [1257546] = "Behind", -- Vigilant Defense
    [1259631] = "TankHit", -- Staggering Blow
    [1257895] = "Out", -- Ancestral Crush
    [1258475] = "Frontal", -- Magma Surge
    [1258806] = "Move", -- Ritual Firebrand
    [1262241] = "Add", -- Invoke Shadow
    [1259786] = "Rescue", -- Ritual Sacrifice
    -- Sanguine Depths: trash
    [320991] = "Frontal", -- Echoing Thrust
    [1321974] = "AoE", -- Sanctified Eruption
    [1322285] = "Spread", -- Overseer's Chains
    [1322051] = "TankHit", -- Consuming Slam
    [1322096] = "Spread", -- Umbral Eruption
    [322429] = "TankHit", -- Severing Slice
    [328170] = "Dodge", -- Craggy Fracture
    [324103] = "AoE", -- Gloom Squall
    [1331767] = "Move", -- Animated Weapon
    [334324] = "Buff", -- Motivational Clubbing
    [1322961] = "TankHit", -- Bludgeoning Bashes
    [1322506] = "Frontal", -- Dust Sweep
    -- Iron Docks: trash
    [173135] = "AoE", -- Thundering Stomp
    [1322844] = "Frontal", -- Ground Pound
    [1327305] = "Bleed", -- Gushing Wound
    [1327304] = "Knock", -- Raging Stomp
    [1322687] = "TankHit", -- Brutal Slash
    [1331323] = "Run", -- Bladestorm
    [1322758] = "Out", -- Explosive Shot
    [1322855] = "Dispell", -- Numbing Spear
    [1324135] = "AoE", -- Bestial Roar
    [1322860] = "Spread", -- Lava Spit
    [1324627] = "Frontal", -- Flame Breath
    [1336497] = "Shield", -- Earthen Bulwark
    -- The Stonecore: trash
    [1326910] = "Out", -- Surging Smash
    [1325439] = "Knock", -- Quaking Stomp
    [1326361] = "Frontal", -- Ground Pound
    [1326637] = "Adds", -- Mirror Images
    [1325304] = "Orb", -- Arcane Orb
    [1326028] = "Avoid", -- Frost Nova
    [1326032] = "Frontal", -- Cone of Cold
    [1326037] = "Dodge", -- Flamestrike
    [1326038] = "Soak", -- Meteor
    [1330575] = "AoE", -- Earthquake
    [1325645] = "Out", -- Shadowflame Conflagration
    [1330611] = "AoE", -- Blazing Shadowflame
    -- The Underrot: trash
    [265568] = "Out", -- Dark Omen
    [1328049] = "Dispell", -- Withering Curse
    [1331524] = "Bomb", -- Defiled Blood Bomb
    [1328159] = "Debuff", -- Corrupt
    [1328166] = "Dodge", -- Abyssal Reach
    -- Uldaman: Legacy of Tyr: trash
    [369811] = "AoE", -- Ground Slam
    [1328025] = "TankHit", -- Brutal Clubbing
    [1327920] = "Debuff", -- Calcifying Gaze
    [369335] = "TankHit", -- Seismic Smash
    [369328] = "AoE", -- Earthquake
    [382696] = "TankHit", -- Bulwark Slam
    [1328720] = "Move", -- Blessing of Tyr
    [369400] = "Shield", -- Terra Ward
    [1328192] = "Frontal", -- Purging Ejection
    [1328156] = "CC", -- Unstable Power
    [1328785] = "AoE", -- Epoch Stomps
    [377500] = "Dispell", -- Hasten
    -- Thraegar's Stand: Deepskar Foremen
    [1319991] = "Out", -- Excavating Tremor
    [1320215] = "AoE", -- Shiny Shakedown
    [1335097] = "AoE", -- Unsupervised Tantrum
    [1319664] = "Dodge", -- Stone Storm
    [1310995] = "Charge", -- Fracturing Wrecking Ball
    [1335104] = "AoE", -- Stone Quake
    [1330726] = "Dodge", -- Earthen Scrap
    -- Thraegar's Stand: Monokk
    [1323219] = "Dodge", -- Rupture Spires
    [1323499] = "TankHit", -- Reverberating Smash
    [1323664] = "Spread", -- Charged Quake
    [1330206] = "Adds", -- Shape Azerite
    [1335986] = "Avoid", -- Charged Echo
    [1325205] = "Dodge", -- Resonating Echo
    -- Thraegar's Stand: Stenvarg
    [1321321] = "Knock", -- Impale
    [1321589] = "TankHit", -- Massacre
    [1321866] = "Linked", -- Titanic Bola
    [1331567] = "Move", -- Titan Caltrops
    [1321415] = "Soak", -- Crushing Leap
    [1322549] = "+Damage", -- Venerating Reprisal
    -- Magisters' Terrace: Arcanotron Custos
    [474345] = "Orbs", -- Refueling Protocol
    [1214081] = "Knock", -- Arcane Expulsion
    [1214038] = "Dispell", -- Ethereal Shackles
    [474496] = "TankHit", -- Repulsing Slam
    [1214032] = "Dispell", -- Ethereal Shackles
    -- Magisters' Terrace: Seranel Sunlash
    [1224903] = "Out", -- Suppression Zone
    [1225193] = "Inside", -- Wave of Silence
    [1225792] = "Debuff", -- Runic Mark
    [1248689] = "Dispell", -- Hastening Ward
    [1225787] = "Debuff", -- Runic Mark
    -- Magisters' Terrace: Gemellus
    [1223847] = "Adds", -- Triplicate
    [1253707] = "Linked", -- Neural Link
    [1224299] = "Pull", -- Astral Grasp
    [1284958] = "Out", -- Cosmic Sting
    [1253709] = "Linked", -- Neural Link
    -- Magisters' Terrace: Degentrius
    [1214714] = "Beam", -- Void Torrent
    [1215087] = "Soak", -- Unstable Void Essence
    [1280113] = "TankHit", -- Hulking Fragment
    [1269631] = "Dodge", -- Void Ray
    [1332819] = "AoE", -- Devouring Entropy
    [1271066] = "TankHit", -- Entropy Blast
    [1215893] = "AoE", -- Devouring Entropy
    [1332555] = "Dodge", -- Void Ray
    [1215067] = "Soak", -- Unstable Void Essence
    [1280106] = "TankHit", -- Hulking Fragment
    -- Maisara Caverns: Muro'jin and Nekraxx
    [1249479] = "Charge", -- Carrion Swoop
    [1243900] = "Dodge", -- Fetid Quillstorm
    [1246666] = "AoE", -- Infected Pinions
    [1260731] = "Trap", -- Freezing Trap
    [1260643] = "Frontal", -- Barrage
    [1266480] = "TankHit", -- Flanking Spear
    -- Maisara Caverns: Vordaza
    [1250708] = "Shield", -- Necrotic Convergence
    [1251204] = "Adds", -- Wrest Phantoms
    [1252054] = "Frontal", -- Unmake
    [1251554] = "TankHit", -- Drain Soul
    [1251775] = "Fixate", -- Final Pursuit
    -- Maisara Caverns: Rak'tul, Vessel of Souls
    [1252676] = "Totem", -- Crush Souls
    [1251023] = "TankHit", -- Spiritbreaker
    [1248863] = "AoE", -- Deathgorged Vessel
    [1253788] = "Intermission", -- Soulrending Roar
    [1254010] = "Kick", -- Eternal Suffering
    -- The Underrot: Elder Leaxa
    [264603] = "Adds", -- Blood Mirror
    [1328533] = "Spread", -- Taint of G'huun
    [264757] = "Out", -- Sanguine Feast
    [264747] = "Out", -- Sanguine Feast
    -- The Underrot: Cragmaw the Infested
    [260333] = "AoE", -- Tantrum
    [260793] = "TankHit", -- Indigestion
    [260292] = "Charge", -- Charge
    [260290] = "Charge", -- Charge
    -- The Underrot: Sporecaller Zancha
    [273271] = "Dodge", -- Volatile Pods
    [259732] = "AoE", -- Festering Harvest
    [259830] = "Dodge", -- Boundless Rot
    [272457] = "TankHit", -- Shockwave
    [259720] = "Out", -- Upheaval
    [259717] = "Out", -- Upheaval
    -- The Underrot: Unbound Abomination
    [1331874] = "Stack", -- Cleansing Light
    [1331900] = "+Damage", -- Purification Beam
    [269843] = "Frontal", -- Vile Expulsion
    [269842] = "Frontal", -- Vile Expulsion
    [1331889] = "AoE", -- Wave of Decay
    [269301] = "AoE", -- Putrid Blood
    [1331891] = "Adds", -- Rotting Spore
    -- Sanguine Depths: Kryxis the Voracious
    [1320573] = "Orbs", -- Devour Essence
    [319685] = "Spread", -- Severing Smash
    [1320562] = "Soak", -- Juggernaut Shockwave
    [319650] = "TankHit", -- Vicious Headbutt
    [1320391] = "Soak", -- Juggernaut Shockwave
    -- Sanguine Depths: Executor Tarvold
    [328494] = "Dodge", -- Sintouched Anima
    [322554] = "Out", -- Castigate
    [322574] = "Add", -- Coalesce Manifestation
    [1321786] = "Out", -- Castigate
    [1331437] = "Add", -- Coalesce Manifestation
    -- Sanguine Depths: Grand Proctor Beryllia
    [325360] = "AoE", -- Rite of Supremacy
    [326039] = "AoE", -- Endless Torment
    [328593] = "Debuff", -- Agonize
    [325254] = "TankHit", -- Iron Spikes
    [325791] = "AoE", -- Rite of Supremacy
    -- Sanguine Depths: General Kaal
    [322895] = "AoE", -- Gloom Squall
    [323845] = "Spread", -- Wicked Rush
    [323821] = "Dodge", -- Piercing Blur
    [1321573] = "Spread", -- Wicked Rush
    -- Iron Docks: Fleshrender Nok'gar
    [1321898] = "Kick", -- Ferocious Howl
    [1321895] = "Leap", -- Savage Leap
    [164632] = "Dodge", -- Burning Arrows
    [1321878] = "Frontal", -- Massive Cleave
    [1321875] = "Frontal", -- Massive Cleave
    [1321891] = "Knock", -- Vicious Swing
    [1321893] = "Leap", -- Savage Leap
    [164635] = "Dodge", -- Burning Arrows
    -- Iron Docks: Grimrail Enforcers
    [1322002] = "Bomb", -- Bombsquad
    [1321997] = "Fixate", -- Targeted Destruction
    [1321966] = "Soak", -- Flaming Slash
    [1321947] = "TankHit", -- Burning Blade
    [1321987] = "Dodge", -- Fiery Cyclone
    [1322053] = "Shield", -- Sanguine Sphere
    [163740] = "Kick", -- Tainted Blood
    [165122] = "Kick", -- Blood Bolt
    [1321957] = "Soak", -- Flaming Slash
    -- Iron Docks: Oshir
    [178124] = "Adds", -- Breakout
    [1327309] = "Frontal", -- Erupting Stomp
    [1327307] = "Frontal", -- Erupting Stomp
    [1327317] = "Spread", -- Rupturing Pounce
    [1327315] = "Spread", -- Rupturing Pounce
    [1322330] = "Stop Cast", -- Deafening Roar
    [178155] = "Out", -- Acid Spit
    [178139] = "Fixate", -- Fixate
    [1322377] = "Adds", -- Breakout
    -- Iron Docks: Skulloc
    [168348] = "Out", -- Focused Fire
    [1322566] = "TankHit", -- Rive
    [1324724] = "Out", -- Crushing Slam
    [168929] = "Dodge", -- Cannon Barrage
    [1324699] = "Bomb", -- Iron Siege Bomb
    [168927] = "Dodge", -- Cannon Barrage
    [1327396] = "Out", -- Crushing Slam
    -- The Stonecore: Corborus
    [1229316] = "Dodge", -- Burrow
    [1229342] = "AoE", -- Quake
    [1228462] = "Spread", -- Rock Blast
    [1326174] = "TankHit", -- Tail Swipe
    [1228449] = "Spread", -- Rock Blast
    -- The Stonecore: Slabhide
    [1324993] = "LoS", -- Crystalline Fracture
    [1324988] = "AoE", -- Erupting Roar
    [1329823] = "Frontal", -- Stone Breath
    [1326268] = "Push", -- Wings of Ruin
    [1329822] = "Frontal", -- Stone Breath
    [1323140] = "AoE", -- Erupting Roar
    -- The Stonecore: Ozruk
    [1323840] = "Behind", -- Elementium Bulwark
    [1230565] = "Debuff", -- Petrifying Aura
    [1323957] = "Dodge", -- Tectonic Stomp
    -- The Stonecore: High Priestess Azil
    [1323323] = "Soak", -- Molten Meteor
    [1323573] = "Dispell", -- Searing Curse
    [1326283] = "TankHit", -- Shadowflame Blast
    [1323704] = "AoE", -- Flames of Ascension
    [1323532] = "Spread", -- Shadowflame Conflagration
    [1323559] = "Dodge", -- Raging Shadowflame
    -- Uldaman: Legacy of Tyr: Bromach
    [369605] = "Adds", -- Chieftain's Call
    [382303] = "Switch", -- Shocking Relic
    [369703] = "AoE", -- Quaking Slam
    [1327861] = "Kick", -- Geovolley
    [1329322] = "Dispell", -- Grounding Brand
    [382306] = "Switch", -- Shocking Relic
    -- Uldaman: Legacy of Tyr: Sentinel Talondras
    [1329758] = "CC", -- Unstable Dynamo
    [372623] = "Orbs", -- Resonating Orbs
    [1329831] = "Frontal", -- Radiant Ejection
    [372701] = "Knock", -- Crushing Stomp
    [1329833] = "Frontal", -- Radiant Ejection
    -- Uldaman: Legacy of Tyr: Emberon
    [368990] = "Intermission", -- Purging Flames
    [369110] = "Out", -- Scorching Embers
    [369061] = "Frontal", -- Searing Clap
    [1330540] = "AoE", -- Searing Nova
    [369052] = "Dodge", -- Traveling Flames
    [369025] = "AoE", -- Blazing Flares
    [1330252] = "Out", -- Scorching Embers
    -- Uldaman: Legacy of Tyr: Chrono-Lord Deios
    [376209] = "AoE", -- Rewind Timeflow
    [377405] = "Dispell", -- Temporal Implosion
    [376049] = "Push", -- Wing Buffet
    [375727] = "Frontal", -- Sand Breath
    [376292] = "Orbs", -- Eternity Orbs
    [1330606] = "Frontal", -- Sand Breath
    [376208] = "AoE", -- Rewind Timeflow
    -- The Worldcore: Azhemoth
    [1327518] = "Dodge", -- Radiant Deluge
    [1311557] = "Out", -- Shattering Descent
    [1313460] = "Fixate", -- Fixate
    [1309207] = "Frontal", -- Radiant Blast
    [1308551] = "Dodge", -- Crystalline Sling
    [1310958] = "Out", -- Rupturing Spikes
    [1310265] = "AoE", -- Earthfracture Stomp
    [1308615] = "AoE", -- Crystalline Rebound
    [1313406] = "TankHit", -- Bonecrumble Slam
    [1328247] = "Kick", -- Explode
    -- The Worldcore: Keth'rezar, Oblivion's Grasp
    [1305273] = "Orbs", -- Writhing Madness
    [1309589] = "Dodge", -- Abyssal Assault
    [1308191] = "Adds", -- Phantasmal Echoes
    [1308484] = "Beam", -- Phantasmal Oblivion
    [1306631] = "Soak", -- Abyssal Domain
    [1310880] = "Adds", -- Phantasmal Wrath
    [1306935] = "Dodge", -- Abyssal Crush
    -- The Worldcore: Forgewatcher Eccutus
    [1323408] = "Dodge", -- Titanic Matrices
    [1321646] = "Intermission", -- Protocol: Forge Order
    [1319070] = "Dodge", -- Lens Flare
    [1319247] = "TankHit", -- Hammer of Conviction
    [1318610] = "AoE", -- Celestial Static
    [1331633] = "AoE", -- Holographic Crash
    [1334330] = "Debuff", -- Alignment Blade
    [1321081] = "Debuff", -- Constellating Arrow
    [1326557] = "Dodge", -- Cynosure Staff
    [1325999] = "Dodge", -- Cynosure Staff
    -- The Worldcore: Vixilath
    [1308392] = "Beam", -- Omega Beam
    [1308158] = "Soak", -- Cosmic Collision
    [1307616] = "Spread", -- Unstable Energy
    [1307463] = "TankHit", -- Voidclaw Slam
    [1312506] = "Leap", -- Frantic Leap
    [1312261] = "Kick", -- Void Spit
    -- The Worldcore: Gemellus Prime
    [1318509] = "AoE", -- Proliferate
    [1318359] = "Out", -- Cosmic Rip
    [1318160] = "Push", -- Gravity Pulse
    [1315895] = "Dispell", -- Astral Cinders
    [1315869] = "Spread", -- Psychic Sear
    [1315808] = "TankHit", -- Galactic Blast
    [1325658] = "Kick", -- Silent Oblivion
    [1319548] = "Shield", -- Shield of Many
    [1319554] = "Dispell", -- Astral Cinders
    [1319555] = "Spread", -- Psychic Sear
    -- The Worldcore: The Oracle
    [1319578] = "Beam", -- Desolation Beam
    [1326343] = "TankHit", -- Mind Crush
    [1318075] = "Soak", -- Riftshred
    [1326654] = "Fixate", -- Fixate
    [1317648] = "Kick", -- Devour Soul
    [1319371] = "Soak", -- Mindshatter Assault
    [1321215] = "AoE", -- Hymn of the Forgotten
    [1320608] = "Dodge", -- Waves of Agony
    [1332539] = "Dodge", -- Lightforce Barrage
    [1317555] = "Charge", -- Ardent Leap
    [1317550] = "Kick", -- Blinding Light
    [1322753] = "Adds", -- Rally the Light
    [1319530] = "TankHit", -- Atonement Strike
    [1317592] = "Out", -- Light's Hammer
    [1335113] = "Dispell", -- Umbral Collapse
    [1322173] = "TankHit", -- Dark Discharge
    -- The Worldcore: Echo of Archaedas
    [1324139] = "AoE", -- Totality
    [1318047] = "TankHit", -- Eclipsed Verdict
    [1336023] = "Soak", -- Stellar Collapse
    [1330345] = "Spread", -- Darkened Cosmos
    [1333721] = "Dodge", -- Directive: Eradicate
    [1323561] = "Soak", -- Corrupted Mass
    [1335978] = "Linked", -- Total Lockdown
    [1329135] = "Adds", -- Malevolent Upload
    [1325258] = "Spread", -- Dark Lightning
    [1321042] = "Knock", -- Core Discharge
    [1321568] = "Spread", -- Lockdown
    [1321060] = "Adds", -- Deploy Constructs
    [1317329] = "TankHit", -- Forging Strike
    [1335375] = "Soak", -- Tempered Spark
    [1322317] = "Avoid", -- Directive: Whirlwind
    [1318179] = "Avoid", -- Directive: Bulwark
    [1335384] = "Soak", -- Eclipsed Spark
    [1326841] = "Kick", -- Containment
    [1326892] = "Beam", -- Extermination Beam
    [1319739] = "Kick", -- Titanic Barrage
    [1331541] = "AoE", -- Reverberating Slams
    [1334568] = "Shield", -- Neutralizing Shield
    [1335603] = "Debuff", -- Umbral Grasp
    -- The Worldcore: Xal'atath
    [1315643] = "Beam", -- Devour the Worldsoul
    [1329567] = "Run", -- Maw of Infinity
    [1315637] = "Dodge", -- Fracture the Cosmos
    [1315628] = "Spread", -- Galaxy's Cloak
    [1315638] = "TankHit", -- Heavenfall
    [1315639] = "TankHit", -- Ruin
    [1315645] = "Adds", -- March of the Eclipse
    [1315646] = "Inside", -- Crescent of Light
    [1336681] = "Soak", -- Apocalypse
    [1336707] = "Soak", -- Armageddon
    [1334534] = "Debuff", -- Death's Requiem
    [1334515] = "Soak", -- Light Siphon
    [1323411] = "Dodge", -- Dark Constellation
    [1335970] = "Out", -- Devouring Cosmos
    [1315604] = "Run", -- Aspect of the End
    [1335966] = "Debuff", -- Grasp of Emptiness
    [1334712] = "AoE", -- Extinguish the Stars
    [1315602] = "Inside", -- Devour
    [1335862] = "Dodge", -- Darkened Sky
    [1315600] = "AoE", -- Decree: Oath-Bound
    [1323304] = "Dodge", -- Command: Behead
    [1323305] = "Dodge", -- Command: Besiege
    [1315598] = "Soak", -- Conquer
    [1323119] = "Frontal", -- Vanquish
    [1334583] = "Soak", -- Scatterblast Canisters
    [1334613] = "Bomb", -- Big Bad Buncha Bombs
    [1334640] = "Dodge", -- Suppression
    [1334639] = "Spread", -- Sapper's Satchel
    [1334424] = "Out", -- Abyssal Infusion
    [1315594] = "Avoid", -- Frothing Gluttony
    [1315596] = "Dodge", -- Web Blades
    [1334476] = "Run", -- Glutton Threads
    [1315496] = "Intermission", -- Psychic Torment
    [1315514] = "TankHit", -- Blade of the Black Empire
    [1335398] = "Kick", -- Obliterate
    [1332490] = "AoE", -- Barrage
    [1332589] = "Soak", -- Plummet
    [1321384] = "Dodge", -- Swarm
    [1321531] = "Dodge", -- Entrap
    [1335355] = "Dodge", -- Mind Rend
    [1335363] = "Shield", -- Sinister Mask
    [1335365] = "Soak", -- Sinister Hand
    [1335362] = "Debuff", -- Sinister Cloak
    -- The Gearhold: Noctinaxx
    [1294387] = "Dodge", -- Shatterfall
    [1294383] = "AoE", -- Resonating Screech
    [1297079] = "Soak", -- Divebomb
    [1302850] = "Spread", -- Echo Assault
    [1323462] = "TankHit", -- Sonic Blast
    [1323566] = "Debuff", -- Falling Fragments
    [1325410] = "Fixate", -- Fixate
}
