-- ==== WAYWALL GENERIC CONFIG ====
local main = require("main")

local remaps = require("remaps")

local monitor = 1440 -- 1080 or 1440

local layouts = {
    [1080] = {
        resolution = { 1920, 1080 },
        thin_res = { 340, 1080 },
        wide_res = { 1920, 300 },
        e_count = { x = 1340, y = 300 },
        pie = { x = 1200, y = 400 },
        percent = { x = 1350, y = 503 },
        pie_labels = { x = 1490, y = 530 },
        measuring_size = 10,
    },
    [1440] = {
        resolution = { 2560, 1440 },
        thin_res = { 400, 1440 },
        wide_res = { 2560, 400 },
        e_count = { x = 1500, y = 400 },
        pie = { x = 1495, y = 645 },
        percent = { x = 1645, y = 748 },
        pie_labels = { x = 2130, y = 710 },
        measuring_size = 14,
    },
}
local layout = layouts[monitor]

local cfg = {
    debug_text = false,

    -- ==== LOOKS ====
    resolution = layout.resolution,

    bg_col = "#000000",
    toggle_bg_picture = false,
    text_col = "#FFFFFF",
    cursor = { theme = "dsm-crosshair", icon = "left_ptr", size = 64 }, -- ~/.local/share/icons
    pie_chart_1 = "#EC6E4E",
    pie_chart_2 = "#46CE66",
    pie_chart_3 = "#E446C4",

    ninbot_anchor = {
        position = "topright", -- topleft, top, topright, left, right, bottomleft, bottomright
        x = 0,
        y = 130,               -- offset
    },
    ninbot_opacity = 1,        -- 0 to 1

    -- needs "Enable API" in Ninjabrain Bot settings (Advanced)
    ninbot_overlay = {
        enabled = true,
        x = 0,
        y = 0,
        size = 22,         -- font size in px
        opacity = 0.6,     -- background, 0 to 1
        predictions = 1,
        show_throws = false,
        reset_key = "m",   -- Ninjabrain Bot reset hotkey, pressed on a new world (nil to disable)
    },


    -- ==== ALTERNATIVE RESOLUTIONS ====
    thin_res = layout.thin_res,
    wide_res = layout.wide_res,
    tall_res = { 384, 16384 },


    -- ==== MIRRORS ====
    e_count = { enabled = true, x = layout.e_count.x, y = layout.e_count.y, size = 5, colorkey = true, show_c = false },

    thin_pie = { enabled = true, x = layout.pie.x, y = layout.pie.y, size = 4, colorkey = true }, -- Turning off colorkeying also maintains the original pie chart's dimensions and shows the percentages
    tall_pie = { enabled = true, x = layout.pie.x, y = layout.pie.y, size = 4, colorkey = true }, -- Leave same as thin for seamlessness

    thin_percent = { enabled = true, x = layout.percent.x, y = layout.percent.y, size = 13 },
    tall_percent = { enabled = true, x = layout.percent.x, y = layout.percent.y, size = 13 }, -- Leave same as thin for seamlessness
    percentages_match_text = false,                                   -- Enabling this makes the percentages match the text color rather than the pie colors

    pie_labels = { enabled = true, x = layout.pie_labels.x, y = layout.pie_labels.y, size = 3, lines = 12 }, -- Enlarged pie chart categories in normal resolution (needs use_shaders)


    measuring_window = { x = 30, y = 340, size = layout.measuring_size },
    stretched_measure = true,

    use_shaders = true, -- Only applies to mirrors with colorkey enabled


    -- ==== MACROS ====
    -- resolution changes
    thin = { key = "*-X", f3_safe = false, ingame_only = true },
    wide = { key = "*-End", f3_safe = true, ingame_only = true },
    tall = { key = "*-J", f3_safe = false, ingame_only = false },

    -- startup actions
    toggle_fullscreen_key = "F11",
    launch_paceman_key = "Shift-P",
    auto_launch_paceman = true,

    -- during game actions
    toggle_ninbot_key = "*-apostrophe",
    toggle_remaps_key = "Insert",


    -- ==== KEYBOARD ====
    xkb_config = {     -- set any setting to nil if unwanted
        enabled = true,
        layout = "us,ru", -- ~/.config/xkb/symbols/mc
        rules = nil,   -- ~/.config/xkb/rules/...
        variant = nil,
        options = "grp:caps_toggle,caps:shift_capslock_nocancel",
    },
    remaps_text_config = { text = "chat mode", x = 100, y = 100, size = 2, color = "#000000" },


    -- ==== MISC ====
    sens_change = { enabled = true, normal = 2.8, tall = 0.035 },
    enable_resize_animations = false,

}

return main(cfg, remaps)
