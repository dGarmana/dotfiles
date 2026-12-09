if status is-interactive
    # No greeting
    set fish_greeting

    # Use starship prompt (~/.config/starship.toml: Lucid repaints its palette in Hyprland, iNiR in niri)
    if command -v starship &>/dev/null
        starship init fish | source
    end

    # Terminal colours: in Hyprland kitty takes Lucid's from kitty.conf (matugen-colors.conf),
    # so only niri gets iNiR's colour sequences.
    if test "$XDG_CURRENT_DESKTOP" != Hyprland; and test -f ~/.local/state/quickshell/user/generated/terminal/sequences.txt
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
