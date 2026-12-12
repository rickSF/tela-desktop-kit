# Changelog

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
