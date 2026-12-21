# dotfiles

My `~/.config` on CachyOS (Arch-based), running **Hyprland** (0.57+ Lua config) with the **[Lucid](https://github.com/Sn3akyy1/lucid)** shell (`v1.21.2`) on an HP EliteBook 845 G10 laptop (1920x1200).

Colours follow the active wallpaper everywhere: Lucid's matugen palette is pushed to kitty, the Starship prompt, GTK 3/4 apps, Chrome, and the SDDM login screen.

## Highlights

| | |
|---|---|
| **Shell** | [Lucid](https://github.com/Sn3akyy1/lucid) (`v1.21.2`, installed to `~/.config/quickshell`): bar, launcher, notifications, lock screen, always-on display, special workspaces, screenshots/OCR, and Settings UI. |
| **Hyprland config** | `hypr/hyprland.lua` loads Lucid's installer-owned `hypr/modules/*` (`dwindle` layout), `hypr/lucid-*.lua` (written by Lucid Settings), and `hypr/hypr-user.lua` (personal hooks preserved across updates). |
| **Keybinds** | Stored in `lucid/keybinds.json` (plus `Super+Q` close, `Super+Shift+arrows` move window, `Super+Return` kitty, `Super+L` lock, `Super+Shift+D` comms special, `Super+Shift+M` music special). `Super+Shift+A` (the rice showcase) is bound in `hypr/hypr-user.lua`. |
| **Theming hooks** | `hypr/scripts/gtk-lucid.sh` points GTK 3/4 `gtk.css` at Lucid's `colors.css`; `hypr/scripts/chrome-theme.sh` keeps Chrome's `BrowserThemeColor` policy synced with `~/.cache/lucid/colours.json`. |
| **Music** | `hypr/scripts/music-menu.sh` toggles the music special workspace, or opens a picker (`hypr/music-menu/shell.qml`) for YouTube Music or Apple Music; `music-quiet/` is a Chrome extension that cuts their decorative motion and fixes the track length Apple Music reports to the media controls. |
| **Boot** | `plymouth-lucid/` draws the Lucid logo as the boot animation and `limine-lucid/` themes the Limine boot menu, both in the current Lucid colours (and wallpaper, for the menu). |
| **Hardware fixes** | `battery-limit/` (HP 80% charge limit), `power-save/` (battery-only power tweaks), `fprint-fix/` (Elan MOC `04f3:0c82` USB autosuspend + sleep/resume reset), and `pipewire/pipewire.conf.d/10-sample-rates.conf` (44.1–192 kHz). |

## Layout

```text
hypr/            hyprland.lua, hypr-user.lua, lucid-*.lua, music-menu/, scripts/ (theming hooks, music menu, rice showcase, usage panel)
lucid/           keybinds.json (Lucid's own runtime scripts/themes are untracked)
kitty/           kitty.conf (includes Lucid-generated matugen-colors.conf + lucid-glass.conf)
fish/            config.fish (Starship prompt + aliases)
starship.toml    prompt layout + [palettes.colors] repainted by Lucid
uwsm/            uwsm session environment
environment.d/   cursor environment
autostart/       nm-applet.desktop override (hides it in Hyprland)
music-quiet/     Chrome extension for YouTube Music and Apple Music
battery-limit/   HP 80% battery charge limit helper + installer
power-save/      battery-only power tweaks (udev + systemd), undone on AC
fprint-fix/      Elan MOC 04f3:0c82 fingerprint suspend/resume & USB reset fix
pipewire/        sample-rate switching override (44.1–192 kHz)
plymouth-lucid/  Lucid logo boot animation (Plymouth theme + frame renderer)
limine-lucid/    Limine boot menu theme from the Lucid palette and wallpaper
pkglist/         explicitly installed packages (native.txt, foreign.txt; refresh with update.sh)
bootstrap.sh     fresh-install script (packages, Lucid v1.21.2, hardware fixes, checklist)
docs/            lucid-motion.patch, lucid-sddm.patch and agent notes (docs/agents/)
CLAUDE.md        detailed notes, hardware fixes, and gotchas
```

`.gitignore` is a whitelist: only the configs listed there are tracked, while Lucid's `quickshell/`, `hypr/modules/`, and generated colour files stay untracked.

## Reinstalling

```sh
git clone https://github.com/dGarmana/dotfiles ~/.config.new
~/.config.new/bootstrap.sh --dry-run    # preview
~/.config.new/bootstrap.sh              # packages, Lucid v1.21.2, hardware fixes, hooks
```

Then follow the manual checklist printed at the end and pick **Hyprland (uwsm)** at SDDM. Machine-specific details are in [CLAUDE.md](CLAUDE.md).

These configs are written for my machine, so borrow freely, but expect to adapt paths, monitors, and packages.

## Reduced motion and battery settings

The Hyprland user override disables compositor blur. For Lucid 1.21.2, apply the media and dock changes once after installing a clean copy. Run from the repository root.

```sh
git apply --check --directory=quickshell docs/lucid-motion.patch &&
  git apply --directory=quickshell docs/lucid-motion.patch
```

`docs/lucid-sddm.patch` stops the login screen showing "Incorrect password" when the fingerprint wait times out (SDDM reports each failure twice). Apply it to the Lucid source, then install the file:

```sh
patch -p1 -d ~/.local/src/lucid < docs/lucid-sddm.patch &&
  sudo install -m644 ~/.local/src/lucid/support/sddm/lucid/components/Lock.qml /usr/share/sddm/themes/lucid/components/Lock.qml
```

The motion patch caps compact album art and title updates at 5 Hz and karaoke at about 12 Hz. The desktop lyrics widget pauses while tiled or fullscreen windows cover it. Turn off urgent pulsing in Lucid to keep colored dock dots static. The local settings use `urgentPulse=false`, a Glass value of `0.0588235294117647` (95% shell opacity) and a separate `kitty=0.95` entry in `glassValues`. Keep other per-app entries intact.

For Orca and Discord, use these commands in the corresponding user desktop entries under `~/.local/share/applications/`. Keep the Discord command in Lucid's pinned launcher in sync, omitting the desktop field code `%u`.

```ini
# orca.desktop
Exec=stably-orca --force-prefers-reduced-motion %U
# discord.desktop
Exec=/usr/bin/discord --force-prefers-reduced-motion --url -- %u
```

In Telegram Desktop, open Settings → Battery and Animations and disable animated stickers, emoji, chat, call and interface animations.

For the optional Quiet Music extension, open `chrome://extensions`, enable Developer mode and load `music-quiet/` as an unpacked extension. Reload YouTube Music and Apple Music to apply it. After updating the extension, press its reload button there first.

## Boot animation and boot menu

Both follow the Lucid palette at the time they are run, and both write outside your home folder (sudo), so run them again after changing the Lucid theme.

```sh
plymouth-lucid/install.sh --preview   # GIF only, nothing installed
plymouth-lucid/install.sh             # installs the "lucid" Plymouth theme and rebuilds the initramfs
limine-lucid/apply.sh --dry-run       # shows the limine.conf change, writes nothing
limine-lucid/apply.sh                 # themes the Limine menu, wallpaper included
```

`apply.sh` changes only a marked block at the top of `/boot/limine.conf` keeps the original as `/boot/limine.conf.pre-lucid` and the previous run's as `/boot/limine.conf.bak`, and refuses to write if the boot entries would change. The wallpaper is copied as a screen-sized JPEG (about 300 KB), since Limine decodes it itself before Linux starts. Undo: `sudo plymouth-set-default-theme -R cachyos` and `sudo cp /boot/limine.conf.pre-lucid /boot/limine.conf`.

## Credits

The shell is [Lucid](https://github.com/Sn3akyy1/lucid) by Sn3akyy1, used under the MIT License. `docs/lucid-motion.patch`, `docs/lucid-sddm.patch`, `hypr/hyprland.lua` and `hypr/lucid-*.lua` contain or modify Lucid code: Copyright (c) 2026 Sn3akyy1, MIT License.
