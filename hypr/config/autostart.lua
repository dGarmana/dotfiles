-- Auto-start config
-- if you dont use UWSM add your auto start programs here, otherwise use XDG autostart https://wiki.archlinux.org/title/XDG_Autostart

hl.on("hyprland.start", function ()
    hl.exec_cmd("dbus-update-activation-environment --systemd --all")
    hl.exec_cmd("caelestia shell -d") -- bar, notifications, launcher, wallpaper (replaced waybar/mako/hyprpaper)
    hl.exec_cmd("/usr/lib/hyprpolkitagent/hyprpolkitagent") -- password pop-ups (Hyprland only; in niri iNiR is the agent)
    hl.exec_cmd("wl-paste --watch cliphist store")
    hl.exec_cmd(os.getenv("HOME") .. "/.config/hypr/scripts/battery-notify.sh")
    hl.exec_cmd("hypridle -c " .. os.getenv("HOME") .. "/.config/hypr/hypridle-unlock.conf") -- unlock hook only: restores the cursor (no idle listeners)
    hl.exec_cmd(os.getenv("HOME") .. "/.config/hypr/scripts/chrome-theme.sh") -- Chrome follows Caelestia colours (iNiR sets them in niri)
    hl.exec_cmd("sh -c 'QT_QPA_PLATFORMTHEME=qt6ct qs -p $HOME/.config/hypr/overview -d'") -- workspace overview (Super+Tab, 4-finger pinch in)
    hl.exec_cmd(os.getenv("HOME") .. "/.config/hypr/scripts/app-theme.sh") -- Qt/KDE/GTK apps in Caelestia colours (iNiR's after a niri session)
    hl.exec_cmd("xhost +SI:localuser:root")
    -- Ricing showcase: fastfetch / btop / AI usage / cmatrix, tiled 2x2 on workspace 10 (sleep lets Caelestia write its colours first)
    hl.exec_cmd("sh -c 'sleep 2; exec $HOME/.config/hypr/scripts/rice-showcase.sh'")
end)
