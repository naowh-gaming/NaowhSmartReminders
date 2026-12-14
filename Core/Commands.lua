-- Commands.lua: /nsr and its aliases, and the addon compartment entry.
local ns = _G.NaowhSmartReminders

local TIP_TITLE = { r = 1, g = 0.82, b = 0 }
local TIP_TEXT = { r = 1, g = 1, b = 1 }
local TEXT_BRAND = "Naowh Smart Reminders"
local TEXT_CLICK = ns.L("Click to open settings.")
local TEXT_HELP_TITLE = ns.L("Commands:")
local HELP_LINES = {
    ns.L("/nsr: opens the settings"),
    "/nsr help: this list",
    ns.L("/nsr move (or /nsr hud): opens or closes the HUD Editor"),
    ns.L("/nsr test: fires a reminder with your current preset"),
}

function _G.NaowhUI_SmartReminders_OnCompartmentClick()
    ns.ToggleOptionsWindow()
end

function _G.NaowhSmartReminders_OnCompartmentEnter(_, button)
    local title, text = ns.ThemeTint("accent", TIP_TITLE), ns.ThemeTint("fg", TIP_TEXT)
    GameTooltip:SetOwner(button, "ANCHOR_LEFT")
    GameTooltip:SetText(TEXT_BRAND, title.r, title.g, title.b)
    GameTooltip:AddLine(TEXT_CLICK, text.r, text.g, text.b)
    GameTooltip:Show()
end

function _G.NaowhSmartReminders_OnCompartmentLeave()
    GameTooltip:Hide()
end

function _G.NaowhSmartReminders_ToggleHudEditor()
    if ns.IsUnlockModeActive() then ns.HideUnlockMode() else ns.ShowUnlockMode() end
end

SLASH_NAOWHSMARTREMINDERS1 = "/nsr"
SLASH_NAOWHSMARTREMINDERS2 = "/smartreminders"
SLASH_NAOWHSMARTREMINDERS3 = "/naowh"
SLASH_NAOWHSMARTREMINDERS4 = "/nao"
SlashCmdList.NAOWHSMARTREMINDERS = function(msg)
    local cmd = strtrim(msg or ""):lower():match("^(%S*)")
    if cmd == "help" or cmd == "?" then
        ns.Print(TEXT_HELP_TITLE)
        for _, line in ipairs(HELP_LINES) do print(line) end
    elseif cmd == "move" or cmd == "hud" then
        NaowhSmartReminders_ToggleHudEditor()
    elseif cmd == "test" then
        ns.Reminders.Alert.Fire("test")
    else
        ns.ToggleOptionsWindow()
    end
end
