#!/bin/sh
# Rebuild this desktop on a fresh CachyOS install from the dotfiles repo.
#
#   git clone https://github.com/dGarmana/dotfiles ~/.config.new
#   ~/.config.new/bootstrap.sh            # moves it into place as ~/.config and runs every step
#   ~/.config/bootstrap.sh --dry-run      # only print what would run
#
# Safe to re-run: every step is idempotent. Steps that only make sense on this laptop
# (HP battery limit, Elan fingerprint fix) ask first. Ends with the manual checklist.
set -eu

DRY=0; [ "${1:-}" = --dry-run ] && DRY=1
run() { echo "+ $*"; [ $DRY = 1 ] || "$@"; }
step() { printf '\n\033[1;33m== %s\033[0m\n' "$*"; }
ask() { [ $DRY = 1 ] && return 0; printf '%s [y/N] ' "$1"; read -r a; [ "$a" = y ] || [ "$a" = Y ]; }

here=$(cd "$(dirname "$0")" && pwd)
CFG="$HOME/.config"

# ── 1. put the repo at ~/.config ─────────────────────────────────────────────
step "repo at ~/.config"
if [ "$here" != "$CFG" ]; then
    # keep whatever the installer already put in ~/.config, then lay the repo over it
    [ -d "$CFG" ] && run cp -a "$CFG" "$CFG.pre-bootstrap"
    run mkdir -p "$CFG"
    run cp -a "$here/." "$CFG/"
    echo "repo copied into $CFG (old contents saved in $CFG.pre-bootstrap); re-run from there:"
    echo "  $CFG/bootstrap.sh"
    [ $DRY = 1 ] || exec "$CFG/bootstrap.sh"
fi
cd "$CFG"

# ── 2. packages ──────────────────────────────────────────────────────────────
step "packages (pkglist/)"
command -v paru >/dev/null || run sudo pacman -S --needed paru
run sudo pacman -S --needed - < pkglist/native.txt
# caelestia-shell must use stable quickshell (iNiR needs it), so it's built from a patched PKGBUILD
if ! pacman -Q caelestia-shell >/dev/null 2>&1; then
    tmp=$(mktemp -d)
    run sh -c "cd '$tmp' && paru -G caelestia-shell && cd caelestia-shell && sed -i 's/quickshell-git/quickshell/g' PKGBUILD && paru -Bi ."
fi
# local packages (inir-deps, ai.storyteller.*) can't come from the AUR: skip what paru can't find
grep -vE '^(inir-deps|ai\.storyteller|caelestia-shell$)' pkglist/foreign.txt > "${TMPDIR:-/tmp}/foreign.txt"
run paru -S --needed - < "${TMPDIR:-/tmp}/foreign.txt" || echo "!! some AUR packages failed; re-run paru for them later"

# ── 3. root-side installs that have their own script ────────────────────────
step "Caelestia shell patches + pacman hook"
run sh caelestia/shell-patches/install.sh
step "SDDM login screen"
run sudo install -d /etc/sddm.conf.d
run sudo sh -c 'printf "[General]\nGreeterEnvironment=QML_XHR_ALLOW_FILE_READ=1,QT_QPA_PLATFORM=xcb\n\n[Theme]\nCurrent=caelestia\n" > /etc/sddm.conf.d/caelestia.conf'
# lets Caelestia's colour postHook sync the login theme, nothing else
sync=/usr/share/sddm/themes/caelestia/scripts/sync.sh
tmp=$(mktemp)
echo "$USER ALL=(root) NOPASSWD: $sync --posthook" > "$tmp"
run sudo visudo -cf "$tmp"
run sudo install -o root -g root -m 440 "$tmp" /etc/sudoers.d/caelestia-sddm-sync
rm -f "$tmp"
run sh caelestia/sddm-extras/install.sh
step "Chrome theme colour policy dir (written by chrome-theme.sh / iNiR)"
run sudo install -d -m 777 /etc/opt/chrome/policies/managed

step "laptop-specific"
if grep -q "HP" /sys/class/dmi/id/sys_vendor 2>/dev/null && ask "HP laptop: install the 80% battery charge limit?"; then
    run sudo sh battery-limit/install.sh
fi
if lsusb 2>/dev/null | grep -q '04f3:0c82' && ask "Elan 04f3:0c82 fingerprint sensor found: install the fprintd fix?"; then
    run sudo sh inir-patches/install-fprint-fix.sh
fi

# ── 4. user-side bits ────────────────────────────────────────────────────────
step "user services + AI usage panel"
run systemctl --user mask mako     # Caelestia owns notifications
if [ ! -x ~/.local/share/tokscale/node_modules/.bin/tokscale ]; then
    run npm i --prefix ~/.local/share/tokscale --save-exact tokscale@4.25.0
fi
run chsh -s /usr/bin/fish

# ── 5. what a script can't do ────────────────────────────────────────────────
step "manual checklist"
cat <<'EOF'
[ ] Copy wallpapers into ~/Pictures/Wallpapers (not in git), then: caelestia wallpaper -f <img>
[ ] Arch mirror: put mirror.citrahost.com first in /etc/pacman.d/mirrorlist (after cachyos-rate-mirrors)
[ ] niri session: clone github.com/snowarch/iNiR to ~/.local/src/inir, ./setup install,
    then python3 ~/.config/inir-patches/apply.py && inir restart
[ ] Fingerprint: fprintd-enroll
[ ] Log in to Claude / Antigravity once so the AI usage panel has data (never `tokscale login/submit`)
[ ] Dolphin: [UiSettings] ColorScheme=Darkly in ~/.config/dolphinrc
[ ] New screen names? check MONITOR1 in hypr/config/variables.lua (eDP-1) against `hyprctl monitors`
[ ] Log out, pick "Hyprland (uwsm)" at SDDM
EOF
