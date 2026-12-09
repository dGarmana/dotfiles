# ~/.config — dotfiles, ricing & laptop troubleshooting

This repo is my `~/.config`. I use it for three things:
1. **Ricing**: tweaking how the desktop looks and feels.
2. **Fixing bugs** in my configs.
3. **Investigating weird laptop behaviour** (hardware, power, display, audio, etc.), even if it isn't caused by a config file here.

## System
- HP EliteBook 845 G10 (Ryzen 5 PRO 7545U, Radeon 740M), 1920x1200. Battery: no hibernation (zram swap only).
- CachyOS (Arch-based), kernel `linux-cachyos-deckify`. Packages: `pacman` / `paru`.
- Located in **Indonesia**; internet tops out at ~1 MB/s (~8 Mbps). Mirrors (ranked 2026-11-10):
  CachyOS has no Indonesian mirrors, so Korean ones (krfoss) are fastest (~1 MB/s). For Arch, `mirror.citrahost.com`
  (Indonesia, 29 ms) was put first by hand in `/etc/pacman.d/mirrorlist`; re-add it after `cachyos-rate-mirrors`.
- **Two sessions** at the SDDM login screen: **Hyprland** (hand-built rice below) and **niri + iNiR** (see that section). Check `$XDG_CURRENT_DESKTOP` to know which one is running before using `hyprctl` or `niri msg`.
- Login shell is **fish**; zsh is also configured (`~/.zshrc`, p10k wizard disabled).
  fish has `fish_features no-query-term` set (universal var) because the Claude app's terminal never answers fish's
  terminal query, which made every new tab hang 10 s and swallow the first typed command.
- sudo accepts the **fingerprint reader** (fprintd) as well as the password.
- Fingerprint on the iNiR lock screen: killing a fprintd client mid-scan wedges fprintd (the Elan MOC 04f3:0c82 driver never
  finishes the cancel; every later Claim gets "Device was already claimed" until fprintd restarts). Quickshell's
  `PamContext.abort()` does exactly that, and stock iNiR aborted every 10 s and on password unlock. So the lock screen
  (`LockContext.qml`, patched via `apply.py`) verifies through `inir-patches/fprint-verify.py` instead, which always does
  VerifyStop + Release on SIGTERM. Don't test with `timeout fprintd-verify`: that wedges it too. The
  `fpi_ssm_mark_failed: assertion 'machine != NULL'` line on every open is harmless. Root side lives in
  `inir-patches/install-fprint-fix.sh` (suspend/resume mask units, `fprint-reset`, `fprintd-recover.service` + a polkit rule
  letting this user start only that unit); the lock screen starts the recovery if it still finds the sensor claimed.
  Manual fix: `systemctl start fprintd-recover.service` (no password) or `sudo fprint-reset`.
- Audio: laptop speakers (Ryzen HD Audio) + **Razer USB Sound Card** headset dongle (1532:0529). On 2026-11-10 21:54 the Razer
  dropped off USB and failed to re-init (-110 timeouts), one second after the ELAN fingerprint reader (usb 1-4) reset; Chrome
  showed "Audio renderer error". Fix: replug (worked on port 1-1), or `wpctl set-default <id>` to the speakers. Watch for a repeat.
  On 2026-11-15 the dongle was gone again (not even in the kernel log that boot), so I switched to the **3.5 mm jack**.
  Jack detection works (`amixer -c Generic_1 contents` → `Headphone Jack` on). Silence came from WirePlumber pinning
  the Speakers port and saving the Headphones port muted at ~0% (`~/.local/state/wireplumber/default-routes`).
  Fix: `pactl set-sink-port <sink> analog-output-headphones` + unmute; plug/unplug auto-switching works after that.
- **iNiR volume protection** (`audio.protection` in `inir/config.json`: maxAllowedIncrease 10, maxAllowed 100) rejects any single
  volume increase over 10%: a jump like 4% → 40% snaps back. Kept on purpose; raise volume in steps (`wpctl set-volume @DEFAULT_AUDIO_SINK@ 8%+`).
- Hyprland **0.57+ with the Lua config** (`hypr/hyprland.lua` → `hypr/config/*.lua`). Not the old `hyprland.conf` format.
- Meant to start via UWSM ("Hyprland (uwsm)" at SDDM). If the plain "Hyprland" session is picked, `~/.config/uwsm/env` is NOT read, so the key Qt vars (`QT_QPA_PLATFORMTHEME=qt6ct` etc.) are duplicated with `hl.env` in `hypr/config/environment.lua` (missing → pink/black missing-icon squares in Caelestia). When restarting Caelestia from a shell, pass `QT_QPA_PLATFORMTHEME=qt6ct` or icons break. Apps launched from binds use `launchPrefix = "uwsm app -- "`.
- Keyboard layout is **US** (system, Hyprland default, niri `layout "us"`). The "AZERTY fix" `digitCode()` in
  `hypr/config/binds.lua` is stock CachyOS code that binds number keys by keycode; it works on any layout.
- Shortcuts differ between sessions (e.g. lock is `Super+L` in Hyprland but `Super+Alt+L` in niri, where `Super+L` = focus right).
  Neither session has duplicate binds (checked 2026-11-10; niri `Mod` == `Super`).
- Layout: `scrolling` (set in `hypr/config/misc.lua`). Monitor scale is fixed to 1.
- Workspace keys: **Super+1..9/0 = workspace 1..10** (0 = Showcase), Super+Shift+N = move window there; Super+Alt+1/2/3 = focus
  monitor (`MONITOR1 = "eDP-1"` in variables.lua; 2/3 empty). External screens change per room (desk monitor, TV,
  projector), so none is named: a catch-all `hl.monitor({output = ""})` in monitors.lua = preferred mode, right of the laptop,
  scale auto. **Super+Shift+P** toggles extend ↔ mirror-the-laptop (state in `$XDG_RUNTIME_DIR/hypr-present-mode`: survives reloads, resets at logout; notification on each toggle).
  `PRIMARY_MONITOR = ""` so Discord/games/gaming workspace follow the focused screen. Super+V (cliphist) copies only when something was picked (Esc used to wipe the clipboard).
- Default apps live in `hypr/config/variables.lua` (kitty, dolphin, google-chrome-stable, gnome-calculator).

## Desktop stack
> **Branch `lucid` (2026-12-09): Hyprland now runs the Lucid shell (github.com/Sn3akyy1/lucid), not Caelestia.**
> Source: `~/.local/src/lucid` (tarball, no git; clone kept dropping), installed to `~/.config/quickshell` (iNiR's dir moved back to
> `quickshell/inir`). `hypr/hyprland.lua` now loads Lucid's `hypr/modules/*` (dwindle layout); the old `hypr/config/*` and the
> Caelestia notes below are no longer loaded (cleanup pending). Lucid Settings writes `hypr/lucid-*.lua` and `lucid/keybinds.json`
> (binds live there: added Super+Q close, Super+Shift+arrows move, Super+Return kitty). Super+Shift+D = "comms" special with
> Telegram/WhatsApp (Chrome app)/Discord (`hypr/lucid-specials.lua`). My additions in `modules/autostart.lua`: `chrome-theme.sh`
> (now reads `~/.cache/lucid/colours.json`) and `gtk-lucid.sh` (gtk.css → `@import colors.css`, iNiR rewrites it in niri).
> fish no longer paints colour sequences in Hyprland (kitty includes Lucid's `matugen-colors.conf`). A Lucid reinstall rewrites
> `modules/autostart.lua`/`env.lua`: re-check. SDDM fingerprint login (Lucid PAM block) leaves the keyring locked: type the password.
**Caelestia shell** (since 2026-12-08: bar, notifications, launcher, dashboard, sidebar, wallpaper + Material You colors; replaced waybar/mako/hyprpaper/fuzzel launcher).
Started by `caelestia shell -d` in `hypr/config/autostart.lua`; restart detached: `caelestia shell -k; QT_QPA_PLATFORMTHEME=qt6ct setsid -f caelestia shell -d` (`-r` ties it to the terminal: closing it kills the shell), log `caelestia shell -l`, IPC list `caelestia shell -s`.
Binds: Super+Space launcher, Super+A sidebar, Super+Shift+D dashboard, Super+Shift+Escape session menu, Super+I settings (Nexus). Wallpaper: `caelestia wallpaper -f <img>`.
Installed **only the shell** (`caelestia-shell` + `caelestia-cli`), never the Caelestia dotfiles installer (it would overwrite the Lua Hypr config).
The AUR `caelestia-shell` PKGBUILD was patched to depend on stable `quickshell` instead of `quickshell-git`, because iNiR needs stable quickshell.
On a Caelestia update, re-apply that patch (`paru -G caelestia-shell`, sed `quickshell-git`→`quickshell`, `paru -Bi .`) or paru will try to swap quickshell.
Polkit agent: `hyprpolkitagent` (started from autostart.lua only, NOT its systemd unit, because iNiR is the agent in niri).
  It is a hyprtoolkit app (not Qt): its fonts come from `hypr/hyprtoolkit.conf` (`font_family = Noto Sans, JetBrainsMono Nerd Font Mono`, so the Nerd Font password-eye glyph isn't borrowed from wide FantasqueSansM and cut off).
**mako is masked** (`systemctl --user mask mako`): D-Bus used to auto-start it at login before Caelestia, stealing org.freedesktop.Notifications so Caelestia never got notifications. `notify-send` is broken until the next full upgrade (libnotify symbol mismatch); test with `gdbus call ... Notify`.
**Text Extractor** (Super+Shift+T, `hypr/scripts/ocr.sh`): slurp → `grim -s 2` → tesseract (eng, +ind if `tesseract-data-ind` is installed;
`OCR_LANG=` overrides) → wl-copy, notification via gdbus.
**Screenshots** (Print = region, frozen first with `hyprpicker -r -z` so tooltips/video hold still, Super+Print = screen; `hypr/scripts/screenshot.py`): saved to `~/Pictures/Screenshots` + copied, then a
Caelestia notification with the thumbnail and Image (copy again) / Text (`ocr.sh --file`, same capture) / Edit (swappy); labels kept short because Caelestia's sidebar row scrolls longer ones off; listens 10 min.
**Drop-down terminal** (Super+` / grave): kitty `--class dropterm`, floated top half in `special:term` (rule in windowrules.lua);
first press launches it, later presses `toggle_special("term")`; the shell stays alive while hidden.
**Shortcut cheat sheet** (Super+/, `hypr/overview/CheatSheet.qml`, in the overview's qs instance): reads `hyprctl binds -j` on open and
lists every bind that has `description = "Group: Action"` (binds.lua), merged per description; gestures are hard-coded there (sync with inputs.lua).
New binds need a description to show up.
**Workspace overview** (`hypr/overview/shell.qml`, own Quickshell instance `qs -p ~/.config/hypr/overview -d` from autostart; hyprexpo was
dropped from hyprland-plugins in 2026-05): live thumbnails per workspace in Caelestia colours. Super+Tab = cycle workspaces (hold Super, tap Tab /
Shift+Tab or arrows, release Super to jump; last tile "+" = new workspace; pinned workspaces (`pins` in shell.qml, also persistent in Hyprland) always show with a label, e.g. 10 "Showcase"; focused monitor only; IPC `next`/`prev`). While open, Hyprland is
in the `overview` submap (binds.lua), so arrows/Super+arrows never reach windows; Esc always resets it. Super release = default-map bind on Super_L/R (`release`, `transparent`, `submap_universal`: release binds match the submap active at press time) → global `overview:release` (QML `onReleased`), 4-finger pinch in = browse (`toggle`). Input via HyprlandFocusGrab.
Off-screen scrolling columns aren't rendered by Hyprland, so tiles show the visible screen only. Restart: `kill` its qs PID (NOT `qs ... kill`: with the global shortcuts it crashes on teardown and Quickshell's crash handler
respawns it, leaving two instances that each get every shortcut), then the command above. Binds use `hl.dsp.global("overview:next")` (no process start).
**Touchpad gestures** (`hypr/config/inputs.lua`): 3f sideways = scroll columns, 3f up/down = workspace, 4f up/down = Caelestia dashboard/launcher,
4f right/left = fullscreen/float, 3f pinch = screen zoom, 4f pinch (fingers closing; Hyprland calls it `pinchout`) = overview. Drawer swipes need ~80 px and are ignored while locked.
Kept: cliphist (Super+V via fuzzel; `fuzzel/fuzzel.ini` is fully rewritten by Caelestia on every colour change, untracked, its `terminal=foot` is unused) · grim + slurp + swappy · wpctl / playerctl / brightnessctl · `hypr/scripts/battery-notify.sh` (low-battery alerts at 20/10/5%, suspend at 3%; test with `BAT_TEST=4 BAT_TEST_STATUS=Discharging hypr/scripts/battery-notify.sh --once`).
**One locker only: Caelestia's lock screen** (chosen 2026-12-08 for its look). Idle is handled by Caelestia too, in `general.idle` of
`caelestia/shell.json`: lock at 300 s, dpms off at 600 s, `lockBeforeSleep: true` (stock had a suspend-then-hibernate step; no hibernation here,
so it was dropped). Super+L = `caelestia shell lock lock`. **hypridle is not started with hypridle.conf** (it would lock a second time); hyprlock + hypridle.conf
stay as a fallback. A second hypridle runs `hypr/hypridle-unlock.conf` (autostart): no listeners, only `on_unlock_cmd` =
`hyprctl setcursor $(set-cursor.sh --get)`, because the cursor was sometimes invisible after unlocking. Fingerprint unlock works (`lock.enableFprint: true`) through `lock-fprint-helper.patch`: stock used `PamContext.abort()`, which
wedges fprintd (see the fingerprint note above), so the patch runs `inir-patches/fprint-verify.py` instead (SIGTERM to stop; exit 3 or
3 errors in a row → `fprintd-recover.service`). No try limit: the helper keeps scanning after a wrong finger, so `maxFprintTries` is unused. If fprintd is wedged anyway: `systemctl start fprintd-recover.service`.
Terminal colors: `fish/config.fish` (written by iNiR) cats Caelestia's `~/.local/state/caelestia/sequences.txt` when `$XDG_CURRENT_DESKTOP`
is Hyprland, else iNiR's `~/.local/state/quickshell/user/generated/terminal/sequences.txt`. `inir update` may reset config.fish; re-apply if kitty shows iNiR colors in Hyprland.
Starship: `starship.toml` uses `palette = "ii"`, whose `[palettes.ii]` block iNiR rewrites (niri). In Hyprland `config.fish` sets
`STARSHIP_CONFIG=~/.local/state/caelestia/theme/starship.toml`, generated by Caelestia from `caelestia/templates/starship.toml` on every
colour change. **The template holds a copy of the prompt layout**: after changing the layout in `starship.toml`, copy it into the template too.
Chrome colour: one shared policy file `/etc/opt/chrome/policies/managed/ii-theme.json` (`BrowserThemeColor`, dir is world-writable). In Hyprland
`hypr/scripts/chrome-theme.sh` (autostart) writes Caelestia's `surface` colour and re-applies when `caelestia/scheme.json` changes (5 s poll, no
inotify-tools). In niri, `niri/config.d/90-user-extra.kdl` runs iNiR's `scripts/colors/modules/40-chrome.sh` at login to put iNiR's colour back.
Login screen (SDDM): `caelestia-sddm-locklike-git` theme, `/etc/sddm.conf.d/caelestia.conf` (`Current=caelestia`; read after iNiR's
`99-inir-theme.conf` = `ii-pixel`, so it wins; delete caelestia.conf to go back). Wallpaper/colours are copied into the theme by root
`/usr/share/sddm/themes/caelestia/scripts/sync.sh`, run automatically by the `postHook`s in `caelestia/cli.json` (`sudo -n ... --posthook`),
allowed by `/etc/sudoers.d/caelestia-sddm-sync` (only that script with exactly `--posthook`). Manual: `sudo .../sync.sh`.
Colour + options template: `caelestia/templates/sddm-theme.conf` (edit THIS, not the root-owned theme.conf; `enableWelcomeMessage=false` = straight to the password box). Changes reach SDDM on the next colour change, or run `caelestia wallpaper -f "$(caelestia shell wallpaper get)"`. Preview without logging out: see the theme's INSTALLATION.md (`sddm-greeter-qt6 --test-mode`).
**Caelestia shell patches** (`caelestia/shell-patches/apply.py`, installed as `/usr/local/bin/caelestia-shell-patches`; idempotent,
prints OK/already/FAILED): `Weather.qml` also fetches US AQI (Open-Meteo air quality) → `Weather.aqi/aqiLabel`; lock screen weather card
(`modules/lock/weather/BriefInfo.qml`) shows "AQI n • label" and "Feels like" uses the real feels-like (upstream showed the plain temp).
Clock colon: lock screen `20:03` (`modules/lock/center/Clock.qml`); bar = two small dots between the stacked hour/minute (a full ":" row
wasted bar height). Preview a shell patch without installing: copy /etc/xdg/quickshell/caelestia to a temp dir, run apply.py on it,
`caelestia shell -k`, `qs -p <copy> -d` (with QT_QPA_PLATFORMTHEME=qt6ct), screenshot, kill, `caelestia shell -d`.
Re-applied automatically after every caelestia-shell install/upgrade by `/etc/pacman.d/hooks/caelestia-shell-patches.hook`.
If the hook prints FAILED, upstream changed the anchor code: fix the anchors in apply.py and run `caelestia/shell-patches/install.sh`.
Login screen extras (`caelestia/sddm-extras/`, installed by its `install.sh` as root; no sudoers): top-left card = weather laid out like the lock screen card
(condition / temp + icon / feels like / AQI / high-low) instead of "Good afternoon"; login clock gets a ":" (`components/MainClock.qml`, patched by the same script) (`/usr/local/bin/sddm-weather`, `sddm-weather.timer`: boot+20 s, then every 30 min; ip-api.com location like
Caelestia, Open-Meteo weather/air quality; keeps the last good `config/welcome.json` when offline, card shows "as of HH:MM"); our
`WelcomeText.qml` replaces the theme's and is re-installed by the weather script if a theme update restores the original.
Top-right card = fastfetch (kernel/CPU/GPU/RAM/disk/pkgs/last `-Syu`) instead of a random quote (`sddm-fastfetch.service` at boot writes
`config/quotes.json`; OS/host left out, the theme's caelestiafetch card shows them; serial number never shown). Quote box is Qt StyledText
(no tables/CSS) and forced italic. Edit the files here, then re-run `install.sh`. Preview: copy the theme to a temp dir and run
`QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=xcb sddm-greeter-qt6 --test-mode --theme <dir>`.
Window borders/shadow follow Caelestia's colours: template `caelestia/templates/hypr-colors.lua` → `~/.local/state/caelestia/theme/hypr-colors.lua`,
loaded by `hypr/config/colors.lua` (falls back to Cachy colours if missing); `caelestia/cli.json` postHooks run `hyprctl reload` after each colour change.
Animations (`hypr/config/animations.lua`) use Material 3 curves like Caelestia; layers only fade (Caelestia animates its own panels).
**Login showcase** (Hyprland): `hypr/scripts/rice-showcase.sh` (autostart) opens fastfetch / btop / AI usage / cmatrix on **workspace 10**,
which uses a custom Lua `grid` layout (`hl.layout.register` in `hypr/config/misc.lua`; workspace rule needs the name `lua:grid`); other workspaces scroll.
btop there runs with a temp copy of btop.conf using Caelestia's `caelestia.theme` (btop.conf itself stays on iNiR's ii-auto for niri).
AI usage panel `hypr/scripts/ai-usage.py` (needs `python-rich`: run `sudo pacman -D --asexplicit python-rich && pkglist/update.sh` so a restore keeps it; btop-styled, reads the btop theme; Antigravity in Google blues): data from
pinned tokscale 4.25.0 in `~/.local/share/tokscale` (`npm i --prefix ~/.local/share/tokscale --save-exact tokscale@<ver>`, only after reviewing a release) JSON (`usage` = real Claude/Antigravity plan limits via their local logins; never run `tokscale login/submit`).
**App colours (Qt/KDE/GTK)** follow Caelestia in Hyprland: `hypr/scripts/app-theme.sh` converts Caelestia's scheme.json into iNiR's colors.json
(temp `XDG_STATE_HOME`) and runs iNiR's own writer `quickshell/inir/scripts/colors/apply-gtk-theme.sh` (kdeglobals, `color-schemes/Darkly.colors`,
`iNiR-qtct.conf` for qt6ct, GTK css). Runs at Hyprland start and (backgrounded) in Caelestia's theme postHook, under iNiR's real lock; Caelestia's own GTK writer is off (`theme.enableGtk: false` in `caelestia/cli.json`) so `gtk.css` has one writer; niri's `90-user-extra.kdl` runs iNiR's writer at login
to put iNiR's colours back. Dolphin needs `[UiSettings] ColorScheme=Darkly` in `dolphinrc` (untracked; it was `BreezeDark`, which ignores both shells;
empty falls back to a light scheme). Qt apps pick up new colours on restart.
Folder icons: `hypr/scripts/folder-colors.py` (run at the end of app-theme.sh) recolours Papirus' blue folder/user icons to Caelestia's
`primary` into `~/.local/share/icons/{Papirus,Papirus-Dark}` (user dir is merged before /usr/share/icons, so the theme name stays
Papirus-Dark; no root). Dirs carry a `.caelestia-folders` stamp; `--remove` = stock blue. Shared with niri (last Caelestia accent).
Dolphin needs a restart to show a new colour (the script drops `~/.cache/icon-cache.kcache`).
Cursor: `capitaine-cursors` (dark) 24 everywhere (was -light until 2026-12-09). **Change it only with `hypr/scripts/set-cursor.sh <theme> [size]`** (or Caelestia
settings → Wallpaper & style → Cursor, `nexus-cursor.patch`): it rewrites uwsm/env, environment.d/cursor.conf, GTK 3/4 settings.ini,
~/.icons/default + ~/.local/share/icons/default and niri's 10-input-and-cursor.kdl (iNiR may reset it on update), then applies it live;
hypridle-unlock.conf reads it with `--get` at unlock (hypridle never reloads its config).
Caelestia settings: `~/.config/caelestia/shell.json` (weather/sensor units set to Celsius; "Auto" follows the en_US locale = °F). GUI: `caelestia shell nexus open`.
**Font clash (fixed 2026-12-08):** iNiR's stripped Google Sans Flex (`~/.local/share/fonts/inir/google-sans-flex/`, no width axis) made Caelestia's
bar clock show the hour as `; :`. Its symlink was moved to `~/inir-backup/GoogleSansFlex.ttf.symlink-disabled` and Caelestia's full variable font
copied to `~/.local/share/fonts/google-sans-flex/` (used by both shells). If `inir update` re-creates the symlink and the clock breaks again, remove it and `fc-cache -f`.
To go back to waybar: `git revert` the "switch to Caelestia shell" commit (later Caelestia-based changes will conflict; waybar/mako configs are still in the repo).

**Noctalia was removed** (2026-12-08: packages `noctalia` + `cachyos-hypr-noctalia` uninstalled, `noctalia/` config deleted; it's in git history). The packages it had pulled in (uwsm, gnome-calculator, gnome-text-editor, qview, nwg-look, swash, xorg-xhost, cachyos-alacritty-config) were marked explicit and kept.

## niri + iNiR session
- iNiR (Quickshell shell, github.com/snowarch/iNiR) installed from `~/.local/src/inir` via `./setup install`. Update with `inir update`; diagnose with `inir doctor` / `inir logs`.
- niri config: `niri/config.kdl` + `niri/config.d/*.kdl` (written by iNiR). Validate with `niri validate`.
  **Put my own niri changes only in `niri/config.d/90-user-extra.kdl`**: iNiR updates never overwrite it, and it loads last (scalar settings like `gaps` win there). Custom so far: `Mod+M` = maximize window to edges; `Print` = iNiR region toolbar (same as `Mod+Shift+S`, overrides niri's own screenshot UI); `gaps 12` (iNiR default 25). Only **one `binds {}` block per file** (niri errors on a second one); a key bound again here overrides 70-binds.
- niri tiles keep 25px gaps; apps that open themselves maximized (e.g. the Claude desktop app) fill to the edges instead. That's expected, not a bug.
- Shell settings: `~/.config/inir/config.json`. Hand edits reload live (back it up first). Look looks: `inir panel-family set ii|waffle|iris` (I use `ii` = Material, bar style M3).
  M3 bar module IDs and presets are in `~/.local/share/inir/plugins/ii/settings/BarConfig.qml`. Current right side:
  weather · clock · batteryIndicator · systemIcons (resources gauges removed 2026-11-16). Dock: hover-to-reveal.
  `networkSpeed` widget is buggy in M3 (light text on light pill, download line clipped) so it was removed.
- Shell config: `quickshell/inir/`.
- **`inir update` reverts every local patch below** (it happened 2026-11-16 16:00; it only backs up `services/*` to
  `~/.local/state/quickshell/user-mods/<date>/`, not plugin files). After an update run **`python3 ~/.config/inir-patches/apply.py`**,
  then `inir restart`. The script is idempotent and reports FAILED if upstream changed the code a patch anchors on.
  When adding a new iNiR patch, add it to that script too.
- **Local patch** in `quickshell/inir/services/Battery.qml`: added `health` and `chargeCycles` properties (M3 battery popup showed Health = NaN and "N/A" cycles
  because iNiR never defined it; real health is ~93%). `inir update` may overwrite it: it saves changed files, see `inir my-changes`.
  After an update, check the popup again and re-apply if NaN is back. It runs as `inir.service`, linked only under `niri.service`/`umbriel.service`, so it never starts in Hyprland.
- **Local bar/sidebar patches** (2026-11-16, under `~/.local/share/inir/plugins/ii/`; originals in `~/inir-backup/*.orig`).
  QML plugin edits need `inir restart` (no hot reload); `inir update` may revert them.
  - `barM3/BatteryIndicator.qml`: pill 52x24 (same as the clock's time pill), bold `smallie`, solid dark number instead of the
    cut-out text; fill = theme ink, muted amber `#d79921` at ≤30%, theme error red at ≤ `battery.low` (20%).
  - `barM3/ClockWidget.qml`: time text `verticalCenterOffset: 1` (sat 1px high). Date size 13 via `m3.clock.datePixelSize`.
  - `sidebarRight/quickToggles/androidStyle/AndroidBluetoothToggle.qml`: always a Bluetooth glyph (stock showed the connected
    device's icon, a keyboard for the REXUS KL100). Clicks are stock (left = power, right = device list); turning on also
    calls `connect()` on paired+trusted devices after 1.5 s. Without that, the REXUS KL100 keyboard and Rexus Clif mouse (BLE)
    stayed disconnected after power-on, and opening the device list (which starts a scan) made `bluetoothctl connect` fail
    with `InProgress` / `le-connection-abort-by-local`. Manual fix: `bluetoothctl scan off`, then `bluetoothctl connect <mac>`.
- **Weather location**: no real GPS (no WWAN modem). Location comes from geoclue's WiFi source via **beaconDB** (geoclue's built-in
  default URL, ~70 m accuracy here); it sends nearby WiFi networks to beaconDB. **Local patch** in `quickshell/inir/services/Weather.qml`
  (`gpsLocator`): iNiR called `where-am-i`, which isn't on PATH on Arch (`/usr/lib/geoclue-2.0/demos/where-am-i`), and took the
  first answer (coarse GeoIP); now uses the full path, `-t 30` (15 s was too short on slow guest Wi-Fi), and the last lat/lon pair.
  Same file: the place name is the kecamatan (Nominatim `zoom=14`, `suburb` → `city_district` → city…) instead of "City, State",
  which overflowed the weather card as "Special Capital Region of Jakarta". Without it, weather fell back to
  ip-api.com and showed Bekasi. Original in `~/inir-backup/Weather.qml.orig`. Location is looked up at shell start / force refresh;
  weather itself refreshes every 60 min (`weather.fetchInterval`, was 10). Open-Meteo often times out on this slow link; iNiR retries.
  Weather popup (`barM3/WeatherPopup.qml`): the Pressure card is swapped for **US AQI** ("178 · Unhealthy"); `Weather.qml`
  also keeps `airQuality.usAqi` (stock keeps only EAQI, which reads "Extremely poor" for anything over 100 in Jakarta).
  Material Symbols has no `aq` glyph (renders as text); the card uses `masks`.
  Left sidebar weather card (`sidebarLeft/widgets/ContextCard.qml`) also shows the US AQI as a 4th stat after feels-like
  (`masks` icon, category in the tooltip; hidden until AQI loads). Original in `~/inir-backup/ContextCard.qml.orig`.
- iNiR provides its own bar, notifications, wallpaper and launcher; Caelestia does the same in Hyprland. Never start Caelestia in niri or iNiR in Hyprland.
- Pre-install backups of replaced configs: `~/inir-backup/.config/` (GTK, KDE, Dolphin, Kvantum, kitty, fish).
- **iNiR's wallpaper theming (matugen) writes into shared configs** used by Hyprland too: `kitty/kitty.conf` (iNiR's version kept on purpose) + `kitty/current-theme.conf`, `alacritty/colors.toml`, `fuzzel/fuzzel_theme.ini`, GTK/KDE colors (in Hyprland, `hypr/scripts/app-theme.sh` writes Caelestia's GTK/KDE colors over them). After a theme change, check that `alacritty/alacritty.toml` still has a single `import = [...]` line (iNiR once added a duplicate, which breaks the TOML).
- KDE Plasma was pulled in as a dependency; its session shows at login but isn't used.

## Hyprland Lua gotchas
- **`hyprctl dispatch` takes Lua**, not the old syntax. `hyprctl dispatch dpms off` fails; use
  `hyprctl dispatch 'hl.dsp.dpms({action = "off"})'`. The same applies in hypridle.conf (fallback) and scripts.
- API reference / type stubs: `/usr/share/hypr/stubs/hl.meta.lua`. Stock example configs: `/usr/share/hypr/`.
  Check these before guessing a dispatcher or option name.
- Binds: `hl.bind(keys, hl.dsp.<dispatcher>(...), { locked = ..., repeating = ... })`.
- Layer rules match on namespace (`hyprctl layers`): Caelestia draws everything on `caelestia-drawers` (+ `caelestia-background`, `caelestia-border-exclusion`), fuzzel=`launcher`.
  Caelestia sets its own blur rule on `caelestia-drawers` (when `appearance.transparency` is on); don't add one in `windowrules.lua`.

## Debugging checklist
- Config errors: `hyprctl configerrors` (empty = OK). Reload: `hyprctl reload`.
- Hyprland log: `$XDG_RUNTIME_DIR/hypr/<instance>/hyprland.log` (newest dir).
- User services / session: `journalctl --user -b`, `uwsm` logs. System: `journalctl -b -p warning`, `dmesg`.
- What's running: `pgrep -a <name>`, `hyprctl clients`, `hyprctl layers`, `hyprctl monitors`.
- After editing a daemon's config, restart that daemon: `hyprctl reload` doesn't. Caelestia reloads `caelestia/shell.json` live; its QML patches need the restart command above.
- Prefer testing a command harmlessly before writing it into a config. Don't run things that would lock the screen, turn it off, or kill the session without asking.

## Git
- `.gitignore` is a **whitelist**: only `hypr/`, `kitty/`, `alacritty/`, `caelestia/`, `uwsm/`, `waybar/`, `mako/`, `fuzzel/`, `pkglist/`, `inir-patches/`, `CLAUDE.md` are tracked.
  `pkglist/` holds explicitly installed packages (`native.txt`, `foreign.txt` = AUR + local); refresh with `pkglist/update.sh` after installing/removing things.
  iNiR-generated colour files (`alacritty/colors.toml`, `fuzzel/fuzzel_theme.ini`, `kitty/theme.conf`, `kitty/current-theme.conf`) are ignored on purpose.
  Any other new config dir must be added to `.gitignore` with `!/<dir>/` to be tracked. `quickshell/` is not tracked and of `niri/` only `config.d/90-user-extra.kdl` is (iNiR manages the rest).
- Commit style: `<app>: <what changed>` (e.g. `hypr: switch to scrolling layout`). Small, one topic per commit.
- Commit only when I ask. **Backed up to a public GitHub repo** (`origin` = github.com/dGarmana/dotfiles, branch `main`, since 2026-12-08):
  push after committing. **Public since 2026-12-09**: scan new files for secrets/personal data before every push.
- Also tracked (2026-12-08): `fish/` (config.fish, conf.d; not `fish_variables`), `starship.toml` (its `[palettes.ii]` block is
  rewritten by iNiR on re-theme, so expect colour-only diffs there), `niri/config.d/90-user-extra.kdl` only, `environment.d/`,
  `autostart/nm-applet.desktop` only. Wallpapers (`~/Pictures/Wallpapers`) are not in git.
  Root-side installs are reproducible from this repo: `caelestia/shell-patches/install.sh`, `caelestia/sddm-extras/install.sh`
  (the SDDM sudoers rule + theme come from the steps in the "Login screen (SDDM)" note).
  **New machine: `bootstrap.sh`** (repo root) runs all of this in order and prints the manual checklist; `--dry-run` to preview.

## Caelestia shell customisations (2026-12-08)
The shell runs from the system install `/etc/xdg/quickshell/caelestia` (no user copy in `~/.config/quickshell/caelestia`: a copy there
would override /etc/xdg and stop receiving updates and patches). All edits live in `caelestia/shell-patches/`:
`apply.py` (anchor patches: AQI, clocks) + `diffs/*.patch` (unified diffs, one per feature). `install.sh` installs them to
`/usr/local/bin/caelestia-shell-patches` + `/usr/local/share/caelestia-shell-patches/diffs`, and a pacman hook re-applies them after every
caelestia-shell update. A FAILED patch means upstream changed that file; the shell still runs, just without that feature.
To change a feature: rebuild the stock tree (copy /etc/xdg, `patch -R` the diffs in reverse order), edit a scratch copy, and regenerate
the diff from stock (`diff -u --label a/<rel> --label b/<rel>`; new files use `--label /dev/null`). Preview with the repo's `apply.py <copy>`
(it prefers its sibling `diffs/`). To install a CHANGED diff, first reinstall caelestia-shell and delete `scripts/audioinfo.py` (stock files),
then run `install.sh`: apply.py only knows "this exact diff applied" or "stock", so an older applied version just reports FAILED and keeps running.
Diffs apply with no fuzz (-F0). After a caelestia-shell upgrade, check `caelestia shell -l` too: a diff can apply cleanly yet break QML
if upstream renamed something it uses.
Features in the diffs:
- **Music panel** (Super+Shift+D → Media): audio-format chips (rate, float→int, channels, "✓ Native rate"/"⚠ resampled", latency),
  from `scripts/audioinfo.py` (pw-dump + ffprobe for local files). Browsers don't expose bitrate over MPRIS.
- **Battery popup**: health + cycles, wattage, "80% charge limit" switch, top 3 apps by live CPU.
- **Dashboard battery tank**: health and cycles on separate lines, wattage.
- **Volume popup**: per-app sliders. **Volume OSD** (right edge): "⋯" expands Android-style per-app sliders.
- **Unread badge** (`unread-badge.patch`): bulges down from the top frame at the top-right corner (own blob `badgeBg` in ContentWindow),
  bell + count. Notification popups stack under it (notifications Wrapper `extraTop`), so it's never hidden by them. A popup that times out
  shrinks up into it and the count pops when it lands; dismissed popups keep the normal slide-away. Covers part of the top-right window's
  close button (fine: windows are closed with Super+Q). Read model: unread from arrival until the sidebar has been open 1 s (so a hover flicker from the cursor warp on Super+Left/Right does not wipe it); counts once its popup
  is gone; resident/transient never count; restored ones after a restart are read. 9+ cap, red if critical, focused monitor only, hidden
  while the sidebar is open or the screen is shared; muted bell always shown during DND.
- **Auto DND**: notification popups hidden while screen sharing (Hyprland `screencast` event). Fullscreen DND is Caelestia's own setting.
- **Cursor picker** (`nexus-cursor.patch`): Wallpaper & style page gets Cursor theme + size rows, calling `hypr/scripts/set-cursor.sh`.
- **Active window unread suffix** (`active-window-unread-suffix.patch`): bar active window in compact mode drops trailing ` – (N)` unread counts (e.g. Telegram) before picking the last segment.
Helpers outside the shell: `battery-limit/` (`install.sh` once with sudo → `/usr/local/bin/battery-limit` + sudoers rule; `health.sh`
caches the true health in `~/.cache/battery-health`, because with the 80% limit on HP reports energy_full as the capped value; `top-apps.sh`).
`pipewire/pipewire.conf.d/10-sample-rates.conf` allows 44.1–192 kHz so PipeWire follows the source rate.

## Agent skills

### Issue tracker

Issues live in GitHub Issues on dGarmana/dotfiles (via `gh`). See `docs/agents/issue-tracker.md`.

### Triage labels

Default labels: needs-triage, needs-info, ready-for-agent, ready-for-human, wontfix. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: one `GLOSSARY.md` + `docs/adr/` at the repo root. See `docs/agents/domain.md`.
