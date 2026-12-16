# 我们具体改了什么

本仓库不复制上游程序。以下是增强层相对 tela v0.5.22 与 Tela Desktop 0.11.0 的改动，全部由本项目编写或在使用者本机执行。

## 1. 引擎版本自检

文件：`scripts/fix-engine.ps1`

- 读取 `bin\tela.exe --version`。当版本 ≥ 0.5.20 时打印 `OK: tela v0.5.20+ has the Chinese Windows fix upstream; no patch is needed.` 并退出 0。
- 只有检测到更老的引擎（如 v0.5.19）时，才执行 1.0.0 时代的老补丁：把 exe 清单里的 `<activeCodePage>UTF-8</activeCodePage>`（100 字节）原地写成空格，让进程代码页回到 936，避免 `Win32 error 1113`。补丁幂等并备份到 `%TEMP%`。
- 背景：上游 issue #260 / PR #262 已在 v0.5.20 修复该崩溃，0.5.22 无需任何修改。

## 2. 可移植启动

文件：`scripts/portable-setup.ps1`

每次启动由 `启动图形界面.bat` 调用：

1. 重写 `TelaDesktop\data\config\settings.json`：`paths.models`、`paths.cache`、`paths.output` 指向当前目录，`paths.comfyui` 为空，跳过首次向导，关闭启动时更新检查；
2. 删除 `data\config\instance.json`（上一台机器的端口、pid、token）；
3. 删除 `data\engines\tela\state.json`（描述旧目录或旧版本时；不再写死 0.5.19）；
4. 递归扫描 `data\jobs\*\job.json`，把指向 `output/models/cache/ffmpeg/bin/TelaDesktop` 的旧绝对路径改到当前根目录；写回时修正 PowerShell 5.1 把单元素数组压成对象的问题（`loras/artifacts/refs/refmods/shots`）。

兼容性：`启动图形界面.bat` 调的是 Windows PowerShell 5.1，而 5.1 没有 `ConvertFrom-Json -AsHashtable`。本脚本用显式递归转换代替，保留已有设置。

## 3. 转发壳（核心）

文件：`scripts/tela-shim.cs`（产物 `payload/bin/tela.exe`，约 12 KB）

真引擎在 `bin\tela-engine.exe`，转发壳占用 `bin\tela.exe`：

- 参数里出现 `--shots`（或 `--shots=`）时，丢弃 `--prompt` 及其值，避免引擎报 `cannot be combined`（0.5.22 仍不接受两者同用）；
- **故事板提示词框生效**：任务 `job.json` 的 `mode == "storyboard"` 且 `spec.storyboard.source != "inline"` 时，解析 `spec.prompt.text` 里的「镜头N（Xs）：」镜头块：
  - 每个镜头块生成一条 `{ prompt, seconds, … }`；`seconds` 取括号内秒数（缺省 5）；
  - 若原 `storyboard.shots` 在同序号有镜头，沿用其 `chain` / `seed` / `prompt_neg` / `cfg` 等附加字段（不沿用旧 `prompt` 与旧 `seconds`）；
  - 覆盖写 `<jobDir>\assets\storyboard.json`（裸数组）；解析不出镜头块时退回 `spec.storyboard.shots`；
  - 这样 0.11.0 原生「作品库 → 一键复现 → 在工作台改提示词框 / 改秒数 / 增删镜头 → 提交」就能生效（0.11.0 前端只改 `prompt.text`，不改 `storyboard.shots`）。
- **整板渲染不干预**：`source == "inline"`（工具 → 故事板 的「渲染整板」）时只信任界面写出的镜头表，仅在其缺失时补写 `assets\storyboard.json`；
- **旧任务兼容**：没有 `--shots` 但存在 `--prompt @<路径>` 时，读取上级 `job.json`；若 `mode=storyboard` 且 `spec.storyboard.shots` 非空则写成 `assets\storyboard.json` 并注入 `--shots @<绝对路径>`；
- 其余参数按 Windows 引号规则转发，继承 stdout/stderr，返回子进程退出码；找不到引擎返回 127；故事板需要镜头却读不到时返回 128；
- 调试：环境变量 `TELA_SHIM_DEBUG=1` 时只打印解析结果（`tela shim: storyboard rebuilt from prompt-text -> N shot(s)` 等摘要）并退出 0，不启动引擎、不写文件。
- 实测：复用 6 镜故事板作品 → 提示词框改为 1 镜 2 秒 → 提交，`run.log` 出现 `storyboard rebuilt from prompt-text -> 1 shot(s)`，56 帧，56.6 秒完成。

## 4. 界面增强（Tela Desktop 0.11.x 前端）

文件：`payload/ui/tela-enhance-0110.js`（约 5.5 KB）

0.11.0 原生已经提供：作品库「一键复现 / 载入内嵌参数 / 1:1 回放」、`#/tools/storyboard` 故事板卡片编辑器、工作台故事板模式回填提示词。剩余缺口是**队列详情页没有复用入口**（只有「在作品库查看」）。补丁做法：

- 用 `MutationObserver` + `hashchange` + 900 ms 轮询兜底，在 `#/queue/<id>` 详情头 `.job-detail-head` 后插入一行：
  - 按钮「↺ 复用参数到工作台」+ 一行说明文案；
- 点击时：
  1. `GET /api/library?limit=500&offset=0` 找到 `item.jobId === jobId` 的作品记录；
  2. `GET /api/library/<item.id>/spec` 取完整 `spec`；
  3. `PUT /api/specs/main` `{ spec, title: "复现 · " + item.name }` 覆盖主草稿（与原生一键复现一致）；
  4. 写入 localStorage 标记用于 toast，`location.hash = '#/generate'` 后整页刷新，工作台载入主草稿；
- 失败（失败任务或没有产出的任务不会进作品库）弹出 toast：「复用失败：作品库里没有这条任务的记录（失败或没有产出的任务不保留参数快照，可直接用「重试」）」；
- 安装脚本只在 `_internal\web\dist\index.html` 的 `</body>` 前插入 `<script src="/assets/tela-enhance-0110.js"></script>`；不再修改 `index-*.js`，不再注入 `window.__telaDraftStore`（0.11.0 前端已无此变量）；
- 旧的 `tela-reuse.js`、`tela-storyboard-editor.js`、`tela-extra.css` 在安装时备份并移除。

### 为什么不再自带分镜编辑器

0.11.0 的「工具 → 故事板」（`#/tools/storyboard`）已原生支持逐镜 prompt、时长来源、seed、prompt_neg、cfg、与上一镜衔接、逐镜参考、导入导出、保存、渲染整板。我们只补两件事：提示词框文本能真正驱动渲染（转发壳）+ 队列详情能一键复用（enhance JS）。复用故事板作品后直接改提示词框里的「镜头N（Xs）：…」即可改词、改时长、增删镜头。

## 5. 打包清理

文件：`scripts/clean-for-share.ps1`（`打包前清理.bat`）

关闭界面后删除 `data\webview`、`data\logs`、`data\downloads` 内容、`config\instance.json`、`engines\tela\state.json`，并把 `settings.json` 的路径字段清空。保留 `data\jobs` 与 `output`，分享后任务卡与成品仍可解析。

## 6. 安装脚本

文件：`scripts/apply-kit.ps1`

- 检查 Tela Desktop 未运行、目录是整合包；
- 旧布局迁移：若只有 `bin\tela.exe` 且 > 100 MB，改名 `bin\tela-engine.exe`；
- 拷入新转发壳、`payload\ui\tela-enhance-0110.js` 并补 `index.html` 一行引用；
- 备份并移除 0.4.1 时代前端遗留（`tela-reuse.js`、`tela-storyboard-editor.js`、`tela-extra.css`、旧 `index-DFv_vTQJ.js` / `index-D1xmHgWc.css`）；
- 拷入 `portable-setup.ps1`、`tools\`（`fix-engine.ps1`、`clean-for-share.ps1`、`tela-shim.cs`、`tela-shim.exe`）、根目录三个 bat；
- 拷入 `skills\tela-manju-bundle`；
- 调用 `fix-engine.ps1`（版本自检）并打印 `tela --version` 与 Tela Desktop 注册表版本；
- 所有覆盖文件备份到 `<包>\_kit-backup\<时间戳>\`。

## 7. 技能与提示词

文件：`payload/skills/tela-manju-bundle`

- `SKILL.md`：整合包路径确认、模型选择、命令模板、批量镜头、报错对照、界面排查、引擎版本与升级、故事板（0.5.22 口径）、复用与改稿链路、原生工具页、转发壳行为、文件地图；
- `references/h3-prompt-format.md`：H3 六段式/三字段式/图片的结构与本项目实测口径；字段名沿用 H3 格式，文字与样例为本项目整理。

## 8. 没有做的事

- 没有修改 tela 源码仓库，也没有把修改后的引擎再分发；
- 没有把 Tela Desktop 安装包或模型放进仓库；
- 没有适配 Tela Desktop 0.11.0 以外的界面版本（旧 0.4.1 补丁已退役）。