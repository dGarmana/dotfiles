-- Animations matched to Caelestia (Material 3 "expressive" motion).
-- https://wiki.hypr.land/Configuring/Advanced-and-Cool/Animations/  (speed = tenths of a second)

-- Material 3 easing curves (same ones Caelestia's QML panels use)
hl.curve("emphasizedDecel", { type = "bezier", points = { {0.05, 0.7}, {0.1, 1}    } })
hl.curve("emphasizedAccel", { type = "bezier", points = { {0.3, 0},    {0.8, 0.15} } })
hl.curve("standard",        { type = "bezier", points = { {0.2, 0},    {0, 1}      } })

-- Springs: "glide" for column scrolling / moving windows, "pop" for opening
hl.curve("glide", { type = "spring", mass = 1, stiffness = 320, dampening = 30 })
hl.curve("pop",   { type = "spring", mass = 1, stiffness = 420, dampening = 26 })

hl.animation({ leaf = "global",      enabled = true, speed = 4, bezier = "standard" })

-- Windows: pop in from 85%, shrink out quickly, glide when the scrolling layout moves columns
hl.animation({ leaf = "windowsIn",   enabled = true, speed = 4, spring = "pop",              style = "popin 85%" })
hl.animation({ leaf = "windowsOut",  enabled = true, speed = 2, bezier = "emphasizedAccel",  style = "popin 85%" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 4, spring = "glide",            style = "slide" })

hl.animation({ leaf = "fadeIn",      enabled = true, speed = 2, bezier = "emphasizedDecel" })
hl.animation({ leaf = "fadeOut",     enabled = true, speed = 2, bezier = "emphasizedAccel" })
hl.animation({ leaf = "fadeSwitch",  enabled = true, speed = 3, bezier = "standard" })  -- inactive opacity change on focus
hl.animation({ leaf = "fadeDim",     enabled = true, speed = 3, bezier = "standard" })

-- Border colour cross-fades on focus change
hl.animation({ leaf = "border",      enabled = true, speed = 3, bezier = "standard" })

-- Layers: Caelestia animates its own panels; keep Hyprland's layer motion to a short fade so they don't double up
hl.animation({ leaf = "layers",      enabled = true, speed = 2, bezier = "emphasizedDecel", style = "fade" })

-- Workspaces slide vertically (matches the vertical workspace list in Caelestia's bar)
hl.animation({ leaf = "workspaces",          enabled = true, speed = 4, bezier = "emphasizedDecel", style = "slidefadevert 20%" })
-- Special workspaces (drop-down terminal): a short slide + fade on the "glide" spring. A full-height slidevert moved
-- 1200 px in a few frames and stuttered.
hl.animation({ leaf = "specialWorkspaceIn",  enabled = true, speed = 4, spring = "glide",          style = "slidefadevert 15%" })
hl.animation({ leaf = "specialWorkspaceOut", enabled = true, speed = 2, bezier = "emphasizedAccel", style = "slidefadevert 15%" })
