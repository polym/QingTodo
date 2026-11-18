---
name: 轻待办 · 目标进度
description: 目标进度 Tab 的视觉规范：继承任务页的 token，把目标做成和任务卡同族的浮卡，打卡和达成有明确的视觉反馈。
status: draft
updated: 2026-11-18
extends: ../ux-QingTodo-2026-11-15/DESIGN.md
sources:
  - ../ux-QingTodo-2026-11-15/DESIGN.md
  - App/Sources/Goals/GoalsTab.swift
  - App/Sources/Goals/GoalDetailView.swift
colors: {}
typography:
  goal-title:
    note: 'iOS Body · Semibold'
  goal-meta:
    note: 'iOS Footnote · Regular, monospaced digits'
  goal-hero-number:
    note: 'iOS Large Title · Bold, monospaced digits'
  amount-number:
    note: 'System 44pt · Semibold, monospaced digits'
  quick-check-in:
    note: 'iOS Subheadline · Bold'
rounded:
  pace-tile: 12px
  chart-bar: 5px
  dock-button: 12px
spacing:
  bar-height-card: 8px
  bar-height-hero: 12px
  chart-height: 76px
components:
  goal-card:
    background: '{colors.card}'
    radius: '{rounded.card}'
    padding: '{spacing.4}'
    shadow: '0 6 18 rgba(40,70,30,0.12)'
  goal-card-reached:
    background: 'linear-gradient(120deg, {colors.badge-goal-fill}, {colors.card} 80%)'
    divider: 'dashed 1px {colors.brand-tint}'
  goal-card-done:
    background: '{colors.card-done}'
    title-color: '{colors.text-done}'
    bar-fill: '{colors.text-done}'
    shadow: none
  progress-bar:
    track: '{colors.brand-tint}'
    fill: '{colors.brand}'
    radius: '{rounded.full}'
  quick-check-in:
    background: '{colors.brand}'
    text: '{colors.on-brand}'
    radius: '{rounded.full}'
    height: 34px
    min-width: 52px
    hit-area: '{spacing.hit-min}'
    shadow: '0 3 10 rgba(79,114,67,0.35)'
  quick-check-in-reached:
    background: '{colors.card}'
    text: '{colors.brand}'
    border: '1.5px {colors.brand}'
    shadow: none
  goal-type-tag:
    background: '{colors.badge-goal-fill}'
    text: '{colors.brand}'
    radius: '{rounded.badge}'
  reached-banner-button:
    background: '{colors.brand}'
    text: '{colors.on-brand}'
    radius: '{rounded.full}'
  goal-hero:
    background: '{colors.card}'
    radius: '{rounded.hero}'
    padding: '{spacing.4}'
  pace-tile:
    background: '{colors.surface-note}'
    radius: '{rounded.pace-tile}'
  week-chart:
    background: '{colors.card}'
    radius: '{rounded.card}'
    bar: '{colors.brand-check}'
    bar-today: '{colors.brand}'
    bar-zero: '{colors.surface-chip}'
    bar-radius: '{rounded.chart-bar}'
  check-in-log:
    background: '{colors.card}'
    radius: '{rounded.card}'
    amount-text: '{colors.brand}'
    day-header-text: '{colors.text-secondary}'
  check-in-dock:
    primary-background: '{colors.brand}'
    primary-text: '{colors.on-brand}'
    secondary-background: '{colors.card}'
    secondary-text: '{colors.brand}'
    radius: '{rounded.dock-button}'
    height: 48px
  amount-sheet:
    stepper-background: '{colors.brand-tint}'
    stepper-icon: '{colors.brand}'
    stepper-size: '{spacing.hit-min}'
    chip: 'date-chip'
  celebration-card:
    background: '{colors.card}'
    radius: '{rounded.panel}'
    shadow: '0 24 60 rgba(0,0,0,0.25)'
    backdrop: '{colors.scrim} at 30%'
    confetti: '{colors.brand}, {colors.brand-check}, {colors.priority-medium}, {colors.priority-low}, {colors.priority-high}, {colors.brand-tint}'
  type-card:
    border: '1.5px {colors.surface-chip}'
    selected-border: '1.5px {colors.brand}'
    selected-background: '{colors.badge-goal-fill}'
    radius: 14px
---

## Brand & Style

沿用任务页的基调：淡绿底色、品牌绿、安静的工具感。目标卡和任务卡是同一族浮卡，但不使用优先级色，目标的颜色只有品牌绿一种，靠进度条的长度说话。

打卡是这个页面里最频繁的动作，所以它的反馈要比任务完成更明显一点：进度条动画、飘字、触感。达到总数是唯一允许“热闹”的时刻，用一次彩纸和达成卡，之后马上回到安静状态。

视觉参考：[mockups/goal-progress.html](mockups/goal-progress.html)，调整后的 6 台依次是 ① 目标列表、② 数量面板、③ 目标详情、④ 编辑面板、⑤ 达成时刻、⑥ 新建目标。本文件与原型冲突时以本文件为准。

## Colors

不新增颜色 token，全部引用任务页 DESIGN.md 的 token，深色值用同名 `-dark` 版本。

- **进度条**：轨道 `{colors.brand-tint}`，填充 `{colors.brand}`。已完成目标的填充改为 `{colors.text-done}`。
- **快速打卡按钮**：`{colors.brand}` 底配 `{colors.on-brand}` 字，对比度沿用任务页实测值（浅色 5.50，深色 9.27）。已达成后改为白底品牌绿字加描边。
- **已达成卡片**：从 `{colors.badge-goal-fill}` 渐变到 `{colors.card}`。
- **类型标签**：沿用目标徽章的配色 `{colors.badge-goal-fill}` 配品牌绿字（浅色 4.56，深色 6.03）。
- **柱状图**：普通柱子 `{colors.brand-check}`，今天 `{colors.brand}`，没有打卡的日子 `{colors.surface-chip}` 细线。柱子是图形，旁边有日期和合计文字，不单独承担信息。
- **彩纸**：只在达成卡出现，用品牌绿和三个优先级色。

**需要补测的对比度：** 柱状图 `{colors.brand-check}` 在卡片底上作为图形 ≥ 3.0；已完成进度条 `{colors.text-done}` 在 `{colors.brand-tint}` 轨道上 ≥ 3.0。加进 `ColorContrastTests`。

## Typography

全部系统字体，支持动态字体，数字一律等宽（`monospacedDigit`）。

- `{typography.goal-title}`：目标卡上的名称。
- `{typography.goal-meta}`：「45 / 100 本」「还差 55 本」，数字部分用 Semibold。
- `{typography.goal-hero-number}`：详情大卡的累计数字，旁边的「/ 100 本」用 Title 3 次要色。
- `{typography.amount-number}`：数量面板中间的数字，单位用 Callout 次要色。
- `{typography.quick-check-in}`：快速打卡按钮上的「+5」。

## Layout & Spacing

沿用任务页的 4pt 栅格、页面边距和卡片间距。目标卡内：标题行和进度条之间 `{spacing.3}`，进度条和数字行之间 `{spacing.2}`。卡片进度条高 `{spacing.bar-height-card}`，详情大卡进度条高 `{spacing.bar-height-hero}`。

详情页底部打卡栏悬浮在 Home 指示条上方 `{spacing.6}`，列表底部留出栏高加 `{spacing.4}`。

## Elevation & Depth

沿用任务页的三层：页面底色；目标卡、概览卡、详情大卡、柱状图卡、底部打卡栏带柔和绿色阴影；数量面板、编辑面板、达成卡是最上层。达成卡背后是 30% 遮罩，不做模糊。已完成目标卡没有阴影。

## Shapes

目标卡和柱状图卡 `{rounded.card}`，详情大卡 `{rounded.hero}`，达成卡 `{rounded.panel}`，节奏卡 `{rounded.pace-tile}`，底部打卡栏按钮 `{rounded.dock-button}`。快速打卡按钮和进度条全圆角。

## Components

- **目标卡**：第一行名称，右边是快速打卡按钮（计数型）或「清单」类型标签（清单型）。第二行进度条。第三行左边「45 / 100 本」，右边「还差 55 本」。已达成时换 `goal-card-reached` 底色，底部加一条虚线和达成提示条。原型 ①。
- **目标概览卡**：直接用任务页的 `hero-card`（任务中心配色），左边「本周 / 打卡 12 次 / 4 个目标进行中」，右边完成环写「1/4」。
- **数量面板**：标题行「取消 · 目标名」，中间 −、数字加单位、+，下面一行快捷数量 chip（用 `date-chip` 外观），预览一行，最下面全宽按钮「打卡 +5 本」。原型 ②。
- **详情大卡**：大数字、「/ 100 本」、「还差 55 本」（「55 本」用品牌绿）、粗进度条、百分比和开始日期，再下面是两格节奏卡。原型 ③。
- **7 天柱状图卡**：标题「最近 7 天」，右侧合计，下面 7 根柱子，柱下是星期，最后一根标「今天」。
- **打卡记录卡**：按天分组的白色卡片，组头是次要色小字，左边日期、右边当天合计；行内「+3」品牌绿加粗，「42 → 45」正文，时间次要色。
- **底部打卡栏**：左边 56pt 宽的白底按钮「+3」，右边全宽品牌绿按钮「打卡…」。原型 ③。
- **编辑面板**：用任务页的 `edit-panel`，去掉优先级色条。字段用 `note-field` 底色的输入块，总数和单位并排。原型 ④。
- **达成卡**：居中浮卡，上面奖牌图标（SF Symbol `medal.fill`，品牌绿），标题、说明，两个并排按钮，「完成目标」是品牌绿实心，「继续打卡」是 `surface-chip` 底。原型 ⑤。
- **类型卡**：新建目标里两张并排卡片，图标（`plus.circle` / `checklist`）、名称、一句说明、一个例子。选中时品牌绿描边加 `badge-goal-fill` 底。原型 ⑥。

## Do's and Don'ts

| Do | Don't |
|---|---|
| 目标只用品牌绿一种颜色 | 给目标套优先级色 |
| 数字后面跟单位，没有单位就只写数字 | 显示「45/100 」这样带多余空格的文字 |
| 打卡后用进度条动画和 Toast 反馈 | 打卡后什么都不变，只靠数字更新 |
| 彩纸只在第一次达到总数时出现 | 每次打卡都放动画 |
| 「还差多少」用文字写出来 | 只靠进度条长度表达剩余 |
| 徽章和图标用 SF Symbol | 照搬原型里的 ＋ ☑ 🏅 字符 |
| 快速打卡按钮热区保持 44pt | 为了卡片紧凑缩小按钮热区 |
