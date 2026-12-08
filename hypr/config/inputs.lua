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
local function caelestia(drawer)
    return function() hl.exec_cmd("caelestia shell drawers toggle " .. drawer) end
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
-- 3-finger pinch out/in: zoom the whole screen around the cursor (macOS accessibility zoom). 2-finger pinch stays with apps.
hl.gesture({ fingers = 3, direction = "pinch", action = "cursorZoom", zoom_level = 2 })

hl.config({
    gestures = {
        workspace_swipe_cancel_ratio = 0.3,   -- let go before 30% and it snaps back
        scrolling = { move_snap_to_grid = true, move_snap_cursor = true },
    },
})
