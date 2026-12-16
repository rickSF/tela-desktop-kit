---
name: tela-manju-bundle
description: 通过本机已解压的 tela 漫剧整合包（文件夹名通常为 tela-manju-bundle，入口是 tela.cmd）在本地 NVIDIA 显卡上生成图片和视频。用于为漫剧、短剧、分镜逐个镜头出图出片、用角色或场景参考图生成视频、生成带声音的视频、批量生成并拼接镜头。使用前会把每个镜头的描述改写成 H3 的标准格式提示词（英文正文加原文台词），再交给 tela。当用户提到 tela 整合包、漫剧整合包、tela.cmd，或要求用整合包给剧本、分镜、镜头清单生成画面时使用。需要用户提供整合包所在文件夹的路径。
---

# tela 漫剧整合包调用

整合包内置 tela v0.5.22（CUDA 13.4 构建，已由官方修复中文系统启动问题）与图形界面 Tela Desktop 0.11.0，两个模型和全部依赖都在包内，本机离线运行。下面 `<包>` 指整合包文件夹，例如 `D:\tela-manju-bundle`。

## 1. 确认整合包位置

- 用户没给路径时，问一次整合包解压到了哪里，不要自行下载安装，也不要全盘搜索。
- 确认 `<包>\tela.cmd` 和 `<包>\models` 存在，否则告诉用户路径不对。
- 第一次使用时先运行自检，退出码为 0 才继续：

```powershell
& "<包>\tela.cmd" doctor
```

自检会输出引擎版本（`v0.5.22 (abi v5)`）、显卡（sm_89 / 16 GB）、`checkpoints | te=1 vae=3 lora=1`、ffmpeg=ok。

## 2. 必须遵守的规则

1. 只通过 `<包>\tela.cmd` 执行命令。不要运行裸的 `tela`，不要自行下载模型或升级程序。注意 `bin` 里有两个程序：`tela.exe` 是本包的**转发壳**（约 12 KB），`tela-engine.exe` 才是**真引擎**；两个都不能删、不能改名。转发壳做的事见第 11 节。
2. 每条生成命令都必须带 `--checkpoint`，文件名只能是下面两个之一：
   - 出视频：`minimax_h3_hybrid_fl2va_ref2va_b25-49.safetensors`
   - 出图片：`minimax_h3_image_pruned_bf16.safetensors`（只能出图）
3. 所有文件路径必须纯英文、不带空格，包括整合包路径、输出路径、参考图路径、提示词文件路径。路径含中文时，画面会生成完但写文件失败。中文文件先复制到英文路径再用。
4. 交给 tela 的提示词必须是标准格式，不能直接用分镜里的中文描述。每次生成前按第 6 节改写，存成 UTF-8 文本文件，再用 `--prompt "@文件路径"` 传入，不要把提示词直接写在命令行里。
5. 一次只运行一个生成任务，上一步结束后再运行下一个。图形界面正在生成时不要提交任务，两者会抢占显卡。
6. 默认逐镜头生成，不要一次提交很多镜头。分镜表 `--shots @文件.json` 支持中文提示词；要一次连续出多镜时使用，JSON 文件路径必须纯英文。`--shots` 不能与 `--prompt` 同时出现。
7. `--steps` 和 `--knots` 不能同时写。带加速 LoRA 的视频默认 `--steps 6`（配合 `--sampler lcm`）；25 步是图片模型的默认值，视频用 25 步会慢一个数量级。`--size` 的宽高必须是 32 的倍数。`--frames` 会自动吸附到 17k+5（22、39、56、73、90、107……），按 24 帧每秒估算时长。
8. 输出文件已存在时不会被覆盖，会自动改名为 `名字_00001`。每个镜头使用不同的输出文件名。
9. 提示词格式以本技能 `references\h3-prompt-format.md` 为准。包里的官方英文文档（`<包>\skills\tela`）是 v0.5.19 时代的说明，命令示例使用裸 `tela` 和本包没有的模型名；需要查写法时可以参考，命令一律以本技能为准。
10. 不要删除 `<包>\TelaDesktop\data` 和 `<包>\output` 里的文件。界面上的任务卡依赖前者记录、后者成品，删掉任何一边，用户的历史作品就会失去画面。用户要求清理时必须先问清是只删测试件还是连记录一起删。
11. 界面里的「检查客户端更新 / 引擎可更新 / 一键更新」不要点：本包是便携布局（外部引擎 + 转发壳 + 便携配置），点了会把界面或引擎换成官方安装版，破坏便携启动。要升级时整包替换（见第 8 节）。

## 3. 命令模板

在 PowerShell 中按下例调用，把 `<包>`、路径、种子换成实际值。以下模板均已在 RTX 4060 Ti 16GB 上实测通过。

加速视频（默认使用，6 步出片）。`--sampler lcm`、`--knots`、`--spark on` 三项与加速 LoRA 一起写：

```powershell
$vid  = 'minimax_h3_hybrid_fl2va_ref2va_b25-49.safetensors'
$pika = 'pika_h3_flex_ref2va_v1_bf16.safetensors'
$knots = '1.0,0.972973,0.923077,0.8,0.571429,0.333333,0.0'

& "<包>\tela.cmd" render --checkpoint $vid --lora "${pika}:1.0:fold" --sampler lcm --knots $knots --spark on --audio none --frames 22 --size 480x832 --seed 1 --prompt "@D:\work\prompt.txt" -o D:\work\shot_001.mp4
```

| 用途 | 在模板上改动 |
|---|---|
| 用参考图（角色设定图、场景图） | 加 `--ref "D:\work\ref\role.jpg"`，可重复写多张，顺序对应提示词里的 `<Picture 1>`、`<Picture 2>`；0.5.22 起参考后可跟 `:match` / `:max` 控制强度，或 `:prompt` 表示只作提示词参考不喂图 |
| 生成声音 | 把 `--audio none` 换成 `--audio generate` |
| 不用加速 | 把 LoRA、`--sampler`、`--knots`、`--spark` 四项换成 `--lora none` |
| 横屏 | `--size 832x480`（与竖屏像素数相同，未单独实测） |

常用参数：竖屏 480x832，方图 512x512；帧数 22（约 1 秒）、56（约 2 秒）、73（约 3 秒）。

出图片：

```powershell
& "<包>\tela.cmd" render --checkpoint minimax_h3_image_pruned_bf16.safetensors --lora none --image-vae auto --size 1024x1024 --seed 1 --prompt "@D:\work\prompt.txt" -o D:\work\still_001.png
```

一次连续出几镜（分镜表）。JSON 可为裸数组或带 `shots` 数组的文档，每镜可写 `prompt`、`seconds`（或 `frames`）、`chain`、`seed`、`prompt_neg`、`cfg`、`refs`、`refmods`（0.5.22 支持逐镜字段）：

```powershell
& "<包>\tela.cmd" render --checkpoint minimax_h3_hybrid_fl2va_ref2va_b25-49.safetensors --lora "${pika}:1.0:fold" --sampler lcm --knots $knots --spark on --audio none --size 480x832 --seed 1 --shots "@D:\work\board.json" -o D:\work\shots.mp4
```

耗时参考（RTX 4060 Ti 16GB）：22 帧 480x832 约 23~35 秒，73 帧 480x832 约 46~77 秒，1280x704 73 帧带声音约 109 秒，1024x1024 图片约 24 秒，2 镜分镜表约 117 秒。0.5.22 同卡实测：单镜 2 秒（56 帧，640×1120，6 步 w4a8）约 56 秒。换到其他显卡会有差异。

## 4. 批量做漫剧镜头

1. 把剧本或分镜整理成镜头清单：编号、镜头描述、台词和旁白、时长、画幅、使用的参考图、种子。清单给用户确认后再开始生成。
2. 按第 6 节把每个镜头改写成标准格式提示词，一个镜头一个提示词文件，逐条运行命令，前一条结束后再运行下一条。输出命名为 `shot_001.mp4`、`shot_002.mp4`。
3. 同一角色的镜头复用同一组角色参考图，以保持人物外观一致。
4. 某个镜头失败时，按第 5 节处理；同一镜头最多重试 2 次，可换种子或缩小尺寸、帧数。
5. 需要合成一集时，用包内 ffmpeg 拼接。先写一个清单文件，每行一个镜头，路径用正斜杠：

```
file 'D:/work/out/shot_001.mp4'
file 'D:/work/out/shot_002.mp4'
```

```powershell
& "<包>\ffmpeg\ffmpeg.exe" -y -f concat -safe 0 -i D:\work\out\list.txt -c copy D:\work\out\episode_01.mp4
```

拼接要求各镜头画幅一致。

6. 完成后告诉用户：每个镜头的文件路径、种子、是否成功；失败的镜头说明原因和已做过的重试。同时保存一份记录每个镜头参数的清单文件，方便以后复现。

## 5. 报错处理

| 现象 | 原因 | 处理 |
|---|---|---|
| 输出路径显示为乱码，`ffmpeg: WriteFile failed (win32 error 109)` | 路径含中文 | 把相关路径全部改成纯英文后重跑 |
| `no tensor model.diffusion_model...comfy_quant` | `--checkpoint` 不是本包的两个模型之一 | 改用第 2 节列出的文件名 |
| `image-only checkpoint only supports single-frame rendering` | 用图片模型出视频 | 视频改用视频模型 |
| `tela: --shots cannot be combined with --prompt` | 分镜表和提示词同时传了 | 二选一；界面走转发壳时由壳自动剥掉 `--prompt` |
| `shot N is missing a string 'prompt'` / 故事板被拒 | 故事板里有空提示词的镜头 | 补齐每一镜的提示词，再提交 |
| 提示显存不足 | 显卡被其他程序占用，或尺寸、帧数过大 | 关闭其他占显卡的程序；减小 `--frames` 或 `--size` |
| 命令窗口一闪就退，退出码是 -1073741819 | 程序启动即崩溃 | 先运行 `<包>\doctor.bat` 自检；仍失败用 `tela.cmd --version` 确认引擎文件完整（见第 8 节） |
| 旧版症状：`Win32 error 1113`，几秒内退出 | 包内引擎被换成了 0.5.19 及更早的旧版 | 换回本包 `bin` 里的 v0.5.22 引擎；`修复引擎.bat` 只会自检并提示，不再需要补丁 |

## 6. 提示词写法

每次生成都必须先做这一步，图片和视频都一样：

1. 读本技能文件夹里的 `references\h3-prompt-format.md`（与本文件在同一文件夹）。
2. 按其中的规则把镜头描述改写成标准格式：带参考图的视频用六段式，不带参考图的视频用三字段式，图片用两三句的简短描述。正文用英文，台词保留原文并放进 `<d>[Chinese] ...</d>` 标签。
3. 按其中的“提交前自检”逐项核对，特别是台词标签数量与剧本句数一致、参考图编号与 `--ref` 顺序一致。
4. 把结果存成 UTF-8 文本文件再交给 tela。

`h3-prompt-format.md` 末尾附有两个在本包实测通过的完整样例，可以照着写。

## 7. 图形界面与任务记录（排查时看这里）

用户用界面出图出片时，界面就是包里的 Tela Desktop 0.11.0，产物同样落在 `<包>\output`。

1. 启动必须用 `<包>\启动图形界面.bat`。它每次启动会把模型、缓存、输出目录写回界面配置；直接双击 `TelaDesktop\TelaDesktop.exe` 会找不到本包的模型。
2. 任务记录在 `<包>\TelaDesktop\data\jobs\<任务id>\job.json`（含 `spec`、`argv`、`display`、`error`）和同目录 `run.log`；界面索引在 `data\config`、`data\library\index.sqlite3`。
3. 卡片显示“失败”时，先读 `job.json` 的 `error` 与 `run.log` 再判断，不要凭截图猜。最常见的是模式与模型不匹配：文生视频模式选了图片模型，报 `image-only checkpoint only supports single-frame rendering`。
4. 产物路径写在 `job.json` 的 `artifacts` 里。成品文件被移走或删掉，卡片就变成没有产物；记录目录被删掉，卡片直接消失。这两个目录属于用户的作品，不要动。
5. 界面正在生成时不要提交命令行任务，两者会抢显卡。
6. 界面顶部「引擎可更新 / 客户端更新」不要点（见第 2 节第 11 条）。
7. 界面版本核对：`<包>\TelaDesktop\data\logs\app-*.log` 开头会写 `Tela Desktop 0.11.0 starting`；`/api/engine` 返回 `external: true`、`version: 0.5.22`。

## 8. 引擎版本与升级（v0.5.22）

包内引擎是 tela v0.5.22（cu134 构建，`--version` 显示 `sfumato tela 0.5.22 (abi v5)`）。这些知识用于解释现象、判断故障：

1. 中文系统启动崩溃已在官方 v0.5.20 修复（上游 issue #260/#262），本包不再对 `tela-engine.exe` 打任何补丁。`修复引擎.bat` 现在只打印版本并提示“无需补丁”，仅当检测到 < 0.5.20 的旧引擎时才套用旧补丁。
2. 0.5.19 → 0.5.22 的主要变化：CUDA 13.4 运行时（`cublasLt64_13.dll` / `cudart64_13.dll`，驱动需 R580+，本机 621.40 正常）；ControlNet-Union v2；原生 3D-Conv Latent Upscaler / SelfLift；RelayVSR x4；`--dial` 引导；`--ref path:match|:max|:prompt`；Turing sm_75 支持；H3 性能优化；新增 `ideogram4.6` 预设；`--shots` 自 0.5.22 起默认 `chain: true`（要硬切必须显式写 `chain: false`）；支持原生 FP16 Video VAE 解码（`--quant vae-video-dec=fp16`）；text=w4a16 精度选项等。
3. 引擎文件布局：`bin\tela-engine.exe`（真引擎）+ `tela.dll` + `cublasLt64_13.dll` + `cudart64_13.dll`，`bin\tela.exe` 是 12 KB 转发壳。0.5.19 时代的 `h3.dll` / `cudart64_12.dll` 已不再使用，旧文件备份在 `_kit-backup\20261216-engine-0519\`。
4. 校验方式：`& "<包>\tela.cmd" doctor` 退出码 0，且版本显示 `v0.5.22 (abi v5)`、`gpu ... supported`、`presets` 含 `ideogram4.6.txt`。
5. 界面顶部「引擎可更新」是界面缓存的版本信息；启动脚本会清掉指向别处的缓存，本包引擎位于 `<包>\bin`（外部目录），不要点更新。
6. 升级整合包的做法：下载上游 `sfumato-ai/tela` 的 `tela-windows-x86_64-cu134.zip` 与 `mailzwj/TelaDesktop` 的 `TelaDesktop-Setup-<版本>.exe`；引擎解压后把 `bin\tela.exe` 改名为 `tela-engine.exe` 复制到本包 `bin\`，同时复制 `tela.dll`、`cublasLt64_13.dll`、`cudart64_13.dll` 和 `presets\` 新增文件（保留本包 `bin\tela.exe` 转发壳！）；界面安装器按注册表 `HKCU\Software\TelaStudio\InstallDir` 就地升级到现有目录，`data\` 会保留。升级后检查 `TelaDesktop\_internal\web\dist\assets` 是否出现新的 `index-*.js`，若是新版前端且不再是 0.11.x，需要重新核对 `tela-enhance-0110.js`（第 10 节）与 `tools\fix-engine.ps1` 的版本判断。
7. 说明文字（`<包>\使用说明.txt`）与本文件保持同一口径。

## 9. 故事板（多镜一次出片）

故事板就是 tela 的分镜表渲染：给一个 JSON，里面若干镜头，引擎逐个渲染后拼成一个 mp4。做 10 秒以上的连续段落优先用它，不要硬堆单镜帧数。

字段与硬规则：

| 字段 | 说明 |
|---|---|
| `prompt` | 必填，该镜头描述（可中文） |
| `seconds` 或 `frames` | `seconds` 按 24fps 折算并吸附到 `17k+5`（5 秒→124 帧）；`frames` 直接给帧数 |
| `chain` | **0.5.22 起省略时默认 true**：接着上一镜的尾帧继续，人物和光线不易跳变；要硬切必须显式写 `false`。界面新提交的镜间串联由「与上一镜衔接」勾选控制（不勾会显式写 `chain:false`）；从旧任务复用的分镜在 `prompt.text` 里改文本时，`chain` 沿用原任务镜头表 |
| 单镜上限 | 651 帧（27.1 秒）。超了必须拆镜；30 秒成片按 6 镜 × 5 秒来排 |
| 可选 | `seed`、`prompt_neg`、`cfg`、`refs`、`refmods`（逐镜参考，0.5.22+） |

- 多镜由引擎各自渲染后按 `chain` 串接或硬切拼接，输出是单个文件，不需要自己再拼。
- 要声音就把 `--audio none` 换成 `--audio generate`，分镜表同样按镜头生成音频；每个镜头的 `prompt` 里用一段【声音】写清雨声、脚步声、环境声或台词，生成出来的声音才贴合画面。
- 命令行 `--shots @文件.json` 与 `--prompt` 二选一。界面 0.11.0 提交故事板时会自己写 `--shots @<任务目录>\assets\storyboard.json`（内容为裸数组），不会同时传 `--prompt`；本包转发壳仍兜底剥掉误传的 `--prompt`。

命令行模板（6 步 + 加速 LoRA，0.7 MP 竖屏）：

```powershell
$vid   = 'minimax_h3_hybrid_fl2va_ref2va_b25-49.safetensors'
$pika  = 'pika_h3_flex_ref2va_v1_bf16.safetensors'
$knots = '1.0,0.972973,0.923077,0.8,0.571429,0.333333,0.0'
& "<包>\tela.cmd" render --checkpoint $vid --lora "${pika}:1.0:fold" --shots "@D:\work\board.json" `
  --sampler lcm --steps 6 --cfg 1 --shift 6/3 --knots $knots --quant dit=w4a8 --spark on `
  --audio none --width 640 --height 1120 --frames 124 --seed 7 --crf 16 --pix-fmt yuv420p `
  --name storyboard-30s
```

- 分辨率口径：界面里的 `0.7` 就是 0.7 MP，9:16 换算成 640×1120（宽高都是 32 的倍数）。
- 步数：带加速 LoRA 的视频一律 `--steps 6`；25 步是图片模型（euler）的默认值，视频用 25 步会慢一个数量级。`--steps` 和 `--knots` 不能同时写，二选一。
- 实测（0.5.19，6 镜 × 5 秒、640×1120、6 步、w4a8）：单镜 162.6 秒，整片 31.0 秒共 16 分 10 秒，峰值显存 13.5 GB。0.5.22 实测单镜 2 秒（56 帧）约 56.6 秒。

## 10. 复用参数（队列与作品库）

0.11.0 界面原生提供作品库复用，本包在队列详情页补了一个同源按钮：

1. **作品库**（`#/library`）选中一件作品，右侧/下方有四个原生按钮：
   - 「一键复现」：读取该作品的完整 `spec`（`GET /api/library/<id>/spec`），写入主草稿 `main` 并跳到 `#/generate`，所有参数可改，改完点「开始生成」。提示词不会空着：故事板作品会显示 `镜头1（5s）：…` 全文；普通视频/图片作品显示原提示词。
   - 「载入内嵌参数」：从成品内嵌的 RenderSpec 读取参数（0.5.22/0.11.0 新产物才会写入）。
   - 「1:1 回放」：直接用成品内嵌的 RenderSpec 重新提交一个一模一样的任务。
   - 「定位产物」：跳到输出目录。
2. **队列**（`#/queue/<任务id>`）详情页标题下方有本包补的「↺ 复用参数到工作台」：按钮是 `TelaDesktop\_internal\web\dist\assets\tela-enhance-0110.js` 注入的，点击后查找该任务在作品库里的记录（`jobId` 对应），取它的 `spec` 写入主草稿 `main` 并刷新到 `#/generate`，效果与作品库「一键复现」一致。若该任务不在作品库（失败或没有产出文件的任务不保留参数快照），会提示复用失败，此时用队列里的「重试」。
3. 两个入口都不会改动原任务与原产物；草稿在 `TelaDesktop\data\config\specs\main.json`，删了只是丢草稿，不影响作品。
4. 复用后可以改的东西：提示词正文、模型/LoRA、采样器与步数、尺寸/画幅、帧数或时长、种子、参考素材、音频模式等全部字段。提交前看底部「校验通过」（阻断项为 0 才能生成）和「命令预览」。
5. **故事板作品的复用注意**：一键复现后草稿 `mode=storyboard`、`storyboard.source="file"`，`storyboard.shots` 是原任务镜头表，提示词框显示的是 `镜头N（Xs）：…` 文本。此时在工作台里**直接改提示词框是有效的**——本包 `bin\tela.exe` 转发壳会在引擎启动前把提示词框文本按「镜头N（Xs）：」重新解析成镜头表，覆盖该任务 `assets\storyboard.json` 再交给引擎（每镜的 `chain` 等附加字段沿用原任务同序号镜头；删掉某镜块就少一镜，改 `（5s）` 就是改时长）。这弥补了 0.11.0 原生实现里“工作台故事板模式改提示词框不入参数”的缺口。实测：一键复现 31 秒 6 镜作品 → 把提示词改成 1 镜 2 秒 → 提交，`run.log` 出现 `tela shim: storyboard rebuilt from prompt-text -> 1 shot(s)`，引擎按新文本 `frames=56` 出片成功（约 57 秒）。
6. 「↺ 复用参数到工作台」注入脚本随界面一起加载（`index.html` 末尾一行 `<script src="/assets/tela-enhance-0110.js">`）。界面升级换了新前端时该脚本通常仍可用（只依赖 DOM 类名 `.job-detail-head` 和 API）；若界面结构变化按钮消失，重新对照 `dist\index.html` 与 `.job-detail` 的 DOM 调整即可。

## 11. 故事板编辑：原生「工具 → 故事板」与转发壳

0.11.0 起，旧版自写的「✎ 分镜编辑器」弹窗、`tela-reuse.js`、`tela-extra.css` 已随 0.4.1 一起退役（旧文件在 `_kit-backup\20261216-old-ui\`，不要再装回新版前端），对应能力由官方原生功能承接：

1. **编辑镜头卡片**：左侧导航「工具」→「故事板」（`#/tools/storyboard`，或「新建故事板」）。每张镜头卡片可改：提示词、时长来源（跟随全局 73 帧 / 指定帧数 / 指定秒数）、seed、负面提示词 `prompt_neg`、`cfg`、「与上一镜衔接」（0.5.22+，勾选写入 `chain:true`，不勾显式 `chain:false`）、镜头参考（添加素材 / 从作品库选；0.5.22+ 逐镜 `refs/refmods`）。可上移/下移/复制/删除镜头、添加镜头，自动保存到 `TelaDesktop\data\config\storyboards\sb-*.json`，可导入/导出 `storyboard.json`。
2. **校验与提交**：页面底部实时校验（如「第 1 镜没有提示词」会阻断），底部「渲染整板」保存并提交 `POST /api/storyboards/<id>/submit`，跳到 `#/queue/<任务id>`；这是 `storyboard.source="inline"` 的任务，转发壳不覆盖它的镜头表。
3. **在工作台改故事板（复用任务）**：见第 10.5 节——改 `prompt.text` 的「镜头N（Xs）：」文本即生效。
4. **转发壳 `bin\tela.exe` 的完整行为**（源码 `tools\tela-shim.cs`，`csc` 编译）：
   - 有 `--shots` 时丢掉误传的 `--prompt`；
   - 任务 `job.json` 为 `mode=storyboard` 且 `storyboard.source != "inline"` 时，按 `spec.prompt.text` 的「镜头N（Xs）：」镜头块重写 `<任务目录>\assets\storyboard.json`（裸数组，`seconds` 取括号里的秒数，缺省沿用原镜头/5 秒，`chain`/`seed`/`prompt_neg` 等附加字段沿用同序号镜头）；解析不出镜头块时退回 `spec.storyboard.shots`；
   - `source == "inline"` 时信任界面/服务端写好的镜头表（仅当文件缺失才用 `spec.storyboard.shots` 补写）；
   - 兼容极旧任务（只有 `--prompt @文件` 没有 `--shots`）时自动生成 `--shots`；
   - 调试：设置环境变量 `TELA_SHIM_DEBUG=1` 只打印解析结果不启动引擎。
5. 口径提醒：
   - 故事板模式下要声音：全局音频模式设 `generate`（界面默认「生成语音」），每镜 prompt 里写【声音】段，否则成片无声。
   - 界面最上方模式是「故事板」时，提示词框文本就是工作台可编辑入口；复杂逐镜参数（seed/负向/逐镜参考/衔接）请到「工具 → 故事板」编辑。

## 12. 0.11.0 界面新功能速览（排查/教学时可用）

- **任务详情采样预览**：运行中可看到采样过程缩略图（`/api/jobs/<id>/preview`）。
- **提示词助手**（`#/tools/prompt`）：AI 优化（云端 OpenAI 兼容端点或本地 llama.cpp/GGUF），内置 `h3-prompt-writing` 技能说明；支持素材理解（图片/视频/音频）。
- **作品库**：`载入内嵌参数`、`1:1 回放`、筛选/收藏/标签。
- **任务队列**：`/api/queue/export` / `import` 批量导入导出；失败任务「重试」。
- **服务控制台**（`#/serve`）：`tela serve` 本地服务管理。
- **素材槽**：「从作品库选」、`:prompt` 仅提示词参考。
- **高级工具**：`--extend` 续写、`--dub` 配音（`#/tools/dub`）、RefMod 构建器（`#/tools/refmod`）。
- **预设**：`presets\ideogram4.6.txt` 为 0.5.22 新增（本包已补）。

## 13. 整合包文件地图（换版/排障用）

- `bin\`：`tela.exe`（转发壳 12 KB）、`tela-engine.exe`（真引擎 0.5.22）、`tela.dll`、`cublasLt64_13.dll`、`cudart64_13.dll`、VC 运行库。
- `TelaDesktop\`：Tela Desktop 0.11.0 安装目录（`TelaDesktop.exe`、`_internal\`、`data\`、`portable-setup.ps1`）。`data\config\` 下：`settings.json`、`specs\main.json`（主草稿）、`storyboards\`、`instance.json`（运行时端口/token，退出即删）、`capabilities\`（含 0.5.22.json）。
- `TelaDesktop\_internal\web\dist\`：`index.html`（引 `index-DgqW1ncp.js`、`index-ChyrkYro.css`、`tela-enhance-0110.js`）、`assets\tela-enhance-0110.js`（本包增强）。
- `tools\`：`tela-shim.cs`（转发壳源码）、`tela-shim.exe`（副本）、`fix-engine.ps1`（现为版本自检）、`clean-for-share.ps1`。
- `_kit-backup\`：换版备份（`20261216-engine-0519\` 旧引擎、`20261216-old-ui\` 旧版前端补丁）。
- `models\`（约 88.7 GB，7 个文件）、`ffmpeg\`、`assets\`、`presets\`、`output\`、`cache\`、`skills\`、`使用说明.txt`。