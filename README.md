# mpv-config

Windows 便携版 mpv（mpv-x86_64-v3，2026-11-10 git 构建）的个人配置，外加一份 Linux 通用配置；内容对应 `portable_config/`。

主要特性：uosc 界面 + 右键全功能菜单、一键视频增强（动画 / 真人两档，含超分与补帧）、精简信息 OSD、时间轴缩略图、单实例排队。

## 目录结构

```
mpv.conf                     Windows 主配置（vo=gpu-next / d3d11va / d3d11 / display-resample / 自动播放列表 / 字幕匹配 / 截图 PNG / 低分辨率去色带 profile）
custom-opts.conf             个人覆盖（script-opts-append：uosc 控制栏控件串，含增强状态灯按钮）
deploy.cmd                   一键部署脚本（Windows）：从本仓库拉配置到 mpv 目录，自动备份旧配置并保留播放进度
linux/mpv.conf               Linux 主配置（与根 mpv.conf 同源：不写 gpu-api、hwdec=auto-safe、thumbfast 走 PATH）
input.conf                   鼠标、按键绑定与 uosc 菜单条目（#menu: 为菜单项，#menu-off: 仅隐藏菜单但保留命令）
script-opts/
  uosc.conf                  uosc 界面配置（中文字体、时间轴、控件）
  single_instance.conf       单实例脚本配置（命名管道 mpv-kk-single，默认 replace；仅 Windows 生效）
  thumbfast.conf             时间轴缩略图配置（mpv_path 是 Windows 路径，Linux 由 linux/mpv.conf 覆盖）
  stats.conf                 完整信息统计（Shift+t）字号
scripts/
  uosc/                      uosc 界面脚本（附 ziggy 二进制与语言包）
  enhance_button.lua         控制栏「视频增强」状态灯按钮：着色器 / 插帧 / vf 任一开启即点亮，点击弹「视频增强」子菜单
  quick_stats.lua            精简信息 OSD（t）：片源 / 输出 / 屏幕 / 增强 / 解码 5 行，含实测帧率
  interp_switch.lua          帧混合四档（关闭 / 电影 / 动漫 / 极致丝滑），n 键
  single_instance.lua        单实例 + 同目录自动排队（非 Windows 平台直接不启用）
  thumbfast.lua              缩略图生成
shaders/                     着色器合集，共 85 个文件（Anime4K 全量、FSRCNNX、KrigBilateral、SSimSuperRes / SSimDownscaler、
                             CuNNy、ArtCNN、ravu、AMD FSR、CfL、nnedi3、hdeband、adaptive_sharpen、nlmeans 等）
vs/                          VapourSynth 补帧脚本（需要另装 VS 运行时，见下文）
  SVP_60.vpy / SVP_120.vpy             SVPflow 补帧到 60 / 120 fps（GPU 运动估计，实时）
  RIFE_DML_60.vpy / RIFE_DML_120.vpy   RIFE v4.6 补帧到 60 / 120 fps（DirectML，画质高但慢）
fonts/
  LXGWWenKai-{Regular,Medium}.ttf   霞鹜文楷，osd-font=LXGW WenKai Medium
  uosc_icons.otf / uosc_textures.ttf uosc 自带图标与纹理
```

## 视频增强

菜单「视频增强」只保留 3 项，其余进阶项在 `input.conf` 里写成 `#menu-off:`：菜单里不显示，但快捷键照常可用。

| 快捷键 | 菜单项 | 内容 |
| --- | --- | --- |
| `Alt+Shift+1` | 视频增强 > 动画模式 | Anime4K 高质量链（Clamp_Highlights → Restore_CNN_VL → Upscale_CNN_x2_VL → AutoDownscalePre_x2/x4 → Upscale_CNN_x2_M）+ SVP 补帧 60 |
| `Alt+Shift+2` | 视频增强 > 真人模式 | FSRCNNX_x2_8_0_4_1 + KrigBilateral + SSimSuperRes_RT + SVP 补帧 60 |
| `Alt+c` | 视频增强 > 关闭所有 | 停用帧混合、清空 `glsl-shaders` 与 `vf` |

- 控制栏字幕按钮右侧有一个「视频增强」按钮：有任意增强生效时点亮，点击直接弹出「视频增强」菜单（由 `enhance_button.lua` + `custom-opts.conf` 的 `uosc-controls` 实现）。
- 进阶项仍绑定着快捷键（在 `input.conf` 里搜 `#menu-off:`）：Anime4K 各档（`Alt+F1` 等）、SVP 60/120、RIFE 60/120、旧帧混合（`n`）。
- 着色器有自带的触发条件：FSRCNNX 要求 `输出/片源 > 1.2`，SSimSuperRes 要求 `OUTPUT > NATIVE`。窗口播放 1080p 片源时画面比片源还小，这类超分着色器会全部空转——要看效果请全屏。
- `Alt+1` / `Alt+2`（窗口 100% / 200%）必须写在 `Alt+Shift+1` / `Alt+Shift+2` 之前：mpv 对 `Alt+1` 也会命中 `Alt+Shift+1`，且后定义者优先。

## 信息显示

| 快捷键 | 内容 |
| --- | --- |
| `t` | 精简信息 OSD（`quick_stats.lua`）：片源分辨率与帧率 / 输出分辨率与实测帧率 / 屏幕 / 增强状态 / 解码与丢帧 |
| `Shift+t` | mpv 自带完整 stats 面板（原绑在 `t`，移到 `Shift+t`） |

## 补帧（VapourSynth）

`vs/*.vpy` 通过 `vf set vapoursynth="~~/vs/SVP_60.vpy"` 这类命令挂载，依赖 **VapourSynth 运行时**，它不在本仓库里（约 780 MB，来自 MPV-lazy-full v2.0.0 的移植）：

- 仓库只收录了 `.vpy` 脚本本身；**不装运行时时，着色器照常可用，但补帧会失败**（`vf` 设置报错，已加载的着色器不受影响）。
- 需要放到 `mpv.exe` 同级的文件 / 目录：`portable.vs`、`VSScript.dll`、`VSScriptPython38.dll`、`python.exe` / `pythonw.exe` / `python3.dll` / `python314.dll` / `python314.zip` / `python314._pth`、各 `*.pyd`、`concrt140.dll`、`msvcp140*.dll`、`vcruntime140*.dll`、`vccorlib140.dll`、`libcrypto-3.dll`、`libssl-3.dll`、`libffi-8.dll`、`sqlite3.dll`；目录 `Lib/`（Python 标准库 + `k7sfunc`、`vapoursynth`、`numpy`、`onnx` 等 site-packages）、`vs-plugins/`（`svpflow1_vs.dll`、`svpflow2_vs.dll`、`vsort.dll` + `vsort/` 下的 `onnxruntime.dll` / `DirectML.dll`、`models/` 下的 RIFE 模型、`MiscFilters`、`akarin`、`libmvtools` 等）、`vs-coreplugins/`（`AvsCompat.dll`）、`vs-scripts/`。
- 本机已从 `vs-plugins/` 删掉 CUDA 专用或重复的 `bm3dcuda_rtc.dll`、`vstrt.dll`、`svpflow2_vs64.dll`（AMD 显卡走 DirectML / SVPflow）。
- 脚本依赖 `k7sfunc`（`k7f.FPS_CTRL` / `FMT_CTRL` / `SVP_PRO` / `RIFE_DML`）。目标帧率是绝对值，源帧率 ≥ 目标时脚本直接透传不补帧；源高于 1440p 时先缩到 1440p 再补帧（`H_Pre = 1440`）。
- 实测（RX 6650 XT，4K120 全屏，1080p24 片源）：SVP 60 / 120 可实时、0 丢帧；RIFE DML v4.6 turbo 只有约 0.37× 实时，所以默认一键模式用的是 SVP，RIFE 仅作备选。

## 用法

### 一键部署（Windows）

把 `deploy.cmd` 放到 `mpv.exe` 旁边双击即可：自动从本仓库拉取配置放进 `portable_config/`，旧的 `portable_config` 改名为 `portable_config.bak-时间戳` 备份，原来的 `watch_later` 播放进度与 `cache` 保留，部署完还会检查 VapourSynth 运行时是否就绪。

- 脚本旁边没有 `mpv.exe` 时会提示把 mpv 文件夹拖进窗口；也可以 `deploy.cmd <mpv目录> [-y]` 直接指定（`-y` 跳过确认）。
- 离线部署：先 `set MPV_CONFIG_SRC=<本地仓库目录>` 再运行。
- 脚本存为 GBK 编码（中文 Windows 的 cmd 直接可读），修改时请保持 GBK/ANSI 与 CRLF 换行。
- 中途失败会自动回滚；入库/拷入时会跳过 `.git`、`linux/`、`README.md`、`deploy.cmd` 本身。

### Windows 便携版

把仓库内容放到 `mpv.exe` 同级的 `portable_config/` 目录下（`linux/` 目录留着无害），mpv 启动时自动加载根 `mpv.conf`。要启用补帧，再按上一节把 VapourSynth 运行时放到 `mpv.exe` 同级。

### Linux（Wayland）

仓库根 `mpv.conf` 里的 `gpu-api=d3d11`、`hwdec=d3d11va` 是 Windows 专用，Linux 直接用会起不来；Linux 请用 `linux/mpv.conf`。推荐把仓库 clone 到 `~/mpv-config`，再用符号链接挂进 `~/.config/mpv/`（不改动仓库，也不复制）：

```sh
git clone https://github.com/pklwj/mpv-config ~/mpv-config
mkdir -p ~/.config/mpv
ln -sf ~/mpv-config/linux/mpv.conf   ~/.config/mpv/mpv.conf
ln -sf ~/mpv-config/input.conf       ~/.config/mpv/input.conf
ln -sf ~/mpv-config/script-opts      ~/.config/mpv/script-opts
ln -sf ~/mpv-config/scripts          ~/.config/mpv/scripts
ln -sf ~/mpv-config/shaders          ~/.config/mpv/shaders
ln -sf ~/mpv-config/vs               ~/.config/mpv/vs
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

- `linux/mpv.conf` 没有 `include = "~~/custom-opts.conf"`，所以在 Linux 上控制栏不会出现「视频增强」按钮（菜单、快捷键、着色器不受影响）；需要的话在 `linux/mpv.conf` 里补一行 include。
- `scripts/uosc/bin/ziggy-linux`（以及 `ziggy-darwin`）在 git 里登记为 `100755`，clone 下来自带执行位，无需手动 `chmod +x`。
- 字体直接放在 `fonts/`，mpv 的 `--osd-fonts-dir` 默认就是 `~~/fonts`，不用装进系统。
- 依赖：uosc 要求 mpv ≥ 0.33；`thumbfast.conf` 里的 `scale_factor` 需要 mpv 0.38+。
- **未验证**（手上没有 Linux 机器）：Wayland 各合成器下 `border=no` 的观感是否与 Windows 一致；`hwdec=auto-safe` 在你的显卡上具体命中哪个解码器；`osd-font=LXGW WenKai Medium` 在部分发行版的 fontconfig 下能否匹配到文楷（匹配不到就改成 `osd-font=LXGW WenKai`）；`vs/` 补帧与 `shaders/` 在 Linux 下的表现。

## Windows 换机器时需要改的地方

- `mpv.conf`：`hwdec=d3d11va`、`vo=gpu-next` + `gpu-api=d3d11` 是 Windows 路径；`video-sync=display-resample` 与注释里的 4K120 结论只对 120Hz 屏幕成立。
- `script-opts/thumbfast.conf`：`mpv_path` 指向本机 `C:\Users\kk\App\...\mpv.exe`，换机器要改成自己的路径或留空走自动探测。
- `script-opts/single_instance.conf` / `scripts/single_instance.lua`：`pipe_name=mpv-kk-single`，多台机器同时在同一台电脑上跑可改名。
- 补帧：换机器后重新装一份 VapourSynth 运行时到 `mpv.exe` 同级（见上文）。`vs/` 脚本里 `Gpu = 0` 指第一块显卡，多卡机器按需改。

## 第三方组件

- `scripts/uosc/`：来自 [tomasklaen/uosc](https://github.com/tomasklaen/uosc) 5.13.0，LGPL-2.1（其中 `lib/fzy.lua` 为 MIT）。
- `scripts/thumbfast.lua`：来自 [po5/thumbfast](https://github.com/po5/thumbfast)，MPL-2.0。
- `fonts/LXGWWenKai-{Regular,Medium}.ttf`：霞鹜文楷，SIL Open Font License 1.1。
- `shaders/`：Anime4K（bloc97，MIT）、FSRCNNX（igv，LGPL）、KrigBilateral / SSimSuperRes / SSimDownscaler（Shiandow）、ravu（bjin，mpv-prescalers）、CuNNy、ArtCNN、AMD FSR、CfL、nnedi3、hdeband、adaptive_sharpen、nlmeans 等，许可证见各文件头注释。
- `vs/` 补帧脚本改写自 MPV-lazy-full v2.0.0，依赖 [k7sfunc](https://github.com/hooke007/MPV_lazy)、VapourSynth、SVPflow 与 RIFE；相关二进制已在运行时里单独安装，不在仓库内。
