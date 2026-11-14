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
- Started via UWSM. Apps launched from binds use `launchPrefix = "uwsm app -- "`.
- Keyboard layout is **US** (system, Hyprland default, niri `layout "us"`). The "AZERTY fix" `digitCode()` in
  `hypr/config/binds.lua` is stock CachyOS code that binds number keys by keycode; it works on any layout.
- Shortcuts differ between sessions (e.g. lock is `Super+L` in Hyprland but `Super+Alt+L` in niri, where `Super+L` = focus right).
  Neither session has duplicate binds (checked 2026-11-10; niri `Mod` == `Super`).
- Layout: `scrolling` (set in `hypr/config/misc.lua`). Monitor scale is fixed to 1.
- Default apps live in `hypr/config/variables.lua` (kitty, dolphin, google-chrome-stable, gnome-calculator).

## Desktop stack
waybar (bar) · mako (notifications) · fuzzel (launcher, clipboard picker) · hyprpaper (wallpaper) · hypridle + hyprlock (idle/lock) · cliphist · nm-applet · grim + slurp + swappy (screenshots) · wpctl / playerctl / brightnessctl (hardware keys) · `hypr/scripts/battery-notify.sh` (low-battery alerts at 20/10/5%, suspend at 3%; test with `BAT_TEST=4 BAT_TEST_STATUS=Discharging hypr/scripts/battery-notify.sh --once`).

**Noctalia was removed** (replaced by the stack above). It's still installed and `noctalia/` is still tracked, but don't add `noctalia msg` calls back.

## niri + iNiR session
- iNiR (Quickshell shell, github.com/snowarch/iNiR) installed from `~/.local/src/inir` via `./setup install`. Update with `inir update`; diagnose with `inir doctor` / `inir logs`.
- niri config: `niri/config.kdl` + `niri/config.d/*.kdl` (written by iNiR). Validate with `niri validate`.
  **Put my own niri changes only in `niri/config.d/90-user-extra.kdl`**: iNiR updates never overwrite it, and it loads last (scalar settings like `gaps` win there). Custom so far: `Mod+M` = maximize window to edges; `gaps 12` (iNiR default 25).
- niri tiles keep 25px gaps; apps that open themselves maximized (e.g. the Claude desktop app) fill to the edges instead. That's expected, not a bug.
- Shell settings: `~/.config/inir/config.json`. Hand edits reload live (back it up first). Look looks: `inir panel-family set ii|waffle|iris` (I use `ii` = Material, bar style M3).
  M3 bar module IDs and presets are in `~/.local/share/inir/plugins/ii/settings/BarConfig.qml`. Current right side:
  resources (RAM/CPU/temp gauges, values on hover) · weather · clock · batteryIndicator · systemIcons. Dock: hover-to-reveal.
  `networkSpeed` widget is buggy in M3 (light text on light pill, download line clipped) so it was removed.
- Shell config: `quickshell/inir/`.
- **Local patch** in `quickshell/inir/services/Battery.qml`: added `health` and `chargeCycles` properties (M3 battery popup showed Health = NaN and "N/A" cycles
  because iNiR never defined it; real health is ~93%). `inir update` may overwrite it: it saves changed files, see `inir my-changes`.
  After an update, check the popup again and re-apply if NaN is back. It runs as `inir.service`, linked only under `niri.service`/`umbriel.service`, so it never starts in Hyprland.
- iNiR provides its own bar, notifications, wallpaper and launcher. waybar/mako/hyprpaper are Hyprland-only; don't start them in niri.
- Pre-install backups of replaced configs: `~/inir-backup/.config/` (GTK, KDE, Dolphin, Kvantum, kitty, fish).
- **iNiR's wallpaper theming (matugen) writes into shared configs** used by Hyprland too: `kitty/kitty.conf` (iNiR's version kept on purpose) + `kitty/current-theme.conf`, `alacritty/colors.toml`, `fuzzel/fuzzel_theme.ini`, GTK/KDE colors. After a theme change, check that `alacritty/alacritty.toml` still has a single `import = [...]` line (iNiR once added a duplicate, which breaks the TOML).
- KDE Plasma was pulled in as a dependency; its session shows at login but isn't used.

## Hyprland Lua gotchas
- **`hyprctl dispatch` takes Lua**, not the old syntax. `hyprctl dispatch dpms off` fails; use
  `hyprctl dispatch 'hl.dsp.dpms({action = "off"})'`. The same applies in hypridle, waybar, and scripts.
- API reference / type stubs: `/usr/share/hypr/stubs/hl.meta.lua`. Stock example configs: `/usr/share/hypr/`.
  Check these before guessing a dispatcher or option name.
- Binds: `hl.bind(keys, hl.dsp.<dispatcher>(...), { locked = ..., repeating = ... })`.
- Layer rules match on namespace (`hyprctl layers`): waybar=`waybar`, fuzzel=`launcher`, mako=`notifications`.

## Debugging checklist
- Config errors: `hyprctl configerrors` (empty = OK). Reload: `hyprctl reload`.
- Hyprland log: `$XDG_RUNTIME_DIR/hypr/<instance>/hyprland.log` (newest dir).
- User services / session: `journalctl --user -b`, `uwsm` logs. System: `journalctl -b -p warning`, `dmesg`.
- What's running: `pgrep -a <name>`, `hyprctl clients`, `hyprctl layers`, `hyprctl monitors`.
- After editing a daemon's config (hypridle, mako, waybar, hyprpaper), restart that daemon. `hyprctl reload` doesn't restart them.
- Prefer testing a command harmlessly before writing it into a config. Don't run things that would lock the screen, turn it off, or kill the session without asking.

## Git
- `.gitignore` is a **whitelist**: only `hypr/`, `kitty/`, `alacritty/`, `noctalia/`, `uwsm/`, `waybar/`, `mako/`, `fuzzel/`, `pkglist/`, `CLAUDE.md` are tracked.
  `pkglist/` holds explicitly installed packages (`native.txt`, `foreign.txt` = AUR + local); refresh with `pkglist/update.sh` after installing/removing things.
  iNiR-generated colour files (`alacritty/colors.toml`, `fuzzel/fuzzel_theme.ini`, `kitty/theme.conf`, `kitty/current-theme.conf`) are ignored on purpose.
  Any other new config dir must be added to `.gitignore` with `!/<dir>/` to be tracked. `niri/` and `quickshell/` are not tracked (iNiR manages them).
- Commit style: `<app>: <what changed>` (e.g. `hypr: switch to scrolling layout`). Small, one topic per commit.
- Commit only when I ask.
