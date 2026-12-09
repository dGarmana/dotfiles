# dotfiles

My `~/.config` on CachyOS (Arch-based), on an HP EliteBook 845 G10 laptop at 1920x1200. Two desktop sessions share these files:

- **Hyprland + Caelestia shell**: a hand-built setup using Hyprland's Lua config (Hyprland 0.57+).
- **niri + [iNiR](https://github.com/snowarch/iNiR)**: a ready-made Quickshell desktop, with a few local patches.

Colours follow the wallpaper everywhere: Caelestia's Material You scheme is pushed to Hyprland borders, the terminals,
the Starship prompt, btop, Qt/KDE/GTK apps, Chrome and the SDDM login screen.

![Desktop: Caelestia bar and wallpaper](docs/screenshots/desktop.webp)

| Login showcase (workspace 10) | Caelestia dashboard |
|---|---|
| ![fastfetch, btop, AI usage panel and cmatrix in a 2x2 grid](docs/screenshots/showcase.webp) | ![Dashboard with weather, calendar, resources and media](docs/screenshots/dashboard.webp) |

## Hyprland highlights

| | |
|---|---|
| **Shell** | [Caelestia](https://github.com/caelestia-dots/shell): bar, launcher, notifications, dashboard, lock screen and idle handling. Installed as the shell only, never through its dotfiles installer. Local patches are in `caelestia/shell-patches/` (see below). |
| **Workspace overview** | `hypr/overview/shell.qml`, a standalone Quickshell instance with live thumbnails. Super+Tab cycles workspaces: hold Super, tap Tab or use the arrows, release Super to jump. A 4-finger pinch opens it for browsing. The last tile is "+" (new workspace). Workspace 10 is pinned as "Showcase". |
| **Screenshots** | Print = region, Super+Print = whole screen. The notification shows a thumbnail with **Image** / **Text** (OCR) / **Edit** (swappy) buttons. |
| **Text Extractor** | Super+Shift+T: select an area, and the text it contains (read with tesseract) goes to the clipboard. |
| **Gestures** | 3 fingers: scroll columns / switch workspace / zoom. 4 fingers: dashboard, launcher, fullscreen, float, overview. |
| **Login showcase** | Opens fastfetch, btop, an AI-usage panel (`hypr/scripts/ai-usage.py`) and cmatrix in a 2×2 grid on workspace 10. The grid is a custom layout written in Lua. |
| **Layout** | Scrolling columns, Material 3 animation curves, window borders in Caelestia's colours. |

## Layout

```
hypr/            hyprland.lua → config/*.lua, scripts/, overview/ (Quickshell)
caelestia/       shell + CLI settings, colour templates, shell-patches/, sddm-extras/
inir-patches/    patches re-applied to iNiR after `inir update` (apply.py)
niri/            only config.d/90-user-extra.kdl (iNiR writes the rest)
kitty/ alacritty/ fish/ starship.toml   terminal + prompt
waybar/ mako/ fuzzel/   older Hyprland setup (kept for a revert), fuzzel for the clipboard picker
pkglist/         explicitly installed packages (native.txt, foreign.txt; refresh with update.sh)
CLAUDE.md        detailed notes, fixes and gotchas for every part of the setup
```

`.gitignore` is a whitelist: only the directories listed there are tracked.

## Patches that survive updates

- **Caelestia**: `caelestia/shell-patches/install.sh` installs `apply.py` together with a set of unified diffs, plus a
  pacman hook that re-applies them after every `caelestia-shell` upgrade. They add things like AQI on the lock screen,
  per-app volume sliders, the battery popup's health/cycles/charge limit, an unread-notification badge, and
  audio-format chips in the media panel.
- **iNiR**: `python3 inir-patches/apply.py` after `inir update`.
- **SDDM**: `caelestia/sddm-extras/install.sh` (run as root) adds a weather/AQI card and a fastfetch card to the login screen.

## Reinstalling

```sh
git clone https://github.com/dGarmana/dotfiles ~/.config     # into an empty ~/.config
paru -S --needed - < ~/.config/pkglist/native.txt
paru -S --needed - < ~/.config/pkglist/foreign.txt
```

Then run the `install.sh` scripts above as needed. Pick **Hyprland (uwsm)** at the login screen.
Machine-specific details (hardware fixes, root-side installs, why things are the way they are) are in `CLAUDE.md`.

These configs are written for my machine, so borrow freely, but expect to adapt paths, monitors and packages.
