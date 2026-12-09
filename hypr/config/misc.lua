hl.config({
    general = {
        layout = "scrolling",
    },
    -- https://wiki.hypr.land/Configuring/Layouts/Scrolling-Layout/
    scrolling = {
        column_width = 0.5,
        explicit_column_widths = "0.333, 0.5, 0.667, 1.0",
    },
    dwindle = {
        preserve_split = true,
    },
    ecosystem = {
        no_update_news = true,
        no_donation_nag = true,
    },
    misc = {
        col = {
            splash = CACHYLGREEN,
        },
        -- No anime-girl/logo default wallpaper in the ~1 s before Caelestia draws its own:
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        force_default_wallpaper = 0,
        background_color = "rgb(0d0e12)",
        middle_click_paste = false,
        enable_swallow = true,
        swallow_regex = "(kitty|ghostty|[Kk]onsole|Alacritty|gnome-terminal|xfce[0-9]?-terminal)",
        vrr = 3,
    },
    render = {
        direct_scanout = 2,
        -- Use the option below if you find games constantly black screening for a couple seconds whenever direct scanout enables/disables
        -- non_shader_cm = 0,
    },
    xwayland = {
        force_zero_scaling = true
    },
})

-- "grid" layout: every window on the workspace gets an equal cell (2 → side by side, 4 → 2x2, 6 → 3x2...).
-- Used on workspace 10 (rice showcase lands there, see hypr/scripts/rice-showcase.sh); other workspaces keep scrolling.
hl.layout.register("grid", {
    recalculate = function(ctx)
        local n = #ctx.targets
        if n == 0 then return end
        local cols = math.ceil(math.sqrt(n))
        local rows = math.ceil(n / cols)
        for i, t in ipairs(ctx.targets) do
            t:place(ctx:grid_cell(i, cols, rows))
        end
    end,
})
-- persistent: workspace 10 survives with no windows, so the overview's pinned "Showcase" tile (hypr/overview, `pins`) always has a target
hl.workspace_rule({ workspace = "10", layout = "lua:grid", persistent = true })
