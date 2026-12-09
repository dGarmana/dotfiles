-- Monitor wiki https://wiki.hypr.land/Configuring/Basics/Monitors/
-- Example: output can be found with hyprctl monitors. Edit variables.lua for the monitor outputs instead of here directly
-- hl.monitor({
--     output    = MONITOR1,
--     mode      = "1920x1080@60",
--     position  = "0x0",
--     scale     = "1",
-- })

hl.monitor({
    output    = MONITOR1,
    mode      = "preferred",
    position  = "auto",
    scale     = "1",
})

-- Any other screen (office desk monitor, meeting-room TV, projector): no names, so every room just works.
-- Best mode, right of the laptop, scale picked by Hyprland (a 4K TV gets readable text, a 1080p projector stays 1x).
-- Presentation mode (Super+Shift+P, binds.lua) mirrors the laptop onto it instead; the choice lives in $XDG_RUNTIME_DIR so a
-- `hyprctl reload` (Caelestia runs one on every colour change) keeps it, but logout/reboot resets to extend.
local f = io.open((os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/hypr-present-mode", "r")
PRESENT_MIRROR = f ~= nil and f:read("l") == "mirror"
if f then f:close() end
hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto-right",
    scale    = "auto",
    mirror   = PRESENT_MIRROR and MONITOR1 or nil,
})
