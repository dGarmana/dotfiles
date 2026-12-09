local mainMod = "SUPER"
local launchPrefix = "uwsm app -- " -- if you are not using UWSM, make this empty (e.g. "")

-- AZERTY fix: the number-row keys emit symbols (& é " ' ...) without Shift, so
-- binding to the digit characters fails. Bind by physical keycode instead.
-- Digit d -> evdev keycode: 1..9 => 10..18, 0 => 19
local function digitCode(d)
    return "code:" .. (d == 0 and 19 or (9 + d))
end

---------------------------
---- WINDOW MANAGEMENT ----
---------------------------

-- Window manipulation
hl.bind(mainMod .. " + Escape",      hl.dsp.exec_cmd("hyprctl kill"), { description = "Windows: Kill a window (click it)" })
hl.bind(mainMod .. " + Q",           hl.dsp.window.close(), { description = "Windows: Close window" })
hl.bind(mainMod .. " + ALT + Space", hl.dsp.window.float({ action = "toggle" }), { description = "Windows: Float / tile" })
hl.bind(mainMod .. " + D",           hl.dsp.window.fullscreen({ mode = 1 }), { description = "Windows: Maximize" })
hl.bind(mainMod .. " + F",           hl.dsp.window.fullscreen(), { description = "Windows: Fullscreen" })
hl.bind(mainMod .. " + J",           hl.dsp.layout("togglesplit"), { description = "Windows: Toggle split" })

-- Change focus (left/right walk columns on the scrolling tape)
hl.bind(mainMod .. " + Left",  hl.dsp.layout("focus l"), { description = "Windows: Focus column left" })
hl.bind(mainMod .. " + Right", hl.dsp.layout("focus r"), { description = "Windows: Focus column right" })
hl.bind(mainMod .. " + Up",    hl.dsp.focus({ direction = "up" }), { description = "Windows: Focus up" })
hl.bind(mainMod .. " + Down",  hl.dsp.focus({ direction = "down" }), { description = "Windows: Focus down" })
hl.bind("ALT + Tab",           hl.dsp.window.cycle_next(), { description = "Windows: Cycle windows" })

-- Move active window around workspaces & monitors
hl.bind(mainMod .. " + SHIFT + Up",                   hl.dsp.window.move({ direction = "u" }), { description = "Windows: Move window up" })
hl.bind(mainMod .. " + SHIFT + Right",                hl.dsp.layout("swapcol r"), { description = "Windows: Swap column right" })
hl.bind(mainMod .. " + SHIFT + Left",                 hl.dsp.layout("swapcol l"), { description = "Windows: Swap column left" })
hl.bind(mainMod .. " + SHIFT + Down",                 hl.dsp.window.move({ direction = "d" }), { description = "Windows: Move window down" })

-- Scrolling layout: column width
hl.bind(mainMod .. " + ALT + Right", hl.dsp.layout("colresize +0.1"), { repeating = true, description = "Windows: Widen column" })
hl.bind(mainMod .. " + ALT + Left",  hl.dsp.layout("colresize -0.1"), { repeating = true, description = "Windows: Narrow column" })
hl.bind(mainMod .. " + R",           hl.dsp.layout("colresize +conf"), { description = "Windows: Next preset width" })
hl.bind(mainMod .. " + SHIFT + R",   hl.dsp.layout("colresize -conf"), { description = "Windows: Previous preset width" })
-- Super+Shift+1..9/0 = move the window to workspace 1..10 (was "move to monitor N"; single panel here, and
-- Super+Shift+wheel still moves between monitors)
for i = 1, 10 do
    hl.bind(mainMod .. " + SHIFT + " .. digitCode(i % 10), hl.dsp.window.move({ workspace = i }), { description = "Workspaces: Move window to workspace 1–10" })
end
hl.bind(mainMod .. " + SHIFT + mouse_up",             hl.dsp.window.move({ monitor   = "-1" }), { description = "Monitors: Move window to previous monitor" })
hl.bind(mainMod .. " + SHIFT + mouse_down",           hl.dsp.window.move({ monitor   = "+1" }), { description = "Monitors: Move window to next monitor" })
hl.bind(mainMod .. " + CONTROL + SHIFT + Right",      hl.dsp.window.move({ workspace = "m+1" }), { description = "Workspaces: Move window to next workspace" })
hl.bind(mainMod .. " + CONTROL + SHIFT + Left",       hl.dsp.window.move({ workspace = "m-1" }), { description = "Workspaces: Move window to previous workspace" })
hl.bind(mainMod .. " + CONTROL + SHIFT + mouse_up",   hl.dsp.window.move({ workspace = "m-1" }), { description = "Workspaces: Move window to previous workspace" })
hl.bind(mainMod .. " + CONTROL + SHIFT + mouse_down", hl.dsp.window.move({ workspace = "m+1" }), { description = "Workspaces: Move window to next workspace" })
for i = 1, NUM_WPM do
    local key = i % 10
    hl.bind(mainMod .. " + SHIFT + CONTROL + " .. digitCode(key), hl.dsp.window.move({ workspace = "m~" .. i }), { description = "Workspaces: Move window to monitor's workspace N" })
end
for i = 1, NUM_WPM do
    local key = i % 10
    hl.bind(mainMod .. " + SHIFT + ALT + " .. digitCode(key), hl.dsp.window.move({ workspace = "m~" .. i, follow = false }), { description = "Workspaces: Send window to monitor's workspace N (stay)" })
end

-- Move & Resize with mouse
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { description = "Windows: Drag window" })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { description = "Windows: Resize window" })

-- Zoom
local function zoomfunction(value)
    local zoomvalue = hl.get_config("cursor:zoom_factor")
    if (zoomvalue + value) > 3.0 then
        hl.config({ cursor = { zoom_factor = 3.0 } })
    elseif (zoomvalue + value) < 1.0 then
        hl.config({ cursor = { zoom_factor = 1.0 } })
    else
        hl.config({ cursor = { zoom_factor = zoomvalue + value } })
    end
end
hl.bind(mainMod .. " + Minus", function() zoomfunction(-0.3) end, { repeating = true, description = "Screen: Zoom out" })
hl.bind(mainMod .. " + Plus", function() zoomfunction(0.3) end, { repeating = true, description = "Screen: Zoom in" })

--# Zoom with keypad
hl.bind(mainMod .. " + code:82", function() zoomfunction(-0.3) end, { repeating = true, description = "Screen: Zoom out" })
hl.bind(mainMod .. " + code:86", function() zoomfunction(0.3) end, { repeating = true, description = "Screen: Zoom in" })


------------------
---- LAUNCHER ----
------------------

hl.bind(mainMod .. " + Return",     hl.dsp.exec_cmd(launchPrefix .. TERMINAL), { description = "Apps: Terminal" })
hl.bind(mainMod .. " + E",          hl.dsp.exec_cmd(launchPrefix .. FILE_MANAGER), { description = "Apps: File manager" })
hl.bind(mainMod .. " + T",          hl.dsp.exec_cmd(launchPrefix .. EDITOR), { description = "Apps: Text editor" })
hl.bind(mainMod .. " + C",          hl.dsp.exec_cmd(launchPrefix .. CALCULATOR), { description = "Apps: Calculator" })
hl.bind("XF86Calculator",           hl.dsp.exec_cmd(launchPrefix .. CALCULATOR), { description = "Apps: Calculator" })
hl.bind(mainMod .. " + W",          hl.dsp.exec_cmd(launchPrefix .. BROWSER), { description = "Apps: Browser" })
hl.bind("CONTROL + SHIFT + Escape", hl.dsp.exec_cmd(launchPrefix .. TERMINAL .. " -e btop"), { description = "Apps: btop task manager" })
hl.bind(mainMod .. " + Z",          hl.dsp.exec_cmd(launchPrefix .. "nwg-look"), { description = "Apps: GTK settings (nwg-look)" })
hl.bind(mainMod .. " + X",          hl.dsp.exec_cmd(launchPrefix .. "pavucontrol"), { description = "Apps: Volume mixer (pavucontrol)" })
hl.bind(mainMod .. " + Space",      hl.dsp.exec_cmd("caelestia shell drawers toggle launcher"), { description = "Shell: Launcher" })
hl.bind(mainMod .. " + SHIFT + D",  hl.dsp.exec_cmd("caelestia shell drawers toggle dashboard"), { description = "Shell: Dashboard" })
hl.bind(mainMod .. " + SHIFT + Escape", hl.dsp.exec_cmd("caelestia shell drawers toggle session"), { description = "Shell: Session menu" })
hl.bind(mainMod .. " + I",          hl.dsp.exec_cmd("caelestia shell nexus open"), { description = "Shell: Settings" })
hl.bind(mainMod .. " + L",          hl.dsp.exec_cmd("caelestia shell lock lock"), { description = "Shell: Lock screen" })

---------------------------
---- HARDWARE CONTROLS ----
---------------------------

-- Audio
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+"),   { locked = true, repeating = true, description = "Hardware: Volume up" })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), { locked = true, repeating = true, description = "Hardware: Volume down" })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true, description = "Hardware: Mute" })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),    { locked = true, description = "Hardware: Mute microphone" })

-- Media
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"),   { locked = true, description = "Hardware: Play / pause" })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"),   { locked = true, description = "Hardware: Play / pause" })
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),     { locked = true, description = "Hardware: Next track" })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"), { locked = true, description = "Hardware: Previous track" })

-- Brightness
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl set 5%+"),   { locked = true, repeating = true, description = "Hardware: Brightness up" })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl set 5%-"), { locked = true, repeating = true, description = "Hardware: Brightness down" })

-------------------
---- UTILITIES ----
-------------------

-- Screen Capture
hl.bind(mainMod .. " + P",     hl.dsp.exec_cmd("hyprpicker -a -n"), { description = "Tools: Colour picker" })
-- capture → saved + copied, notification with thumbnail: Copy image / Copy text (OCR) / Annotate (hypr/scripts/screenshot.py)
hl.bind("Print",               hl.dsp.exec_cmd(os.getenv("HOME") .. "/.config/hypr/scripts/screenshot.py"), { description = "Tools: Screenshot region (frozen)" })
hl.bind(mainMod .. " + Print", hl.dsp.exec_cmd(os.getenv("HOME") .. "/.config/hypr/scripts/screenshot.py screen"), { description = "Tools: Screenshot whole screen" })
-- Workspace overview, Alt-Tab style: hold Super, tap Tab / Shift+Tab, release Super to jump (hypr/overview/shell.qml)
-- global shortcuts go straight to the running overview (no process start), so a quick Super tap isn't missed
hl.bind(mainMod .. " + Tab",         hl.dsp.global("overview:next"), { description = "Workspaces: Overview, next workspace (hold Super)" })
hl.bind(mainMod .. " + SHIFT + Tab", hl.dsp.global("overview:prev"), { description = "Workspaces: Overview, previous workspace" })
-- Releasing Super ends a Super+Tab cycle (the overlay ignores it when opened by toggle/gesture). Bound in the default map
-- with submap_universal: release binds match the submap active at PRESS time, which is before the overview submap exists.
-- transparent so Super+Tab doesn't shadow it; a release bind fires the global's "released" event.
for _, k in ipairs({ "Super_L", "Super_R" }) do
    hl.bind(mainMod .. " + " .. k, hl.dsp.global("overview:release"), { release = true, transparent = true, submap_universal = true })
end
-- While the overview is open it switches Hyprland to this submap: only these keys do anything, so normal
-- shortcuts (Super+arrows moving windows…) can't act behind it. Super release / clicks go to the overlay itself.
-- Escape resets the submap HERE as well, so even a crashed overview can't leave the keyboard stuck.
hl.define_submap("overview", function()
    for _, m in ipairs({ "", mainMod .. " + " }) do
        hl.bind(m .. "Tab",         hl.dsp.global("overview:next"))
        hl.bind(m .. "SHIFT + Tab", hl.dsp.global("overview:prev"))
        hl.bind(m .. "Left",        hl.dsp.global("overview:left"))
        hl.bind(m .. "Right",       hl.dsp.global("overview:right"))
        hl.bind(m .. "Up",          hl.dsp.global("overview:up"))
        hl.bind(m .. "Down",        hl.dsp.global("overview:down"))
        hl.bind(m .. "Return",      hl.dsp.global("overview:commit"))
        hl.bind(m .. "Escape", function()
            hl.dispatch(hl.dsp.submap("reset"))
            hl.dispatch(hl.dsp.global("overview:close"))
        end)
    end
end)
hl.bind(mainMod .. " + SHIFT + T", hl.dsp.exec_cmd(os.getenv("HOME") .. "/.config/hypr/scripts/ocr.sh"), { description = "Tools: Text Extractor (OCR)" }) -- Text Extractor: select area → text on clipboard

-- Clipboard
-- Only copy when something was picked: Esc gives an empty selection, and `cliphist decode | wl-copy` would then
-- replace the clipboard with nothing (cliphist exits 0 on bad input).
hl.bind(mainMod .. " + V", hl.dsp.exec_cmd("sh -c 'sel=$(cliphist list | fuzzel --dmenu) && [ -n \"$sel\" ] && printf %s \"$sel\" | cliphist decode | wl-copy'"), { description = "Tools: Clipboard history" })

-- Keyboard shortcut cheat sheet (hypr/overview/CheatSheet.qml): lists every bind with a description below
hl.bind(mainMod .. " + slash", hl.dsp.global("overview:cheatsheet"), { description = "Shell: Keyboard shortcuts (this sheet)" })
-- While the sheet is open: only closing keys work (Esc resets here too, so a crashed sheet can't trap the keyboard)
hl.define_submap("cheatsheet", function()
    hl.bind(mainMod .. " + slash", hl.dsp.global("overview:cheatsheet"))
    hl.bind("Escape", function()
        hl.dispatch(hl.dsp.submap("reset"))
        hl.dispatch(hl.dsp.global("overview:cheatsheet"))
    end)
end)

-- Notifications
hl.bind(mainMod .. " + A", hl.dsp.exec_cmd("caelestia shell drawers toggle sidebar"), { description = "Shell: Notifications sidebar" })

-------------------------------
---- WORKSPACES & MONITORS ----
-------------------------------

-- Focus on monitors (Super+Alt+1/2/3; swapped with workspaces, which get the shorter chord)
hl.bind(mainMod .. " + ALT + " .. digitCode(1), hl.dsp.focus({ monitor = MONITOR1 }), { description = "Monitors: Focus monitor 1–3" })
hl.bind(mainMod .. " + ALT + " .. digitCode(2), hl.dsp.focus({ monitor = MONITOR2 }), { description = "Monitors: Focus monitor 1–3" })
hl.bind(mainMod .. " + ALT + " .. digitCode(3), hl.dsp.focus({ monitor = MONITOR3 }), { description = "Monitors: Focus monitor 1–3" })

-- Focus on workspace number
-- Absolute: Super+1..9/0 = workspace 1..10 (0 = the pinned Showcase)
for i = 1, 10 do
    hl.bind(mainMod .. " + " .. digitCode(i % 10), hl.dsp.focus({ workspace = i }), { description = "Workspaces: Go to workspace 1–10" })
end
-- Relative
for i = 1, NUM_WPM do
    local key = i % 10
    hl.bind(mainMod .. " + CONTROL + " .. digitCode(key), hl.dsp.focus({ workspace = "m~" .. i }), { description = "Workspaces: Go to monitor's workspace N" })
end

-- Move to adjacent workspaces and next empty on a given monitor
hl.bind(mainMod .. " + CONTROL + Right",       hl.dsp.focus({ workspace = "m+1" }), { description = "Workspaces: Next workspace" })
hl.bind(mainMod .. " + CONTROL + Left",        hl.dsp.focus({ workspace = "m-1" }), { description = "Workspaces: Previous workspace" })
hl.bind(mainMod .. " + CONTROL + Down",        hl.dsp.focus({ workspace = "emptym" }), { description = "Workspaces: First empty workspace" })

-- Scroll through existing workspaces & monitors
hl.bind(mainMod .. " + mouse_down",           hl.dsp.focus({ workspace = "m-1" }), { description = "Workspaces: Previous workspace" })
hl.bind(mainMod .. " + mouse_up",             hl.dsp.focus({ workspace = "m+1" }), { description = "Workspaces: Next workspace" })
hl.bind(mainMod .. " + CONTROL + mouse_up",   hl.dsp.focus({ workspace = "m-1" }), { description = "Workspaces: Previous workspace" })
hl.bind(mainMod .. " + CONTROL + mouse_down", hl.dsp.focus({ workspace = "m+1" }), { description = "Workspaces: Next workspace" })

-- Special workspace (scratchpad)
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special" }), { description = "Windows: Send window to scratchpad" })
hl.bind(mainMod .. " + S",         hl.dsp.workspace.toggle_special(), { description = "Windows: Show / hide scratchpad" })

-- Drop-down terminal (Super+`): kitty in the special workspace "term", slid down over the current workspace.
-- First press starts it, later presses show/hide it; the shell keeps running while hidden.
-- A press within ~1-2 s of a launch is ignored, so a double tap before kitty maps doesn't start a second one.
local droptermLaunched = 0
hl.bind(mainMod .. " + grave", function()
    for _, w in ipairs(hl.get_windows()) do
        if w.class == "dropterm" then return hl.dispatch(hl.dsp.workspace.toggle_special("term")) end
    end
    if os.time() - droptermLaunched < 2 then return end
    droptermLaunched = os.time()
    hl.dispatch(hl.dsp.exec_cmd("kitty --class dropterm"))
end, { description = "Apps: Drop-down terminal" })

-- Presentation mode (Super+Shift+P; Super+P is the colour picker): toggle external screens between extend and mirror-the-laptop.
-- monitors.lua reads the choice from the cache file on reload.
hl.bind(mainMod .. " + SHIFT + P", function()
    local path = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/hypr-present-mode"
    local f = io.open(path, "w")
    if not f then return end
    local mode = PRESENT_MIRROR and "extend" or "mirror"
    f:write(mode); f:close()
    hl.dispatch(hl.dsp.exec_cmd("hyprctl reload"))
    local text = mode == "mirror" and "Mirroring the laptop on external screens" or "External screens extend the desktop"
    hl.dispatch(hl.dsp.exec_cmd("gdbus call --session --dest org.freedesktop.Notifications --object-path /org/freedesktop/Notifications "
        .. "--method org.freedesktop.Notifications.Notify Display 0 video-display 'Presentation mode' '" .. text .. "' '[]' '{}' 3000"))
end, { description = "Monitors: Presentation mode (mirror / extend)" })
