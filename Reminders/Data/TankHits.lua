-- TankHits.lua: boss tank hits called for by default, marked [tank hit] in Add Ability.
-- [spellID] = damage type. Classified from a public Season 2 dungeon sheet and community boss research.
-- Left out on purpose: ids no boss mod ever sends (Frigid Shard 372808, Chaos Barrage 1230298, Warden's Wrath
-- 1239821, Forceful Slam 1297797, Heart Attack 268007, Tainted Strike 1303446, Searing Beak's aura 466091);
-- Rav'i's Triple Shot 1296220, which the journal flags Healer; and the tank bleeds Hollowing Strikes 1284110,
-- Hunting Leap 269230 and Savage Maul 1303488, which called a second defensive two seconds before Blade Combo.
local ns = _G.NaowhSmartReminders

ns.Reminders.TANK_HITS = {
    [265910] = "Physical", -- The Golden Serpent: Tail Thrash
    [266237] = "Physical", -- The Council of Tribes: Debilitating Backhand
    [268586] = "Physical", -- Dazar, The First King: Blade Combo
    [372858] = "Mixed", -- Kokia Blazehoof: Searing Blows
    [381512] = "Mixed", -- Kyrakka and Erkhart Stormvein: Stormslam
    [473898] = "Physical", -- Xathuux the Annihilator: Legion Strike
    [1222642] = "Magical", -- Atroxus: Hulking Claw
    [1222795] = "Mixed", -- Zaen Bladesorrow: Envenom
    [1234753] = "Mixed", -- Lightblossom Trinity: Bedrock Slam
    [1247685] = "Mixed", -- Ziekket: Thornspike
    [1311804] = "Mixed", -- Adderis and Aspix: Overload (was 1288428; BigWigs bars 1311804)
    [1290797] = "Mixed", -- Merektha: Lightning Bite
    [1297017] = "Magical", -- Taz'Rah: Void Blast
    [1298949] = "Physical", -- The Writhing Coil: Tail Scythe
    [1301350] = "Physical", -- Zul'jan: Chop Down
    [1311923] = "Magical", -- Charonus: Dark Waves
    [466064] = "Unknown", -- Emberdawn: Searing Beak
    [1241692] = "Unknown", -- Vorasius: Shadowclaw Slam
    [467620] = "Unknown", -- Commander Kro'luk: Rampage
    [472888] = "Unknown", -- Derelict Duo: Bone Hack
    [1247937] = "Unknown", -- Nysarra: Void Gash
    [1251023] = "Unknown", -- Rak'tul: Spiritbreaker
    [1251554] = "Unknown", -- Vor'daza: Drain Soul
    [1253950] = "Unknown", -- Lothraxion: Searing Rend (Nexus Point Xenas)
    [1255335] = "Unknown", -- Lothraxion: Searing Rend
    [1268562] = "Unknown", -- Nymrissa Wavecaller: Water Jet (Mythic only)
    [1267049] = "Unknown", -- Midnight Falls: Heaven's Lance
    [1221781] = "Unknown", -- Rotmire: Putrid Fist
    [1233787] = "Unknown", -- Crown of the Cosmos: Dark Hand
    [1245645] = "Unknown", -- Vaelgor & Ezzorak: Rakfang
    [1246461] = "Unknown", -- Crown of the Cosmos: Rift Slash
    [1246736] = "Unknown", -- Lightblinded Vanguard: Judgement
    [1251857] = "Unknown", -- Lightblinded Vanguard: Judgement
    [1262623] = "Unknown", -- Vaelgor & Ezzorak: Nullbeam
    [1265131] = "Unknown", -- Vaelgor & Ezzorak: Vaelwing
    [1280458] = "Unknown", -- Vaelgor & Ezzorak: Grappling Maw
    [1280935] = "Unknown", -- Vashnik the Malignant: Dripping Fangs
    [1284458] = "Unknown", -- Entombed Sentinels: Empowering Slam
    [1284487] = "Unknown", -- Entombed Sentinels: Bloodvenom Injection
    [1288538] = "Unknown", -- The Twin Fangs: Stone Breaker
    [1295854] = "Unknown", -- The Lost Explorers: Shredding Shards
    [1250803] = "Unknown", -- Fallen-King Salhadaar: Shattering Twilight
    [1260763] = "Unknown", -- Belo'ren, Child of Al'ar: Guardian's Edict
    [1277025] = "Unknown", -- Sszorak: Apex Predator
    [1286573] = "Unknown", -- The Coiled Altar: Soul Sever
    [1299680] = "Unknown", -- The Coiled Altar: Sever
    [1307279] = "Unknown", -- The Coiled Altar: Blighted Sever
    [1292036] = "Unknown", -- Nek'zali the Soulcoiler: Possession Barrage
    [472662] = "Unknown", -- The Restless Heart: Tempest Slash
    [474496] = "Unknown", -- Arcanotron Custos: Repulsing Slam
    [1243569] = "Unknown", -- Nalorakk: Overwhelming Onslaught
    [1266480] = "Unknown", -- Murojin and Nekraxx: Flanking Spear
    [1280113] = "Unknown", -- Degentrius: Hulking Fragment
    [1298367] = "Unknown", -- Ula'tek: Mother's Wrath
    [260793] = "Magical", -- Cragmaw the Infested: Indigestion
    [272457] = "Physical", -- Sporecaller Zancha: Shockwave
    [1321947] = "Mixed", -- Grimrail Enforcers: Burning Blade
    [1322566] = "Physical", -- Skulloc: Rive
}

-- The boss frame each raid tank hit comes from, for fights where the tanks hold different bosses or an add has a frame
-- of its own.
ns.Reminders.TANK_HIT_UNIT = {
    [1221781] = "boss1", -- Rotmire: Putrid Fist
    [1241692] = "boss1", -- Vorasius: Shadowclaw Slam
    [1245645] = "boss2", -- Vaelgor & Ezzorak: Rakfang
    [1250803] = "boss1", -- Fallen-King Salhadaar: Shattering Twilight
    [1260763] = "boss1", -- Belo'ren, Child of Al'ar: Guardian's Edict
    [1262623] = "boss1", -- Vaelgor & Ezzorak: Nullbeam
    [1265131] = "boss1", -- Vaelgor & Ezzorak: Vaelwing
    [1267049] = "boss1", -- Midnight Falls: Heaven's Lance
    [1268562] = "boss1", -- Nymrissa Wavecaller: Water Jet
    [1277025] = "boss1", -- Sszorak: Apex Predator
    [1280935] = "boss1", -- Vashnik the Malignant: Dripping Fangs
    [1284458] = "boss1", -- Entombed Sentinels: Empowering Slam (Breath of Ula'tek)
    [1284487] = "boss2", -- Entombed Sentinels: Bloodvenom Injection (Blood of Ula'tek)
    [1286573] = "boss2", -- The Coiled Altar: Soul Sever (Hex Lord Malacrass)
    [1288538] = "boss2", -- The Twin Fangs: Stone Breaker (Ithraz)
    [1289192] = "boss1", -- The Twin Fangs: Caustic Deluge (Vexhul)
    [1292036] = "boss1", -- Nek'zali the Soulcoiler: Possession Barrage
    [1295854] = "boss4", -- The Lost Explorers: Shredding Shards (Scrollsage Iku)
    [1298367] = "boss1", -- Ula'tek: Mother's Wrath
    [1299680] = "boss1", -- The Coiled Altar: Sever (Zul'jan)
    [1307279] = "boss1", -- The Coiled Altar: Blighted Sever (Zul'jan)
}
