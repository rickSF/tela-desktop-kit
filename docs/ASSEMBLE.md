# 从零组装一个可用的 tela 整合包

目标：得到一个能双击启动、能换盘、能交给 Agent 的 Windows 目录。所有路径建议纯英文、无空格。

## 1. 准备目录

```text
D:\tela-manju-bundle\
  bin\
  models\
  cache\
  output\
  ffmpeg\
  TelaDesktop\
  skills\
```

## 2. tela 引擎（上游，v0.5.22）

- 下载：https://github.com/sfumato-ai/tela/releases/tag/v0.5.22
- 文件：`tela-windows-x86_64-cu134.zip`（CUDA 13.4 构建，约 458 MB；旧显卡可用 cu128 构建）
- 解压后把 `bin\tela.exe` **改名**为 `bin\tela-engine.exe`，并保留同目录的 `tela.dll`、`cublasLt64_13.dll`、`cudart64_13.dll` 以及 `presets\`（含新预设 `ideogram4.6.txt`）。
- 需要 NVIDIA 驱动 R580 以上（实测 621.40）。
- v0.5.20 起已修复中文 Windows 代码页崩溃，无需任何补丁。

> 如果你拿到的是已经带 `bin\tela.exe` 转发壳（约 12 KB）的包，直接跳到第 5 步；官方引擎应在 `bin\tela-engine.exe`。

## 3. Tela Desktop（上游，0.11.0）

- 下载：https://github.com/mailzwj/TelaDesktop/releases/tag/v0.11.0
- 文件：`TelaDesktop-Setup-0.11.0.exe`（约 21.7 MB）
- 安装到 `D:\tela-manju-bundle\TelaDesktop`。如果安装器只能装到默认目录，装完后把整个安装目录复制成 `<包>\TelaDesktop`，并把注册表 `HKCU\Software\TelaStudio\InstallDir` 指向新位置（以便后续升级仍就地覆盖）。
- `<包>\TelaDesktop\TelaDesktop.exe` 必须存在。

> 0.11.0 已原生支持作品库一键复现、内嵌参数回放、工具 → 故事板编辑器；只需我们的 `tela-enhance-0110.js` 补队列详情复用入口，无需再打旧前端补丁。

## 4. 模型、LoRA、ffmpeg

把下列文件放到对应位置，文件名必须一致：

| 文件 | 位置 | 大小 |
|---|---|---|
| `minimax_h3_hybrid_fl2va_ref2va_b25-49.safetensors` | `models\diffusion_models\` | 19.53 GB |
| `minimax_h3_image_pruned_bf16.safetensors` | `models\diffusion_models\` | 37.47 GB |
| `pika_h3_flex_ref2va_v1_bf16.safetensors` | `models\loras\` | 1.82 GB |
| `qwen3vl_32b_minimax_h3_int8_convrot.safetensors` | `models\text_encoders\` | 25.28 GB |
| `minimax_h3_video_vae_int8_convrot.safetensors` | `models\vae\` | 2.95 GB |
| `minimax_h3_audio_vae_fp32.safetensors` | `models\vae\` | 0.56 GB |
| `minimax_h3_image_vae_fp16.safetensors` | `models\vae\` | 1.09 GB |

合计约 88.7 GB。模型来源与许可由各自发布方决定，本仓库不提供。

ffmpeg：把 `ffmpeg.exe`、`ffprobe.exe` 放到 `<包>\ffmpeg\`。

## 5. 安装增强层

把 `tela-desktop-kit-v2.0.0.zip` 解压到 `<包>` 根目录（与 `bin`、`models` 同级），双击 `安装增强.bat`。

脚本会：

1. 如果发现旧布局（只有 `bin\tela.exe` 且它大于 100 MB），改名成 `bin\tela-engine.exe`；
2. 安装转发壳 `bin\tela.exe`；
3. 安装 `tela-enhance-0110.js` 并给 `index.html` 补一行引用，清理 0.4.1 时代前端遗留；
4. 安装 `TelaDesktop\portable-setup.ps1`、`tools\` 与启动/检查/清理 bat；
5. 安装 `skills\tela-manju-bundle`；
6. 运行 `fix-engine.ps1`（版本自检，0.5.20+ 直接通过）；
7. 打印 `sfumato tela 0.5.22 (abi v5)`。

备份在 `<包>\_kit-backup\<时间戳>\`。

## 6. 启动与验证

双击 `启动图形界面.bat`。这个脚本每次都会按当前位置重写界面配置，所以换盘、换目录、换电脑不需要手工改。

验证：

- 界面顶部显示引擎 `0.5.22`、显卡显存；
- 作品库打开一个故事板作品，点「一键复现」能回填提示词，修改后提交会生效；
- 队列里点开一个有产出的任务，标题下有「↺ 复用参数到工作台」；
- 左侧「工具 → 故事板」可新建镜头卡片。

命令行自检：

```powershell
& "<包>\tela.cmd" doctor
```

最后一行 `exit code: 0` 为正常。

## 7. 分享前

1. 关闭界面窗口；
2. 双击 `打包前清理.bat`：清缓存、日志、运行态与本机路径，保留任务记录与成品；
3. 压缩整个目录。接收方解压到任意纯英文路径后，直接双击 `启动图形界面.bat` 即可；若对方还没装增强层，先让他解压 kit 并跑 `安装增强.bat`。

如果只想分享“增强层”，直接发 `tela-desktop-kit-v2.0.0.zip`，对方在已组装的整合包根目录解压并双击 `安装增强.bat`。