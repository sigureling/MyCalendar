# 环境声素材

以下 Freesound 雨声录音由作者以 [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) 发布。
App 内置处理后的录音，运行时不下载。

| 文件 | 原录音与作者 | 公开音频 |
|---|---|---|
| rain.caf | [Rain Loop (unfiltered) — hargissssound](https://freesound.org/people/hargissssound/sounds/321647/) | https://cdn.freesound.org/previews/321/321647_387219-hq.mp3 |

处理：取原录音第 5–45 秒，头尾 4 秒等功率交叉融合，移除直流偏置；
按 RMS 0.08 / 峰值 0.6 两者较小的增益统一音量。结果为 36 秒、32kHz、
双声道、16-bit PCM CAF，避免有损编码首尾填充影响循环。
原录音通过开发工具离线解码，播放与构建仅依赖 Apple 系统框架和已打包资源。
