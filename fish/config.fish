if status is-interactive
    # No greeting
    set fish_greeting

    # Use starship prompt (in Hyprland, the copy with Caelestia's colours, generated from
    # ~/.config/caelestia/templates/starship.toml; niri uses ~/.config/starship.toml with iNiR's)
    if test "$XDG_CURRENT_DESKTOP" = Hyprland; and test -f ~/.local/state/caelestia/theme/starship.toml
        set -gx STARSHIP_CONFIG ~/.local/state/caelestia/theme/starship.toml
    end
    if command -v starship &>/dev/null
        starship init fish | source
    end

    # Apply terminal color sequences (Material You from wallpaper):
    # Caelestia's in Hyprland, iNiR's everywhere else (niri).
    if test "$XDG_CURRENT_DESKTOP" = Hyprland; and test -f ~/.local/state/caelestia/sequences.txt
        cat ~/.local/state/caelestia/sequences.txt
    else if test -f ~/.local/state/quickshell/user/generated/terminal/sequences.txt
        cat ~/.local/state/quickshell/user/generated/terminal/sequences.txt
    end

    # Aliases
    alias clear "printf '\033[2J\033[3J\033[1;1H'" # fix: kitty doesn't clear scrollback properly
    alias celar "printf '\033[2J\033[3J\033[1;1H'"
    alias claer "printf '\033[2J\033[3J\033[1;1H'"
    if command -v eza &>/dev/null
        alias ls 'eza --icons=auto'
    end
    alias q 'inir run'
end

# opencode
fish_add_path /home/coupdefri/.opencode/bin
