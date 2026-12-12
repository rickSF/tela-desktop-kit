# H3 提示词格式（本项目整理版）

本文件是给 tela（MiniMax H3）用的提示词规范整理，字段名与段落顺序沿用 H3 官方的 Ref2VA / T2VA 提示词结构；判断口径与样例来自本项目在 RTX 4060 Ti 16GB 上的实测。它不是官方文档的替代品。

## 1. 选择结构

| 场景 | 结构 |
|---|---|
| 带参考图的视频（`--ref`） | 六段：`subject_definitions` / `summary` / `retention_analysis` / `detailed_description` / `overall_soundscape` / `non_diegetic_music` |
| 不带参考图的视频 | 三字段：`integrated_multimodal_description` / `overall_soundscape` / `non_diegetic_music` |
| 图片 | 两三句英文短描述，不用上述段落名 |

正文用英文；只有台词、歌词和画面中要出现的文字保留原语言（例如中文）。

## 2. 六段式

```text
subject_definitions:
<Subject 1> is the young woman in <Picture 1>, with ... 
<Subject 2> is the stone courtyard in <Picture 2>, with ...

summary:
[reference generation] The target video shows <Subject 1> ... one or two sentences.

retention_analysis:
<Subject 1> (appears in [Shot 1]): fully_preserved - face, hair and clothing are retained.
<Subject 2> (appears in [Shot 1]): fully_preserved - layout and lanterns are retained.

detailed_description:
The target video is in a ... style with ... lighting.
[Shot 1] ... camera movement, action order, dialogue ...

overall_soundscape:
Rain on tiles, footsteps in puddles, one distant dog bark.

non_diegetic_music:
N/A
```

要点：

- `<Picture N>` 与命令行 `--ref` 的顺序一一对应，全文编号不变。只作参考的图写在对象定义里，不单独占行。
- `summary` 开头用任务类型标签：`[reference generation]`、`[keyframe completion]`、`[video continuation]`、`[audio reuse]`，可组合。
- `retention_analysis` 每个对象一行，保留程度取 `fully_preserved` / `partially_preserved` / `attribute_transfer` / `weak_reference`。
- `detailed_description` 先定风格与光线，再按顺序写镜头。第 1 镜写 `[Shot 1]`；后续写 `[Shot 2] At 00:03.000, ...`，时间不得超过片长。单镜通常 80–150 个英文词。
- `overall_soundscape` 写环境声与动作声，一到三句，不放台词。
- `non_diegetic_music` 只写观众能听到的配乐；没有写 `N/A`。

## 3. 三字段式

```text
integrated_multimodal_description: [Shot 1] 2D-animated, a medium close-up frames ... 

overall_soundscape: ...

non_diegetic_music: N/A
```

风格词写在 `[Shot 1]` 最前面（`2D-animated`、`3D CG animated`、`Live-action` 等）。实测只写风格词不一定能锁定画风，固定画风最可靠的办法仍是给一张风格或角色参考图。

## 4. 写法规则

1. 写看得见、听得见的东西：构图、外观、位置、动作先后、镜头运动、声音；不要写剧情梗概。
2. 动作写成链：起始状态 → 触发 → 主要动作 → 接触或反应 → 结束状态。
3. 运镜写清方式（推、拉、摇、移、跟、固定）、幅度、速度；不要写“电影感运镜”这类空话。
4. 情绪写成可见表现（目光躲闪、手指收紧），不要写“她很紧张”。
5. 不写分辨率与画幅，由命令参数控制。
6. 不描述参考图上的网格、分格、遮罩、骨架点；不写“去掉某物”“没有某字”这类否定句——提到的东西往往会被画出来。
7. 不堆 `cinematic`、`photorealistic`、`8K`、`masterpiece` 之类空词。
8. 台词逐句写，一句一个 `<d>` 标签：

```text
The young woman with a soft, clear voice (S1) says quietly: <d>[Chinese] 今晚的雨，真大。</d>
```

同一角色全片用同一编号 `(S1)`、`(S2)`；不说话的角色不编号。画外音/旁白要注明嘴唇未动。台词原文不改，舞台提示不要放进标签。中文 3 秒镜头建议不超过 10 个字，放不下就加长镜头，不要删词。

## 5. 提交前自检

- 正文是英文，只有台词是原语言。
- 段落名与顺序正确；`<Picture N>` 数量、顺序与 `--ref` 一致。
- `<d>` 标签数量等于台词加旁白的句数。
- `[Shot N]` 的时间在片长以内。
- 存成 UTF-8 文本，文件路径纯英文，用 `--prompt "@文件路径"` 传入。

## 6. 本项目实测样例（雨夜灯笼，六段式节选）

```text
subject_definitions:
<Subject 1> is the young woman in <Picture 1>, wearing a pale teal ruqun, holding a tall red paper lantern in her right hand.
<Subject 2> is the rainy old-town street at night, with wet flagstones, half-open wooden doors and a wine banner moving in the wind.

summary:
[reference generation] The target video shows <Subject 1> walking into <Subject 2> with a red lantern, stopping once, then continuing into a narrower alley while rain gets heavier.

retention_analysis:
<Subject 1> (appears in [Shot 1]): fully_preserved - face, hair, teal dress and red lantern are retained.
<Subject 2> (appears in [Shot 1]): fully_preserved - wet street, wooden facades and hanging lanterns are retained.

detailed_description:
The target video is a low-saturation, cinematic live-action look with one warm red light source.
[Shot 1] A wide shot frames <Subject 1> entering the wet street from the left, her steps small and careful, the lantern swaying with her body. The camera tracks right at slow speed, rain streaks catching the lantern light. She lifts the lantern slightly as a gust pushes her sleeve.
[Shot 2] At 00:05.000, the shot cuts to a medium shot from behind her shoulder, wooden walls passing, puddles reflecting the red lantern. She keeps walking, then pauses and turns her head toward the camera.

overall_soundscape:
Dense rain on stone and wood, light splashes under her steps, one distant dog bark.

non_diegetic_music:
N/A
```

同一组镜头开 `--audio generate` 后，实测 6 镜 × 5 秒、640×1120、6 步可出 31.03 秒带 AAC 立体声的成片。要声音时，每镜 prompt 里加一段【声音】，写雨声、脚步、环境声或台词。
