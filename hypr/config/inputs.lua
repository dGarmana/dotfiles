-- Input configuration

hl.config({
    input = {
        -- sensitivity = -0.25,
        accel_profile = "flat",
    },
    -- Uncomment the section below to enable software cursors; this can help with cursor display or behavior issues
    -- cursor = {
    --     no_hardware_cursors = 1,
    -- },
})

-- Touchpad gestures, macOS-style, fitted to the scrolling layout and Caelestia
-- (the CachyOS 3-finger-down "close window" default is gone: too easy to trigger by accident)
-- Drawer gestures: fire on release, only after ~80 px of travel and if not cancelled (swiping back aborts),
-- and never while Caelestia's lock screen is up (the check runs in the shell, so Hyprland never blocks on it).
local MIN_TRAVEL = 80
local function travel(e)  -- defensive: use whichever distance field this Hyprland version provides
    if type(e) ~= "table" then return nil end
    if type(e.distance) == "number" then return math.abs(e.distance) end
    local d = e.delta
    if type(d) == "number" then return math.abs(d) end
    if type(d) == "table" then return math.abs(d.x or d[1] or 0) + math.abs(d.y or d[2] or 0) end
    return nil
end
local function caelestia(drawer)
    local moved, measured = 0, false
    return {
        start  = function() moved, measured = 0, false end,
        update = function(e)
            local t = travel(e)
            if t then moved, measured = moved + t, true end
        end,
        finish = function(e)
            if type(e) == "table" and e.cancelled then return end
            if measured and moved < MIN_TRAVEL then return end
            hl.exec_cmd("sh -c '[ \"$(caelestia shell lock isLocked)\" = true ] || caelestia shell drawers toggle " .. drawer .. "'")
        end,
    }
end
-- 3 fingers: move around. Sideways drags the scrolling-layout columns under your fingers;
-- up/down switches workspace (matches the vertical workspace animation and Caelestia's vertical workspace list).
hl.gesture({ fingers = 3, direction = "horizontal", action = "scroll_move" })
hl.gesture({ fingers = 3, direction = "vertical",   action = "workspace" })
-- 4 fingers: shell. Up = dashboard (like Mission Control), down = launcher; sideways = fullscreen / float.
hl.gesture({ fingers = 4, direction = "up",    action = caelestia("dashboard") })
hl.gesture({ fingers = 4, direction = "down",  action = caelestia("launcher") })
hl.gesture({ fingers = 4, direction = "right", action = "fullscreen" })
hl.gesture({ fingers = 4, direction = "left",  action = "float" })
-- 4-finger pinch (fingers closing): workspace overview (hypr/overview); ignored if cancelled or while locked
local overview = {
    finish = function(e)
        if type(e) == "table" and e.cancelled then return end
        hl.exec_cmd("sh -c '[ \"$(caelestia shell lock isLocked)\" = true ] || qs -p $HOME/.config/hypr/overview ipc call overview toggle'")
    end,
}
hl.gesture({ fingers = 4, direction = "pinchout", action = overview })  -- Hyprland 0.57 names it by scale: "pinchout" = fingers closing
-- 3-finger pinch: zoom the whole screen around the cursor, following the fingers (out = in, in = back out; macOS accessibility zoom).
-- 2-finger pinch stays with apps.
hl.gesture({ fingers = 3, direction = "pinch", action = "cursorZoom", mode = "live" })

hl.config({
    gestures = {
        workspace_swipe_cancel_ratio = 0.3,   -- let go before 30% and it snaps back
        scrolling = { move_snap_to_grid = true, move_snap_cursor = true },
    },
})
