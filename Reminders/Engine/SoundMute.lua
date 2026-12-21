-- SoundMute.lua: Mute Game Sounds, muting every game sound file except the pings.
local ns = _G.NaowhSmartReminders

local Reminders = ns.Reminders
local LIMIT = 10000000
local BUDGET_MS = 2
-- The files of the PingType sound kits (build 12.1.7.71586).
local PING_FILES = {
    [5339002] = true, [5339006] = true, [5340601] = true, [5340605] = true,
    [5342387] = true, [5350036] = true, [7903953] = true,
}

-- MuteSoundFile takes one file ID at a time, so every ID below LIMIT is muted over many frames,
-- newest first. Mutes outlast /reload and end with the client, so progress is saved against the
-- client's start time and a reload carries on instead of starting over.
-- IDs from low up to LIMIT are muted.
local low, client

local function Target()
    return Reminders.GameSoundsMuted() and 1 or LIMIT + 1
end

local frame = CreateFrame("Frame")
frame:Hide()
frame:SetScript("OnUpdate", function(self)
    local target = Target()
    local mute = target == 1
    local set = mute and MuteSoundFile or UnmuteSoundFile
    local stop = debugprofilestop() + BUDGET_MS
    while low ~= target and debugprofilestop() < stop do
        local from, to
        if mute then
            from, to = math.max(low - 512, 1), low - 1
            low = from
        else
            from, to = low, math.min(low + 511, LIMIT)
            low = to + 1
        end
        for id = from, to do
            if not PING_FILES[id] then set(id) end
        end
    end
    ns.AccountSettings().soundMute = low <= LIMIT and { client = client, low = low } or nil
    if low == target then self:Hide() end
end)

local function Apply()
    if not low then
        client = GetTime() - GetSessionTime()
        local saved = ns.AccountSettings().soundMute
        low = saved and math.abs(saved.client - client) < 1 and saved.low or LIMIT + 1
    end
    if low ~= Target() then frame:Show() end
end

ns.OnApply(Apply)
hooksecurefunc(Reminders, "SetGameSoundsMuted", Apply)
