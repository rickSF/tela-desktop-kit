---
name: tela-manju-bundle
description: 通过本机已解压的 tela 漫剧整合包（文件夹名通常为 tela-manju-bundle，入口是 tela.cmd）在本地 NVIDIA 显卡上生成图片和视频。用于为漫剧、短剧、分镜逐个镜头出图出片、用角色或场景参考图生成视频、生成带声音的视频、批量生成并拼接镜头。使用前会把每个镜头的描述改写成 H3 的标准格式提示词（英文正文加原文台词），再交给 tela。当用户提到 tela 整合包、漫剧整合包、tela.cmd，或要求用整合包给剧本、分镜、镜头清单生成画面时使用。需要用户提供整合包所在文件夹的路径。
---

# tela 漫剧整合包调用

整合包内置 tela v0.5.19（已修正中文系统下的启动崩溃问题）、两个模型和全部依赖，在本机离线运行。下面 `<包>` 指整合包文件夹，例如 `D:\tela-manju-bundle`。

## 1. 确认整合包位置

- 用户没给路径时，问一次整合包解压到了哪里，不要自行下载安装，也不要全盘搜索。
- 确认 `<包>\tela.cmd` 和 `<包>\models` 存在，否则告诉用户路径不对。
- 第一次使用时先运行自检，退出码为 0 才继续：

```powershell
& "<包>\tela.cmd" doctor
```

## 2. 必须遵守的规则

1. 只通过 `<包>\tela.cmd` 执行命令。不要运行裸的 `tela`，不要下载模型，不要升级程序。若程序被换成了官方原版（症状是生成时报 Win32 1113），让用户双击 `<包>\修复引擎.bat` 重新修正，不要自行下载新版本。注意 `bin` 里有两个程序：`tela.exe` 是转发壳（当前约 8 KB，会把 `--prompt` 剥掉，并在故事板内联模式下把镜头写成 `assets\storyboard.json`），`tela-engine.exe` 才是真引擎；两个都不能删、不能改名，`修复引擎.bat` 会自动认准大文件去打补丁。
2. 每条生成命令都必须带 `--checkpoint`，文件名只能是下面两个之一：
   - 出视频：`minimax_h3_hybrid_fl2va_ref2va_b25-49.safetensors`
   - 出图片：`minimax_h3_image_pruned_bf16.safetensors`（只能出图）
3. 所有文件路径必须纯英文、不带空格，包括整合包路径、输出路径、参考图路径、提示词文件路径。路径含中文时，画面会生成完但写文件失败。中文文件先复制到英文路径再用。
4. 交给 tela 的提示词必须是标准格式，不能直接用分镜里的中文描述。每次生成前按第 6 节改写，存成 UTF-8 文本文件，再用 `--prompt "@文件路径"` 传入，不要把提示词直接写在命令行里。
5. 一次只运行一个生成任务，上一步结束后再运行下一个。图形界面正在生成时不要提交任务，两者会抢占显卡。
6. 默认逐镜头生成，不要一次提交很多镜头。分镜表 `--shots @文件.json` 在 v0.5.19 里已支持中文提示词（实测 2 个镜头通过），需要一次连续出多镜时可以少量使用；文件里的镜头描述可以写中文，但 JSON 文件本身的路径必须纯英文。
7. `--steps` 和 `--knots` 不能同时写。`--size` 的宽高必须是 32 的倍数。`--frames` 会自动吸附到 17k+5（22、39、56、73、90、107……），按 24 帧每秒估算时长。
8. 输出文件已存在时不会被覆盖，会自动改名为 `名字_00001`。每个镜头使用不同的输出文件名。
9. 提示词格式以本技能 `references\h3-prompt-format.md` 为准。包里的官方文档（`<包>\skills\tela`）是英文的完整说明，其中的命令示例使用裸 `tela` 和本包没有的模型名；需要查更多写法时可以参考，命令一律以本技能为准。
10. 不要删除 `<包>\TelaDesktop\data` 和 `<包>\output` 里的文件。界面上的任务卡依赖前者记录、后者成品，删掉任何一边，用户的历史作品就会失去画面。用户要求清理时必须先问清是只删测试件还是连记录一起删。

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
| 用参考图（角色设定图、场景图） | 加 `--ref "D:\work\ref\role.jpg"`，可重复写多张，顺序对应提示词里的 `<Picture 1>`、`<Picture 2>` |
| 生成声音 | 把 `--audio none` 换成 `--audio generate` |
| 不用加速 | 把 LoRA、`--sampler`、`--knots`、`--spark` 四项换成 `--lora none` |
| 横屏 | `--size 832x480`（与竖屏像素数相同，未单独实测） |

常用参数：竖屏 480x832，方图 512x512；帧数 22（约 1 秒）、56（约 2 秒）、73（约 3 秒）。

出图片：

```powershell
& "<包>\tela.cmd" render --checkpoint minimax_h3_image_pruned_bf16.safetensors --lora none --image-vae auto --size 1024x1024 --seed 1 --prompt "@D:\work\prompt.txt" -o D:\work\still_001.png
```

一次连续出几镜（分镜表，v0.5.19 支持中文提示词，实测 2 镜通过）。JSON 根为 `shots` 数组，每镜可写 `prompt`、`frames`（或 `seconds`）、`chain`：

```powershell
& "<包>\tela.cmd" render --checkpoint minimax_h3_hybrid_fl2va_ref2va_b25-49.safetensors --lora "${pika}:1.0:fold" --sampler lcm --knots $knots --spark on --audio none --size 480x832 --seed 1 --shots "@D:\work\board.json" -o D:\work\shots.mp4
```

耗时参考（RTX 4060 Ti 16GB）：22 帧 480x832 约 23~35 秒，73 帧 480x832 约 46~77 秒，1280x704 73 帧带声音约 109 秒，1024x1024 图片约 24 秒，2 镜分镜表约 117 秒。换到其他显卡会有差异。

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
| `tela: ... Win32 error 1113`，几秒内退出 | 程序被换成了官方未修正的版本，中文 Windows 上遇中文名进程即崩 | 让用户双击 `<包>\修复引擎.bat` |
| 提示显存不足 | 显卡被其他程序占用，或尺寸、帧数过大 | 关闭其他占显卡的程序；减小 `--frames` 或 `--size` |
| 命令窗口一闪就退，退出码是 -1073741819 | 程序启动即崩溃 | 让用户双击 `<包>\doctor.bat` 自检，并把结果反馈给整合包提供者 |

## 6. 提示词写法

每次生成都必须先做这一步，图片和视频都一样：

1. 读本技能文件夹里的 `references\h3-prompt-format.md`（与本文件在同一文件夹）。
2. 按其中的规则把镜头描述改写成标准格式：带参考图的视频用六段式，不带参考图的视频用三字段式，图片用两三句的简短描述。正文用英文，台词保留原文并放进 `<d>[Chinese] ...</d>` 标签。
3. 按其中的“提交前自检”逐项核对，特别是台词标签数量与剧本句数一致、参考图编号与 `--ref` 顺序一致。
4. 把结果存成 UTF-8 文本文件再交给 tela。

`h3-prompt-format.md` 末尾附有两个在本包实测通过的完整样例，可以照着写。

## 7. 图形界面与任务记录（排查时看这里）

用户用界面出图出片时，界面就是包里的 Tela Desktop，产物同样落在 `<包>\output`。

1. 启动必须用 `<包>\启动图形界面.bat`。它每次启动会把模型、缓存、输出目录写回界面配置；直接双击 `TelaDesktop\TelaDesktop.exe` 会找不到本包的模型。
2. 任务记录在 `<包>\TelaDesktop\data\jobs\<任务id>\job.json`（含 `argv`、`display`、`error.detail`）和同目录 `run.log`，索引是 `data\jobs\index.sqlite3`。
3. 卡片显示"失败"时，先读 `job.json` 的 `error.detail` 再判断，不要凭截图猜。最常见的是模式与模型不匹配：文生视频模式选了图片模型，报 `image-only checkpoint only supports single-frame rendering`。
4. 产物路径写在 `job.json` 的 `artifacts` 里。成品文件被移走或删掉，卡片就变成没有产物；记录目录被删掉，卡片直接消失。这两个目录属于用户的作品，不要动。
5. 界面正在生成时不要提交命令行任务，两者会抢显卡。
6. 界面顶部提示的"引擎可更新"不要点；误点后会变回官方未修正版本（生成时报 Win32 1113），双击 `<包>\修复引擎.bat` 即可修回。

## 8. 引擎版本与中文系统补丁（v0.5.19）

包内引擎是 tela v0.5.19，并且已经手工修正过。这些知识用来解释现象、判断故障，不要据此自行改装程序。

1. 官方 v0.5.19 的问题：它给 `tela.exe` 内嵌了 `<activeCodePage>UTF-8</activeCodePage>` 清单，进程代码页从系统默认 936 变成 65001；而 `nvidia-smi` 没有这条清单，显卡进程名仍按 936 输出中文。tela 读显卡占用时用 `fs::path()` 解析这些 GBK 字节，抛 Win32 1113，几秒内退出。只要显卡上有程序名含中文的程序就会触发。
2. 修正原理：exe 未签名，内嵌清单是明文 XML。把这段 100 字节的元素 `<activeCodePage xmlns="http://schemas.microsoft.com/SMI/2019/WindowsSettings">UTF-8</activeCodePage>` 原地填成空格，资源大小和其它标签都不变，进程代码页回到 936。v0.5.19 里它起始于文件偏移 156709475（文件总长 156716032 字节）。定位必须用原始字节，不能用整文件 UTF-8 解码后的字符索引。
3. 校验方式：`& "<包>\\bin\\tela.exe" --version` 输出 `0.5.19 (abi v5)`；`& "<包>\\tela.cmd" doctor` 退出码 0，且不出现 1113。
4. 症状与处置：若生成几秒内失败并报 `Win32 error 1113` 或 `No mapping for the Unicode character exists in the target multi-byte code page`，说明 `bin` 被换成了官方未修正版本，让用户双击 `<包>\\修复引擎.bat`（脚本幂等，已修过会提示 nothing to do）。
5. 界面顶部「引擎可更新」是界面缓存了旧版本号；启动脚本会清掉这份缓存，不要点更新。
6. 官方 v0.5.20 已把修复并入正式发布；届时直接替换 `bin`、`assets`、`presets` 三个文件夹即可，模型和本技能的命令不变。
7. 说明文字（`<包>\\使用说明.txt` 第六节）与本节保持同一口径；官方 issue #260 记录了同一现象的根因，可引用给用户。

## 9. 故事板（多镜一次出片）

故事板就是 tela 的分镜表渲染：给一个 JSON，里面若干镜头，引擎逐个渲染后拼成一个 mp4。做 10 秒以上的连续段落优先用它，不要硬堆单镜帧数。

字段与硬规则：

| 字段 | 说明 |
|---|---|
| `prompt` | 必填，该镜头描述（可中文） |
| `seconds` 或 `frames` | `seconds` 按 24fps 折算并吸附到 `17k+5`（5 秒→124 帧）；`frames` 直接给帧数 |
| `chain` | 默认第 2 镜起为 true，接着上一镜的尾帧继续，人物和光线不易跳变；要硬切就设 false |
| 单镜上限 | 651 帧（27.1 秒）。超了必须拆镜；30 秒成片按 6 镜 × 5 秒来排 |

- 多镜由引擎各自渲染后硬切拼接，输出是单个文件，不需要自己再拼。
- 要声音就把 `--audio none` 换成 `--audio generate`，分镜表同样按镜头生成音频；每个镜头的 `prompt` 里用一段【声音】写清雨声、脚步声、环境声或台词，生成出来的声音才贴合画面。
- `--shots` 不能与 `--prompt` 同时出现（引擎直接报 `tela: --shots cannot be combined with --prompt`）。命令行两个只能留一个。
- 界面上的「专业工具 → 故事板」会固定塞 `--prompt`，本包已用 `bin\tela.exe` 转发壳在参数层把这条 `--prompt` 剥掉，所以在界面里选故事板 + 分镜 JSON 可以直接跑；不要删这个转发壳。界面用「分镜编辑器」存的内联镜头（`storyboard.source=inline` + `shots`）也由同一个转发壳在启动引擎前读任务的 `job.json`，写成该任务的 `assets\storyboard.json` 再传 `--shots`。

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
- 实测：6 镜 × 5 秒、640×1120、6 步、w4a8，单镜 162.6 秒（DiT 143.4 / encode 6.7 / decode 11.8），整片 31.0 秒共 16 分 10 秒，峰值显存 13.5 GB。

## 10. 复用参数（队列与作品库）

1. 队列详情页右上角有「↺ 复用参数」：读取该任务的完整 `spec`，存成草稿 `reuse-<任务id>`，载入生成工作台并跳到 `#/generate`。参数全部可改，改完直接提交。提示词不会空着：规格里没有正文时，会从任务的 `assets\prompt.txt` 读回；故事板任务则从分镜 JSON 里把每一镜的 prompt 拼成「镜头1（5s）：…」回填到提示词框，同时把 shots 填进 `storyboard.shots`。
2. 作品库详情页有原生的「一键复现」：读取产物的参数并载入工作台，行为同上（写的是主草稿）。
3. 两个入口都不会改动原任务与原产物；草稿在 `TelaDesktop\data\specs`，删了只是丢草稿，不影响作品。
4. 「↺ 复用参数」是本包给界面打的补丁：`TelaDesktop\_internal\web\dist\assets\tela-reuse.js`，并在 bundle 里暴露了工作台草稿 store。换新版 Tela Desktop 会覆盖掉这两处，需要重新应用 `tools\ui-patch` 里的备份与脚本。

## 11. 分镜编辑器（界面内改镜头）

工作台右下角的「✎ 分镜编辑器」只出现在「生成」页、且模式是「故事板」时。它把分镜从手写 JSON 变成可视化列表：

1. 打开时优先读草稿里的 `storyboard.shots`；没有就读 `storyboard.filePath` 指向的分镜 JSON；再没有就从提示词框里按「镜头N（Xs）：」自动拆镜。
2. 每一镜可以改提示词、时长（秒）、是否「接续上一镜」；可以加镜、删镜、上移、下移。时长会吸附到 `17k+5` 帧并实时显示「多少帧 / 实际多少秒」，单镜上限 651 帧。
3. 「保存草稿」：把镜头列表写回 `storyboard.source=inline`、`filePath=''`、`shots=[...]`，并把「镜头1（Xs）：…」拼成正文写进 `prompt.text`（`prompt.fileMode=true`），再 `PUT /api/specs/<draftId>`。提示词框会立刻同步这份文本。
4. 「保存并提交生成」：保存后直接 `POST /api/jobs {spec,title}`，然后跳到 `#/queue/<任务id>`。提交时 `bin\tela.exe` 读该任务 `job.json` 的 `storyboard.shots`，写出 `assets\storyboard.json` 并注入 `--shots @…`，同时丢掉 `--prompt`，所以引擎拿到的是干净的镜头表。
5. 每个任务都会留下自己的 `assets\storyboard.json`，复现、改版、审片都从这份文件追溯。

界面文件与换版影响：

- `TelaDesktop\_internal\web\dist\assets\tela-storyboard-editor.js`（编辑器逻辑与样式注入）
- `TelaDesktop\_internal\web\dist\assets\tela-extra.css`（编辑器样式，沿用界面的暗色变量）
- `TelaDesktop\_internal\web\dist\index.html` 里多了这两行引用
- 依赖 bundle 里的 `window.__telaDraftStore`（与「复用参数」同一处补丁）

换新版 Tela Desktop 会覆盖 `web\dist`，三处文件与 store 补丁要照 `tools\ui-patch` 重新应用；转发壳源码在 `tools\tela-shim.cs`，重新编译后覆盖 `bin\tela.exe`。

口径提醒：

- 故事板模式下提示词框只是展示与记录，真正驱动渲染的是镜头列表（或 `filePath` 的分镜 JSON）。要改内容用编辑器，别只改提示词框。
- 要声音：全局音频模式设 `generate`，每镜 prompt 里加【声音】段，否则成片无声。
- 实测（2026-12-12）：界面内改第 1 镜为 2 秒、提交 2 镜（56 帧 + 22 帧），渲染 14 秒，成片正常，任务 `assets` 下自动出现 `storyboard.json`。

