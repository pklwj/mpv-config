# mpv-config

Windows 便携版 mpv（mpv-x86_64-v3，2026-11-10 git 构建）的个人配置：`portable_config/` 下的内容。

## 目录结构

```
mpv.conf                     主配置（vo=gpu-next / d3d11va / display-resample / 自动播放列表 / 字幕匹配 / 截图 PNG 等）
input.conf                   鼠标与按键绑定（左键暂停、Ctrl+滚轮缩放）
script-opts/
  uosc.conf                  uosc 界面配置（中文字体、时间轴、控件）
  single_instance.conf       单实例脚本配置（命名管道 mpv-kk-single，默认 replace）
  thumbfast.conf             时间轴缩略图配置
  stats.conf                 信息统计（i 键）字号
scripts/
  uosc/                      uosc 界面脚本（附 ziggy 二进制与语言包）
  single_instance.lua        单实例 + 同目录自动排队
  thumbfast.lua              缩略图生成
fonts/
  LXGWWenKai-{Regular,Medium}.ttf   霞鹜文楷，osd-font=LXGW WenKai Medium
  uosc_icons.otf / uosc_textures.ttf uosc 自带图标与纹理
```

## 用法

- **Windows 便携版**：把仓库内容放到 `mpv.exe` 同级的 `portable_config/` 目录下，mpv 启动时自动加载。
- **其他平台**：把内容放进 mpv 的用户配置目录（Linux `~/.config/mpv/`，macOS `~/.config/mpv/`）。

## 换机器时需要改的地方

- `mpv.conf`：`hwdec=d3d11va`、`vo=gpu-next` + `gpu-api=d3d11` 是 Windows 路径；`video-sync=display-resample` 与注释里的 4K120 结论只对 120Hz 屏幕成立。
- `script-opts/thumbfast.conf`：`mpv_path` 指向本机 `C:\Users\kk\App\...\mpv.exe`，换机器要改成自己的路径或留空走自动探测。
- `script-opts/single_instance.conf` / `scripts/single_instance.lua`：`pipe_name=mpv-kk-single`，多台机器同时在同一台电脑上跑可改名。

## 第三方组件

- `scripts/uosc/`：来自 [tomasklaen/uosc](https://github.com/tomasklaen/uosc) 5.13.0，LGPL-2.1（其中 `lib/fzy.lua` 为 MIT）。
- `scripts/thumbfast.lua`：来自 [po5/thumbfast](https://github.com/po5/thumbfast)，MPL-2.0。
- `fonts/LXGWWenKai-{Regular,Medium}.ttf`：霞鹜文楷，SIL Open Font License 1.1。
