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

if exists(data .. "plugins/hyprsnapedge.so") then
    hl.plugin.load(data .. "plugins/hyprsnapedge.so")
end

local snap = hl.plugin and hl.plugin.hyprsnapedge
if snap then
    local function zone_rect(monitor, name)
        if not monitor or name == "none" then
            return nil
        end
        local scale = monitor.scale or 1
        local reserved = monitor.reserved or {}
        local x = monitor.x + (reserved.left or 0) + 8
        local y = monitor.y + (reserved.top or 0) + 8
        local w = math.floor(monitor.width / scale) - (reserved.left or 0) - (reserved.right or 0) - 16
        local h = math.floor(monitor.height / scale) - (reserved.top or 0) - (reserved.bottom or 0) - 16
        local half_w, half_h = math.floor((w - 8) / 2), math.floor((h - 8) / 2)
        local right, bottom = x + w - half_w, y + h - half_h
        local zones = {
            top = { x, y, w, h },
            left = { x, y, half_w, h },
            right = { right, y, half_w, h },
            tl = { x, y, half_w, half_h },
            tr = { right, y, half_w, half_h },
            bl = { x, bottom, half_w, half_h },
            br = { right, bottom, half_w, half_h },
        }
        local z = zones[name]
        return z and { x = z[1], y = z[2], w = z[3], h = z[4] } or nil
    end

    hl.on("hyprsnapedge.zone", function(_, monitor, name)
        local r = zone_rect(monitor, name)
        if r then
            snap.preview(monitor.name, r.x, r.y, r.w, r.h)
        else
            snap.preview_off()
        end
    end)

    hl.on("hyprsnapedge.drop", function(window, monitor, name)
        local r = zone_rect(monitor, name)
        if r and window then
            hl.dispatch(hl.dsp.window.resize({ x = r.w, y = r.h, window = window }))
            hl.dispatch(hl.dsp.window.move({ x = r.x, y = r.y, window = window }))
        end
    end)
end
