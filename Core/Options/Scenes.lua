-- Scenes.lua: the game's loading screen for each dungeon and raid, as the art behind the options window's header.
-- [instance map ID] = { file = FileDataID, top = where the picture starts below its frame and logo, 0 to 1 }
local ns = _G.NaowhSmartReminders

local NEW, OLD = 0.19, 0.3

ns.UI.SCENES = {
    [658] = { file = 335909, top = OLD }, -- Pit of Saron
    [725] = { file = 401942, top = OLD }, -- The Stonecore
    [1195] = { file = 1058991, top = OLD }, -- Iron Docks
    [1209] = { file = 1033900, top = OLD }, -- Skyreach
    [1592] = { file = 7864815, top = NEW }, -- Sporefall
    [1753] = { file = 1717768, top = OLD }, -- Seat of the Triumvirate
    [1762] = { file = 2000399, top = OLD }, -- Kings' Rest
    [1841] = { file = 2175832, top = OLD }, -- The Underrot
    [1877] = { file = 2061464, top = OLD }, -- Temple of Sethraliss
    [2284] = { file = 3565435, top = NEW }, -- Sanguine Depths
    [2451] = { file = 4566644, top = NEW }, -- Uldaman: Legacy of Tyr
    [2521] = { file = 4550300, top = NEW }, -- Ruby Life Pools
    [2526] = { file = 4550301, top = NEW }, -- Algeth'ar Academy
    [2805] = { file = 7266211, top = NEW }, -- Windrunner Spire
    [2811] = { file = 7439363, top = NEW }, -- Magisters' Terrace
    [2813] = { file = 7266209, top = NEW }, -- Murder Row
    [2825] = { file = 7266210, top = NEW }, -- Den of Nalorakk
    [2859] = { file = 7354407, top = NEW }, -- The Blinding Vale
    [2874] = { file = 7322720, top = NEW }, -- Maisara Caverns
    [2912] = { file = 7488403, top = NEW }, -- The Voidspire
    [2913] = { file = 7454099, top = NEW }, -- March on Quel'Danas
    [2915] = { file = 7551421, top = NEW }, -- Nexus-Point Xenas
    [2923] = { file = 7439364, top = NEW }, -- Voidscar Arena
    [2939] = { file = 7551422, top = NEW }, -- The Dreamrift
    [2987] = { file = 8122708, top = NEW }, -- The Tidebound Grotto
    [2993] = { file = 7956025, top = NEW }, -- Altar of Fangs
    [3004] = { file = 8039537, top = NEW }, -- The Venomous Abyss
    [3051] = { file = 8572851, top = NEW }, -- The Worldcore
    [3062] = { file = 8500164, top = NEW }, -- Thraegar's Stand
    [3086] = { file = 8429054, top = NEW }, -- The Gearhold
    [3095] = { file = 8269724, top = NEW }, -- The Unbinding of Kith'ix
}

-- Below this a loading screen has its bar and lower frame.
local BOTTOM = 0.82
local SCREEN = 16 / 9

-- Fills a texture of this size with the largest part of the picture that fits it. Returns whether there is one.
function ns.UI.PaintScene(texture, mapID, width, height)
    local scene = ns.UI.SCENES[mapID]
    texture:SetShown(scene ~= nil)
    if not scene then return false end
    texture:SetTexture(scene.file)
    local tall, room = height / width * SCREEN, BOTTOM - scene.top
    local side = math.max(0, 1 - room / tall) / 2
    texture:SetTexCoord(side, 1 - side, scene.top, scene.top + math.min(tall, room))
    return true
end
