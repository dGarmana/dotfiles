# ~/.config — dotfiles, ricing & laptop troubleshooting

This repo is my `~/.config` (branch `lucid`). I use it for three things:
1. **Ricing**: tweaking how the desktop looks and feels.
2. **Fixing bugs** in my configs.
3. **Investigating weird laptop behaviour** (hardware, power, display, audio, etc.), even if it isn't caused by a config file here.

## System
- HP EliteBook 845 G10 (Ryzen 5 PRO 7545U, Radeon 740M), 1920x1200. Battery: no hibernation (zram swap only).
  - `battery-limit/` (`install.sh` once with sudo → `/usr/local/bin/battery-limit` + sudoers rule; `health.sh` caches true health in `~/.cache/battery-health` because HP reports `energy_full` as the capped value when the 80% limit is on).
- CachyOS (Arch-based), kernel `linux-cachyos` (with `linux-cachyos-lts` as a fallback). Packages: `pacman` / `paru`.
- Located in **Indonesia**; internet tops out at ~1 MB/s (~8 Mbps). Mirrors (ranked 2026-11-10):
  CachyOS has no Indonesian mirrors, so Korean ones (krfoss) are fastest (~1 MB/s). For Arch, `mirror.citrahost.com`
  (Indonesia, 29 ms) was put first by hand in `/etc/pacman.d/mirrorlist`; re-add it after `cachyos-rate-mirrors`.
- Active session at SDDM: **Hyprland (uwsm)** with Lucid's SDDM theme (`Current=lucid`). Legacy Caelestia and niri/iNiR configs are preserved on the `pre-lucid` tag (the `main` tip before this branch merged).
- Login shell is **fish**; zsh is also configured (`~/.zshrc`, p10k wizard disabled).
  fish has `fish_features no-query-term` set (universal var) because the Claude app's terminal never answers fish's
  terminal query, which made every new tab hang 10 s and swallow the first typed command.
- sudo accepts the **fingerprint reader** (`fprintd`, Elan MOC `04f3:0c82`) as well as the password.
  - `fprint-fix/install.sh` (once with sudo) installs `/usr/local/bin/fprint-reset`, the `fprintd-suspend`/`fprintd-resume` units (runtime-mask fprintd around sleep, USB reset on resume), the udev rule that keeps the sensor out of runtime autosuspend, and a polkit-gated `fprintd-recover.service` (`sudo systemctl start fprintd-recover.service`).
  - Note: killing a `fprintd` client mid-scan wedges the Elan driver ("Device was already claimed"); run the recover unit above. SDDM fingerprint login (Lucid's PAM block in `/etc/pam.d/sddm`) leaves the GNOME keyring locked: type the password when prompted.
- Audio: laptop speakers (Ryzen HD Audio) + **3.5 mm jack** (previously Razer USB Sound Card dongle `1532:0529`, which dropped off USB with `-110` timeouts).
  - Jack detection works (`amixer -c Generic_1 contents` → `Headphone Jack` on); if muted at 0%, fix with `pactl set-sink-port <sink> analog-output-headphones` + unmute.
  - `pipewire/pipewire.conf.d/10-sample-rates.conf` allows 44.1–192 kHz so PipeWire follows the source rate.
- Keyboard layout is **US**.
- `tokscale` 4.25.0 is pinned in `~/.local/share/tokscale` (`npm i --prefix ~/.local/share/tokscale --save-exact tokscale@4.25.0`; never run `tokscale login/submit`).

## Desktop stack (Lucid v1.21.2)
- **Lucid shell** (`github.com/Sn3akyy1/lucid`, pinned at **v1.21.2**, installed from `~/.local/src/lucid` tarball — no git, clone kept dropping) runs from `~/.config/quickshell`.
- **Hyprland 0.57+ Lua config** (`hypr/hyprland.lua` → Lucid's `hypr/modules/*`, `dwindle` layout):
  - `hypr/modules/*` (and `hypr/scripts/reload.sh`, `cursor-plugin.sh`, `wallpaper/`) are owned by Lucid's installer (`.gitignore`d, sha256-checked against `hypr/modules/.lucid-shipped`). Do **not** edit them directly — Lucid updates overwrite them.
  - Lucid Settings writes `hypr/lucid-{glass,monitors,settings,specials,startup}.lua` and `lucid/keybinds.json`.
  - `hypr/lucid-specials.lua` is **regenerated** from `~/.config/quickshell/lucidprefs/prefs.json` (untracked) whenever the Workspaces settings change, so hand edits there are temporary. `quickshell/Specials.qml` is patched locally so a custom app only takes the class guess when its desktop entry has no `StartupWMClass` (otherwise the Chrome web-app entries added a wildcard `google-chrome` rule that pulled every Chrome window into the special workspace); a Lucid update overwrites that patch.
  - `quickshell/shell.qml` is also patched locally: the bar window's `WlrLayershell.keyboardFocus` is `OnDemand` while the System panel is open on the Wi‑Fi view (`systemMod.expanded && systemMod.view === "wifi"`). Stock Lucid only allows it for the launcher, so the Wi‑Fi password field got no keystrokes. Re-apply after a Lucid update.
  - Personal Hyprland overrides live in `hypr/hypr-user.lua` (loaded at the bottom of `hypr/hyprland.lua`; `install.sh` preserves `require("hypr-user")` across updates).
- **Custom hooks in `hypr/hypr-user.lua`**:
  - `hypr/scripts/gtk-lucid.sh` — points `~/.config/gtk-{3,4}.0/gtk.css` at Lucid's generated `colors.css`.
  - `hypr/scripts/chrome-theme.sh` — writes `/etc/opt/chrome/policies/managed/ii-theme.json` (`BrowserThemeColor`) from `~/.cache/lucid/colours.json` and polls for changes.
  - `Super+Shift+A` opens the `"showcase"` special workspace: three kitty windows from `hypr/scripts/rice-showcase.sh` (class `showcase-*`), snapped back if moved out.
  - Compositor blur is turned off here (`decoration.blur.enabled = false`); transparency stays.
- **Local Lucid patches** (Lucid updates overwrite `quickshell/`): `docs/lucid-motion.patch` (Mpris, DockItem, lyrics; apply with the `git apply --directory=quickshell` commands in `README.md`), plus the `Specials.qml` and `shell.qml` patches above.
- **Music**: `Super+Shift+M` runs `hypr/scripts/music-menu.sh` (toggles the `"music"` special workspace, or opens the `hypr/music-menu/shell.qml` picker for YouTube Music / Apple Music when neither is open). `music-quiet/` is an unpacked Chrome extension (CSS only) that tones down motion on both sites (see `README.md`).
- **Idle** is managed by Lucid (Settings → Idle, `idle*` keys in `prefs.json`): it writes `hypr/hypridle.conf` (generated, untracked; the old hand-written one is `hypridle.conf.pre-lucid`) and enables the `hypridle` user unit. Currently: lock at 5 min, screen off at 10 min, skipped while media plays. `qs ipc call idle status|keepawake|normal`.
- **Keybinds** (`lucid/keybinds.json`, edited via Lucid Settings → Keybinds): added `Super+Q` close, `Super+Shift+arrows` move, `Super+Return` kitty. `Super+Shift+D` toggles the `"comms"` special workspace (Telegram, WhatsApp Chrome app, Discord in `hypr/lucid-specials.lua`). The specials file takes each app's command from its desktop entry, so Discord's `--force-prefers-reduced-motion` lives in `~/.local/share/applications/discord.desktop` (untracked) and survives regeneration.
- **Terminal & prompt**:
  - `kitty/kitty.conf` includes Lucid's generated `./matugen-colors.conf` and `./lucid-glass.conf` (both ignored in git).
  - `starship.toml` uses `palette = 'colors'`, whose `[palettes.colors]` block is repainted by `~/.config/lucid/sync-starship.sh` on every theme change (expect palette-only diffs there).
  - `fish/config.fish` does not print terminal colour sequences in Hyprland (kitty reads `matugen-colors.conf`).
- **Polkit & notifications**: Lucid ships its own polkit agent (`quickshell/Polkit.qml`). `mako` is masked (`systemctl --user mask mako`) so Lucid owns notifications.
- **Dolphin**: keep `[UiSettings] ColorScheme=Darkly` in `~/.config/dolphinrc` (untracked).

## Hyprland Lua gotchas
- **`hyprctl dispatch` takes Lua**, not the old syntax: e.g. `hyprctl dispatch 'hl.dsp.dpms({action = "off"})'`.
- API reference / type stubs: `/usr/share/hypr/stubs/hl.meta.lua`. Stock example configs: `/usr/share/hypr/`.
- Binds: `hl.bind(keys, hl.dsp.<dispatcher>(...), { locked = ..., repeating = ... })`.

## Debugging checklist
- Config errors: `hyprctl configerrors` (empty = OK). Reload: `hyprctl reload`.
- Hyprland log: `$XDG_RUNTIME_DIR/hypr/<instance>/hyprland.log` (newest dir).
- User services / session: `journalctl --user -b`, `uwsm` logs. System: `journalctl -b -p warning`, `dmesg`.
- What's running: `pgrep -a <name>`, `hyprctl clients`, `hyprctl layers`, `hyprctl monitors`, `qs ipc call ...`.
- Prefer testing a command harmlessly before writing it into a config. Don't run things that would lock the screen, turn it off, or kill the session without asking.

## Git
- `.gitignore` is a **whitelist**: tracked configs are `hypr/` (excluding `modules/`, `colors.conf`, and Lucid-owned scripts), `kitty/` (excluding `matugen-colors.conf`, `lucid-glass.conf`), `lucid/keybinds.json`, `fish/` (only `config.fish` exists; `fish_variables` and `*.old` are ignored), `starship.toml`, `uwsm/`, `environment.d/`, `autostart/nm-applet.desktop`, `pipewire/`, `battery-limit/`, `fprint-fix/`, `music-quiet/` (manifest + CSS), `pkglist/`, `bootstrap.sh`, `docs/`, `CLAUDE.md`, `README.md`.
- **Live `~/.config` hazard**: never run `git switch main` inside a live Hyprland session — Hyprland hot-reloads `hypr/hyprland.lua` as soon as the file changes. Log out first before switching branches. Also pass `--` after branch name (`git log lucid --`) because the `lucid/` directory exists.
- `pkglist/` holds explicitly installed packages (`native.txt`, `foreign.txt`); refresh with `pkglist/update.sh` after installing/removing things.
- Commit style: `<app>: <what changed>` (e.g. `hypr: switch to Lucid shell`). Small, one topic per commit.
- Commit only when I ask. **Backed up to a public GitHub repo** (`origin` = github.com/dGarmana/dotfiles): scan new files for secrets/personal data before every push.
- **New machine**: `./bootstrap.sh` (repo root) installs packages, fetches/installs Lucid v1.21.2, offers the HP battery limit and the Elan fingerprint fix, ensures `require("hypr-user")` stays in `hypr/hyprland.lua`, and prints the manual checklist (`--dry-run` to preview).

## Agent skills

### Issue tracker

Issues live in GitHub Issues on dGarmana/dotfiles (via `gh`). See `docs/agents/issue-tracker.md`.

### Triage labels

Default labels: needs-triage, needs-info, ready-for-agent, ready-for-human, wontfix. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: one `GLOSSARY.md` + `docs/adr/` at the repo root (neither exists yet; create them when the first term or decision needs recording). See `docs/agents/domain.md`.
