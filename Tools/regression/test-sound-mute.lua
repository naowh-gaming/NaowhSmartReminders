local file = assert(io.open(arg[1] or "NaowhUI_SmartReminders.lua", "rb"))
local source = file:read("*a"):gsub("\r\n", "\n"); file:close()
local a = assert(source:find("-- MuteSoundFile takes one file ID at a time", 1, true))
local b = assert(source:find("-- Sounds: engine-played sound", a, true))
local block = source:sub(a, b - 1)
local n
block, n = block:gsub("SOUND_ID_LIMIT = 10000000", "SOUND_ID_LIMIT = 3000")
assert(n == 1)
block, n = block:gsub("%[5339002%] = true", "[1500] = true")
assert(n == 1)

local function Fixture(account, clock)
    local e = { account = account or {}, muted = {}, clock = 0, frames = 0, session = 100, now = clock or 1000 }
    local env = {
        ns = { AccountSettings = function() return e.account end },
        MuteSoundFile = function(id) e.muted[id] = true; e.clock = e.clock + 0.01 end,
        UnmuteSoundFile = function(id) e.muted[id] = nil; e.clock = e.clock + 0.01 end,
        debugprofilestop = function() return e.clock end,
        GetTime = function() return e.now end,
        GetSessionTime = function() return e.session end,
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
    setmetatable(env, { __index = _G })
    local chunk = assert(loadstring(block))
    setfenv(chunk, env)
    chunk()
    e.apply = env.ns.ApplySoundMute
    function e:run()
        local steps = 0
        while self.frame and self.frame.shown do
            self.frame.fn(self.frame); steps = steps + 1
        end
        return steps
    end
    function e:count()
        local c = 0
        for _ in pairs(self.muted) do c = c + 1 end
        return c
    end
    return e
end

do
    local e = Fixture()
    e.apply(); e:run()
    assert(e:count() == 0 and e.account.soundMute == nil, "off does nothing")
    e.account.muteNpcDialogue = true
    e.apply()
    assert(e:run() > 1, "mutes over several frames")
    assert(e:count() == 2999 and e.muted[1] and e.muted[3000] and not e.muted[1500], "all but the ping")
    assert(e.account.soundMute.low == 1)
    e.account.muteNpcDialogue = nil
    e.apply(); e:run()
    assert(e:count() == 0 and e.account.soundMute == nil, "off unmutes everything")
    assert(e.frames == 1, "one frame, reused")
end

do
    local e = Fixture()
    e.account.muteNpcDialogue = true
    e.apply()
    e.frame.fn(e.frame)
    assert(e:count() > 0 and e:count() < 2999 and e.muted[3000] and not e.muted[1], "newest first")
    e.account.muteNpcDialogue = nil
    e.apply(); e:run()
    assert(e:count() == 0, "turning it off part way unmutes what was muted")
end

do
    local first = Fixture()
    first.account.muteNpcDialogue = true
    first.apply()
    first.frame.fn(first.frame)
    local low = first.account.soundMute.low

    local reload = Fixture(first.account, 1000.4)
    reload.session = 100.4
    reload.apply()
    reload.frame.fn(reload.frame)
    assert(not reload.muted[3000] and reload.account.soundMute.low < low, "a reload carries on")

    local restart = Fixture(first.account, 5000)
    restart.session = 3
    restart.apply()
    restart.frame.fn(restart.frame)
    assert(restart.muted[3000], "a new client starts over")
end

print("test-sound-mute: ok")
