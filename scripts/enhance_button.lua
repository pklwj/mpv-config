-- 视频增强状态灯按钮（配合 script-opts/uosc.conf 的 controls 里 button:enhance 使用）
-- 作用：监听 glsl-shaders / interpolation / vf，只要任一处于开启状态，就把控制栏按钮点亮；
--       点击按钮 = 弹出「视频增强」子菜单（command 由本脚本下发给 uosc 的托管按钮）。
-- 注：按钮的图标 / 高亮 / 提示文字全部通过 uosc 的 set-button 消息下发。

local BUTTON = 'enhance'
local SUBMENU = '视频增强'

local function json_escape(s)
	return (tostring(s):gsub('[%c\\"]', function(c)
		if c == '"' then return '\\"' end
		if c == '\\' then return '\\\\' end
		return string.format('\\u%04x', c:byte())
	end))
end

-- 是否处于「有增强生效」状态：着色器链非空 / 插帧开 / vf 滤镜非空
local function is_active()
	local shaders = mp.get_property_native('glsl-shaders') or {}
	for _, s in ipairs(shaders) do
		if type(s) == 'string' and s ~= '' then return true end
	end
	if mp.get_property('interpolation') == 'yes' then return true end
	local vf = mp.get_property_native('vf') or {}
	return #vf > 0
end

local function update()
	local active = is_active()
	local tooltip = active and '视频增强（已开启）' or '视频增强'
	local json = string.format(
		'{"icon":"auto_awesome","active":%s,"command":"%s","tooltip":"%s"}',
		active and 'true' or 'false',
		json_escape('script-message-to uosc show-submenu ' .. SUBMENU),
		json_escape(tooltip)
	)
	mp.commandv('script-message-to', 'uosc', 'set-button', BUTTON, json)
end

mp.observe_property('glsl-shaders', 'native', update)
mp.observe_property('interpolation', 'string', update)
mp.observe_property('vf', 'native', update)

mp.register_event('file-loaded', function() mp.add_timeout(0.1, update) end)
-- 本脚本按文件名排在 uosc 之前加载，uosc 还没注册 set-button 时先发会丢；延迟补发几次兜底
mp.add_timeout(0.5, update)
mp.add_timeout(2.0, update)
