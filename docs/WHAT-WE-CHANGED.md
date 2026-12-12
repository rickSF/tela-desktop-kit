# 我们具体改了什么

本仓库不复制上游程序。以下是增强层相对 tela v0.5.19 与 Tela Desktop 0.4.1 的改动，全部由本项目编写或在使用者本机执行。

## 1. 引擎代码页补丁

文件：`scripts/fix-engine.ps1`

- 问题：v0.5.19 的 Windows exe 内嵌清单把进程代码页设为 UTF-8（65001），而 `nvidia-smi` 仍按系统代码页 936 输出中文 GPU 进程名。tela 用 `fs::path()` 解析这些字节，抛 `Win32 error 1113`，进程几秒内退出。
- 触发条件：显卡上存在名称含中文的进程即可发生。
- 修复：清单是明文 XML。把 100 字节的
  `<activeCodePage xmlns="http://schemas.microsoft.com/SMI/2019/WindowsSettings">UTF-8</activeCodePage>`
  原地写成空格，资源尺寸与其他标签不变，进程代码页回到 936。
- 位置：v0.5.19 的 `tela.exe` 中起始偏移 `156709475`，文件总长 `156716032`。脚本按字节查找，不依赖固定偏移；找不到元素视为已修。
- 幂等：重复运行输出 `already fixed` 或 `nothing to do`。修改前备份到 `%TEMP%\tela-executable-backup-<时间>.exe`。
- 验证：`tela.exe --version` 输出 `sfumato tela 0.5.19 (abi v5)`；`doctor` 退出码 0；FL2VA、中文提示词、中文 `--shots`、GUI 提交均通过。

> v0.5.20 起上游已并入修复（issue #260 / PR #262）。升级后不要再跑本补丁。

## 2. 可移植启动

文件：`scripts/portable-setup.ps1`

每次启动由 `启动图形界面.bat` 调用，做四件事：

1. 重写 `TelaDesktop\data\config\settings.json`：`paths.models`、`paths.cache`、`paths.output` 指向当前目录，`paths.comfyui` 为空，跳过首次向导，关闭启动时更新检查；
2. 删除 `data\config\instance.json`（上一台机器的端口、pid、token）；
3. 删除 `data\engines\tela\state.json`（描述旧目录或旧版本时）；
4. 递归扫描 `data\jobs\*\job.json`，把指向 `output/models/cache/ffmpeg/bin/TelaDesktop` 的旧绝对路径改到当前根目录；写回时修正 PowerShell 5.1 把单元素数组压成对象的问题（`loras/artifacts/refs/refmods/shots`）。

兼容性：`启动图形界面.bat` 调的是 Windows PowerShell 5.1，而 5.1 没有 `ConvertFrom-Json -AsHashtable`。本脚本用显式递归转换代替，保留已有设置。

## 3. 转发壳

文件：`scripts/tela-shim.cs`（产物 `payload/bin/tela.exe`）

真引擎在 `bin\tela-engine.exe`，转发壳占用 `bin\tela.exe`：

- 参数里出现 `--shots`（或 `--shots=`）时，丢弃 `--prompt` 及其值，避免引擎报 `cannot be combined`；
- 若没有 `--shots`，但 `--prompt @<路径>` 存在，则读该路径上一级的 `job.json`：当 `mode=storyboard` 且 `spec.storyboard.shots` 非空时，把它写成同目录 `assets\storyboard.json`，注入 `--shots @<绝对路径>`，再丢弃 `--prompt`；
- 其余参数按 Windows 引号规则转发，继承 stdout/stderr，返回子进程退出码；找不到引擎返回 127；故事板需要镜头却读不到时返回 128，避免静默退化成单镜头。

这样界面既能跑“分镜文件”模式，也能跑“内联镜头”模式，任务目录下始终留一份 `storyboard.json`。

## 4. 界面增强

文件：`payload/ui/tela-reuse.js`、`payload/ui/tela-storyboard-editor.js`、`payload/ui/tela-extra.css`

两个脚本通过 `window.__telaDraftStore` 读写工作台草稿。安装脚本会在 `assets/index-*.js` 中 `];function mb(` 之后插入 `window.__telaDraftStore=Je;`，并保留 `.orig` 备份。

### 4.1 队列「↺ 复用参数」

- 只作用于 `#/queue/<jobId>`；在详情头插入按钮；
- `GET /api/jobs/<id>` → 回填 `prompt.text`：为空时读 `argv` 里的 `assets/prompt.txt`；故事板任务读分镜 JSON，把每镜拼成「镜头N（Xs）：…」，并填充 `storyboard.shots`；
- `PUT /api/specs/reuse-<jobid>` → `loadDraft` → 回 `#/generate`。
- 作品库原生的「一键复现」也受益于同一份回填数据。

### 4.2 分镜编辑器

- 仅在 `#/generate` 且 `spec.mode === 'storyboard'` 时显示右下角「✎ 分镜编辑器 · N 镜」；
- 打开时依次尝试：草稿 `storyboard.shots` → `storyboard.filePath` 的分镜 JSON → 从提示词框按「镜头N（Xs）：」自动拆；
- 每镜可改提示词、秒数、接续；可增删、上下移；秒数实时显示吸附后的帧数（`17k+5`，单镜 ≤ 651 帧）；
- 保存：写 `storyboard.source='inline'`、`filePath=''`、`shots=[...]`，把「镜头N（Xs）：…」拼成正文写回 `prompt.text`（`fileMode=true`），`PUT /api/specs/<draftId>`；
- 保存并提交：保存后 `POST /api/jobs {spec,title}`，跳 `#/queue/<id>`；
- 提交后由转发壳生成该任务的 `assets\storyboard.json`。

界面视觉沿用 Tela Desktop 的暗色变量（`--bg`、`--surface-*`、`--accent` 等），不覆盖原布局。

## 5. 打包清理

文件：`scripts/clean-for-share.ps1`

关闭界面后删除 `data\webview`、`data\logs`、`data\downloads` 内容、`config\instance.json`、`engines\tela\state.json`，并把 `settings.json` 的路径字段清空。保留 `data\jobs` 与 `output`，分享后任务卡与成品仍可解析。实测一次清理约 31 MB。

## 6. 技能与提示词

文件：`payload/skills/tela-manju-bundle`

- `SKILL.md`：整合包路径确认、模型选择、命令模板、批量镜头、报错对照、界面排查、引擎补丁、故事板、复用、分镜编辑器；
- `references/h3-prompt-format.md`：H3 六段式/三字段式/图片的结构与本项目实测口径；字段名沿用 H3 格式，文字与样例为本项目整理。

## 7. 没有做的事

- 没有修改 tela 源码仓库，也没有把修改后的引擎再分发；
- 没有把 Tela Desktop 安装包或模型放进仓库；
- 没有实现 Tela Desktop 0.5.0 的适配。
