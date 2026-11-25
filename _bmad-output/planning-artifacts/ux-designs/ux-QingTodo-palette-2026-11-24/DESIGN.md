---
name: 轻待办 · 纸感与日落橘
description: 全 App 统一成一套配色：暖纸色中性底、暖白纸卡、一个日落橘强调色。质感来自纸纹、两层阴影和顶部高光，不靠颜色堆。取代目标、闪念和日历任务统一稿里的墨色概览块和马卡龙色。
status: final
updated: 2026-11-25
supersedes:
  - ../ux-QingTodo-unify-2026-11-24/DESIGN.md
  - ../ux-QingTodo-ideas-2026-11-20/DESIGN.md
  - ../ux-QingTodo-goals-2026-11-18/DESIGN.md
sources:
  - App/Sources/Theme.swift
  - QingCore/Sources/QingCore/ColorContrast.swift
colors:
  page: '#F6F1EA'
  card: '#FFFDF9'
  ink: '#2A2420'
  ink-secondary: '#665D56'
  text-done: '#7A716A'
  line: '#ECE5DB'
  accent: '#F25A2C'
  accent-top: '#FF6A3D'
  accent-text: '#B83A15'
  on-accent: '#2A2420'
  accent-soft: '#FFE9DF'
  bar-track: '#F2E4D9'
  heat-1: '#FFE3D6'
  heat-2: '#FFBFA3'
  heat-3: '#FF8F66'
  heat-4: '#C9421A'
  heat-4-ink: '#FFFFFF'
  heat-low-stroke: 'rgba(42,36,32,0.30)'
  destructive-text: '#D70015'
  page-dark: '#1C1815'
  card-dark: '#2A2420'
  ink-dark: '#F4EEE8'
  ink-secondary-dark: '#B8ADA3'
  text-done-dark: '#978C83'
  line-dark: '#3A322C'
  accent-dark: '#FF8A5C'
  accent-top-dark: '#FF9A70'
  accent-text-dark: '#FF8A5C'
  on-accent-dark: '#2A2420'
  accent-soft-dark: '#4A2C20'
  bar-track-dark: '#3E332C'
  heat-1-dark: '#3D2820'
  heat-2-dark: '#6B3622'
  heat-3-dark: '#B44D27'
  heat-4-dark: '#FF8A5C'
  heat-4-ink-dark: '#2A2420'
  heat-low-stroke-dark: 'rgba(244,238,232,0.35)'
  destructive-text-dark: '#FF8A80'
  anchor-top: '#4A372C'
  anchor-bottom: '#3A2C24'
  anchor-top-dark: '#5A4436'
  anchor-bottom-dark: '#47362B'
  on-anchor: '#FBF3EC'
  on-anchor-secondary: '#D9C9BC'
  anchor-number: '#FF9A70'
  anchor-number-dark: '#FFA57E'
  anchor-tag-text: '#FFD4BF'
typography:
  big-number:
    note: 'SF Pro Rounded · Black，概览块的大数字 28pt 起，用 {colors.accent-text}'
  overview-unit:
    note: 'iOS Subheadline · Bold，跟在大数字后面的「件事还没做」'
  card-title:
    note: 'iOS Subheadline · Bold；完成后 Regular + 删除线 + {colors.text-done}'
  caption:
    note: 'iOS Caption 1，{colors.ink-secondary}；数字用 SF Pro Rounded 等宽'
rounded:
  card: 16px
  overview: 20px
  tile: 18px
  button: 12px
  chip: 12px
  composer: 18px
  tab-bar: 23px
spacing:
  page-margin: 11px
  card-gap: 7px
components:
  page:
    background: '{colors.page} + paper grain'
    grain: '分形噪点，6% 不透明度（深色 4%），120pt 平铺；增强对比度和降低透明度下去掉'
  paper-card:
    background: '{colors.card}'
    shadow-light: 'inset 0 1 0 white（顶部高光）+ 0 1 2 rgba(80,50,20,.08) + 0 8 20 -6 rgba(80,50,20,.14)'
    shadow-dark: 'inset 0 1 0 white 6% + 0 1 2 black 40% + 0 8 20 -6 black 50%'
    border-increased-contrast: '1pt {colors.ink-secondary}'
    used-by: '任务卡、日历卡、完成记录行、目标方块、闪念便签、输入条、标签栏、编辑面板'
  overview:
    note: '每页唯一的锚点：只有它不是纸卡'
    background: '从上到下 {colors.anchor-top} → {colors.anchor-bottom} 的暖棕渐变；深色模式用 -dark，比卡片亮一档'
    shadow: '0 8 20 -8 black 45%（深色模式靠它和卡片拉开）'
    text: '{colors.on-anchor}；小字 {colors.on-anchor-secondary}'
    number: '{typography.big-number}，颜色 {colors.anchor-number}（深色 {colors.anchor-number-dark}）'
    ring: '轨道 white 16%，填充 {colors.accent}，环内数字 {colors.on-anchor}'
    tag: '{colors.accent} 24% 底，{colors.anchor-tag-text} 字'
    button: '{components.button}，不变'
    right: '进度环、主按钮或状态标签'
  progress-ring:
    track: '{colors.accent-soft}'
    fill: '{colors.accent}'
    label: '{colors.ink}'
  button:
    background: '从上到下 {colors.accent-top} → {colors.accent} 的渐变'
    text: '{colors.on-accent}，Heavy'
    highlight: 'inset 0 1 0 white 40%'
    shadow: '0 2 4 rgba(201,66,26,.25)'
    pressed: '下沉 1pt，阴影收起，轻触感'
    radius: '{rounded.button}'
  checkbox:
    stroke: '{colors.ink-secondary}；「高」优先级用 {colors.accent}'
    done: '{colors.accent} 实心 + {colors.on-accent} 对勾'
  priority-tag:
    high: '{colors.accent} 底，{colors.on-accent} 字'
    medium: '1.5pt {colors.ink-secondary} 描边，{colors.ink-secondary} 字'
    low: '只有 {colors.ink-secondary} 字'
  badge:
    background: '{colors.line}'
    text: '{colors.ink-secondary}'
    overdue: '同 badge，文字「逾期」'
  goal-tile:
    background: '{components.paper-card}'
    header: '24pt {colors.accent-soft} 圆底里放图标，右边名称（Subheadline Bold，一行，放不下时省略）'
    number: '{typography.big-number} 26pt，单位 Caption 1 {colors.ink-secondary}'
    bar: '8pt 高，{colors.bar-track} 轨道，{colors.accent} 填充，占满方块宽度'
    footer: '左边两行说明（剩余 / 本周增量），右边打卡按钮'
    check-in: '{components.secondary-button}；今天已打卡后变成 {colors.line} 底 {colors.ink-secondary} 的「✓」'
    near: '剩余一行用 {colors.accent-text} Heavy'
    reached-tag: '方块上边缘的角标「🏅 已达成」，{colors.accent-soft} 底 {colors.accent-text} 字'
  secondary-button:
    background: '{colors.card}'
    border: '1.5pt {colors.accent}'
    text: '{colors.accent-text}，Heavy'
    radius: '{rounded.button}'
  status-tag:
    background: '{colors.accent-soft}'
    text: '{colors.accent-text}，Heavy'
    shadow: none
    note: '只表示状态，不能点'
  idea-note:
    background: '{components.paper-card}'
  heat-cell:
    fills: 'heat-1 … heat-4'
    number: '前三档 {colors.ink}，第四档 {colors.heat-4-ink}'
    low-stroke: '第一档 1pt 内描边 {colors.heat-low-stroke}'
    selected: '格子不变形、不放大；格子下方 4pt 一条 16 × 3.5pt 的 {colors.accent} 圆角短线；周标题那一列 {colors.accent-text} 加粗'
    today: '格子外圈 2pt {colors.card} 间隙 + 2pt {colors.accent} 描边，数字加粗；今天被选中时描边和短线同时出现'
    row-height: '52pt（不再为放大留空间）'
  tab-bar:
    background: '{components.paper-card}'
    selected: '{colors.accent-text}'
    unselected: '{colors.ink-secondary}'
  segmented:
    track: '{colors.line}'
    selected: '{colors.card}'
  celebration:
    illustration: '120pt 圆形 {colors.accent-soft} 底，中间一个大 emoji 或插画'
    confetti: '{colors.accent} 和 {colors.accent-soft} 两色，约 2 秒'
---

## Brand & Style

轻待办整体是一张暖色的纸：米白底、暖白纸卡，只有一个日落橘强调色。用户觉得之前的方案太花，问题出在颜色种类太多、大块色块太多、颜色太艳、渐变太重。这一版把颜色收到中性色加一个强调色，年轻感改由三样东西承担：

- 一个亮眼的橙色，只出现在要用户动手或要庆祝的地方；
- 动效和触感：按钮按下去会沉，勾选会弹，数字会滚；
- 小插画、贴纸和彩纸，只在关键时刻出现。

质感来自纸：底色带很淡的纸纹，卡片有两层阴影（贴着的细影和散开的柔影）和一道顶部高光，按钮从上到下有轻微的明暗过渡。

每页只有一块不是纸：最上面的统计块（概览块）是一块暖深棕的「锚点」，橙色大数字在上面最亮。浅色下它是全页最深的一块；深色下页面和卡片本来就深，它反过来比卡片亮一档，靠更深的投影浮起来。这样一眼就能分出「这页的总结」和「下面一条条可以操作的东西」。整体参考多邻国的「干净底色 + 一个亮色 + 插画」思路，配色和形象是轻待办自己的。

只有这一套配色，不做皮肤，也不保留墨色概览块和马卡龙色。本文件取代 `ux-QingTodo-unify-2026-11-24`、`ux-QingTodo-ideas-2026-11-20`、`ux-QingTodo-goals-2026-11-18` 三份 DESIGN.md 里的颜色、概览块、方块和便签外观；它们的布局、尺寸和组件结构不变，仍然有效。

视觉参考：[mockups/paper.html](mockups/paper.html)，依次是浅色四个 Tab、深色四个 Tab、关键时刻和空状态；目标进度改版单独见 [mockups/goals.html](mockups/goals.html)，目标页以它为准；统计块的锚点样式见 [mockups/anchor.html](mockups/anchor.html)，概览块以它为准。探索过程中的方案留在 `.working/`（`color-themes-1.html`、`color-themes-2.html`、`skins.html`、`calm.html`、`accent.html`、`texture.html`），不实现。本文件与原型冲突时以本文件为准。

## Colors

**一屏只有一种颜色：日落橘。** 其他都是暖调的白、灰、墨。优先级、目标、闪念都不再用颜色区分。

- **强调色 `{colors.accent}`**：按钮、勾选后的实心圆、进度环、进度条、「高」优先级的圆圈和标签、日历热度。按钮在 `{colors.accent-top}` 到 `{colors.accent}` 之间做从上到下的渐变。
- **按钮和实心块上的字一律用 `{colors.on-accent}`（墨色）**，不用白字：白字在橙色上只有 2.85，达不到 AA。
- **橙色文字用 `{colors.accent-text}`**：概览块大数字、标签栏选中项。`{colors.accent}` 直接当文字在卡片上只有 3.29，小字不够。
- **热度**：四档都是橙色深浅，第四档（8 件以上）是 `{colors.heat-4}` 配白字。第一档和卡片差得少，加 1pt 内描边。
- **目标颜色**：数据里的 `goalColorRaw` 保留，但界面不再显示；方块、详情大卡、专注页的颜色都改成纸卡加橙色。
- **深色模式**：暖色深纸，底 `{colors.page-dark}`，卡片 `{colors.card-dark}`；强调色提亮一档到 `{colors.accent-dark}`，按钮上仍是墨色字。

**对比度（WCAG 2.x 实测，写进 `ColorContrastTests`）：**

| 组合 | 要求 | 浅色 | 深色 |
|---|---|---|---|
| 正文 `ink` 在 `card` 上 | 4.5 | 15.07 | 13.30 |
| 次要文字 `ink-secondary` 在 `card` 上 | 4.5 | 5.53 以上 | 6.96 |
| 次要文字在 `page` 上 | 4.5 | 5.0 以上 | 8.01 |
| 徽标文字 `ink-secondary` 在 `line` 上 | 4.5 | 5.14 | 5.71 |
| 完成标题 `text-done` 在 `card` 上 | 4.5 | 4.70 | 4.66 |
| 按钮字 `on-accent` 在 `accent` 上（渐变较浅一端 `accent-top` 也算） | 4.5 | 4.57 / 5.38 | 6.59 |
| 橙色文字 `accent-text` 在 `card` 上 | 4.5 | 5.66 | 6.59 |
| 橙色文字在 `page` 上（标签栏外的文字） | 4.5 | 5.11 | 7.0 以上 |
| 状态标签 `accent-text` 在 `accent-soft` 上 | 4.5 | 4.92 | 5.41 |
| 进度条轨道 `bar-track` 在 `card` 上 | 无硬性要求 | 1.22 | 1.25 |
| 进度条填充 `accent` 在 `bar-track` 上 | 3.0 | 2.69 | 5.27 |
| 进度环、进度条、「高」圆圈 `accent` 在 `card` 上 | 3.0 | 3.29 | 6.59 |
| 热度第三档上的数字 | 4.5 | 6.83 | 4.52 |
| 热度第四档上的数字 | 4.5 | 4.91 | 6.59 |
| 热度相邻档（卡片→1→2→3→4） | 1.2 下限 | 1.20 / 1.30 / 1.41 / 2.24 以上 | 1.11 / 1.43 / 1.85 / 2.24 |
| 第一档内描边在卡片上 | 2.0 | 2.03 | 3.10 |
| 锚点文字 `on-anchor` 在锚点渐变两端 | 4.5 | 10.21 / 12.22 | 8.27 / 10.45 |
| 锚点小字 `on-anchor-secondary` 在两端 | 4.5 | 6.95 / 8.32 | 5.63 / 7.12 |
| 锚点大数字在两端 | 3.0（大字） | 5.39 / 6.46 | 4.72 / 5.97 |
| 锚点标签字 `anchor-tag-text` 在标签底上（24% 橙叠在锚点两端） | 4.5 | 6.26 / 7.21 | 4.64 / 5.58 |
| 锚点进度环填充 `accent` 在两端 | 3.0 | 4.82 以上 | 3.91 以上 |

深色第一档和卡片只差 1.11，靠描边区分。浅色进度条填充和轨道只有 2.69，低于 3.0：轨道再加深会和卡片糊在一起，所以每个方块都用文字写出「还差 N」，进度信息不只靠图形。按钮字、深色热度第三档两组压在 4.5 附近，测试里单独断言。

## Typography

- `{typography.big-number}`：概览块和目标方块的大数字。数字放大、单位缩小跟在后面，是这版的主要视觉锚点。
- `{typography.overview-unit}`：大数字后面的说明，如「件事还没做」「次打卡」「条待整理」。
- `{typography.card-title}`：任务卡、便签、方块名称。
- `{typography.caption}`：日期、时间、徽标、说明行。

## Layout & Spacing

布局沿用各 Tab 现有规范。卡片之间的间距改成 `{spacing.card-gap}`，页面左右边距 `{spacing.page-margin}`。任务中心和收集箱的概览块是一张纸卡：左边大数字加单位、上下各一行小字，右边是进度环或按钮。

## Elevation & Depth

除统计块外，所有卡片都是同一种「纸」（`{components.paper-card}`），靠两层阴影加顶部高光浮在纸纹底上。统计块是唯一的锚点（`{components.overview}`）：暖棕渐变加一道更深的投影，不用纸卡的顶部高光。输入条和标签栏也是纸卡。深色模式阴影改成黑色，高光降到 6%。增强对比度下卡片加 1pt 描边，纸纹去掉。

## Shapes

卡片 `{rounded.card}`，概览块 `{rounded.overview}`，目标方块 `{rounded.tile}`，按钮和 chip `{rounded.button}`，输入条 `{rounded.composer}`，标签栏 `{rounded.tab-bar}`。进度环、发送钮、勾选框是圆形。

## Components

- **概览块**：每页唯一的暖棕锚点（见 frontmatter `overview` 和 [mockups/anchor.html](mockups/anchor.html)），大数字用 `{colors.anchor-number}`。任务中心右边是进度环；日历、闪念右边是主按钮（「还有 3 项 →」「开始整理 →」）；目标右边是 `{components.status-tag}`「🏅 N 个已达成」，没有已达成时不显示。原型第一、二组。
- **任务卡**：纸卡。勾选框灰色描边，「高」优先级用橙色描边；完成后橙色实心加墨色对勾。优先级标签：高是橙底墨字，中是灰色描边，低只有灰字。「逾期」「目标」徽标都是 `{colors.line}` 底灰字。
- **日历**：日历卡和完成记录行都是纸卡；热度格四档橙色；完成记录前的圆点是墨色。选中的那天用格子下方的橙色短线表示（方案 A，见 [mockups/selected-day.html](mockups/selected-day.html) 和 [mockups/selected-day-month.html](mockups/selected-day-month.html)），格子不变圆、不放大，热度方块保持原样；今天是格子外圈一道橙色描边。原型里今天格子上方的「今天」小字不做：整月里它会撑高那一行。今天的描边画在格子外面而不是里面，因为橙色描边贴在第三、四档的橙色格子上几乎看不出来。
- **目标方块**：见 frontmatter `goal-tile` 和 [mockups/goals.html](mockups/goals.html)。从上到下：图标加名称一行、大数字加单位一行、整宽进度条、说明行（左边「还差 55 页」和「本周 +12」，右边打卡按钮）。打卡按钮不再压在进度条上，用描边的次要按钮，所以一屏的实心橙色只剩进度条。四种状态：
  - 还没打卡：「+N」描边按钮。
  - 今天已打卡：按钮变灰色「✓」，第二行说明换成「今天已打卡」。
  - 快完成（剩余不超过总数的 20%）：「还差 30 分」用 `{colors.accent-text}` 加粗。
  - 已达成：上边缘挂「🏅 已达成」角标，剩余一行写「做到了」，进度条满格。
  - 专注时长型目标的按钮是「▶ 专注」，清单型目标是整行方块，按钮位置不变。
- **闪念便签**：纸卡，两列错落。不再按顺序轮换颜色。
- **输入条和发送钮**：纸卡，发送钮是圆形主按钮。
- **编辑面板、完成记录面板、闪念操作面板**：纸卡底，主按钮用 `{components.button}`，次要按钮用 `{colors.line}` 底墨字，删除用 `{colors.destructive-text}`。
- **标签栏和分段控件**：标签栏是纸卡，选中项 `{colors.accent-text}`；分段控件轨道 `{colors.line}`，选中块 `{colors.card}`。
- **庆祝页**：120pt 浅橙圆底加大号插画或 emoji、标题、一句统计、一个「好耶」主按钮，背后落两色彩纸。原型第三组。

## Do's and Don'ts

| Do | Don't |
|---|---|
| 一屏只用中性色加日落橘 | 用颜色区分优先级、目标或便签 |
| 按钮和实心块上用墨色字 | 在橙色上放白字（2.85） |
| 橙色文字用 `accent-text` | 直接用 `accent` 写小字 |
| 统计块是唯一的暖棕锚点，其余都是纸卡 | 再给任务卡、方块或便签加深色或彩色底 |
| 插画和彩纸只在关键时刻出现 | 平时页面上放装饰插画 |
| 增强对比度下加描边、去纸纹 | 让纸纹压低文字对比度 |
