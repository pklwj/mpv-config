-- 精简信息 OSD（按 t 切换；完整的 stats.lua 改绑 Shift+t）
-- 只显示 5 行：片源 / 输出 / 屏幕 / 增强 / 解码
-- 数据来源均为 mpv 原生属性：
--   video-params(v.w/h) / video-target-params(w/h 屏幕输出尺寸) / video-out-params(滤镜后尺寸)
--   container-fps / estimated-vf-fps / display-fps / estimated-display-fps / vsync-ratio
--   decoder-frame-drop-count / frame-drop-count / glsl-shaders / interpolation /
--   tscale / tscale-blur / vf / current-tracks/video / hwdec-current / video-bitrate

local overlay = mp.create_osd_overlay('ass-events')
local timer = nil
local visible = false

-- 把 input.conf 里 Anime4K 各档的 shader 链（去 Anime4K_ 前缀、按字母排序）映射成档位名
local ANIME4K = {
	["AutoDownscalePre_x2,AutoDownscalePre_x4,Clamp_Highlights,Restore_CNN_VL,Upscale_CNN_x2_M,Upscale_CNN_x2_VL"] = "Anime4K Mode A (HQ)",
	["AutoDownscalePre_x2,AutoDownscalePre_x4,Clamp_Highlights,Restore_CNN_Soft_VL,Upscale_CNN_x2_M,Upscale_CNN_x2_VL"] = "Anime4K Mode B (HQ)",
	["AutoDownscalePre_x2,AutoDownscalePre_x4,Clamp_Highlights,Upscale_CNN_x2_M,Upscale_Denoise_CNN_x2_VL"] = "Anime4K Mode C (HQ)",
	["AutoDownscalePre_x2,AutoDownscalePre_x4,Clamp_Highlights,Restore_CNN_M,Restore_CNN_VL,Upscale_CNN_x2_M,Upscale_CNN_x2_VL"] = "Anime4K Mode A+A (HQ)",
	["AutoDownscalePre_x2,AutoDownscalePre_x4,Clamp_Highlights,Restore_CNN_Soft_M,Restore_CNN_Soft_VL,Upscale_CNN_x2_M,Upscale_CNN_x2_VL"] = "Anime4K Mode B+B (HQ)",
	["AutoDownscalePre_x2,AutoDownscalePre_x4,Clamp_Highlights,Restore_CNN_M,Upscale_CNN_x2_M,Upscale_Denoise_CNN_x2_VL"] = "Anime4K Mode C+A (HQ)",
	["AutoDownscalePre_x2,AutoDownscalePre_x4,Clamp_Highlights,Restore_CNN_M,Upscale_CNN_x2_M,Upscale_CNN_x2_S"] = "Anime4K Mode A (Fast)",
	["AutoDownscalePre_x2,AutoDownscalePre_x4,Clamp_Highlights,Restore_CNN_Soft_M,Upscale_CNN_x2_M,Upscale_CNN_x2_S"] = "Anime4K Mode B (Fast)",
	["AutoDownscalePre_x2,AutoDownscalePre_x4,Clamp_Highlights,Upscale_CNN_x2_S,Upscale_Denoise_CNN_x2_M"] = "Anime4K Mode C (Fast)",
	["AutoDownscalePre_x2,AutoDownscalePre_x4,Clamp_Highlights,Restore_CNN_M,Restore_CNN_S,Upscale_CNN_x2_M,Upscale_CNN_x2_S"] = "Anime4K Mode A+A (Fast)",
	["AutoDownscalePre_x2,AutoDownscalePre_x4,Clamp_Highlights,Restore_CNN_Soft_M,Restore_CNN_Soft_S,Upscale_CNN_x2_M,Upscale_CNN_x2_S"] = "Anime4K Mode B+B (Fast)",
	["AutoDownscalePre_x2,AutoDownscalePre_x4,Clamp_Highlights,Restore_CNN_S,Upscale_CNN_x2_S,Upscale_Denoise_CNN_x2_M"] = "Anime4K Mode C+A (Fast)",
	["Darken_HQ,Deblur_DoG,Denoise_Bilateral_Mode,Thin_HQ"] = "A4K-DTDD",
}

local CODEC = {
	h264 = "H.264", hevc = "HEVC", av1 = "AV1", vp9 = "VP9", vp8 = "VP8",
	mpeg4 = "MPEG-4", mpeg2video = "MPEG-2", vc1 = "VC-1", prores = "ProRes",
}

local function num(p) return mp.get_property_number(p) end
local function str(p) return mp.get_property(p) end

local function pretty_shader(name)
	if name:match("^FSRCNNX_x2_2_12") then return "FSRCNNX/2x2" end
	if name:match("^FSRCNNX_x2_8_") then return "FSRCNNX/2x8" end
	if name:match("^FSRCNNX_x2_16") then return "FSRCNNX/2x16" end
	if name:match("^FSRCNNX_x2_56") then return "FSRCNNX/2x56" end
	if name == "KrigBilateral" then return "Krig" end
	if name:match("^SSimSuperRes") then return "SSimSuperRes" end
	if name:match("^CuNNy%-") then return "CuNNy/" .. name:gsub("^CuNNy%-", "") end
	if name:match("^ArtCNN_") then return "ArtCNN/" .. name:gsub("^ArtCNN_", "") end
	return name
end

local function shader_label()
	local list = mp.get_property_native("glsl-shaders") or {}
	local bases = {}
	for _, s in ipairs(list) do
		if type(s) == "string" and s ~= "" then
			local b = s:match("([^/\\]+)$") or s
			bases[#bases + 1] = (b:gsub("%.glsl$", ""))
		end
	end
	if #bases == 0 then return "无" end

	-- 先按 Anime4K 组合查档位名（去掉 Anime4K_ 前缀、排序后拼接）
	local sig = {}
	for i, b in ipairs(bases) do sig[i] = (b:gsub("^Anime4K_", "")) end
	table.sort(sig)
	local hit = ANIME4K[table.concat(sig, ",")]
	if hit then return hit end

	local names = {}
	for _, b in ipairs(bases) do names[#names + 1] = pretty_shader(b) end
	if #names > 3 then
		return table.concat(names, " + ", 1, 3) .. " +" .. (#names - 3)
	end
	return table.concat(names, " + ")
end

local function interp_label()
	if str("interpolation") ~= "yes" then return "关" end
	local ts = str("tscale") or ""
	local blur = num("tscale-blur") or 0
	if ts == "sphinx" then return "动漫 Anime" end
	if ts == "bicubic" and blur < 0 then return "极致丝滑 Smooth" end
	if ts == "oversample" then return "电影 Movie" end
	return string.format("%s (blur %.2f)", ts, blur)
end

local VF_LABELS = {
	["SVP_60.vpy"] = "SVP 补帧 60",
	["SVP_120.vpy"] = "SVP 补帧 120",
	["RIFE_DML_60.vpy"] = "RIFE 补帧 60",
	["RIFE_DML_120.vpy"] = "RIFE 补帧 120",
}

local function vf_label()
	local vf = mp.get_property_native("vf") or {}
	local names = {}
	for _, f in ipairs(vf) do
		if f.name then
			local p = (type(f.params) == "table" and f.params.file) or ""
			local base = tostring(p):match("([^/\\]+)$")
			if base and VF_LABELS[base] then
				names[#names + 1] = VF_LABELS[base]
			elseif f.name == "vapoursynth" and base then
				names[#names + 1] = "vapoursynth " .. base
			else
				names[#names + 1] = (f.label and ("@" .. f.label .. ":") or "") .. f.name
			end
		end
	end
	if #names == 0 then return nil end
	return table.concat(names, " + ")
end

local function fmt_fps(v)
	if not v or v <= 0 then return nil end
	return string.format("%.2f fps", v)
end

local function fmt_hz(v)
	if not v or v <= 0 then return nil end
	return string.format("%.1f Hz", v)
end

local function fmt_bitrate(b)
	if not b or b <= 0 then return nil end
	if b >= 1e6 then return string.format("%.1f Mbps", b / 1e6) end
	return string.format("%d kbps", math.floor(b / 1000 + 0.5))
end

local function build_rows()
	local rows = {}
	local v = mp.get_property_native("video-params")
	if not v or not v.w or not v.h then
		return { { "信息", "未加载视频" } }
	end
	local sw, sh = v.w, v.h

	-- 1) 片源：片源分辨率 + 标称帧率（container-fps；没有时退回实测）
	local cfps = num("container-fps")
	local efps = num("estimated-vf-fps")
	local fps_s
	if cfps then
		fps_s = "标称 " .. fmt_fps(cfps)
	elseif efps then
		fps_s = "实测 " .. fmt_fps(efps)
	else
		fps_s = "帧率未知"
	end
	rows[#rows + 1] = { "片源", string.format("%d×%d · %s", sw, sh, fps_s) }

	-- 2) 输出：屏幕目标尺寸（video-target-params）+ 放大倍数 + 窗口/全屏 + 实测播出帧率
	local t = mp.get_property_native("video-target-params") or {}
	local o = mp.get_property_native("video-out-params") or {}
	local tw, th = t.w, t.h
	if (not tw or not th) and o.dw and o.dh then tw, th = o.dw, o.dh end
	if tw and th and th > 0 then
		local scale = th / sh
		local fs = mp.get_property_native("fullscreen")
		local out_s = string.format("%d×%d（%.2f× %s）", tw, th, scale, fs and "全屏" or "窗口")
		if o.dw and o.dh and (o.dw ~= sw or o.dh ~= sh) then
			out_s = out_s .. string.format(" · 滤镜后 %d×%d", o.dw, o.dh)
		end
		-- 实测播出帧率 = estimated-vf-fps（mpv 文档：滤镜输出帧率）
		if efps then
			out_s = out_s .. " · 实测 " .. fmt_fps(efps)
		end
		rows[#rows + 1] = { "输出", out_s }
	else
		rows[#rows + 1] = { "输出", "未知" }
	end

	-- 3) 屏幕：刷新率 + VSync 倍数 + 丢帧（解码/输出）
	local hz = fmt_hz(num("estimated-display-fps") or num("display-fps"))
	local vr = num("vsync-ratio")
	local dd = num("decoder-frame-drop-count") or 0
	local od = num("frame-drop-count") or 0
	local parts = {}
	if hz then parts[#parts + 1] = hz end
	parts[#parts + 1] = vr and string.format("VSync %.1f", vr) or "VSync —"
	parts[#parts + 1] = string.format("丢帧 %d/%d", dd, od)
	rows[#rows + 1] = { "屏幕", table.concat(parts, " · ") }

	-- 4) 增强：shader 档位 + 插帧档位 + vf 滤镜
	local enh = shader_label() .. " · 插帧 " .. interp_label()
	local vfs = vf_label()
	if vfs then enh = enh .. " · vf " .. vfs end
	rows[#rows + 1] = { "增强", enh }

	-- 5) 解码：编码 + 硬解 + 码率
	local tr = mp.get_property_native("current-tracks/video") or {}
	local dec = {}
	if tr.codec then dec[#dec + 1] = CODEC[tr.codec] or tr.codec:upper() end
	local hw = str("hwdec-current")
	if hw and hw ~= "" and hw ~= "no" then
		dec[#dec + 1] = "硬解 " .. hw
	else
		dec[#dec + 1] = "软解"
	end
	local br = fmt_bitrate(num("video-bitrate"))
	if br then dec[#dec + 1] = br end
	rows[#rows + 1] = { "解码", table.concat(dec, " · ") }

	return rows
end

local function render()
	local od = mp.get_property_native("osd-dimensions") or {}
	local w = od.w or 1920
	local h = od.h or 1080
	local fs = math.max(12, math.floor(h * 0.028 + 0.5))
	local margin = math.floor(fs * 0.9)

	local lines = {}
	for _, row in ipairs(build_rows()) do
		lines[#lines + 1] = string.format("{\\c&HBFBFBF&}%s{\\c&HFFFFFF&}  %s", row[1], row[2])
	end

	overlay.res_x = w
	overlay.res_y = h
	overlay.data = string.format(
		"{\\an7\\pos(%d,%d)\\fs%d\\bord%d\\shad0}%s",
		margin, margin, fs, math.max(1, math.floor(fs / 14)),
		table.concat(lines, "\\N")
	)
	overlay:update()
end

local function hide()
	visible = false
	if timer then
		timer:kill()
		timer = nil
	end
	overlay:remove()
end

local function show()
	visible = true
	render()
	if not timer then
		timer = mp.add_periodic_timer(0.5, function()
			if visible then render() end
		end)
	end
end

local function toggle()
	if visible then hide() else show() end
end

mp.register_script_message("toggle", toggle)
mp.register_event("end-file", function() if visible then hide() end end)
