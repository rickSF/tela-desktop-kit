# Changelog

## 2.0.0 — 2026-12-16

跟随上游升级到 **tela v0.5.22（cu134）+ Tela Desktop 0.11.0**，并把增强层从“补旧版缺口”调整为“补新版剩余缺口”。

### 引擎 / 转发壳

- `bin\tela.exe` 转发壳重写（约 12 KB）：故事板任务的 `storyboard.source != "inline"` 时，按 `spec.prompt.text` 中的「镜头N（Xs）：」镜头块重写该任务 `assets\storyboard.json`（保留同序号镜头的 chain/seed/prompt_neg 等字段），让工作台故事板模式改提示词框 / 改时长 / 增删镜头真正生效；`source == "inline"` 的整板渲染保持原样；兼容极旧 `--prompt @文件` 任务；支持 `TELA_SHIM_DEBUG=1` 只打印解析结果不启动引擎。
- `fix-engine.ps1` 改为版本自检：`bin\tela.exe --version` ≥ 0.5.20 直接通过、不打补丁；只有旧引擎才套原来的 `activeCodePage` 原地补丁。
- 0.5.22 自带 `presets\ideogram4.6.txt`（本次升级顺带放入 presets）。

### 界面

- 移除 0.4.1 时代自写的 `tela-reuse.js`、`tela-storyboard-editor.js`、`tela-extra.css` 与 `window.__telaDraftStore` 注入（0.11.0 前端已无该变量；原生作品库「一键复现 / 载入内嵌参数 / 1:1 回放」与「工具 → 故事板」卡片编辑器已覆盖其功能）。
- 新增 `payload/ui/tela-enhance-0110.js`：在队列详情标题下注入「↺ 复用参数到工作台」，按 `jobId` 从 `/api/library` 找到作品记录并取其 `spec`，写入主草稿后跳生成页；失败/无产出任务给出 toast 提示。`apply-kit.ps1` 只在 `index.html` 末尾加一行脚本引用，不再改 `index-*.js`。

### 可移植与分享

- `portable-setup.ps1` 去掉对 `0.5.19` 的硬编码判断，适用于 0.5.22 及以后版本。
- 安装脚本自动迁移旧布局（官方 zip 的 `bin\tela.exe` 真引擎 → `bin\tela-engine.exe`），备份并清理 0.4.1 时代的残留前端文件。

### 技能与文档

- `skills/tela-manju-bundle/SKILL.md` 按 v0.5.22 / 0.11.0 整篇重写；补充 0.5.22 新参数（`chain` 默认 true、`--ref :match/:max/:prompt`、逐镜 refs/refmods、`--extend/--dub`、`--shots` 默认 chain）、故事板改稿链路与实测记录。
- README / NOTICE / THIRD_PARTY / docs 全部更新到 0.5.22 + 0.11.0；替换为新版界面截图。

### 兼容

- tela v0.5.22（Windows x86_64，cu134；需要 NVIDIA R580+ 驱动）+ Tela Desktop 0.11.0。
- 不含模型、引擎、界面本体与 ffmpeg。

## 1.0.0 — 2026-12-12

首个公开版本，把 tela v0.5.19 + Tela Desktop 0.4.1 的整合增强层独立成包。

### 引擎

- 新增 v0.5.19 中文 Windows 代码页补丁脚本（`activeCodePage` 清单原地置空，幂等、自动备份）。
- 新增转发壳 `bin\tela.exe`：`--shots` 场景剥掉 `--prompt`；内联故事板从 `job.json` 生成 `assets\storyboard.json` 后注入 `--shots`。
- 提供转发壳源码与一键编译脚本。

### 界面

- 队列「↺ 复用参数」：载入完整 spec；提示词/分镜内容回填，不再空白。
- 新增「分镜编辑器」：逐镜改提示词与秒数、增删/上下移/接续开关；保存回填提示词框，保存并提交直接进队列。
- 配套暗色样式，沿用 Tela Desktop 主题变量。
- 安装脚本自动 patch `index.html` 与 `assets/index-*.js` 的草稿 store，并保留 `.orig` 备份。

### 可移植与分享

- `portable-setup.ps1` 重写：按当前位置重写模型/缓存/输出，修正历史任务绝对路径，清运行态，兼容 PowerShell 5.1。
- `clean-for-share.ps1` / `打包前清理.bat`：清缓存、日志、运行态与本机路径，保留任务记录与成品。

### 技能与文档

- `skills/tela-manju-bundle`：完整作业规范与 H3 提示词整理版。
- 新增从零组装、改动说明、测试记录与上游许可全文。

### 兼容

- tela v0.5.19（Windows x86_64）、Tela Desktop 0.4.1。
- 不含模型、引擎、界面本体与 ffmpeg。