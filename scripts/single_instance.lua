-- single_instance.lua — 只允许一个 mpv 播放实例
-- 原理：第一个启动的 mpv 在脚本加载时创建命名管道（input-ipc-server）；
--       之后启动的 mpv 尝试连接该管道，连上就说明已有实例在跑，
--       于是把要播放的文件通过 IPC 发给它，然后自己退出。
--       管道随主实例退出/崩溃自动销毁，不会留下过期锁。

local mp = require 'mp'
local msg = require 'mp.msg'
local opts = require 'mp.options'
local utils = require 'mp.utils'

-- 只支持 Windows：下面用 io.open 以写模式探测/写入命名管道，Windows 命名管道可以这样用；
-- Linux 的 input-ipc-server 是 Unix domain socket，open(2) 对其返回 ENXIO，探测永远失败，
-- 且 FILE* 无法写 socket（没有 connect），所以非 Windows 平台直接不启用本脚本。
if package.config:sub(1, 1) ~= '\\' then
    return
end

local o = {
    -- 管道名：同一时间只允许一个使用该名字的 mpv 实例
    pipe_name = 'mpv-kk-single',
    -- 第二个实例打开文件时的动作：
    -- replace（替换当前播放）/ append-play（排队到下一首）/ append（仅加入列表）
    loadfile_mode = 'replace',
    -- 第二个实例转发时，若同目录同类型文件超过这个数量，不再整目录展开（只转交所选文件）。
    -- 实测：一次性向主实例 IPC 灌 150~600 条 loadfile 会让主实例处理约 59 条后停滞、第二实例退不出；
    -- 50 条以内正常。故阈值取 50，超过就只转交所选文件。
    max_siblings = 50,
}
opts.read_options(o, 'single_instance')

local is_windows = package.config:sub(1, 1) == '\\'
local pipe_path = is_windows and ('\\\\.\\pipe\\' .. o.pipe_name) or ('/tmp/' .. o.pipe_name)

-- 把字符串转成 JSON 字符串字面量（路径里的反斜杠和引号要转义）
local function json_quote(s)
    s = s:gsub('[%z\1-\31\\"]', function(c)
        if c == '\\' then
            return '\\\\'
        elseif c == '"' then
            return '\\"'
        else
            return string.format('\\u%04x', c:byte())
        end
    end)
    return '"' .. s .. '"'
end

-- 把相对路径转成绝对路径：第二个实例的 cwd 可能和主实例不同
local function to_absolute(path)
    if path:find('^%a[%w+.-]*://') or (is_windows and path:match('^%a:')) then
        return path
    end
    if is_windows and (path:sub(1, 2) == '\\\\' or path:sub(1, 2) == '//') then
        return path
    end
    if not is_windows and path:sub(1, 1) == '/' then
        return path
    end
    local cwd = mp.get_property('working-directory')
    if cwd and cwd ~= '' then
        return cwd:gsub('[\\/]+$', '') .. (is_windows and '\\' or '/') .. path
    end
    return path
end

-- 目标文件所属的类型扩展名表（对应 mpv 的 --video-exts / --audio-exts / --image-exts），
-- 与 autocreate-playlist=same 的语义一致：同类型后缀都算（比如 mp4 和 mkv 都算视频）。
local function category_exts(ext)
    for _, cat in ipairs({'video', 'audio', 'image', 'archive', 'playlist'}) do
        local list = mp.get_property('options/' .. cat .. '-exts') or ''
        for e in list:gmatch('[^%s,]+') do
            if e:lower() == ext then
                local set = {}
                for e2 in list:gmatch('[^%s,]+') do
                    set[e2:lower()] = true
                end
                return set
            end
        end
    end
    return nil
end

-- 目录里与 path 同类型后缀的文件（按文件名排序），用于配合 autocreate-playlist=same。
-- 为什么需要：IPC 的 loadfile 命令不会触发 autocreate-playlist（实测 playlist 被清空成单文件），
-- 所以第二个实例双击文件转发时，得自己把同目录同类型文件一起发过去，才能"播完自动下一集"。
local function sibling_files(path)
    local autocreate = mp.get_property('options/autocreate-playlist') or 'no'
    if autocreate ~= 'same' then
        return {}
    end
    -- 只处理本地普通文件：带协议的 URL、相对路径都不展开
    if path:find('^%a[%w+.-]*://') then
        return {}
    end
    local sep_pos = path:match('^.*()[/\\]')
    if not sep_pos then
        return {}
    end
    local dir = path:sub(1, sep_pos - 1)
    local fname = path:sub(sep_pos + 1)
    local ext = fname:match('%.([^%.]+)$')
    if not ext then
        return {}
    end
    ext = ext:lower()
    local matched = category_exts(ext) or { [ext] = true } -- 不在任何列表里：退回只认同后缀
    local ok, entries = pcall(utils.readdir, dir, 'files')
    if not ok or type(entries) ~= 'table' then
        return {}
    end
    local siblings = {}
    for _, name in ipairs(entries) do
        local e = name:match('%.([^%.]+)$')
        if name ~= fname and e and matched[e:lower()] then
            siblings[#siblings + 1] = name
        end
    end
    if #siblings > o.max_siblings then
        msg.info(('同目录同类文件 %d 个，超过上限 %d：不展开同目录列表，只转交所选文件'):format(#siblings, o.max_siblings))
        return {}
    end
    table.sort(siblings)
    local out = {}
    for i, name in ipairs(siblings) do
        out[i] = dir .. (is_windows and '\\' or '/') .. name
    end
    return out
end

-- 收集本次启动要播放的文件：拖入多个文件时，第一个替换当前播放，其余追加到列表
local function collect_files()
    local path = mp.get_property('path')
    if not path or path == '' then
        return {}
    end
    local files, seen = {}, {}
    local ok, playlist = pcall(mp.get_property_native, 'playlist')
    if ok and type(playlist) == 'table' then
        for _, item in ipairs(playlist) do
            local filename = item.filename
            if type(filename) == 'string' and filename ~= '' and not seen[filename] then
                seen[filename] = true
                files[#files + 1] = to_absolute(filename)
            end
        end
    end
    if #files == 0 then
        files[1] = to_absolute(path)
    end
    return files
end

-- 脚本加载时判定自己是主实例还是第二个实例：
-- 以写模式打开命名管道成功 => 已有实例在监听；把连接留着，等 start-file 时发文件
local pipe_handle = io.open(pipe_path, 'wb')

if not pipe_handle then
    -- 没有已存在的实例：自己当主实例，创建 IPC 管道
    local ok = pcall(mp.set_property, 'input-ipc-server', pipe_path)
    if ok then
        msg.info('作为主实例运行，IPC 管道：' .. pipe_path)
    else
        msg.warn('无法创建 IPC 管道 ' .. pipe_path .. '，单实例功能不可用')
    end
else
    -- 已有实例在运行
    local handled = false
    mp.register_event('start-file', function()
        -- 只处理一次：转发后本实例若在退出前又加载了下一个文件（同目录的后续图片），
        -- start-file 会再次触发，此时 pipe_handle 已关闭，必须直接忽略（否则索引 nil 报错）
        if handled then
            return
        end
        handled = true
        local files = collect_files()
        if #files == 0 then
            -- 没有任何文件可转交：直接退出，避免留下第二个空窗口
            pipe_handle:close()
            pipe_handle = nil
            mp.commandv('quit')
            return
        end

        -- 单个文件时，若主实例配置了 autocreate-playlist=same，把同目录同后缀文件一并转发
        if #files == 1 then
            for _, f in ipairs(sibling_files(files[1])) do
                files[#files + 1] = f
            end
        end

        msg.info('已有 mpv 实例在运行，转交文件后退出：' .. table.concat(files, ', '))
        local sent = true
        for i, file in ipairs(files) do
            local mode = (i == 1) and o.loadfile_mode or 'append'
            local line = '{"command":["loadfile",' .. json_quote(file) .. ',' .. json_quote(mode) .. ']}\n'
            local ok, err = pipe_handle:write(line)
            if not ok then
                msg.error('转发失败：' .. tostring(err))
                sent = false
                break
            end
        end
        pipe_handle:close()
        pipe_handle = nil

        if sent then
            mp.commandv('quit')
        else
            -- 主实例恰好退出了：自己接手成为主实例，继续正常播放
            msg.info('转为独立实例，IPC 管道：' .. pipe_path)
            mp.set_property('input-ipc-server', pipe_path)
        end
    end)
end
