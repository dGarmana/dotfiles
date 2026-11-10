# ~/.config — dotfiles, ricing & laptop troubleshooting

This repo is my `~/.config`. I use it for three things:
1. **Ricing**: tweaking how the desktop looks and feels.
2. **Fixing bugs** in my configs.
3. **Investigating weird laptop behaviour** (hardware, power, display, audio, etc.), even if it isn't caused by a config file here.

## System
- CachyOS (Arch-based), kernel `linux-cachyos-deckify`. Packages: `pacman` / `paru`.
- Hyprland **0.57+ with the Lua config** (`hypr/hyprland.lua` → `hypr/config/*.lua`). Not the old `hyprland.conf` format.
- Started via UWSM. Apps launched from binds use `launchPrefix = "uwsm app -- "`.
- AZERTY keyboard (number-row workaround in `hypr/config/binds.lua`).
- Layout: `scrolling` (set in `hypr/config/misc.lua`). Monitor scale is fixed to 1.
- Default apps live in `hypr/config/variables.lua` (kitty, dolphin, google-chrome-stable, gnome-calculator).

## Desktop stack
waybar (bar) · mako (notifications) · fuzzel (launcher, clipboard picker) · hyprpaper (wallpaper) · hypridle + hyprlock (idle/lock) · cliphist · nm-applet · grim + slurp + swappy (screenshots) · wpctl / playerctl / brightnessctl (hardware keys).

**Noctalia was removed** (replaced by the stack above). It's still installed and `noctalia/` is still tracked, but don't add `noctalia msg` calls back.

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
  Any other new config dir must be added to `.gitignore` with `!/<dir>/` to be tracked.
- Commit style: `<app>: <what changed>` (e.g. `hypr: switch to scrolling layout`). Small, one topic per commit.
- Commit only when I ask.
