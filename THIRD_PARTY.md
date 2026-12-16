# THIRD_PARTY

本仓库分发的只是我们自己的增强层。上游程序、模型权重与工具链需要使用者自行获取，并遵守各自许可。

## 分发明细

| 组件 | 来源 | 许可 | 本仓库是否分发 | 使用者需要做什么 |
|---|---|---|---|---|
| tela 推理引擎（Windows x86_64, v0.5.22, cu134） | https://github.com/sfumato-ai/tela/releases/tag/v0.5.22 | BUSL-1.1 + Additional Use Grant | 否 | 下载 `tela-windows-x86_64-cu134.zip`，把 `bin\tela.exe` 改名为 `bin\tela-engine.exe`（保留同目录 dll 与 `presets\`），再运行本仓库安装脚本换入转发壳 |
| Tela Desktop（0.11.0） | https://github.com/mailzwj/TelaDesktop/releases/tag/v0.11.0 | Apache-2.0 | 否 | 下载 `TelaDesktop-Setup-0.11.0.exe`，安装/便携化到 `<包>\TelaDesktop` |
| MiniMax H3 视频模型 `minimax_h3_hybrid_fl2va_ref2va_b25-49.safetensors` | 模型发布方/社区 | 模型自带许可 | 否 | 放到 `models\diffusion_models\`，保持文件名 |
| MiniMax H3 图片模型 `minimax_h3_image_pruned_bf16.safetensors` | 模型发布方/社区 | 模型自带许可 | 否 | 放到 `models\diffusion_models\` |
| Qwen3-VL 文本编码器 `qwen3vl_32b_minimax_h3_int8_convrot.safetensors` | 模型发布方/社区 | 模型自带许可 | 否 | 放到 `models\text_encoders\` |
| H3 视频/音频/图片 VAE 三个文件 | 模型发布方/社区 | 模型自带许可 | 否 | 放到 `models\vae\` |
| Pika H3 Flex 加速 LoRA `pika_h3_flex_ref2va_v1_bf16.safetensors` | 社区作者 | 以原作者声明为准 | 否 | 放到 `models\loras\` |
| ffmpeg / ffprobe（Windows 构建） | FFmpeg 项目及其构建者 | LGPL/GPL（取决于构建选项） | 否 | 放到 `<包>\ffmpeg\` |
| Tela Desktop 的 Apache-2.0 许可全文 | mailzwj/TelaDesktop | Apache-2.0 | 是（仅许可文本） | 保留 `THIRD_PARTY_LICENSES/TelaDesktop-Apache-2.0.txt` |
| tela 的 BUSL 许可全文 | sfumato-ai/tela | BUSL-1.1 | 是（仅许可文本） | 保留 `THIRD_PARTY_LICENSES/tela-BUSL-1.1.txt` |

## 许可要点（非法律意见）

- tela 采用 BUSL-1.1：个人/非商业使用，以及总财务规模（营收、融资、预算取最高）低于 100 万美元的个人或实体，可在额外授权下进行生产使用；超过门槛、或对外提供托管推理/白标服务，需要商业许可。具体以许可全文为准。
- Tela Desktop 为 Apache-2.0：允许再分发与修改，但需保留版权与许可声明。本仓库没有把它打包进来，只提供针对使用者本地安装的独立前端资源与安装脚本。
- 模型与 LoRA 的许可由各自发布方决定；本仓库不提供任何模型权重，也不对其用途作授权。
- 本仓库原创部分采用 MIT；若与上游许可冲突，以上游许可为准。

## 我们不打补丁的部分

为避免混淆：本仓库**不会**修改 tela 的源码仓库，也不会把修改后的引擎再分发。`fix-engine.ps1` 只在使用者自己的机器上读取版本；仅当本地引擎低于 v0.5.20 时，按其请求修正本地 exe 的清单字节；v0.5.22 等新版直接跳过。修改后的副本仍受原许可约束。