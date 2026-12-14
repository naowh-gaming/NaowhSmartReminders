-- Launchers.lua: the Naowh Smart Reminders launcher, for the minimap and broker displays.
local ns = _G.NaowhSmartReminders

local LOGO = ns.MEDIA .. "LogoAddon.tga"
local LAUNCHER_NAME = "NaowhSmartReminders"
local LAUNCHER_LABEL = "Naowh Smart Reminders"
local MINIMAP_POS = 220
local TIP_TITLE = { r = 1, g = 0.82, b = 0 }
local TIP_TEXT = { r = 1, g = 1, b = 1 }
local TEXT_CLICK = ns.L("Click to open settings.")
local TEXT_DRAG = ns.L("Drag to move the minimap button.")

local function TipLine(tooltip, text, key, fallback)
    local c = ns.ThemeTint(key, fallback)
    tooltip:AddLine(text, c.r, c.g, c.b)
end

local function MainLauncher(account)
    if type(account.minimap) ~= "table" then
        account.minimap = { minimapPos = MINIMAP_POS }
    end
    local launcher = LibStub("LibDataBroker-1.1"):NewDataObject(LAUNCHER_NAME, {
        type = "launcher",
        label = LAUNCHER_LABEL,
        icon = LOGO,
        OnClick = function() ns.ToggleOptionsWindow() end,
        OnTooltipShow = function(tooltip)
            TipLine(tooltip, LAUNCHER_LABEL, "accent", TIP_TITLE)
            TipLine(tooltip, TEXT_CLICK, "fg", TIP_TEXT)
            TipLine(tooltip, TEXT_DRAG, "fg", TIP_TEXT)
        end,
    })
    LibStub("LibDBIcon-1.0"):Register(LAUNCHER_NAME, launcher, account.minimap)
end

local launcherEvents = CreateFrame("Frame")
launcherEvents:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_LOGIN")
    ns.SaveModuleDefaults()
    MainLauncher(ns.AccountSettings())
end)
launcherEvents:RegisterEvent("PLAYER_LOGIN")
