# tela-desktop-kit

把 **tela**（MiniMax H3 本地推理引擎）和 **Tela Desktop**（第三方图形界面）组装成一套在中文 Windows 上可直接用的漫剧/短片生产环境时，本项目负责补上中间那段“能跑、能搬、能交给 Agent、能一键复用改稿”的增强层。

> 本仓库**不包含**模型、tela 引擎、Tela Desktop 程序本体。它们体积大、各有自己的许可，请从上游获取；这里只放我们自己的脚本、转发壳、界面增强、Agent 技能与文档。

当前版本对应 **tela v0.5.22**（CUDA 13.4 构建）+ **Tela Desktop 0.11.0**。

![队列详情：↺ 复用参数到工作台](docs/images/queue-reuse-0110.png)

## 下载

- 源码与文档：<https://github.com/rickSF/tela-desktop-kit>
- 增强层安装包：<https://github.com/rickSF/tela-desktop-kit/releases/latest>（`tela-desktop-kit-v2.0.0.zip`）

解压到已组装的整合包根目录，与 `bin`、`models` 同级，双击 `安装增强.bat`。

## 它解决什么

上游到 0.11.0 / 0.5.22 之后，很多老问题官方已经自己修好了，我们的增强层也随之瘦身：

- **中文 Windows 启动崩溃（旧版 0.5.19）**：上游 v0.5.20 起已修复（issue #260 / PR #262）。本仓库不再对 v0.5.22 打任何补丁，`fix-engine.ps1` 改为版本自检，只在检测到 < 0.5.20 的旧引擎时才套用旧的原地补丁。
- **整合包换盘、换目录就失效**：界面把模型、缓存、输出和历史任务的绝对路径写死。`portable-setup.ps1` 每次启动按当前位置重写。
- **故事板改稿的缺口**：0.11.0 原生作品库「一键复现」会把故事板任务载入工作台并回填 `镜头1（5s）：…` 全文，但其提交仍用任务记录里的 `storyboard.shots`，在工作台直接改提示词框不会生效。本包的转发壳 `bin\tela.exe` 会在引擎启动前按提示词框文本（「镜头N（Xs）：」镜头块、括号里的秒数）重写该任务的 `assets\storyboard.json`，于是改词、改时长、增删镜头都会生效。逐镜 seed / 负面词 / 逐镜参考等仍用官方原生的「工具 → 故事板」卡片编辑器。
- **队列详情没有复用入口**：0.11.0 的「一键复现」只在作品库有；队列详情只有一个「在作品库查看」。`tela-enhance-0110.js` 在队列详情标题下注入「↺ 复用参数到工作台」，直接读作品库参数 → 写主草稿 → 跳到生成页。
- **打包分享留着别人的机器状态**：`打包前清理.bat` 保留任务记录与成品，只清运行时缓存与本机路径。

## 引用与致谢

本项目是**非官方**的整合与增强，与下列项目的作者没有隶属或背书关系。

| 项目 | 作者 / 组织 | 许可 | 在本项目中的角色 | 是否随本仓库分发 |
|---|---|---|---|---|
| [sfumato-ai/tela](https://github.com/sfumato-ai/tela) | ScrapeGraphAI Inc. (d/b/a Sfumato AI) | Business Source License 1.1（含额外生产使用授权） | 推理引擎；当前适配 v0.5.22（cu134 构建） | **否**。请自行下载 `tela-windows-x86_64-cu134.zip`；仓库只提供转发壳与脚本 |
| [mailzwj/TelaDesktop](https://github.com/mailzwj/TelaDesktop) | mailzwj | Apache-2.0 | 图形界面；当前适配 0.11.0（前端 `index-DgqW1ncp.js`） | **否**。请自行下载 `TelaDesktop-Setup-0.11.0.exe`；仓库只放我们自己的 JS 与安装脚本 |
| MiniMax H3 视频/图片模型、Qwen3-VL 文本编码器、H3 VAE | 模型发布方 / 社区 | 各模型自带许可 | 生成能力 | **否**。模型约 88.7 GB，GitHub 单文件上限 100 MB，也无法在此再分发 |
| Pika H3 Flex 加速 LoRA（`pika_h3_flex_ref2va_v1_bf16`） | 社区作者 | 以原作者声明为准 | 6 步加速 | **否** |
| [MieMieeeee/ComfyUI-Mie-Tela](https://github.com/MieMieeeee/ComfyUI-Mie-Tela) | MieMieeeee | 以仓库声明为准 | 调研过的第三方 ComfyUI 插件 | **否**。本项目最终未采用它，仅在选型时评估 |
| MiniMax H3 提示词字段与段落结构 | MiniMax / H3 文档体系 | 事实性格式 | `payload/skills/.../h3-prompt-format.md` 的结构依据 | 文本为本项目重新整理，非原文复制 |

上游许可全文放在 [`THIRD_PARTY_LICENSES/`](THIRD_PARTY_LICENSES)：

- [`tela-BUSL-1.1.txt`](THIRD_PARTY_LICENSES/tela-BUSL-1.1.txt)
- [`TelaDesktop-Apache-2.0.txt`](THIRD_PARTY_LICENSES/TelaDesktop-Apache-2.0.txt)

商业使用前请先读 tela 的 BUSL：个人/非商业、以及总财务规模低于 100 万美元的个人或实体可在额外授权下生产使用；对外提供托管推理服务、或以超过该门槛的第三方名义生产使用，需要商业许可。模型与 LoRA 另有各自条款。

## 我们做了什么

相对上游的 tela v0.5.22 与 Tela Desktop 0.11.0，本项目的改动都在“使用层”，没有修改它们的源码仓库：

### 1. 可移植启动（Tela Desktop 配置层）

`TelaDesktop\portable-setup.ps1` 在每次启动时按整合包当前位置：

- 重写 `settings.json` 的模型、缓存、输出目录；
- 递归修正历史 `job.json` 里的绝对路径（含 `argv`、产物、参考图）；
- 删除上一台机器的 `instance.json` 与指向别处的引擎 `state.json`（不再写死版本号）；
- 跳过首次向导、关闭引擎更新检查；
- 兼容 Windows PowerShell 5.1（`启动图形界面.bat` 调用的就是它）。

### 2. 转发壳 `bin\tela.exe`

一个约 12 KB 的 C# 启动器，位于真引擎 `bin\tela-engine.exe` 前面：

- 参数里同时有 `--shots` 与 `--prompt` 时，丢掉 `--prompt`（引擎不接受两者同用）；
- **故事板提示词框生效**：任务 `job.json` 为 `mode=storyboard` 且 `storyboard.source != "inline"` 时，按 `spec.prompt.text` 的「镜头N（Xs）：」镜头块解析出新镜头表（`seconds` 取括号秒数，`chain`/`seed`/`prompt_neg` 等附加字段沿用同序号镜头），重写该任务的 `assets\storyboard.json`（裸数组），再交给 0.5.22 引擎；解析不出镜头块时退回 `spec.storyboard.shots`。`source == "inline"`（「工具 → 故事板」直接渲染的整板）保持原样，只在文件缺失时补写；
- 兼容极旧任务（只有 `--prompt @文件` 没有 `--shots`）时仍会自动生成 `--shots`；
- 其余参数原样转发，继承 stdio 与退出码；故事板需要镜头却读不到时返回 128；
- 调试：`TELA_SHIM_DEBUG=1` 时只打印解析结果与重写摘要，不启动引擎。

源码在 [`scripts/tela-shim.cs`](scripts/tela-shim.cs)，可用 [`scripts/build-shim.ps1`](scripts/build-shim.ps1) 重新编译。

### 3. 界面增强（Tela Desktop 0.11.x 前端）

| 功能 | 文件 | 说明 |
|---|---|---|
| 队列「↺ 复用参数到工作台」 | `payload/ui/tela-enhance-0110.js` | 队列详情标题下注入按钮：按 `jobId` 找作品库记录 → `GET /api/library/<id>/spec` → `PUT /api/specs/main` → 跳到 `#/generate`（整页刷新后载入主草稿）。所有参数可改；失败/无产出的任务不在作品库，会提示改用「重试」 |
| 生成页故事板改稿 | 无界面代码（转发壳承担） | 复用故事板作品后，提示词框里的「镜头N（Xs）：…」文本可直接改词、改秒数、增删镜头，提交时由转发壳重写镜头表 |

0.4.1 时代自写的「✎ 分镜编辑器」「↺ 复用参数」「tela-extra.css」以及 `window.__telaDraftStore` 补丁已**退役**：0.11.0 原生已有作品库「一键复现 / 载入内嵌参数 / 1:1 回放」和「工具 → 故事板」卡片编辑器（逐镜提示词、时长、seed、负面词、cfg、衔接、逐镜参考、校验、渲染整板），不再需要改 `index-*.js`。安装脚本会自动把残留的旧文件备份并移除，只在 `index.html` 末尾加一行 `<script src="/assets/tela-enhance-0110.js">`。

界面结构截图：`docs/images/`（队列复用按钮、复用后的工作台、原生故事板编辑器）。

### 4. 打包与清理

`scripts/clean-for-share.ps1`（`打包前清理.bat`）：删除 WebView 缓存、日志、`instance.json`、引擎 `state.json`，清空配置里的本机路径；**保留**任务记录与 `output` 成品。

### 5. Agent 技能与文档

`payload/skills/tela-manju-bundle`：给 Agent 用的完整作业规范（已按 0.5.22 / 0.11.0 重写），包括模型选择、命令模板、显存与帧数口径、故事板（含 0.5.22 `chain` 默认 true 的变化）、复用与故事板改稿链路、转发壳行为、界面排查、报错对照表，以及整理版 H3 提示词格式。

### 6. 实测

测试机：RTX 4060 Ti 16 GB（sm_89，驱动 621.40）、Windows、31.2 GB 内存；tela v0.5.22（cu134）+ Tela Desktop 0.11.0。

| 项目 | 结果 |
|---|---|
| `tela doctor` | 退出码 0；`v0.5.22 (abi v5)`；presets 含 `ideogram4.6.txt` |
| 界面启动与数据保留 | 17 条任务 / 15 件作品库记录全部保留，读取外部引擎 0.5.22 |
| 作品库「一键复现」故事板作品 | 成功；提示词框回填 6 镜全文（1067 字），校验通过 |
| 队列详情「↺ 复用参数到工作台」 | 成功；参数载入工作台；失败任务给出提示 |
| 复用故事板作品 → 改提示词为 1 镜 2 秒 → 提交 | 成功；`run.log` 记录 `tela shim: storyboard rebuilt from prompt-text -> 1 shot(s)`，56 帧，56.6 秒出片 |
| 原生「工具 → 故事板」新建镜头 | 成功；镜头卡片可编辑、校验、保存 |
| 22 帧 480×832 / 73 帧 / 图片等旧测试 | 见 `docs/TESTED.md`（v0.5.19 时代记录仍保留作参考） |

## 快速开始

### 前提

1. 一个已经组装好的 tela 整合包目录，包含：
   - `bin\tela-engine.exe`（tela v0.5.22 的真引擎；官方 zip 解压后把 `bin\tela.exe` 改名成它，并保留 `tela.dll`、`cublasLt64_13.dll`、`cudart64_13.dll`）
   - `TelaDesktop\TelaDesktop.exe`（0.11.0）
   - `models\...` 下 7 个模型文件
   - `ffmpeg\ffmpeg.exe`、`ffmpeg\ffprobe.exe`
   - `output\`、`cache\` 可写
2. 关闭 Tela Desktop 窗口。

### 安装

把本仓库的 release 包 `tela-desktop-kit-v2.0.0.zip` 解压到**整合包根目录**（与 `bin`、`models` 同级），双击：

```text
安装增强.bat
```

或命令行：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\apply-kit.ps1 -Root "D:\tela-manju-bundle"
```

脚本会：迁移旧引擎布局 → 安装转发壳 → 安装界面增强（并清理旧版残留）→ 安装便携启动与维护脚本 → 安装技能 → 引擎版本自检 → 打印版本。所有被覆盖的文件备份在 `<包>\_kit-backup\<时间戳>\`。

之后双击 `启动图形界面.bat`。队列里点开任一任务，标题下方出现「↺ 复用参数到工作台」即表示界面增强生效。

### 从零组装

见 [`docs/ASSEMBLE.md`](docs/ASSEMBLE.md)：上游下载地址、模型放置清单、ffmpeg 与界面目录要求、分享前清理。

## 仓库结构

```text
安装增强.bat                 解压到整合包根目录后双击
scripts/
  apply-kit.ps1              安装/升级增强层（幂等，自动备份）
  portable-setup.ps1         每次启动按当前位置重写配置
  fix-engine.ps1             引擎版本自检（< 0.5.20 才套用旧代码页补丁）
  clean-for-share.ps1        打包前清理
  tela-shim.cs               转发壳源码
  build-shim.ps1             用 .NET Framework 的 csc 重新编译
  *.bat                      启动、检查引擎、清理的包装
payload/
  bin/tela.exe               编译好的转发壳（我们自己的代码，MIT）
  ui/tela-enhance-0110.js    队列详情复用按钮（0.11.x）
  skills/tela-manju-bundle/  Agent 技能
docs/
  ASSEMBLE.md                从零组装与分享
  WHAT-WE-CHANGED.md         改动细节与文件级说明
  TESTED.md                  测试记录
  images/                    界面截图（0.11.0）
THIRD_PARTY_LICENSES/        上游许可全文
```

## 不包含什么，为什么

- **模型（约 88.7 GB）**：GitHub 单文件上限 100 MB，仓库也不适合放二进制大模型；模型许可也不允许在本仓库再分发。请把模型放到 `models\` 对应子目录，文件名必须一致。
- **tela 引擎与 Tela Desktop 本体**：体积、许可与更新节奏都应由上游控制。本仓库只提供针对它们的转发壳与增强。
- **ffmpeg**：体积大、许可独立，请自行放入 `ffmpeg\`。

因此，如果对方只拿到本仓库，得到的是“增强层”，还需要一个已组装的整合包（或按 `docs/ASSEMBLE.md` 自行组装）。

## 已知限制

- 适配 **tela v0.5.22 + Tela Desktop 0.11.0**。界面升级换了前端时 `tela-enhance-0110.js` 通常仍可用（只依赖 `.job-detail-head` 与 `/api/*`）；若 DOM 变化按钮消失，按 `docs/WHAT-WE-CHANGED.md` 第 4 节调整即可。引擎升级后请先跑 `tela.cmd doctor` 确认版本。
- 官方 zip 的 `bin\tela.exe` 是真引擎，本包把它改名为 `bin\tela-engine.exe` 并由转发壳占用 `bin\tela.exe`；升级引擎时**不要**丢掉转发壳。
- 界面里的「检查客户端更新 / 引擎可更新 / 一键更新」不要点，会把便携布局换成官方安装版。
- 所有路径建议纯英文、无空格。输出路径含中文时，引擎会画面生成完但写文件失败（`ffmpeg: WriteFile failed (win32 error 109)`）。
- 16 GB 显存起步；同时只能跑一个生成任务，界面和命令行不要并行抢卡。
- 故事板单镜上限 651 帧（27.1 秒）；秒数会吸附到 `17k+5` 帧；v0.5.22 起 `--shots` 的 `chain` 省略时默认 `true`，要硬切请显式写 `false`。
- 队列复用按钮依赖作品库索引：失败或没有产出的任务不在作品库，无法复用参数，请用「重试」。
- 商业使用与再分发请遵守 tela 的 BUSL 与各模型许可；本项目不提供法律意见。

## 许可

- 本仓库中**由本项目编写**的脚本、JS、转发壳、文档与技能：MIT，见 [`LICENSE`](LICENSE)。
- 上游许可与归属：见 [`NOTICE.md`](NOTICE.md)、[`THIRD_PARTY.md`](THIRD_PARTY.md) 与 [`THIRD_PARTY_LICENSES/`](THIRD_PARTY_LICENSES)。本仓库不包含上游程序与模型。

## 免责声明

本项目为非官方整合工具，与 Sfumato AI、mailzwj、MiniMax 及模型/LoRA 作者无隶属关系，也未获得其背书。使用前请自行确认所在地法律、上游许可与模型条款。因使用本工具造成的设备、数据或版权问题，由使用者自行承担。