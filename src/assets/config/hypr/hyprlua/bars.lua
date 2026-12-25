local home = os.getenv("HOME") or ""
local data = home .. "/.local/share/lickintosh/"

local function exists(path)
    local f = io.open(path, "r")
    if f then
        f:close()
        return true
    end
    return false
end

local script = debug.getinfo(1, "S").source:sub(2):match("(.*/)") or "./"

local function buttons(mode)
    hl.exec_cmd("sh '" .. script .. "app-buttons.sh' " .. mode)
end

local function settings()
    local values = { enabled = "1", right = "0" }
    local f = io.open(home .. "/.config/lickintosh/bars.conf", "r")
    if f then
        for line in f:lines() do
            local key, value = line:match("^(%a+)=(%d)$")
            if key then
                values[key] = value
            end
        end
        f:close()
    end
    return values
end

local options = settings()

if not exists(data .. "hyprpm-managed") then
    hl.on("hyprland.start", function()
        hl.exec_cmd("sh -c 'PATH=\"$HOME/.local/share/lickintosh/hyprpm-bin:$PATH\" hyprpm reload -n'")
    end)
end

hl.on("hyprland.start", function()
    hl.exec_cmd("sh -c 'sleep 15; hyprctl plugin list | grep -qi lickintosh_bars || sh \"$0\" on' '" .. script .. "app-buttons.sh'")
end)

if not (hl.plugin and hl.plugin.hyprbars) then
    return
end

if options.enabled == "0" then
    buttons("on")
    hl.config({ plugin = { hyprbars = { enabled = false } } })
    return
end

buttons("off")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")

hl.config({
    plugin = {
        hyprbars = {
            bar_height = 30,
            bar_color = "rgb(2a2a2c)",
            bar_blur = true,
            bar_text_font = "SF Pro Text",
            ["col.text"] = "rgb(e6e6e8)",
            bar_text_size = 11,
            bar_text_weight = "semibold",
            bar_text_align = "center",
            bar_buttons_alignment = options.right == "1" and "right" or "left",
            enabled = true,
            bar_padding = 12,
            bar_button_padding = 8,
            bar_part_of_window = true,
            bar_precedence_over_border = true,
            icon_on_hover = true,
            on_double_click = [[hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" })']],
        },
    },
})

if hl.get_config("plugin.hyprbars.bar_color_auto") ~= nil then
    hl.config({ plugin = { hyprbars = { bar_color_auto = true } } })
end

local function button(color, icon, action)
    hl.plugin.hyprbars.add_button({ bg_color = color, fg_color = "rgb(4a2a10)", size = 12, icon = icon, action = action })
end

button("rgb(ff5f57)", "✕", "hyprctl dispatch 'hl.dsp.window.close()'")
button("rgb(febc2e)", "−", [[hyprctl dispatch 'hl.dsp.event("lickintosh-minimize")']])
button("rgb(28c840)", "+", [[hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" })']])

hl.window_rule({ name = "lickintosh-sans-barre", match = { class = "^(org\\.quickshell|lickintosh-finder.*)$" }, ["hyprbars:no_bar"] = "1" })
