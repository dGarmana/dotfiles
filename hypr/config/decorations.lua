-- Look and feel configuration

hl.config({
    general = {
        gaps_in = 3,
        gaps_out = 8,
        border_size = 2,
        extend_border_grab_area = 10,
        resize_on_border = true,
        col = {
            active_border = {
                colors = { MY_ACTIVE1, MY_ACTIVE2 },
                angle = 45,
            },
            inactive_border = MY_INACTIVE,
        },
    },
    group = {
        col = {
            border_active = MY_ACTIVE1,
            border_inactive = CACHYGRAY,
            border_locked_active = CACHYDBLUE,
            border_locked_inactive = CACHYGRAY,
        },
        groupbar = {
            col = {
                active = MY_ACTIVE1,
                inactive = CACHYGRAY,
                locked_active = CACHYDBLUE,
                locked_inactive = CACHYGRAY,
            },
        },
    },
    decoration = {
        dim_special = 0.3,
        rounding = 12,
        active_opacity = 1.0,
        inactive_opacity = 0.8,
        fullscreen_opacity = 1,
        blur = {
            size = 6,
            passes = 3,
            popups = true,
            noise = 0.02,
            vibrancy = 0.2,
            special = false,  -- blurring behind a special workspace re-blurs the whole screen every frame of its slide (stutter on the 740M)
        },
        shadow = {
            enabled = true,
            range = 24,
            render_power = 3,
            color = MY_SHADOW,
        },
    },
})
