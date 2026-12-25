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
