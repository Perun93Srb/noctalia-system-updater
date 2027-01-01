--!nonstrict

local state = nil
local ignored = {}

local function ignoredCount()
    local n = 0
    if state == nil or type(state.adapters) ~= "table" then
        return 0
    end
    for _, adapter in pairs(state.adapters) do
        for _, pkg in ipairs(adapter.updates or {}) do
            if pkg.name ~= nil and ignored[pkg.name] == true then
                n = n + 1
            end
        end
    end
    return n
end

local function visibleTotal()
    local t = (state ~= nil and tonumber(state.total) or 0) - ignoredCount()
    if t < 0 then
        t = 0
    end
    return t
end

local function log(msg)
    noctalia.log("[system-updater] " .. msg)
end

local function err(msg)
    noctalia.log("[ERR][system-updater] " .. msg)
end

-- Updates are "pending" only while they are worth interrupting the user for:
-- a dismissed result stays visible in the panel but takes the bar back to its
-- resting colour.
local function pending()
    return state ~= nil
        and state.state == "idle"
        and visibleTotal() > 0
end

local function render()
    barWidget.setGlyph(noctalia.getConfig("glyph"))

    local phase = state ~= nil and state.state or "idle"
    local error = state ~= nil and state.error or false
    if error then
        barWidget.setGlyphColor("error")
    elseif phase ~= "idle" then
        barWidget.setGlyphColor("secondary")
    elseif pending() then
        barWidget.setGlyphColor("primary")
    else
        barWidget.setGlyphColor("on_surface")
    end

    if pending() and noctalia.getConfig("show_count") == true then
        barWidget.setText(tostring(visibleTotal()))
    else
        barWidget.setText("")
    end
end

function update()
    render()
end

function onClick()
    noctalia.togglePanel("ilija/system-updater:panel")
end

-- Live updates from the plugin's background service.
noctalia.state.watch("state", function(value)
    if type(value) == "table" then
        state = value
        render()
    end
end)

noctalia.setUpdateInterval(1000)
noctalia.state.watch("ignored", function(value)
    ignored = (type(value) == "table") and value or {}
    render()
end)

local ig = noctalia.state.get("ignored")
ignored = (type(ig) == "table") and ig or {}

state = noctalia.state.get("state")
render()
