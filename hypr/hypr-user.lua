-- Personal Hyprland overrides kept outside Lucid's shipped modules/
-- (install.sh preserves this require line in hyprland.lua across updates).

hl.on("hyprland.start", function()
    -- Point GTK 3/4 gtk.css at Lucid's generated colors.css
    hl.exec_cmd(os.getenv("HOME") .. "/.config/hypr/scripts/gtk-lucid.sh")
    -- Keep Chrome's BrowserThemeColor policy synced with Lucid's palette
    hl.exec_cmd(os.getenv("HOME") .. "/.config/hypr/scripts/chrome-theme.sh")
end)

-- Ricing showcase: four terminals (hypr/scripts/rice-showcase.sh) live in the "showcase" special workspace
hl.window_rule({
    match     = { class = "^showcase-.*$" },
    workspace = "special:showcase silent",
})
hl.bind("SUPER + SHIFT + A", hl.dsp.workspace.toggle_special("showcase"))
hl.on("hyprland.start", function()
    hl.exec_cmd("sh -c 'sleep 4; exec $HOME/.config/hypr/scripts/rice-showcase.sh'")
end)
