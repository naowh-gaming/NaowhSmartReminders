-- Dialogue.lua: picks dialogue options at dungeon NPCs: the ones the player picked before, or the only one there is.
local ns = _G.NaowhSmartReminders

local Reminders = ns.Reminders
local S = Reminders.Settings

local AVAILABLE = Enum.GossipOptionStatus.Available

local Dialogue = {}
Reminders.Dialogue = Dialogue

local listener = CreateFrame("Frame")
local options, tried = {}, {}
local live, hooked, picking = false, false, false

-- account.dialoguePicks[gossipOptionID] = the option's text when it was picked.
local function Picks() return ns.AccountSettings().dialoguePicks or {} end

function Dialogue.Count()
    local n = 0
    for _ in pairs(Picks()) do n = n + 1 end
    return n
end

function Dialogue.Forget() ns.AccountSettings().dialoguePicks = nil end

-- Another option at the same NPC takes the place of the one remembered there.
local function Remember(field, value)
    if not live or picking or not S.Get("dialogueRemember") then return end
    for _, option in ipairs(options) do
        if option[field] == value and option.gossipOptionID then
            local picks = Picks()
            for _, other in ipairs(options) do
                if other.gossipOptionID then picks[other.gossipOptionID] = nil end
            end
            picks[option.gossipOptionID] = option.name
            ns.AccountSettings().dialoguePicks = picks
            return
        end
    end
end

local function Choice()
    local only, count, picks = nil, 0, Picks()
    for _, option in ipairs(options) do
        if option.status == AVAILABLE and option.gossipOptionID then
            if S.Get("dialogueRemember") and picks[option.gossipOptionID] then return option.gossipOptionID end
            only, count = option.gossipOptionID, count + 1
        end
    end
    return S.Get("dialogueOnly") and count == 1 and only or nil
end

-- Each option is picked once per conversation, so an NPC that offers it again cannot loop.
local function Opened()
    options = C_GossipInfo.GetOptions()
    if IsShiftKeyDown() or C_GossipInfo.GetNumActiveQuests() + C_GossipInfo.GetNumAvailableQuests() > 0 then return end
    local id = Choice()
    if not id or tried[id] then return end
    tried[id] = true
    picking = true
    C_GossipInfo.SelectOption(id)
    picking = false
end

listener:SetScript("OnEvent", function(_, event, continuing)
    if event == "GOSSIP_SHOW" then return Opened() end
    if not continuing then wipe(tried) end
end)

local function Update()
    local _, instanceType = GetInstanceInfo()
    local want = S.Get("enabled") and S.Get("dialogue") and instanceType == "party"
    if want == live then return end
    live = want
    if not live then return listener:UnregisterAllEvents() end
    listener:RegisterEvent("GOSSIP_SHOW")
    listener:RegisterEvent("GOSSIP_CLOSED")
    if hooked then return end
    hooked = true
    hooksecurefunc(C_GossipInfo, "SelectOption", function(id) Remember("gossipOptionID", id) end)
    hooksecurefunc(C_GossipInfo, "SelectOptionByIndex", function(index) Remember("orderIndex", index) end)
end

S.OnChange(function(key)
    if key == "enabled" or key == "dialogue" then Update() end
end)
ns.OnApply(Update)
