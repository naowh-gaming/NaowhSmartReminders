local file = assert(io.open(arg[1] or "NaowhUI_SmartReminders.lua", "rb"))
local source = file:read("*a"):gsub("\r\n", "\n"); file:close()
local a = assert(source:find("-- About 100k MuteSoundFile calls", 1, true))
local b = assert(source:find("-- Sounds: engine-played sound", a, true))

local data = {}
assert(loadfile(arg[2] or "NaowhUI_SmartReminders_DialogueData.lua"))(nil, data)
local files = data.DIALOGUE_FILES
assert(#files > 0 and #files % 2 == 0, "pairs of first, last")
for i = 1, #files, 2 do
    assert(files[i] <= files[i + 1], "range " .. i .. " runs backwards")
    assert(i == 1 or files[i] > files[i - 1] + 1, "range " .. i .. " overlaps or touches the one before")
end

local function Fixture()
    local e = { account = {}, muted = {}, clock = 0, frames = 0 }
    local env = {
        ns = { DIALOGUE_FILES = { 10, 12, 20, 20, 30, 33 } },
        MuteSoundFile = function(id) e.muted[id] = true; e.clock = e.clock + 1 end,
        UnmuteSoundFile = function(id) e.muted[id] = nil; e.clock = e.clock + 1 end,
        debugprofilestop = function() return e.clock end,
        CreateFrame = function()
            e.frames = e.frames + 1
            local f = { shown = false }
            function f:SetScript(_, fn) self.fn = fn end
            function f:Show() self.shown = true end
            function f:Hide() self.shown = false end
            e.frame = f
            return f
        end,
    }
    env.ns.AccountSettings = function() return e.account end
    setmetatable(env, { __index = _G })
    local chunk = assert(loadstring(source:sub(a, b - 1)))
    setfenv(chunk, env)
    chunk()
    e.apply = env.ns.ApplyDialogueMute
    function e:run()
        local steps = 0
        while self.frame and self.frame.shown do
            self.frame.fn(self.frame); steps = steps + 1
        end
        return steps
    end
    function e:count()
        local n = 0
        for _ in pairs(self.muted) do n = n + 1 end
        return n
    end
    return e
end

do
    local e = Fixture()
    e.apply()
    assert(e.frames == 0, "off at login does no work")
    e.account.muteNpcDialogue = true
    e.apply()
    assert(e:run() > 1, "mutes over several frames")
    assert(e:count() == 8 and e.muted[10] and e.muted[12] and e.muted[33] and not e.muted[13])
    e.apply()
    assert(not e.frame.shown, "applying the same setting again does nothing")
end

do
    local e = Fixture()
    e.account.muteNpcDialogue = true
    e.apply()
    e.frame.fn(e.frame)
    assert(e:count() > 0 and e:count() < 8, "part way through")
    e.account.muteNpcDialogue = nil
    e.apply()
    e:run()
    assert(e:count() == 0, "turning it off mid-run unmutes everything")
    assert(e.frames == 1, "one frame, reused")
    assert(e.account.dialogueMutePending == nil, "a finished pass clears its pending mark")
end

do
    local e = Fixture()
    e.account.dialogueMutePending = true
    for id = 10, 12 do e.muted[id] = true end
    e.apply()
    assert(e.frames == 0, "outside login a pending mark alone starts nothing")
    e.apply(true)
    e:run()
    assert(e:count() == 0 and e.account.dialogueMutePending == nil,
        "login finishes an unmute that a reload cut short")
end

print("test-dialogue-mute: ok")
