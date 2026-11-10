# ~/.config — dotfiles, ricing & laptop troubleshooting

This repo is my `~/.config`. I use it for three things:
1. **Ricing**: tweaking how the desktop looks and feels.
2. **Fixing bugs** in my configs.
3. **Investigating weird laptop behaviour** (hardware, power, display, audio, etc.), even if it isn't caused by a config file here.

## System
- HP EliteBook 845 G10 (Ryzen 5 PRO 7545U, Radeon 740M), 1920x1200. Battery: no hibernation (zram swap only).
- CachyOS (Arch-based), kernel `linux-cachyos-deckify`. Packages: `pacman` / `paru`.
- **Two sessions** at the SDDM login screen: **Hyprland** (hand-built rice below) and **niri + iNiR** (see that section). Check `$XDG_CURRENT_DESKTOP` to know which one is running before using `hyprctl` or `niri msg`.
- Login shell is **fish**; zsh is also configured (`~/.zshrc`, p10k wizard disabled).
- Hyprland **0.57+ with the Lua config** (`hypr/hyprland.lua` → `hypr/config/*.lua`). Not the old `hyprland.conf` format.
- Started via UWSM. Apps launched from binds use `launchPrefix = "uwsm app -- "`.
- AZERTY keyboard (number-row workaround in `hypr/config/binds.lua`).
- Layout: `scrolling` (set in `hypr/config/misc.lua`). Monitor scale is fixed to 1.
- Default apps live in `hypr/config/variables.lua` (kitty, dolphin, google-chrome-stable, gnome-calculator).

## Desktop stack
waybar (bar) · mako (notifications) · fuzzel (launcher, clipboard picker) · hyprpaper (wallpaper) · hypridle + hyprlock (idle/lock) · cliphist · nm-applet · grim + slurp + swappy (screenshots) · wpctl / playerctl / brightnessctl (hardware keys) · `hypr/scripts/battery-notify.sh` (low-battery alerts at 20/10/5%, suspend at 3%; test with `BAT_TEST=4 BAT_TEST_STATUS=Discharging hypr/scripts/battery-notify.sh --once`).

**Noctalia was removed** (replaced by the stack above). It's still installed and `noctalia/` is still tracked, but don't add `noctalia msg` calls back.

## niri + iNiR session
- iNiR (Quickshell shell, github.com/snowarch/iNiR) installed from `~/.local/src/inir` via `./setup install`. Update with `inir update`; diagnose with `inir doctor` / `inir logs`.
- niri config: `niri/config.kdl` + `niri/config.d/*.kdl` (written by iNiR). Validate with `niri validate`.
- Shell config: `quickshell/inir/`. It runs as `inir.service`, linked only under `niri.service`/`umbriel.service`, so it never starts in Hyprland.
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
- `.gitignore` is a **whitelist**: only `hypr/`, `kitty/`, `alacritty/`, `noctalia/`, `uwsm/`, `waybar/`, `mako/`, `fuzzel/`, `CLAUDE.md` are tracked.
  Any other new config dir must be added to `.gitignore` with `!/<dir>/` to be tracked. `niri/` and `quickshell/` are not tracked (iNiR manages them).
- Commit style: `<app>: <what changed>` (e.g. `hypr: switch to scrolling layout`). Small, one topic per commit.
- Commit only when I ask.
