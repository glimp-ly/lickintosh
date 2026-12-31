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

if exists(data .. "hyprpm-managed") then
    hl.on("hyprland.start", function()
        hl.exec_cmd("sh -c 'PATH=\"$HOME/.local/share/lickintosh/hyprpm-bin:$PATH\" hyprpm reload -n'")
    end)
elseif exists(data .. "plugins/lickintosh_capture.so") then
    hl.plugin.load(data .. "plugins/lickintosh_capture.so")
end

local capture = hl.plugin and hl.plugin.lickintosh_capture
if capture and capture.scale then
    local settings = { scale = 1, max_fps = 0 }
    local f = io.open(home .. "/.config/lickintosh/capture.conf", "r")
    if f then
        for key, value in f:read("a"):gmatch("([%w_]+)=(%d+)") do
            settings[key] = tonumber(value)
        end
        f:close()
    end
    capture.scale(settings.scale)
    capture.max_fps(settings.max_fps)
end

if exists(data .. "plugins/hymission.so") then
    hl.plugin.load(data .. "plugins/hymission.so")
end

local mission = hl.plugin and hl.plugin.hymission
if mission then
    hl.config({
        plugin = {
            hymission = {
                workspace_strip_anchor = "top",
                hide_bar_when_strip = 1,
                workspace_strip_force_show = 1,
                backdrop_blur = 1,
                backdrop_color = "rgba(00000040)",
                workspace_strip_background_color = "rgba(1e1e1e4d)",
                workspace_strip_active_color = "rgba(ffffff38)",
                workspace_strip_inactive_color = "rgba(ffffff1f)",
                focus_selected_color = "rgba(0a84fff2)",
                workspace_strip_new_color = "rgba(ffffff1f)",
                workspace_strip_empty_color = "rgba(ffffff14)",
            },
        },
    })
    hl.bind("CTRL + SUPER + up", function() mission.toggle("onlycurrentworkspace") end)
    hl.bind("CTRL + SUPER + down", function() mission.toggle("forceall") end)
    hl.bind("CTRL + SUPER + S", function() mission.stage_toggle() end)
    mission.gesture({ fingers = 3, direction = "vertical", action = "toggle", args = "onlycurrentworkspace" })
end
