#!/bin/sh
# Rebuild this desktop on a fresh CachyOS install from the dotfiles repo (main = Lucid setup).
#
#   git clone https://github.com/dGarmana/dotfiles ~/.config.new
#   ~/.config.new/bootstrap.sh            # moves it into place as ~/.config and runs every step
#   ~/.config/bootstrap.sh --dry-run      # only print what would run
#
# Safe to re-run: every step is idempotent. Steps that only make sense on this laptop
# (HP battery limit) ask first. Ends with the manual checklist.
set -eu

DRY=0; [ "${1:-}" = --dry-run ] && DRY=1
run() { echo "+ $*"; [ $DRY = 1 ] || "$@"; }
step() { printf '\n\033[1;33m== %s\033[0m\n' "$*"; }
ask() { [ $DRY = 1 ] && return 0; printf '%s [y/N] ' "$1"; read -r a; [ "$a" = y ] || [ "$a" = Y ]; }

here=$(cd "$(dirname "$0")" && pwd)
CFG="$HOME/.config"
LUCID_VER="1.21.2"
# sha256 of Sn3akyy1/lucid v1.21.2 tarball (1.3 GB: the repo vendors a wallpaper pack)
LUCID_SHA256="ac3a139f8f0dc1c34709a10918a56c76d861407c34de955d913923930a150802"
LUCID_SRC="$HOME/.local/src/lucid"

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
# Legacy main-branch packages (Caelestia shell, niri, waybar, fuzzel, mako) and local
# ones paru can't fetch are skipped on a fresh Lucid install.
legacy='^(caelestia-|inir-|ai\.storyteller\.|niri$|niri-|waybar$|mako$|fuzzel$)'
grep -vE "$legacy" pkglist/native.txt > "${TMPDIR:-/tmp}/native.txt"
run sudo pacman -S --needed - < "${TMPDIR:-/tmp}/native.txt"
grep -vE "$legacy" pkglist/foreign.txt > "${TMPDIR:-/tmp}/foreign.txt"
run paru -S --needed - < "${TMPDIR:-/tmp}/foreign.txt" || echo "!! some AUR packages failed; re-run paru for them later"

# ── 3. Lucid shell (pinned tarball, no git; keeps ~/.config/quickshell) ──────
step "Lucid shell v$LUCID_VER"
if [ ! -x "$LUCID_SRC/install.sh" ]; then
    tmp=$(mktemp -d)
    run mkdir -p "$HOME/.local/src"
    run curl -fsSL "https://github.com/Sn3akyy1/lucid/archive/refs/tags/v${LUCID_VER}.tar.gz" -o "$tmp/lucid.tar.gz"
    if [ $DRY = 0 ] && ! echo "$LUCID_SHA256  $tmp/lucid.tar.gz" | sha256sum --check --status -; then
        echo "!! Lucid tarball checksum mismatch (expected $LUCID_SHA256)" >&2
        exit 1
    fi
    run tar -xzf "$tmp/lucid.tar.gz" -C "$tmp"
    run mv "$tmp/lucid-${LUCID_VER}" "$LUCID_SRC"
    rm -rf "$tmp"
fi
run bash "$LUCID_SRC/install.sh" --terminal --with-hypr --no-look --no-apps --login-screen
# First install before modules/ exists won't carry over custom requires in hyprland.lua; ensure hypr-user stays loaded.
if [ $DRY = 0 ] && ! grep -qF 'require("hypr-user")' "$CFG/hypr/hyprland.lua"; then
    printf '\nrequire("hypr-user")\n' >> "$CFG/hypr/hyprland.lua"
fi

# ── 4. Chrome policy dir + laptop-specific ───────────────────────────────────
step "Chrome theme colour policy dir (written by chrome-theme.sh)"
run sudo install -d -o "$(id -un)" -g "$(id -gn)" -m 0755 /etc/opt/chrome/policies/managed

step "laptop-specific"
if grep -q "HP" /sys/class/dmi/id/sys_vendor 2>/dev/null && ask "HP laptop: install the 80% battery charge limit?"; then
    run sudo sh battery-limit/install.sh
fi
# Elan MOC fingerprint sensor (04f3:0c82): stop fprintd around sleep, reset the USB
# device on resume, and keep it out of USB runtime autosuspend.
elan=0
for d in /sys/bus/usb/devices/*; do
    if [ "$(cat "$d/idVendor" 2>/dev/null)" = 04f3 ] && [ "$(cat "$d/idProduct" 2>/dev/null)" = 0c82 ]; then
        elan=1; break
    fi
done
if [ "$elan" = 1 ] && ask "Elan fingerprint sensor found: install the suspend/resume + autosuspend fix?"; then
    run sudo sh fprint-fix/install.sh
fi

# ── 5. user-side bits ────────────────────────────────────────────────────────
step "user services + AI usage panel"
run systemctl --user mask mako     # Lucid owns notifications
if [ ! -x ~/.local/share/tokscale/node_modules/.bin/tokscale ]; then
    run npm i --prefix ~/.local/share/tokscale --save-exact tokscale@4.25.0
fi
run chsh -s /usr/bin/fish

# ── 6. what a script can't do ────────────────────────────────────────────────
step "manual checklist"
cat <<'EOF'
[ ] Copy wallpapers into ~/Pictures/Wallpapers (not in git), then pick one in Lucid (Super -> Wallpaper)
[ ] Arch mirror: put mirror.citrahost.com first in /etc/pacman.d/mirrorlist (after cachyos-rate-mirrors)
[ ] Fingerprint: fprintd-enroll (accept the PAM block if Lucid's installer asks; the Elan fix is installed above)
[ ] Log in to Claude / Antigravity once so tokscale has data (never `tokscale login/submit`)
[ ] Dolphin: [UiSettings] ColorScheme=Darkly in ~/.config/dolphinrc
[ ] Check display/layout/glass preferences in Lucid Settings (Super+, or launcher -> Settings)
[ ] Log out, pick "Hyprland (uwsm)" at SDDM
EOF
