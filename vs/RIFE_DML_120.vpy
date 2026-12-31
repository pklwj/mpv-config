### RIFE 补帧 -> 120 fps（DirectML 后端，AMD/Intel/NVIDIA DX12 通用）
### 改写自 MPV-lazy-full v2.0.0 的 portable_config/vs/MEMC_RIFE_DML.vpy：
###   目标帧率固定为 60，倍率按源帧率自动计算（24->120 取 5/1，30->120 取 4/1，25->120 取 24/5）
### 依赖：VapourSynth 运行时 + k7sfunc + vs-plugins（vsort/onnxruntime.dll + DirectML.dll）

import vapoursynth as vs
from vapoursynth import core
from fractions import Fraction
import k7sfunc as k7f

core.num_threads = k7f.vs_t_dft
clip = video_in

TARGET_FPS = 120
H_Pre = 1440          # 预处理高度上限：源高于 1440p 时先缩到 1440p 再补帧（省显存/算力）
MODEL = 46            # 46 = rife_v4.6（turbo=True 时实读 rife_v2/rife_v4.6.onnx）
Gpu = 0
Gpu_T = 2
Lk_Fmt = False

fps_in = float(container_fps) if container_fps else 23.976
src = Fraction(fps_in).limit_denominator(1001)
ratio = Fraction(TARGET_FPS) / src

if ratio <= 1:
    # 源帧率已 >= 目标，直接透传不补帧
    clip.set_output()
else:
    ret = k7f.FPS_CTRL(clip, fps_in=fps_in, fps_ret=True)
    clip = k7f.FMT_CTRL(clip, h_max=H_Pre, fmt_pix=1 if Lk_Fmt else 0)
    clip = k7f.RIFE_DML(clip, model=MODEL, turbo=True, fps_in=fps_in,
                        fps_num=ratio.numerator, fps_den=ratio.denominator,
                        sc_mode=1, gpu=Gpu, gpu_t=Gpu_T)
    clip.set_output()
