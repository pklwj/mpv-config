### SVPflow 补帧 -> 120 fps（GPU 加速，速度优先）
### 依赖：VapourSynth 运行时 + k7sfunc + vs-plugins（svpflow1_vs.dll / svpflow2_vs.dll）
### 注：目标帧率是绝对值（abs=True），源帧率 >= 120 时直接透传

import vapoursynth as vs
from vapoursynth import core
import k7sfunc as k7f

clip = video_in

TARGET_FPS = 120
H_Pre = 1440          # 预处理高度上限：源高于 1440p 时先缩到 1440p 再补帧
Gpu = 0
Lk_Fmt = False

fps_in = float(container_fps) if container_fps else 23.976
if TARGET_FPS <= fps_in:
    clip.set_output()
else:
    ret = k7f.FPS_CTRL(clip, fps_in=fps_in, fps_ret=True)
    clip = k7f.FMT_CTRL(clip, h_max=H_Pre, fmt_pix=1 if Lk_Fmt else 0)
    clip = k7f.SVP_PRO(clip, fps_in=fps_in, fps_num=TARGET_FPS, fps_den=1, abs=True, nvof=False, gpu=Gpu)
    clip.set_output()
