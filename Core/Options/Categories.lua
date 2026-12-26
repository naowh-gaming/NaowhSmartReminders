-- Categories.lua: the options window's categories, their pages and the cards each page shows, taken from the modules' own pages (ns.Options).
local ns = _G.NaowhSmartReminders
local O = ns.Options

local MODULES, PAGES = O.MODULES, O.PAGES
local Loaded = O.Loaded

local OVERVIEW = "Overview"
local PAGE_KEY = "%s > %s"
local MODULE_CARD = "^@(.+)$"
local CARD_UID = "^(.-):[^:]+$"
local COMMAND = "/nsr %s"
local NONE = {}
local TEXT_OTHER_CLASSES = "Other Classes"
local ERROR_NO_MODULE = "Categories: no module named "
local ERROR_NO_PAGE = "Categories: no module page for "
local ERROR_TWICE = "Categories: placed twice: "

local CATEGORIES = {
    { name = "Get Ready", navIcon = "checklist", noOverview = true,
      subtitle = "Set up in one click, and see what is missing before you pull.",
      pages = { { name = "Get Ready", tab = "Smart Reminders/Get Ready", header = "BuildReadyHeader", live = true } } },
    { name = "Bosses", navIcon = "swords", noOverview = true, band = "Fights",
      subtitle = "What each boss ability calls for, in dungeons and raids.",
      pages = {
          { name = "Dungeon Bosses", tab = "Smart Reminders/Dungeon Bosses", header = "BuildBossesHeader" },
          { name = "Raid Bosses", tab = "Smart Reminders/Raid Bosses", header = "BuildBossesHeader" },
          { name = "Custom Reminders", tab = "Smart Reminders/Custom Reminders" },
      } },
    { name = "Trash & Debuffs", navIcon = "aura", noOverview = true, band = "Fights",
      subtitle = "Reminders for dangerous trash casts and the debuffs that land on you.",
      pages = {
          { name = "Trash", tab = "Smart Reminders/Trash", header = "BuildTrashHeader" },
          { name = "Debuffs", tab = "Smart Reminders/Debuffs", header = "BuildDebuffsHeader" },
      } },
    { name = "Cooldown Presets", navIcon = "shield", noOverview = true, band = "Your Defensives",
      subtitle = "The defensives you press, in the order you want them called.",
      pages = { { name = "Cooldown Presets", tab = "Smart Reminders/Cooldown Presets" } } },
    { name = "General", navIcon = "bell", noOverview = true, band = "Your Defensives",
      subtitle = "When reminders fire, dungeon dialogue, and saved looks.",
      pages = { { name = "General", cards = {
          "Smart Reminders/Setup:reminders", "Smart Reminders/Setup:dialogue", "Smart Reminders/Setup:appearance",
      } } } },
    { name = "Callouts", navIcon = "window", noOverview = true, band = "Your Screen",
      subtitle = "What tells you to press a defensive, and the colors of the abilities behind it.",
      pages = { { name = "Callouts", stage = "BuildStage", cards = {
          "Smart Reminders/Setup:display", "Smart Reminders/Setup:raidDisplays",
          "Smart Reminders/Setup:abilityColors",
      } } } },
    { name = "Timers", navIcon = "bars", noOverview = true, band = "Your Screen",
      subtitle = "When the next trash casts are due, and a countdown for boss abilities.",
      pages = { { name = "Timers", stage = "BuildStage", cards = {
          "Smart Reminders/Setup:trashBars", "Smart Reminders/Setup:trashIcons", "Smart Reminders/Setup:countdown",
          "Smart Reminders/Setup:barStyle",
      } } } },
    { name = "Casts & Interrupts", navIcon = "spark", noOverview = true, band = "Your Screen",
      subtitle = "What enemies are casting now, and who can stop it.",
      pages = { { name = "Casts & Interrupts", stage = "BuildStage", cards = {
          "Smart Reminders/Setup:castBars", "Smart Reminders/Setup:bossCast", "Smart Reminders/Setup:kickBars",
      } } } },
    { name = "Warnings", navIcon = "compass", noOverview = true, band = "Your Screen",
      subtitle = "Phases, casts aimed at you, and the game's own warnings.",
      pages = { { name = "Warnings", stage = "BuildStage", cards = {
          "Smart Reminders/Setup:phaseBars", "Smart Reminders/Setup:onYou", "Smart Reminders/Setup:gameWarnings",
      } } } },
    { name = "Sound", navIcon = "speaker", noOverview = true, band = "Your Screen",
      subtitle = "What you hear when an ability is coming.",
      pages = { { name = "Sound", cards = {
          "Smart Reminders/Setup:sound",
      } } } },
}

local placed, whole, firstOf, moduleHome = {}, {}, {}, {}
local windows, classPages = {}, {}
local moduleCards = {}
local otherClasses = { heading = TEXT_OTHER_CLASSES }
local lent, lenders, lentHome = {}, {}, {}
for _, mod in ipairs(MODULES) do
    for _, uid in ipairs(mod.cards or NONE) do
        lent[#lent + 1] = uid
        lenders[uid] = mod
    end
end

local function ModuleNamed(name)
    for _, mod in ipairs(MODULES) do
        if mod.name == name then return mod end
    end
end

local function ModuleCard(mod)
    local card = moduleCards[mod]
    if card then return card end
    card = { id = mod.name, uid = "@" .. mod.name, name = mod.label or mod.name, help = mod.subtitle, rows = {},
        summary = mod.command and COMMAND:format(mod.command) or nil,
        switchGet = function() return O.ModuleOn(mod) end,
        switchSet = function(v) O.SetModuleOn(mod, v) end }
    moduleCards[mod] = card
    return card
end

local function Entries(cards)
    local out = {}
    for _, card in ipairs(cards) do
        if type(card) == "table" then
            for _, source in ipairs(card) do out[#out + 1] = { source = source, classes = card.classes } end
        else
            out[#out + 1] = { source = card }
        end
    end
    return out
end

local function AddModule(page, mod)
    for _, known in ipairs(page.modules) do
        if known == mod then return end
    end
    page.modules[#page.modules + 1] = mod
end

local function Place(page, source)
    local key = page.key
    local name = source:match(MODULE_CARD)
    if name then
        local mod = assert(ModuleNamed(name), ERROR_NO_MODULE .. name)
        assert(not moduleHome[mod], ERROR_TWICE .. source)
        moduleHome[mod] = key
        if mod.open then windows[#windows + 1] = mod end
        return AddModule(page, mod)
    end
    local pageKey = source:match(CARD_UID)
    local lender = lenders[source]
    if lender then lentHome[lender] = lentHome[lender] or key end
    local map = pageKey and placed or whole
    pageKey = pageKey or source
    assert(PAGES[pageKey] and PAGES[pageKey].module, ERROR_NO_PAGE .. source)
    assert(not map[source], ERROR_TWICE .. source)
    map[source] = key
    firstOf[pageKey] = firstOf[pageKey] or key
    AddModule(page, PAGES[pageKey].module)
end

local function AddCategory(cat)
    cat.tabs = {}
    if not cat.noOverview then
        cat.overview = { name = OVERVIEW, category = cat, overview = true, reuse = true }
        cat.tabs[1] = cat.overview
    end
    for _, page in ipairs(cat.pages) do
        page.category, page.reuse = cat, true
        page.heading = { heading = page.name }
        if page.tab then
            local tab = assert(PAGES[page.tab], ERROR_NO_PAGE .. page.tab)
            page.build, page.arg, page.terms = tab.build, tab.arg, tab.terms
        else
            page.sources = Entries(page.cards)
        end
        cat.tabs[#cat.tabs + 1] = page
    end
    cat.overview = cat.overview or cat.tabs[1]
    for _, page in ipairs(cat.tabs) do
        page.key, page.modules = PAGE_KEY:format(cat.name, page.name), {}
        PAGES[page.key] = page
        if page.overview and cat.module then Place(page, cat.module) end
        if page.tab then Place(page, page.tab) end
        for _, entry in ipairs(page.sources or NONE) do
            Place(page, entry.source)
            if entry.classes and classPages[#classPages] ~= page then classPages[#classPages + 1] = page end
        end
    end
end

local function Add(items, seen, item)
    if seen[item] then return end
    seen[item] = true
    items[#items + 1] = item
end

local function AddSource(items, seen, source)
    local name = source:match(MODULE_CARD)
    if name then return Add(items, seen, ModuleCard(ModuleNamed(name))) end
    local pageKey = source:match(CARD_UID) or source
    local mod = lenders[source] or PAGES[pageKey].module
    if not Loaded(mod) then return Add(items, seen, ModuleCard(mod)) end
    local page = ns.Shared.Settings.pages[pageKey]
    for _, item in ipairs(page and page.items or NONE) do
        local lender = lenders[item.uid]
        if item.uid == source or (pageKey == source and not placed[item.uid] and (not lender or Loaded(lender))) then
            Add(items, seen, item)
        end
    end
    if pageKey ~= source then return end
    for _, uid in ipairs(lent) do
        local lender = lenders[uid]
        if uid:match(CARD_UID) == pageKey and not placed[uid] and not Loaded(lender) then
            Add(items, seen, ModuleCard(lender))
        end
    end
end

local function Mine(entry, class)
    return not entry.classes or entry.classes[class] == true
end

local function PageItems(page, mineOnly)
    local items, seen, others = {}, {}, false
    local class = select(2, UnitClass("player"))
    if page.category.module then AddSource(items, seen, page.category.module) end
    for _, entry in ipairs(page.sources) do
        if Mine(entry, class) then AddSource(items, seen, entry.source) else others = true end
    end
    if mineOnly or not others then return items end
    Add(items, seen, otherClasses)
    for _, entry in ipairs(page.sources) do
        if not Mine(entry, class) then AddSource(items, seen, entry.source) end
    end
    return items
end

local function OverviewItems(cat)
    local items, seen = {}, {}
    if cat.module then AddSource(items, seen, cat.module) end
    for _, page in ipairs(cat.pages) do
        local heading = page.heading
        for _, item in ipairs(page.sources and PageItems(page, true) or NONE) do
            if not seen[item] then
                if heading then Add(items, seen, heading) end
                heading = nil
                Add(items, seen, item)
            end
        end
    end
    return items
end

local function PageFor(key)
    if placed[key] then return placed[key] end
    local pageKey = key:match(CARD_UID) or key
    return whole[pageKey] or firstOf[pageKey]
end

local function ModuleHome(mod)
    if moduleHome[mod] then return moduleHome[mod] end
    for _, tab in ipairs(mod.tabs) do
        local key = PageFor(tab.key)
        if key then return key end
    end
    return lentHome[mod]
end

for _, cat in ipairs(CATEGORIES) do AddCategory(cat) end

O.CATEGORIES = CATEGORIES
O.FIRST_PAGE = PAGE_KEY:format(CATEGORIES[1].name, CATEGORIES[1].pages[1].name)

function O.Compose(page)
    local Settings = ns.Shared.Settings
    if page.overview then return Settings.Compose(page.key, OverviewItems(page.category)) end
    if page.sources then return Settings.Compose(page.key, PageItems(page)) end
    local mod = page.tab and PAGES[page.tab].module
    if mod and not Loaded(mod) then return Settings.Compose(page.key, { ModuleCard(mod) }) end
end

function O.NavPage(name)
    local page = PAGES[name]
    if page and not page.module then return name end
    local key = PageFor(name)
    if key then return key end
    for _, cat in ipairs(CATEGORIES) do
        if cat.name == name then return cat.overview.key end
    end
    for _, mod in ipairs(MODULES) do
        if mod.name == name then return ModuleHome(mod) end
        for _, tab in ipairs(mod.tabs) do
            if tab.name == name then return PageFor(tab.key) end
        end
    end
end

function O.OffCards()
    local list = {}
    for _, uid in ipairs(lent) do
        local mod = lenders[uid]
        if not Loaded(mod) and Loaded(PAGES[uid:match(CARD_UID)].module) and PageFor(uid) then
            list[#list + 1] = { uid = uid, module = mod }
        end
    end
    return list
end

function O.ModuleCardUid(mod)
    return ModuleCard(mod).uid
end

function O.IsModuleCard(uid)
    return type(uid) == "string" and uid:match(MODULE_CARD) ~= nil
end

function O.Windows()
    local list = {}
    for _, mod in ipairs(windows) do
        if Loaded(mod) then list[#list + 1] = mod end
    end
    return list
end

function O.ClassItems()
    local items, seen = {}, {}
    local class = select(2, UnitClass("player"))
    for _, page in ipairs(classPages) do
        for _, entry in ipairs(page.sources) do
            if entry.classes and entry.classes[class] then AddSource(items, seen, entry.source) end
        end
    end
    return items
end
