-- Dialogue.lua: Mute NPC Dialogue, muting the NPC speech files in Data\Dialogue.lua.
local ns = _G.NaowhSmartReminders

local Reminders = ns.Reminders
local FILES = Reminders.DIALOGUE_FILES
local BUDGET_MS = 2

local muted, index = false, 1

-- About 100k MuteSoundFile calls, too many for one frame. Mutes outlast /reload and end with the client,
-- so every load applies them again and finishes an unmute that a reload cut short.
local frame = CreateFrame("Frame")
frame:Hide()
frame:SetScript("OnUpdate", function(self)
    local set = muted and MuteSoundFile or UnmuteSoundFile
    local stop = debugprofilestop() + BUDGET_MS
    while index < #FILES do
        for id = FILES[index], FILES[index + 1] do set(id) end
        index = index + 2
        if debugprofilestop() > stop then return end
    end
    ns.AccountSettings().dialogueMutePending = nil
    self:Hide()
end)

local function Apply()
    local account = ns.AccountSettings()
    local want = Reminders.DialogueMuted()
    if want == muted and not (account.dialogueMutePending and not frame:IsShown()) then return end
    muted, index = want, 1
    account.dialogueMutePending = true
    frame:Show()
end

ns.OnApply(Apply)
hooksecurefunc(Reminders, "SetDialogueMuted", Apply)
