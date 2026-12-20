local wezterm = require("wezterm")
local action = wezterm.action

local ssh_domains = {
	{
		name = "gmk",
		remote_address = "gmk",
	},
}

local unix_domains = { { name = "unix" } }

local keys = {
	-- CMD + w: Close tab.
	{
		key = "w",
		mods = "CMD",
		action = action.CloseCurrentTab({ confirm = false }),
	},
	-- Alt + h: Horizontal split(Left/Right).
	{
		key = "h",
		mods = "ALT",
		action = action.SplitHorizontal({ domain = "CurrentPaneDomain" }),
	},
	-- Alt + v: Vertical split(Top/Bottom).
	{
		key = "v",
		mods = "ALT",
		action = action.SplitVertical({ domain = "CurrentPaneDomain" }),
	},
}

local config = {}
if wezterm.config_builder then
	config = wezterm.config_builder()
end

-- color_scheme
config.color_scheme = "Catppuccin Frappe"
-- end

-- window size
config.initial_cols = 110
config.initial_rows = 35
-- font
config.font = wezterm.font("UDEV Gothic 35NF")
config.font_size = 14
config.use_ime = true
-- 描画は WebGpu で行う (既定の OpenGL だと Intel Iris Xe でブロックノイズが出る)
config.front_end = "WebGpu"
-- window background
config.window_background_opacity = 0.8
config.macos_window_background_blur = 10
config.send_composed_key_when_left_alt_is_pressed = true
-- ssh, unix domain
config.ssh_domains = ssh_domains
config.unix_domains = unix_domains
config.default_gui_startup_args = { "connect", "unix" }
-- keys
config.keys = keys
-- wayland config(arch linux, manjaro linux)
config.enable_wayland = false
-- windows: cmd.exe ではなく PowerShell 7 を使う
if wezterm.target_triple:find("windows") then
	config.default_prog = { "pwsh.exe", "-NoLogo" }
end

return config
