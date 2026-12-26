-- Modules.lua: the options window's modules and pages (ns.Options).
local ns = _G.NaowhSmartReminders
local UI = ns.UI

local PROFILES_PAGE = "Profiles"

local SYSTEM_PAGES = {
    { name = "Settings", build = "BuildSettingsPage", terms = "SettingsSearchTerms", reuse = true,
      subtitle = "Options for the whole addon, saved for this computer." },
    { name = PROFILES_PAGE, build = "BuildProfileSettings", terms = "ProfilesSearchTerms", reuse = true,
      subtitle = "Switch, copy and share everything these pages save." },
}

local MODULES = {
    { name = "Smart Reminders", navIcon = "bell",
      subtitle = "Which defensive to press before each boss ability, shown and spoken.",
      tabs = {
          { name = "Get Ready", build = "BuildReadyPage", reuse = true },
          { name = "Setup", reuse = true },
          { name = "Cooldown Presets", build = "BuildPresetsPage", reuse = true },
          { name = "Dungeon Bosses", build = "BuildBossesPage", arg = false, reuse = true },
          { name = "Raid Bosses", build = "BuildBossesPage", arg = true, reuse = true },
          { name = "Custom Reminders", build = "BuildCustomRemindersPage", reuse = true },
          { name = "Trash", build = "BuildTrashPage", reuse = true },
          { name = "Debuffs", build = "BuildDebuffsPage", reuse = true },
      } },
}

local Options = {}
ns.Options = Options
UI.PROFILES_PAGE = PROFILES_PAGE

local PAGES = {}

local function DisplayName(mod)
    return ns.L(mod.label or mod.name)
end

local function Loaded()
    return true
end

local function ModuleOn(mod)
    local store = mod.settings and ns[mod.settings]
    if not store then return true end
    return store.Get(mod.enabledKey or "enabled")
end

local function SetModuleOn(mod, on)
    local store = mod.settings and ns[mod.settings]
    if store then store.Set(mod.enabledKey or "enabled", on) end
    UI:RefreshPage(true)
end

local function AddPages()
    for _, page in ipairs(SYSTEM_PAGES) do
        page.key, page.title = page.name, page.name
        PAGES[page.key] = page
    end
    for _, mod in ipairs(MODULES) do
        for _, tab in ipairs(mod.tabs) do
            tab.key, tab.module = mod.name .. "/" .. tab.name, mod
            PAGES[tab.key] = tab
        end
    end
end

AddPages()

Options.SYSTEM_PAGES, Options.MODULES, Options.PAGES = SYSTEM_PAGES, MODULES, PAGES
Options.DisplayName, Options.Loaded = DisplayName, Loaded
Options.ModuleOn, Options.SetModuleOn = ModuleOn, SetModuleOn
