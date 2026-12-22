-- ==== WAYWALL ====
local waywall = require("waywall")
local helpers = require("waywall.helpers")

-- ==== RESOURCES ====
local waywall_config_path = os.getenv("HOME") .. "/.config/waywall/"
local bg_path = waywall_config_path .. "resources/background.png"
local tall_overlay_path = waywall_config_path .. "resources/overlay_tall.png"
local thin_overlay_path = waywall_config_path .. "resources/overlay_thin.png"
local wide_overlay_path = waywall_config_path .. "resources/overlay_wide.png"

local pacem_path = waywall_config_path .. "resources/paceman-tracker-0.7.2.jar"
local nb_path = waywall_config_path .. "resources/Ninjabrain-Bot-1.5.2.jar"
local overlay_path = waywall_config_path .. "resources/measuring_overlay.png"
local stretched_overlay_path = waywall_config_path .. "resources/stretched_overlay.png"

-- ==== INITS ====
local remaps_active = true
local rebind_text = nil
local paceman_text = nil
local thin_active = false
local keybinds_text = nil
local debug_text1 = nil
local debug_text2 = nil
local debug_text3 = nil
local debug_text4 = nil
local debug_text = "Press Shift + I to show keybinds.\n\n" ..
    "Look at the Github's README for a guide to config.\n\n" ..
    "disable this message by setting\n" ..
    "\'debug_text\' to false in ~/.config/waywall/init.lua\n"

-- ==== CONFIG TABLE ====

return function(cfg, remaps)
    local config = {
        input = {
            layout = (cfg.xkb_config.enabled and cfg.xkb_config.layout) or nil,
            rules = (cfg.xkb_config.enabled and cfg.xkb_config.rules) or nil,
            variant = (cfg.xkb_config.enabled and cfg.xkb_config.variant) or nil,
            options = (cfg.xkb_config.enabled and cfg.xkb_config.options) or nil,

            repeat_rate = 40,
            repeat_delay = 300,
            remaps = remaps,
            sensitivity = (cfg.sens_change.enabled and cfg.sens_change.normal) or 1.0,
            raw_sensitivity = (cfg.sens_change.enabled and cfg.sens_change.normal) or 1.0,
            confine_pointer = false,
        },
        theme = {
            background = cfg.bg_col,
            background_png = cfg.toggle_bg_picture and bg_path or nil,
            ninb_anchor = cfg.ninbot_anchor,
            ninb_opacity = cfg.ninbot_opacity,
            cursor_theme = cfg.cursor.theme,
            cursor_icon = cfg.cursor.icon,
            cursor_size = cfg.cursor.size,
        },
        experimental = {
            debug = false,
            jit = false,
            tearing = false,
        },
        window = {
            fullscreen_width = cfg.resolution[1],
            fullscreen_height = cfg.resolution[2],
        }
    }

    -- ==== TOOLS ====
    local is_ninb_running = function()
        local handle = io.popen("ps aux | grep '[N]injabrain-Bot.*\\.jar'")
        local result = handle:read("*l")
        handle:close()
        return result ~= nil
    end
    local start_ninb = function()
        if not is_ninb_running() then
            waywall.exec("java -Dawt.useSystemAAFontSettings=on -jar " .. nb_path)
        end
    end
    local show_ninb = function()
        start_ninb()
        waywall.show_floating(true)
    end
    local is_pacem_running = function()
        local handle = io.popen("ps aux | grep '[p]aceman-tracker.*\\.jar'")
        local result = handle:read("*l")
        handle:close()
        return result ~= nil
    end
    local set_sens = function(sens)
        waywall.set_sensitivity(sens)
        waywall.set_raw_sensitivity(sens)
    end
    local read_file = function(name)
        local file = io.open(waywall_config_path .. name, "r")
        if file then
            local data = file:read("*a")
            file:close()
            return data
        else
            print("Error: File \"" .. name .. "\" not found.")
            return
        end
    end
    local hex_to_vec = function(var, hex)
        hex = hex:match("^%s*(.-)%s*$")
        hex = hex:gsub("^#", "")
        hex = hex:lower()

        local hex_segs = {}
        for pair in hex:gmatch("%x%x") do
            table.insert(hex_segs, pair)
        end
        if #hex_segs == 3 then
            table.insert(hex_segs, "ff")
        end

        local r = tonumber(hex_segs[1], 16) / 255
        local g = tonumber(hex_segs[2], 16) / 255
        local b = tonumber(hex_segs[3], 16) / 255
        local a = tonumber(hex_segs[4], 16) / 255

        return "const vec4 " .. var .. " = vec4(" .. r .. ", " .. g .. ", " .. b .. ", " .. a .. ");"
    end


    local compile_colors = function(colors)
        local output = "precision highp float;\n\n"

        for name, hex in pairs(colors) do
            output = output .. hex_to_vec(name, hex) .. "\n\n"
        end

        return output
    end

    -- ==== MIRRORS ====
    -- colors
    if cfg.use_shaders then
        local shader_colors = {
            text_color = cfg.text_col,
            pie1_color = cfg.pie_chart_1,
            pie2_color = cfg.pie_chart_2,
            pie3_color = cfg.pie_chart_3,
            percent1_color = cfg.percentages_match_text and cfg.text_col or cfg.pie_chart_1,
            percent2_color = cfg.percentages_match_text and cfg.text_col or cfg.pie_chart_2,
        }

        local compiled_colors = compile_colors(shader_colors)
        local general_vertex = read_file("shaders/general.vert")

        config.shaders = {
            ["text"] = {
                vertex   = general_vertex,
                fragment = compiled_colors .. read_file("shaders/text.frag"),
            },
            ["pie_chart"] = {
                vertex   = general_vertex,
                fragment = compiled_colors .. read_file("shaders/pie_chart.frag"),
            },
            ["pie_labels"] = {
                vertex   = general_vertex,
                fragment = compiled_colors .. read_file("shaders/pie_labels.frag"),
            },
        }

        for slot = 1, 2 do
            for line = 0, 2 do
                config.shaders["percentages" .. slot .. line] = {
                    vertex   = general_vertex,
                    fragment = string.format("#define SLOT %d\n#define LINE %d\n", slot, line)
                        .. compiled_colors .. read_file("shaders/percentages.frag"),
                }
            end
        end
    end
    local pie_colors = {
        { input = "#EC6E4E", output = cfg.pie_chart_1 },
        { input = "#46CE66", output = cfg.pie_chart_2 },
        { input = "#CC6C46", output = cfg.pie_chart_2 },
        { input = "#464C46", output = cfg.pie_chart_2 },
        { input = "#E446C4", output = cfg.pie_chart_3 }
    }
    local percentage_colors = {
        { input = "#E96D4D", output = cfg.percentages_match_text and cfg.text_col or cfg.pie_chart_1 },
        { input = "#45CB65", output = cfg.percentages_match_text and cfg.text_col or cfg.pie_chart_2 },
    }

    -- the pie lists entries sorted by usage, so each color can be on any line;
    -- mirror every line into a fixed slot per color
    local percent_mirrors = function(pc, src_x, src_y, res)
        if not pc.enabled then
            return
        end
        for slot, ck in ipairs(percentage_colors) do
            for line = 0, 2 do
                helpers.res_mirror(
                    {
                        src = { x = src_x, y = src_y + line * 8, w = 18, h = 9 },
                        dst = { x = pc.x, y = pc.y + (slot - 1) * 8 * pc.size, w = 18 * pc.size, h = 9 * pc.size },
                        depth = 3,
                        color_key = not cfg.use_shaders and ck or nil,
                        shader = cfg.use_shaders and ("percentages" .. slot .. line) or nil,
                    },
                    res[1], res[2]
                )
            end
        end
    end

    if cfg.e_count.enabled then
        helpers.res_mirror(
            {
                src = cfg.e_count.show_c
                    and { x = 1, y = 28, w = 49, h = 18 }
                    or { x = 13, y = 37, w = 37, h = 9 },
                dst = cfg.e_count.show_c
                    and { x = cfg.e_count.x, y = cfg.e_count.y, w = 49 * cfg.e_count.size, h = 18 * cfg.e_count.size }
                    or { x = cfg.e_count.x, y = cfg.e_count.y, w = 37 * cfg.e_count.size, h = 9 * cfg.e_count.size },
                depth = 2,
                color_key = (cfg.e_count.colorkey and not cfg.use_shaders) and {
                    input = "#DDDDDD",
                    output = cfg.text_col,
                } or nil,
                shader = (cfg.e_count.colorkey and cfg.use_shaders) and "text" or nil,
            },
            cfg.thin_res[1], cfg.thin_res[2]
        )
        helpers.res_mirror(
            {
                src = cfg.e_count.show_c
                    and { x = 1, y = 28, w = 49, h = 18 }
                    or { x = 13, y = 37, w = 37, h = 9 },
                dst = cfg.e_count.show_c
                    and { x = cfg.e_count.x, y = cfg.e_count.y, w = 49 * cfg.e_count.size, h = 18 * cfg.e_count.size }
                    or { x = cfg.e_count.x, y = cfg.e_count.y, w = 37 * cfg.e_count.size, h = 9 * cfg.e_count.size },
                depth = 2,
                color_key = (cfg.e_count.colorkey and not cfg.use_shaders) and {
                    input = "#DDDDDD",
                    output = cfg.text_col,
                } or nil,
                shader = (cfg.e_count.colorkey and cfg.use_shaders) and "text" or nil,
            },
            cfg.tall_res[1], cfg.tall_res[2]
        )
    end

    -- thin mirrors
    if cfg.thin_pie.enabled then
        if cfg.thin_pie.colorkey then
            if cfg.use_shaders then
                helpers.res_mirror(
                    {
                        src = { x = cfg.thin_res[1] - 340, y = cfg.thin_res[2] - 406, w = 340, h = 178 },
                        dst = { x = cfg.thin_pie.x, y = cfg.thin_pie.y, w = 420 * cfg.thin_pie.size / 4, h = 423 * cfg.thin_pie.size / 4 },
                        depth = 2,
                        shader = "pie_chart",
                    },
                    cfg.thin_res[1], cfg.thin_res[2]
                )
            else
                for _, ck in ipairs(pie_colors) do
                    helpers.res_mirror(
                        {
                            src = { x = cfg.thin_res[1] - 340, y = cfg.thin_res[2] - 406, w = 340, h = 178 },
                            dst = { x = cfg.thin_pie.x, y = cfg.thin_pie.y, w = 420 * cfg.thin_pie.size / 4, h = 423 * cfg.thin_pie.size / 4 },
                            depth = 2,
                            color_key = ck,
                        },
                        cfg.thin_res[1], cfg.thin_res[2]
                    )
                end
            end
        else
            helpers.res_mirror(
                {
                    src = { x = cfg.thin_res[1] - 340, y = cfg.thin_res[2] - 406, w = 340, h = 221 },
                    dst = { x = cfg.thin_pie.x, y = cfg.thin_pie.y, w = 420 * cfg.thin_pie.size / 4, h = 273 * cfg.thin_pie.size / 4 },
                    depth = 2,
                },
                cfg.thin_res[1], cfg.thin_res[2]
            )
        end
    end

    percent_mirrors(cfg.thin_percent, cfg.thin_res[1] - 98, cfg.thin_res[2] - 221, cfg.thin_res)

    -- tall mirrors
    if cfg.tall_pie.enabled then
        if cfg.tall_pie.colorkey then
            if cfg.use_shaders then
                helpers.res_mirror(
                    {
                        src = { x = 44, y = 15978, w = 340, h = 178 },
                        dst = { x = cfg.tall_pie.x, y = cfg.tall_pie.y, w = 420 * cfg.tall_pie.size / 4, h = 423 * cfg.tall_pie.size / 4 },
                        depth = 2,
                        shader = "pie_chart",
                    },
                    cfg.tall_res[1], cfg.tall_res[2]
                )
            else
                for _, ck in ipairs(pie_colors) do
                    helpers.res_mirror(
                        {
                            src = { x = 44, y = 15978, w = 340, h = 178 },
                            dst = { x = cfg.tall_pie.x, y = cfg.tall_pie.y, w = 420 * cfg.tall_pie.size / 4, h = 423 * cfg.tall_pie.size / 4 },
                            depth = 2,
                            color_key = ck,
                        },
                        cfg.tall_res[1], cfg.tall_res[2]
                    )
                end
            end
        else
            helpers.res_mirror(
                {
                    src = { x = 44, y = 15978, w = 340, h = 221 },
                    dst = { x = cfg.tall_pie.x, y = cfg.tall_pie.y, w = 420 * cfg.tall_pie.size / 4, h = 273 * cfg.tall_pie.size / 4 },
                    depth = 2,
                },
                cfg.tall_res[1], cfg.tall_res[2]
            )
        end
    end

    percent_mirrors(cfg.tall_percent, 286, 16163, cfg.tall_res)

    -- normal res mirrors
    if cfg.pie_labels.enabled and cfg.use_shaders then
        local pl = cfg.pie_labels
        local src_h = pl.lines * 8 + 1
        local options = {
            src = { x = cfg.resolution[1] - 331, y = cfg.resolution[2] - 221, w = 140, h = src_h },
            dst = { x = pl.x, y = pl.y, w = 140 * pl.size, h = src_h * pl.size },
            depth = 3,
            shader = "pie_labels",
        }
        -- "resolution" isn't guaranteed to fire on startup, so check on load too
        local mirror = nil
        local update = function()
            local w, h = waywall.active_res()
            if w == 0 and h == 0 then
                mirror = mirror or waywall.mirror(options)
            elseif mirror then
                mirror:close()
                mirror = nil
            end
        end
        waywall.listen("load", update)
        waywall.listen("resolution", update)
    end

    helpers.res_mirror(
        {
            src = cfg.stretched_measure
                and { x = (cfg.tall_res[1] - 30) / 2, y = (cfg.tall_res[2] - 580) / 2, w = 30, h = 580 }
                or { x = (cfg.tall_res[1] - 60) / 2, y = (cfg.tall_res[2] - 580) / 2, w = 60, h = 580 },
            dst = { x = cfg.measuring_window.x, y = cfg.measuring_window.y, w = 70 * cfg.measuring_window.size, h = 40 * cfg.measuring_window.size },
            depth = 2,
        },
        cfg.tall_res[1], cfg.tall_res[2]
    )

    -- ==== IMAGES ====
    helpers.res_image(
        cfg.stretched_measure and stretched_overlay_path or overlay_path,
        {
            dst = { x = cfg.measuring_window.x, y = cfg.measuring_window.y, w = 70 * cfg.measuring_window.size, h = 40 * cfg.measuring_window.size },
            depth = 3,
        },
        cfg.tall_res[1], cfg.tall_res[2]
    )
    helpers.res_image(
        tall_overlay_path,
        {
            dst = { x = 0, y = 0, w = cfg.resolution[1], h = cfg.resolution[2] },
            depth = 1,
        },
        cfg.tall_res[1], cfg.tall_res[2]
    )
    helpers.res_image(
        wide_overlay_path,
        {
            dst = { x = 0, y = 0, w = cfg.resolution[1], h = cfg.resolution[2] },
            depth = 1,
        },
        cfg.wide_res[1], cfg.wide_res[2]
    )
    helpers.res_image(
        thin_overlay_path,
        {
            dst = { x = 0, y = 0, w = cfg.resolution[1], h = cfg.resolution[2] },
            depth = 1,
        },
        cfg.thin_res[1], cfg.thin_res[2]
    )

    -- ==== NINJABRAIN OVERLAY ====
    -- ninb_overlay.py listens to the Ninjabrain Bot API, draws the overlay to ninb_png_path
    -- and writes "<version> <width> <height>" to ninb_state_path
    if cfg.ninbot_overlay.enabled then
        local overlay = cfg.ninbot_overlay
        local runtime_dir = os.getenv("XDG_RUNTIME_DIR") or "/tmp"
        local ninb_state_path = runtime_dir .. "/waywall-ninb.txt"
        local ninb_png_path = runtime_dir .. "/waywall-ninb.png"
        local image = nil

        waywall.listen("load", function()
            -- waywall kills X11 windows opened before minecraft's, so wait for the game
            while not pcall(waywall.state) do
                waywall.sleep(100)
            end
            start_ninb()
            waywall.exec(string.format("python3 -I %sninb_overlay.py %s %s %d %s %d %d %s",
                waywall_config_path, ninb_state_path, ninb_png_path, overlay.size,
                overlay.opacity, overlay.predictions, overlay.show_throws and 1 or 0, overlay.reset_key or ""))

            local last = ""
            local was_generating = false
            while true do
                if overlay.reset_key then
                    local ok, game = pcall(waywall.state)
                    local generating = ok and (game.screen == "generating" or game.screen == "previewing")
                    if generating and not was_generating then
                        local pid_file = io.open(ninb_state_path .. ".pid", "r")
                        local pid = pid_file and pid_file:read("*n")
                        if pid_file then
                            pid_file:close()
                        end
                        if pid then
                            waywall.exec("kill -USR1 " .. pid)
                        end
                    end
                    was_generating = generating
                end

                local file = io.open(ninb_state_path, "r")
                local state = file and file:read("*a") or ""
                if file then
                    file:close()
                end
                if state ~= last then
                    last = state
                    if image then
                        image:close()
                        image = nil
                    end
                    local w, h = state:match("^%d+ (%d+) (%d+)")
                    if w then
                        image = waywall.image(ninb_png_path, {
                            dst = { x = overlay.x, y = overlay.y, w = tonumber(w), h = tonumber(h) },
                            depth = 10,
                        })
                    end
                end
                waywall.sleep(100)
            end
        end)
    end

    -- ==== PACEMAN ====
    if cfg.auto_launch_paceman then
        waywall.listen("load", function()
            if not is_pacem_running() then
                waywall.exec("java -jar " .. pacem_path .. " --nogui")
            end
        end)
    end

    -- ==== DEBUG TEXT ====
    waywall.listen("load", function()
        if cfg.debug_text then
            debug_text1 = waywall.text(debug_text,
                { x = 10, y = 10, color = "#FFFF00", size = 3 })
            debug_text2 = waywall.text(debug_text,
                { x = 11, y = 11, color = "#FFFF00", size = 3 })
            debug_text3 = waywall.text(debug_text,
                { x = 13, y = 13, color = "#000000", size = 3 })
            debug_text4 = waywall.text(debug_text,
                { x = 14, y = 14, color = "#000000", size = 3 })
        end
    end)

    -- ==== RESIZING STATES ====
    local thin_enable = function()
        thin_active = true
        if cfg.sens_change.enabled then
            set_sens(cfg.sens_change.normal)
        end
    end
    local tall_enable = function()
        if cfg.sens_change.enabled and not thin_active then
            set_sens(cfg.sens_change.tall)
        end
        thin_active = false
    end
    local wide_enable = function()
        if cfg.sens_change.enabled then
            set_sens(cfg.sens_change.normal)
        end
        thin_active = false
    end
    local res_disable = function()
        if cfg.sens_change.enabled then
            set_sens(cfg.sens_change.normal)
        end
        thin_active = false
    end

    -- ==== RESOLUTIONS ====
    local make_res = function(width, height, enable, disable)
        return function()
            local active_width, active_height = waywall.active_res()

            if active_width == width and active_height == height then
                if cfg.enable_resize_animations then
                    os.execute('echo "0x0" > ~/.resetti_state')
                    waywall.sleep(17)
                end
                waywall.set_resolution(0, 0)
                disable()
            else
                if cfg.enable_resize_animations then
                    os.execute(string.format('echo "%dx%d" > ~/.resetti_state', width, height))
                    waywall.sleep(17)
                end
                waywall.set_resolution(width, height)
                enable()
            end
        end
    end

    local resolutions = {
        thin = make_res(cfg.thin_res[1], cfg.thin_res[2], thin_enable, res_disable),
        tall = make_res(cfg.tall_res[1], cfg.tall_res[2], tall_enable, res_disable),
        wide = make_res(cfg.wide_res[1], cfg.wide_res[2], wide_enable, res_disable),
    }

    local function chat_mode_helper(body)
        return function()
            if not remaps_active then
                return false
            end
            return body()
        end
    end

    local function resize_helper(mode, run, ingame_only)
        local resize = chat_mode_helper(function()
            if mode.f3_safe and waywall.get_key("F3") then
                return false
            end
            return run()
        end)

        if ingame_only then
            return helpers.ingame_only(resize)
        end

        return resize
    end

    -- ==== KEYBINDS ====
    config.actions = {

        [cfg.thin.key] = resize_helper(cfg.thin, resolutions.thin, cfg.thin.ingame_only),
        [cfg.wide.key] = resize_helper(cfg.wide, resolutions.wide, cfg.wide.ingame_only),
        [cfg.tall.key] = resize_helper(cfg.tall, resolutions.tall, cfg.tall.ingame_only),

        [cfg.toggle_fullscreen_key] = chat_mode_helper(waywall.toggle_fullscreen),

        [cfg.launch_paceman_key] = chat_mode_helper(function()
            if paceman_text then return end
            if is_pacem_running() then
                print("Paceman Already Running")
                paceman_text = waywall.text("Paceman Already Running",
                    { x = 10, y = cfg.resolution[2] - 50, color = "#FFFFFF", size = 3 })
                waywall.sleep(1500)
                paceman_text:close()
                paceman_text = nil
            else
                waywall.exec("java -jar " .. pacem_path .. " --nogui")
                print("Paceman Running")
                paceman_text = waywall.text("Paceman Running",
                    { x = 10, y = cfg.resolution[2] - 50, color = "#FFFFFF", size = 3 })
                waywall.sleep(1500)
                paceman_text:close()
                paceman_text = nil
            end
        end),

        [cfg.toggle_ninbot_key] = chat_mode_helper(function()
            if not is_ninb_running() then
                show_ninb()
            else
                helpers.toggle_floating()
            end
        end),

        ["*-C"] = function()
            if waywall.get_key("F3") then
                if cfg.ninbot_overlay.enabled then
                    start_ninb()
                else
                    show_ninb()
                end
            end
            return false
        end,

        [cfg.toggle_remaps_key] = function()
            if rebind_text then
                rebind_text:close()
                rebind_text = nil
            end
            if remaps_active then
                remaps_active = false
                waywall.set_remaps({})

                if cfg.xkb_config.enabled then
                    waywall.set_keymap({
                        layout = nil,
                        rules = nil,
                        variant = nil,
                        options = nil,
                    })
                end

                rebind_text = waywall.text(cfg.remaps_text_config.text,
                    {
                        x = cfg.remaps_text_config.x,
                        y = cfg.remaps_text_config.y,
                        color = cfg.remaps_text_config.color,
                        size = cfg.remaps_text_config.size
                    })
            else
                remaps_active = true
                waywall.set_remaps(remaps)

                if cfg.xkb_config.enabled then
                    waywall.set_keymap({
                        layout = cfg.xkb_config.layout,
                        rules = cfg.xkb_config.rules,
                        variant = cfg.xkb_config.variant,
                        options = cfg.xkb_config.options
                    })
                end
            end
        end,

        ["Shift-I"] = chat_mode_helper(function()
            if keybinds_text then
                keybinds_text:close()
                keybinds_text = nil
                return false
            end
            keybinds_text = waywall.text(
                "KEYBINDS:\n" ..
                "Thin = " .. cfg.thin.key .. "\n" ..
                "Wide = " .. cfg.wide.key .. "\n" ..
                "Tall = " .. cfg.tall.key .. "\n" ..
                "Toggle Ninbot = " .. cfg.toggle_ninbot_key .. "\n" ..
                "Launch paceman = " .. cfg.launch_paceman_key .. "\n" ..
                "Fullscreen = " .. cfg.toggle_fullscreen_key .. "\n" ..
                "Chat Mode = " .. cfg.toggle_remaps_key .. "\n"
                ,
                { x = 10, y = 10, color = "#FFFFFF", size = 3 })
            if debug_text1 and debug_text2 and debug_text3 and debug_text4 then
                debug_text1:close()
                debug_text1 = nil
                debug_text2:close()
                debug_text2 = nil
                debug_text3:close()
                debug_text3 = nil
                debug_text4:close()
                debug_text4 = nil
            end
        end),

    }

    -- binds are matched against the system layout, so duplicate them for the russian one
    local ru_keys = {
        q = "Cyrillic_shorti", w = "Cyrillic_tse", e = "Cyrillic_u", r = "Cyrillic_ka", t = "Cyrillic_ie",
        y = "Cyrillic_en", u = "Cyrillic_ghe", i = "Cyrillic_sha", o = "Cyrillic_shcha", p = "Cyrillic_ze",
        a = "Cyrillic_ef", s = "Cyrillic_yeru", d = "Cyrillic_ve", f = "Cyrillic_a", g = "Cyrillic_pe",
        h = "Cyrillic_er", j = "Cyrillic_o", k = "Cyrillic_el", l = "Cyrillic_de", z = "Cyrillic_ya",
        x = "Cyrillic_che", c = "Cyrillic_es", v = "Cyrillic_em", b = "Cyrillic_i", n = "Cyrillic_te",
        m = "Cyrillic_softsign", apostrophe = "Cyrillic_e", grave = "Cyrillic_io",
    }
    local ru_actions = {}
    for bind, action in pairs(config.actions) do
        local prefix, key = bind:match("^(.*%-)([^%-]+)$")
        if not prefix then
            prefix, key = "", bind
        end
        local ru = ru_keys[key:lower()]
        if ru then
            ru_actions[prefix .. ru] = action
        end
    end
    for bind, action in pairs(ru_actions) do
        config.actions[bind] = action
    end

    require("extras")(config)

    return config
end
