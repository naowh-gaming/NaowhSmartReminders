-- EditSeveral.lua: the Edit Several window: one change made to many saved alerts at once.
local ns = _G.NaowhSmartReminders

local UI = ns.UI
local T = ns.THEME
local Reminders = ns.Reminders

local PANEL_W = 480
local LEAVE, PICKS = "_leave", "_picks"
local TEXT_LEAVE = ns.L("Leave Alone")
local TEXT_COUNT = ns.L("This changes |cff0091ed%d|r alerts.")
local TEXT_DONE = ns.L("Changed |cff0091ed%d|r alerts.")
local TEXT_UNDONE = ns.L("Put back the way they were.")
local TEXT_PICK = ns.L("Pick something to change first.")
local TEXT_SECONDS = ns.L("%d s")

local WHICH = { all = "Every Alert", on = "Only Those Switched On", off = "Only Those Switched Off",
    new = "Every Ability, Set Up or Not", sounds = "Not Added Yet (Added as Sound Only)" }

local EditSeveral = {}
Reminders.EditSeveral = EditSeveral

-- A field's Set(alert, value, spellID) writes the picked value into the copy that is saved.
function EditSeveral.Switch(label, Set)
    return { label = label, values = { [true] = ns.L("On"), [false] = ns.L("Off") }, order = { true, false },
        Set = Set }
end

function EditSeveral.Seconds(label, from, to, Set)
    local values, order = {}, {}
    for i = from, to do
        values[i] = TEXT_SECONDS:format(i)
        order[#order + 1] = i
    end
    return { label = label, values = values, order = order, Set = Set }
end

-- Naowh's Picks gives each ability its own call through Pick(spellID); one without a pick keeps the sound it has.
function EditSeveral.Sound(values, order, Set, Pick)
    if Reminders.HasNaowhSounds() then
        values[PICKS] = ns.L("Naowh's Picks")
        table.insert(order, 1, PICKS)
    end
    return { label = "Sound", values = values, order = order, Set = function(alert, value, spellID)
        if value == PICKS then value = (Pick or Reminders.NaowhPick)(spellID) end
        if value then Set(alert, value) end
    end }
end

function EditSeveral.Text()
    return { label = "On-Screen Text", values = { name = ns.L("The Ability's Name"), none = ns.L("None") },
        order = { "name", "none" }, Set = function(alert, value, spellID)
            alert.text = value == "name" and ("{spell:%d}"):format(spellID) or nil
        end }
end

local function Cfg(state, field)
    local values, order = { [LEAVE] = TEXT_LEAVE }, { LEAVE }
    for _, value in ipairs(field.order) do
        values[value] = field.values[value]
        order[#order + 1] = value
    end
    return { type = "dropdown", text = ns.L(field.label), values = values, order = order,
        getValue = function()
            local value = state.changes[field]
            if value == nil then return LEAVE end
            return value
        end,
        setValue = function(v)
            if v == LEAVE then v = nil end
            state.changes[field] = v
        end }
end

-- Saved alerts are replaced by changed copies, never written into, so putting the old ones back undoes it.
local function Apply(spec, state)
    local undo = {}
    for _, item in ipairs(spec.Items(state.scope, state.which, true)) do
        local copy = CopyTable(item.alert)
        for field, value in pairs(state.changes) do field.Set(copy, value, item.spellID) end
        if not spec.Valid or spec.Valid(copy) then
            local key = item.key or spec.NewKey(item.saved)
            undo[#undo + 1] = { saved = item.saved, key = key, was = item.saved[key] }
            item.saved[key] = copy
        end
    end
    spec.Changed()
    state.undo, state.status = undo, TEXT_DONE:format(#undo)
end

local function Undo(spec, state)
    for _, entry in ipairs(state.undo) do entry.saved[entry.key] = entry.was end
    spec.Changed()
    state.undo, state.status = nil, TEXT_UNDONE
end

local function Render(spec, state)
    local W = UI.Widgets
    local dimmer, panel = ns.MakeModal(PANEL_W, 400, "editSeveral")
    local head = UI.KeepFont(panel, "head", 14, "OUTLINE")
    head:SetPoint("TOP", 0, -16)
    head:SetText(ns.L(spec.title))
    local function Again()
        state.status = nil
        Render(spec, state)
    end
    local which = {}
    for _, key in ipairs(spec.which) do which[key] = ns.L(WHICH[key]) end
    local y = -46
    local _, h = W:DualRow(panel, y,
        { type = "dropdown", text = ns.L("Where"), values = spec.scopes, order = spec.scopeOrder,
          getValue = function() return state.scope end,
          setValue = function(v)
              state.scope = v
              Again()
          end },
        { type = "dropdown", text = ns.L("Which"), values = which, order = spec.which,
          getValue = function() return state.which end,
          setValue = function(v)
              state.which = v
              Again()
          end })
    y = y - h - 8
    for i = 1, #spec.fields, 2 do
        local other = spec.fields[i + 1]
        _, h = W:DualRow(panel, y, Cfg(state, spec.fields[i]), other and Cfg(state, other) or nil)
        y = y - h
    end
    local status = UI.KeepFont(panel, "status", 12, nil, T.muted)
    status:SetPoint("TOP", panel, "TOP", 0, y - 10)
    status:SetText(state.status or TEXT_COUNT:format(#spec.Items(state.scope, state.which)))
    panel:SetHeight(-y + 90)
    UI.KeepButton(panel, "apply", "Apply", 90, 26, function()
        if not next(state.changes) and state.which ~= "sounds" then
            state.status = TEXT_PICK
        else
            Apply(spec, state)
        end
        Render(spec, state)
    end):SetPoint("BOTTOM", panel, "BOTTOM", -100, 16)
    local undo = UI.KeepButton(panel, "undo", "Undo", 90, 26, function()
        Undo(spec, state)
        Render(spec, state)
    end)
    undo:SetPoint("BOTTOM", panel, "BOTTOM", 0, 16)
    undo:SetShown(state.undo ~= nil)
    UI.KeepButton(panel, "cancel", "Close", 90, 26, function() dimmer:Hide() end)
        :SetPoint("BOTTOM", panel, "BOTTOM", 100, 16)
    dimmer:Show()
end

-- spec: { title, scopes, scopeOrder, scope, which = { keys of WHICH }, fields, Items(scope, which, create),
--     Valid(alert), NewKey(saved), Changed() }.
-- An item is { saved = table it is kept in, key (nil for a new one), alert, spellID }; that table is only
-- created in the profile when Items gets a third argument.
function EditSeveral.Show(spec)
    Render(spec, { scope = spec.scope, which = spec.which[1], changes = {} })
end
