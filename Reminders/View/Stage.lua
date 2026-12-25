-- Stage.lua: the preview beside the settings on the Your Screen pages. It borrows the displays themselves, so each one
-- looks as it will in a fight, and gives them back for combat, a rehearsal and the HUD Editor.
local ns = _G.NaowhSmartReminders

local T = ns.THEME
local UI = ns.UI
local Settings = ns.Shared.Settings
local Reminders = ns.Reminders
local S = Reminders.Settings

local CARD = "Smart Reminders/Setup:%s"
local PAD, TOP, BOTTOM, GAP = 16, 44, 36, 18
local RAISE = 5
local ART_ALPHA, OFF_ALPHA = 0.45, 0.4
local LETTER = 0.55
local EVENTS = { "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "ENCOUNTER_START", "ENCOUNTER_END" }
local TEXT_TITLE = ns.L("On Your Screen")
local TEXT_BUSY = ns.L("The preview comes back after combat.")
local TEXT_REHEARSING = ns.L("A rehearsal is playing on your screen. Stop it to see the preview here.")
local TEXT_DISABLED = ns.L("Smart Reminders is switched off. Turn it on under General.")
local TEXT_FADED = ns.L("Faded: switched off.")
local TEXT_SHRUNK = ns.L("Shown at %d%% of its real size.")

-- Each page's displays in rows. One is there while it is switched on or one of its cards is open; with onlyOpen, just
-- while a card is open.
local PAGES = {
    Callouts = {
        empty = ns.L("Turn on Show Icon or Show Text Call Out to see the callout here."),
        { { id = "callout", cards = { "display" } } },
        { { id = "raid:text", cards = { "raidDisplays" }, onlyOpen = true } },
        { { id = "raid:timer", cards = { "raidDisplays" }, onlyOpen = true },
            { id = "raid:icon", cards = { "raidDisplays" }, onlyOpen = true },
            { id = "raid:circle", cards = { "raidDisplays" }, onlyOpen = true } },
        { { id = "raid:bar", cards = { "raidDisplays" }, onlyOpen = true } },
        { { id = "bossBar", cards = { "abilityColors" }, onlyOpen = true } },
    },
    Timers = {
        { { id = "bossBar", cards = { "bossBars", "barStyle" } }, { id = "trashBar", cards = { "trashBars" } } },
        { { id = "countdown", cards = { "countdown" } } },
        { { id = "bossTrack", cards = { "bossTrack" } }, { id = "trashIcons", cards = { "trashIcons" } } },
    },
    ["Casts & Interrupts"] = {
        { { id = "castBar", cards = { "castBars" } }, { id = "kickBar", cards = { "kickBars" } } },
        { { id = "bossCast", cards = { "bossCast" } } },
    },
    Warnings = {
        { { id = "phaseBar", cards = { "phaseBars" } } },
        { { id = "onYou", cards = { "onYou" } } },
    },
}
local TEXT_EMPTY = ns.L("Nothing here is switched on. Open one of the cards to see what it looks like.")

local Stage = {}
Reminders.Stage = Stage

local views, borrowed = {}, {}
local stage, page
local fighting, editing = false, false

-- view: On() whether it is switched on, Show(true) and Hide() its samples, Frame() what to borrow, and Extent() how far
-- it reaches left, right, up and down from that frame's center, or nothing when its settings leave nothing to see.
function Stage.Add(id, view) views[id] = view end

-- Where a display belongs on the player's screen, which it goes back to when the stage is done with it.
function Stage.Place(anchor, pos)
    anchor.home = pos
    if anchor.staged then return end
    anchor:ClearAllPoints()
    anchor:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
end

function Stage.TextWidth(size, letters) return size * letters * LETTER end

local function Borrow(view)
    view.Show(true)
    local anchor = view.Frame()
    anchor.staged = true
    anchor:SetClampedToScreen(false)
    anchor:SetParent(stage)
    anchor:SetFrameStrata(stage:GetFrameStrata())
    anchor:SetFrameLevel(stage:GetFrameLevel() + RAISE)
    borrowed[view] = true
end

local function Return(view)
    borrowed[view] = nil
    local anchor = view.Frame()
    anchor.staged = nil
    anchor:SetParent(UIParent)
    anchor:SetFrameStrata("HIGH")
    anchor:SetClampedToScreen(true)
    anchor:SetScale(1)
    anchor:SetAlpha(1)
    if anchor.home then Stage.Place(anchor, anchor.home) end
    view.Hide()
end

local function AnyOpen(cards)
    for _, id in ipairs(cards) do
        if Settings.IsOpen(Settings.CardOf(CARD:format(id))) then return true end
    end
    return false
end

local function Wanted()
    local rows = {}
    for _, row in ipairs(page) do
        local cells = { width = 0, height = 0 }
        for _, spot in ipairs(row) do
            local view = views[spot.id]
            local on = view.On()
            if (on and not spot.onlyOpen) or AnyOpen(spot.cards) then
                local left, right, up, down = view.Extent()
                if left then
                    cells[#cells + 1] = { view = view, on = on, left = left, up = up, width = left + right,
                        height = up + down }
                    cells.width = cells.width + left + right
                    cells.height = math.max(cells.height, up + down)
                end
            end
        end
        if #cells > 0 then rows[#rows + 1] = cells end
    end
    return rows
end

-- Everything keeps its real size next to the rest; when it does not fit, all of it shrinks together. Returns the scale.
local function Arrange(rows)
    local ratio = UIParent:GetEffectiveScale() / stage:GetEffectiveScale()
    local wide, tall = (stage:GetWidth() - PAD * 2) / ratio, (stage:GetHeight() - TOP - BOTTOM) / ratio
    local scale, height = 1, 0
    for _, cells in ipairs(rows) do
        scale = math.min(scale, wide / (cells.width + GAP * (#cells - 1)))
        height = height + cells.height
    end
    scale = math.min(scale, tall / (height + GAP * (#rows - 1)))
    local spareY, y = (tall - height * scale) / (#rows + 1), TOP / ratio
    for _, cells in ipairs(rows) do
        y = y + spareY
        local spareX, x = (wide - cells.width * scale) / (#cells + 1), PAD / ratio
        for _, cell in ipairs(cells) do
            x = x + spareX
            local top = y + (cells.height - cell.height) * scale / 2
            local anchor = cell.view.Frame()
            anchor:SetScale(ratio * scale)
            anchor:SetAlpha(cell.on and 1 or OFF_ALPHA)
            anchor:ClearAllPoints()
            anchor:SetPoint("CENTER", stage, "TOPLEFT", x / scale + cell.left, -(top / scale + cell.up))
            x = x + cell.width * scale
        end
        y = y + cells.height * scale
    end
    return scale
end

local function Reason()
    if fighting or InCombatLockdown() or Reminders.Timeline.InEncounter() then return TEXT_BUSY end
    if Reminders.Rehearsal.Boss() then return TEXT_REHEARSING end
end

local function Caption(rows, scale)
    local parts, faded = {}, false
    for _, cells in ipairs(rows) do
        for _, cell in ipairs(cells) do faded = faded or not cell.on end
    end
    if faded then parts[1] = S.Get("enabled") and TEXT_FADED or TEXT_DISABLED end
    local percent = math.floor(scale * 100)
    if percent < 100 then parts[#parts + 1] = TEXT_SHRUNK:format(percent) end
    return table.concat(parts, "  ")
end

function Stage.Refresh()
    if not stage then return end
    local shown = stage:IsVisible() and not editing
    local reason = shown and Reason() or nil
    local rows = shown and not reason and Wanted() or {}
    local keep, moved = {}, false
    for _, cells in ipairs(rows) do
        for _, cell in ipairs(cells) do keep[cell.view] = true end
    end
    for view in pairs(borrowed) do
        if not keep[view] then
            Return(view)
            moved = true
        end
    end
    -- One attached to another display in the HUD Editor may have changed size while it was here.
    if moved then C_Timer.After(0, ns.HudEditor.ReapplyAll) end
    for view in pairs(keep) do
        if not borrowed[view] then
            Borrow(view)
            moved = true
        end
    end
    local scale = #rows > 0 and Arrange(rows)
    if moved or scale ~= stage.fit then ns.RefitPixels() end
    stage.fit = scale
    if not shown then return end
    stage.caption:SetText(scale and Caption(rows, scale) or "")
    stage.note:SetText(reason or #rows == 0 and (S.Get("enabled") and (page.empty or TEXT_EMPTY) or TEXT_DISABLED) or "")
end

local function Build(slot)
    stage = Reminders.BossTimeline.Panel(slot)
    stage:SetAllPoints()
    stage:SetClipsChildren(true)
    stage.art = stage:CreateTexture(nil, "BACKGROUND", nil, 1)
    stage.art:SetPoint("TOPLEFT", 1, -1)
    stage.art:SetPoint("BOTTOMRIGHT", -1, 1)
    stage.art:SetAlpha(ART_ALPHA)
    local title = ns.Font(stage, 14)
    title:SetPoint("TOPLEFT", PAD, -PAD)
    title:SetText(TEXT_TITLE)
    stage.note = ns.Font(stage, 13, nil, T.muted)
    stage.note:SetPoint("LEFT", PAD * 3, 0)
    stage.note:SetPoint("RIGHT", -PAD * 3, 0)
    stage.note:SetWordWrap(true)
    stage.caption = ns.Font(stage, 12, nil, T.muted)
    stage.caption:SetPoint("BOTTOMLEFT", PAD, PAD - 4)
    stage:SetScript("OnShow", function(self)
        fighting = false
        for _, event in ipairs(EVENTS) do self:RegisterEvent(event) end
        Stage.Refresh()
    end)
    stage:SetScript("OnHide", function(self)
        self:UnregisterAllEvents()
        Stage.Refresh()
    end)
    -- Combat is not locked down yet when PLAYER_REGEN_DISABLED arrives, and the encounter events reach the timeline and
    -- this in no set order.
    stage:SetScript("OnEvent", function(_, event)
        if event:find("^ENCOUNTER") then return C_Timer.After(0, Stage.Refresh) end
        fighting = event == "PLAYER_REGEN_DISABLED"
        Stage.Refresh()
    end)
    stage:SetScript("OnSizeChanged", function(self)
        UI.PaintScene(self.art, self.scene, self:GetSize())
        Stage.Refresh()
    end)
    stage:Hide()
end

-- Fills the options window's stage slot for one of the pages above, over the art of the dungeon in its header.
function ns.BuildStage(slot, name, scene)
    if not stage then Build(slot) end
    page, stage.scene = PAGES[name], scene
    UI.PaintScene(stage.art, scene, stage:GetSize())
    if stage:IsShown() then Stage.Refresh() else stage:Show() end
end

S.OnChange(function() Stage.Refresh() end)
ns.OnApply(function() Stage.Refresh() end)
hooksecurefunc(Settings, "SetOpen", function() Stage.Refresh() end)
hooksecurefunc(ns, "ShowUnlockMode", function() editing = true end)
-- Closing the HUD Editor opens the window again before the displays have put their samples away.
hooksecurefunc(ns, "HideUnlockMode", function()
    C_Timer.After(0, function()
        editing = false
        Stage.Refresh()
    end)
end)
