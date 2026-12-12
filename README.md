# tela-desktop-kit

把 **tela**（MiniMax H3 本地推理引擎）和 **Tela Desktop**（第三方图形界面）组装成一套在中文 Windows 上可直接用的漫剧/短片生产环境时，本项目负责补上中间那段“能跑、能搬、能分镜、能交给 Agent”的增强层。

> 本仓库**不包含**模型、tela 引擎、Tela Desktop 程序本体。它们体积大、各有自己的许可，请从上游获取；这里只放我们自己的脚本、补丁、界面增强、Agent 技能与文档。

![分镜编辑器](docs/images/storyboard-editor.png)

## 下载

- 源码与文档：<https://github.com/rickSF/tela-desktop-kit>
- 增强层安装包：<https://github.com/rickSF/tela-desktop-kit/releases/latest>（`tela-desktop-kit-v1.0.0.zip`，约 770 KB）

解压到已组装的整合包根目录，与 `bin`、`models` 同级，双击 `安装增强.bat`。

## 它解决什么

- **中文 Windows 上 tela v0.5.19 启动即崩**：显卡上有中文名进程时，引擎读显存报 `Win32 error 1113`。本仓库提供幂等的原地补丁脚本。
- **整合包换盘、换目录就失效**：界面把模型、缓存、输出和历史任务的绝对路径写死。启动脚本每次按当前位置重写。
- **故事板只能手写 JSON**：界面里的「故事板」卡片原本只接受分镜文件路径。我们补了可视化分镜编辑器：逐镜改提示词/秒数、增删镜头、保存后直接提交。
- **复用任务时提示词是空的**：队列与作品库的“复用/复现”只带参数，不带正文。补丁会把提示词或分镜内容回填到工作台。
- **打包分享留着别人的机器状态**：提供打包前清理脚本，保留任务记录与成品，只清运行时缓存与本机路径。

## 引用与致谢

本项目是**非官方**的整合与增强，与下列项目的作者没有隶属或背书关系。

| 项目 | 作者 / 组织 | 许可 | 在本项目中的角色 | 是否随本仓库分发 |
|---|---|---|---|---|
| [sfumato-ai/tela](https://github.com/sfumato-ai/tela) | ScrapeGraphAI Inc. (d/b/a Sfumato AI) | Business Source License 1.1（含额外生产使用授权） | 推理引擎；中文系统修复针对其 v0.5.19 Windows 构建 | **否**。请自行下载 `tela-windows-x86_64.zip`；仓库只提供补丁脚本 |
| [mailzwj/TelaDesktop](https://github.com/mailzwj/TelaDesktop) | mailzwj | Apache-2.0 | 图形界面；界面增强与故事板编辑器挂在它的前端资源上 | **否**。请自行下载 `TelaDesktop-Setup-0.4.1.exe`；仓库只放我们自己的 JS/CSS 与安装脚本 |
| MiniMax H3 视频/图片模型、Qwen3-VL 文本编码器、H3 VAE | 模型发布方 / 社区 | 各模型自带许可 | 生成能力 | **否**。模型约 88.7 GB，GitHub 单文件上限 100 MB，也无法在此再分发 |
| Pika H3 Flex 加速 LoRA（`pika_h3_flex_ref2va_v1_bf16`） | 社区作者 | 以原作者声明为准 | 6 步加速 | **否** |
| [MieMieeeee/ComfyUI-Mie-Tela](https://github.com/MieMieeeee/ComfyUI-Mie-Tela) | MieMieeeee | 以仓库声明为准 | 调研过的第三方 ComfyUI 插件 | **否**。本项目最终未采用它，仅在选型时评估 |
| MiniMax H3 提示词字段与段落结构 | MiniMax / H3 文档体系 | 事实性格式 | `payload/skills/.../h3-prompt-format.md` 的结构依据 | 文本为本项目重新整理，非原文复制 |

上游许可全文放在 [`THIRD_PARTY_LICENSES/`](THIRD_PARTY_LICENSES)：

- [`tela-BUSL-1.1.txt`](THIRD_PARTY_LICENSES/tela-BUSL-1.1.txt)
- [`TelaDesktop-Apache-2.0.txt`](THIRD_PARTY_LICENSES/TelaDesktop-Apache-2.0.txt)

商业使用前请先读 tela 的 BUSL：个人/非商业、以及总财务规模低于 100 万美元的个人或实体可在额外授权下生产使用；对外提供托管推理服务、或以超过该门槛的第三方名义生产使用，需要商业许可。模型与 LoRA 另有各自条款。

## 我们做了什么

相对上游的原始 tela v0.5.19 与 Tela Desktop 0.4.1，本项目的改动都在“使用层”，没有修改它们的源码仓库：

### 1. 中文 Windows 崩溃修复（引擎）

- 根因：v0.5.19 的 Windows exe 内嵌了 `<activeCodePage>UTF-8</activeCodePage>` 清单，进程代码页变成 65001；`nvidia-smi` 仍按 936 输出中文 GPU 进程名，tela 用 `fs::path()` 解析这些 GBK 字节时抛 `Win32 error 1113`。上游 issue #260、修复 PR #262（随 v0.5.20 发布）记录了同一问题。
- 做法：在被授权的本地副本上，把这段 100 字节的清单元素原地填成空格，资源大小不变。v0.5.19 中它起始于文件偏移 `156709475`，文件总长 `156716032` 字节。
- 脚本 `scripts/fix-engine.ps1` 幂等，自动识别 `bin\tela-engine.exe`（真引擎）与 `bin\tela.exe`（转发壳）；修过会提示 `nothing to do`，并在 `%TEMP%` 留一份改前备份。

### 2. 可移植启动（Tela Desktop 配置层）

`TelaDesktop\portable-setup.ps1` 在每次启动时按整合包当前位置：

- 重写 `settings.json` 的模型、缓存、输出目录；
- 递归修正历史 `job.json` 里的绝对路径（含 `argv`、产物、参考图）；
- 删除上一台机器的 `instance.json` 与过期引擎 `state.json`；
- 跳过首次向导、关闭引擎更新检查；
- 兼容 Windows PowerShell 5.1（`启动图形界面.bat` 调用的就是它）。

### 3. 转发壳 `bin\tela.exe`

一个约 8 KB 的 C# 启动器，位于真引擎 `bin\tela-engine.exe` 前面：

- 参数里同时有 `--shots` 与 `--prompt` 时，丢掉 `--prompt`（引擎不接受两者同用）；
- 工作台用“内联分镜”提交时，读该任务的 `job.json`，把 `storyboard.shots` 写成 `assets\storyboard.json`，再注入 `--shots @…`；
- 其余参数原样转发，继承 stdio 与退出码。

源码在 [`scripts/tela-shim.cs`](scripts/tela-shim.cs)，可用 [`scripts/build-shim.ps1`](scripts/build-shim.ps1) 重新编译。

### 4. 界面增强（Tela Desktop 0.4.1 前端）

| 功能 | 文件 | 说明 |
|---|---|---|
| 队列「↺ 复用参数」 | `payload/ui/tela-reuse.js` | 读取任务 `spec`，把模型、LoRA、步数、画幅、分镜、种子、提示词载入工作台；故事板任务从分镜 JSON 回填「镜头N（Xs）：…」 |
| 分镜编辑器 | `payload/ui/tela-storyboard-editor.js` + `tela-extra.css` | 只在「生成」页 + 故事板模式出现：逐镜改提示词/秒数、增删、上下移、接续开关；保存回填提示词框，保存并提交直接进队列 |
| 样式 | `payload/ui/tela-extra.css` | 沿用界面的暗色变量，不覆盖原有布局 |

这两个脚本依赖工作台草稿 store。安装脚本会在 `assets/index-*.js` 的已知锚点插入 `window.__telaDraftStore=Je;`，并备份原文件；锚点不存在时只跳过界面增强并给出提示，不影响引擎与技能。

> 只验证过 Tela Desktop **0.4.1** 的 bundle（`index-DFv_vTQJ.js`）。0.5.0 已发布，但前端结构不同，本补丁未适配。

### 5. 打包与清理

`scripts/clean-for-share.ps1`（`打包前清理.bat`）：删除 WebView 缓存、日志、`instance.json`、引擎 `state.json`，清空配置里的本机路径；**保留**任务记录与 `output` 成品。实测一次清掉约 31 MB。

### 6. Agent 技能与文档

`payload/skills/tela-manju-bundle`：给 Agent 用的完整作业规范，包括模型选择、命令模板、显存与帧数口径、故事板、复用、界面排查、报错对照表，以及整理版 H3 提示词格式。安装后告诉 Agent 整合包路径即可接管出图出片。

### 7. 实测

测试机：RTX 4060 Ti 16 GB、Windows、31.2 GB 内存、tela v0.5.19（已打补丁）+ Tela Desktop 0.4.1。

| 项目 | 结果 |
|---|---|
| 22 帧 480×832 视频 | 约 23–35 秒 |
| 73 帧 480×832，带声音 | 约 46–77 秒 |
| 1280×704、73 帧、带声音 | 约 109 秒 |
| 1024×1024 图片 | 约 24 秒 |
| 故事板 6 镜 × 5 秒、640×1120、6 步、无声音 | 31.0 秒成片，共 16 分 10 秒 |
| 同上，每镜【声音】+ `--audio generate` | 31.03 秒，AAC 32 kHz 立体声，约 13 分 30 秒 |
| 界面内分镜编辑器改词/改时长后提交，2 镜（56+22 帧） | 渲染 14 秒，成功 |
| 中文系统 1113 复现与修复 | 修复后 `--version`、FL2VA、中文提示词、中文分镜表、GUI 提交全部通过 |

## 快速开始

### 前提

1. 一个已经组装好的 tela 整合包目录，包含：
   - `bin\tela-engine.exe`（tela v0.5.19 的真引擎；旧布局可能只有 `bin\tela.exe`，安装脚本会自动改名迁移）
   - `TelaDesktop\TelaDesktop.exe`（0.4.1）
   - `models\...` 下 7 个模型文件
   - `ffmpeg\ffmpeg.exe`、`ffmpeg\ffprobe.exe`
   - `output\`、`cache\` 可写
2. 关闭 Tela Desktop 窗口。

### 安装

把本仓库的 release 包 `tela-desktop-kit-v1.0.0.zip` 解压到**整合包根目录**（与 `bin`、`models` 同级），双击：

```text
安装增强.bat
```

或命令行：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\apply-kit.ps1 -Root "D:\tela-manju-bundle"
```

脚本会：迁移旧引擎布局 → 安装转发壳 → 安装界面增强并打补丁 → 安装便携启动与维护脚本 → 安装技能 → 修引擎代码页 → 打印版本。所有被覆盖的文件备份在 `<包>\_kit-backup\<时间戳>\`。

之后双击 `启动图形界面.bat`。界面右下角出现「✎ 分镜编辑器」即表示界面增强生效。

### 从零组装

见 [`docs/ASSEMBLE.md`](docs/ASSEMBLE.md)：上游下载地址、模型放置清单、ffmpeg 与界面目录要求、分享前清理。

## 仓库结构

```text
安装增强.bat                 解压到整合包根目录后双击
scripts/
  apply-kit.ps1              安装/升级增强层（幂等，自动备份）
  portable-setup.ps1         每次启动按当前位置重写配置
  fix-engine.ps1             v0.5.19 中文 Windows 代码页补丁
  clean-for-share.ps1        打包前清理
  tela-shim.cs               转发壳源码
  build-shim.ps1             用 .NET Framework 的 csc 重新编译
  *.bat                      启动、修复引擎、清理的包装
payload/
  bin/tela.exe               编译好的转发壳（我们自己的代码，MIT）
  ui/                        界面增强 JS/CSS
  skills/tela-manju-bundle/  Agent 技能
docs/
  ASSEMBLE.md                从零组装与分享
  WHAT-WE-CHANGED.md         改动细节与文件级说明
  TESTED.md                  测试记录
  images/                    界面截图
THIRD_PARTY_LICENSES/        上游许可全文
```

## 不包含什么，为什么

- **模型（约 88.7 GB）**：GitHub 单文件上限 100 MB，仓库也不适合放二进制大模型；模型许可也不允许在本仓库再分发。请把模型放到 `models\` 对应子目录，文件名必须一致。
- **tela 引擎与 Tela Desktop 本体**：体积、许可与更新节奏都应由上游控制。本仓库只提供针对它们的补丁与增强。
- **ffmpeg**：体积大、许可独立，请自行放入 `ffmpeg\`。

因此，如果对方只拿到本仓库，得到的是“增强层”，还需要一个已组装的整合包（或按 `docs/ASSEMBLE.md` 自行组装）。

## 已知限制

- 只适配 tela **v0.5.19** 与 Tela Desktop **0.4.1**。tela v0.5.20 起官方已并入代码页修复，届时不要重复打补丁；Tela Desktop 0.5.0 的界面增强尚未适配。
- 所有路径建议纯英文、无空格。输出路径含中文时，引擎会画面生成完但写文件失败（`ffmpeg: WriteFile failed (win32 error 109)`）。
- 16 GB 显存起步；同时只能跑一个生成任务，界面和命令行不要并行抢卡。
- 故事板单镜上限 651 帧（27.1 秒）；秒数会吸附到 `17k+5` 帧。界面提示词框在故事板模式下只作展示，真正驱动渲染的是镜头列表或分镜 JSON。
- 商业使用与再分发请遵守 tela 的 BUSL 与各模型许可；本项目不提供法律意见。

## 许可

- 本仓库中**由本项目编写**的脚本、JS/CSS、文档与技能：MIT，见 [`LICENSE`](LICENSE)。
- 上游许可与归属：见 [`NOTICE.md`](NOTICE.md)、[`THIRD_PARTY.md`](THIRD_PARTY.md) 与 [`THIRD_PARTY_LICENSES/`](THIRD_PARTY_LICENSES)。本仓库不包含上游程序与模型。

## 免责声明

本项目为非官方整合工具，与 Sfumato AI、mailzwj、MiniMax 及模型/LoRA 作者无隶属关系，也未获得其背书。使用前请自行确认所在地法律、上游许可与模型条款。因使用本工具造成的设备、数据或版权问题，由使用者自行承担。
