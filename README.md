# mpv-config

Windows 便携版 mpv（mpv-x86_64-v3，2026-11-10 git 构建）的个人配置，外加一份 Linux 通用配置；内容对应 `portable_config/`。

## 目录结构

```
mpv.conf                     Windows 主配置（vo=gpu-next / d3d11va / d3d11 / display-resample / 自动播放列表 / 字幕匹配 / 截图 PNG 等）
linux/mpv.conf               Linux 主配置（与根 mpv.conf 同源：不写 gpu-api、hwdec=auto-safe、thumbfast 走 PATH）
input.conf                   鼠标与按键绑定（左键暂停、Ctrl+滚轮缩放）
script-opts/
  uosc.conf                  uosc 界面配置（中文字体、时间轴、控件）
  single_instance.conf       单实例脚本配置（命名管道 mpv-kk-single，默认 replace；仅 Windows 生效）
  thumbfast.conf             时间轴缩略图配置（mpv_path 是 Windows 路径，Linux 由 linux/mpv.conf 覆盖）
  stats.conf                 信息统计（i 键）字号
scripts/
  uosc/                      uosc 界面脚本（附 ziggy 二进制与语言包）
  single_instance.lua        单实例 + 同目录自动排队（非 Windows 平台直接不启用）
  thumbfast.lua              缩略图生成
fonts/
  LXGWWenKai-{Regular,Medium}.ttf   霞鹜文楷，osd-font=LXGW WenKai Medium
  uosc_icons.otf / uosc_textures.ttf uosc 自带图标与纹理
```

## 用法

### Windows 便携版

把仓库内容放到 `mpv.exe` 同级的 `portable_config/` 目录下（`linux/` 目录留着无害），mpv 启动时自动加载根 `mpv.conf`。

### Linux（Wayland）

仓库根 `mpv.conf` 里的 `gpu-api=d3d11`、`hwdec=d3d11va` 是 Windows 专用，Linux 直接用会起不来；Linux 请用 `linux/mpv.conf`。推荐把仓库 clone 到 `~/mpv-config`，再用符号链接挂进 `~/.config/mpv/`（不改动仓库，也不复制）：

```sh
git clone https://github.com/pklwj/mpv-config ~/mpv-config
mkdir -p ~/.config/mpv
ln -sf ~/mpv-config/linux/mpv.conf   ~/.config/mpv/mpv.conf
ln -sf ~/mpv-config/input.conf       ~/.config/mpv/input.conf
ln -sf ~/mpv-config/script-opts      ~/.config/mpv/script-opts
ln -sf ~/mpv-config/scripts          ~/.config/mpv/scripts
ln -sf ~/mpv-config/fonts            ~/.config/mpv/fonts
```

Linux 版相对 Windows 版的全部差异（都在 `linux/mpv.conf` 里，带注释）：

| 项 | Windows（根 mpv.conf） | Linux（linux/mpv.conf） | 原因 |
| --- | --- | --- | --- |
| `gpu-api` | `d3d11` | 不写（auto） | mpv 手册：`d3d11` 上下文是 Win32 专用 |
| `hwdec` | `d3d11va` | `auto-safe` | 手册：`d3d11va` 仅 Windows 8+；`auto-safe` 按白名单自动选（AMD/Intel→vaapi，NVIDIA→nvdec） |
| thumbfast 的 `mpv_path` | `script-opts/thumbfast.conf` 里的 `C:\Users\kk\...\mpv.exe` | `script-opt=thumbfast-mpv_path=mpv` | Linux 走 PATH 找 `mpv` |
| `single_instance.lua` | 启用 | 脚本开头平台判断后直接 `return` | 探测依赖 Windows 命名管道，Linux 的 Unix socket 上 `open(2)` 返回 ENXIO，功能必然失效 |

其他说明：

- `scripts/uosc/bin/ziggy-linux`（以及 `ziggy-darwin`）在 git 里登记为 `100755`，clone 下来自带执行位，无需手动 `chmod +x`。
- 字体直接放在 `fonts/`，mpv 的 `--osd-fonts-dir` 默认就是 `~~/fonts`，不用装进系统。
- 依赖：uosc 要求 mpv ≥ 0.33；`thumbfast.conf` 里的 `scale_factor` 需要 mpv 0.38+。
- **未验证**（手上没有 Linux 机器）：Wayland 各合成器下 `border=no` 的观感是否与 Windows 一致；`hwdec=auto-safe` 在你的显卡上具体命中哪个解码器；`osd-font=LXGW WenKai Medium` 在部分发行版的 fontconfig 下能否匹配到文楷（匹配不到就改成 `osd-font=LXGW WenKai`）。

## Windows 换机器时需要改的地方

- `mpv.conf`：`hwdec=d3d11va`、`vo=gpu-next` + `gpu-api=d3d11` 是 Windows 路径；`video-sync=display-resample` 与注释里的 4K120 结论只对 120Hz 屏幕成立。
- `script-opts/thumbfast.conf`：`mpv_path` 指向本机 `C:\Users\kk\App\...\mpv.exe`，换机器要改成自己的路径或留空走自动探测。
- `script-opts/single_instance.conf` / `scripts/single_instance.lua`：`pipe_name=mpv-kk-single`，多台机器同时在同一台电脑上跑可改名。

## 第三方组件

- `scripts/uosc/`：来自 [tomasklaen/uosc](https://github.com/tomasklaen/uosc) 5.13.0，LGPL-2.1（其中 `lib/fzy.lua` 为 MIT）。
- `scripts/thumbfast.lua`：来自 [po5/thumbfast](https://github.com/po5/thumbfast)，MPL-2.0。
- `fonts/LXGWWenKai-{Regular,Medium}.ttf`：霞鹜文楷，SIL Open Font License 1.1。
