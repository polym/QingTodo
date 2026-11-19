---
name: 轻待办 · 目标进度
description: 目标进度 Tab 的视觉规范（方案 B 便当格）：两列马卡龙色方块、大号圆体数字、深色按钮，比日历和任务页更年轻，但顶栏、概览和底部新建的骨架与它们一致。
status: draft
updated: 2026-11-19
extends: ../ux-QingTodo-2026-11-15/DESIGN.md
sources:
  - ../ux-QingTodo-2026-11-15/DESIGN.md
  - App/Sources/Goals/GoalsTab.swift
  - App/Sources/Goals/GoalDetailView.swift
colors:
  goal-ink: '#18201A'
  goal-ink-secondary: '#4A524C'
  goal-lime: '#C8F169'
  goal-page: '#F7F8F4'
  goal-mint: '#BFEBD6'
  goal-peach: '#FFD8C2'
  goal-lavender: '#DCD3FF'
  goal-sky: '#CFE6FF'
  goal-lemon: '#FFF1B8'
  goal-rose: '#FFD3DE'
  goal-ink-dark: '#F2F2F2'
  goal-ink-secondary-dark: '#C4C9C0'
  goal-page-dark: '#121411'
  goal-mint-dark: '#1F3A2E'
  goal-peach-dark: '#45291C'
  goal-lavender-dark: '#2E2850'
  goal-sky-dark: '#1B2E44'
  goal-lemon-dark: '#3B3417'
  goal-rose-dark: '#43222C'
typography:
  tile-title:
    note: 'iOS Subheadline · Heavy'
  tile-number:
    note: 'SF Pro Rounded 30pt · Black, monospaced digits; the "/100 本" part Footnote · Semibold secondary'
  week-headline:
    note: 'iOS Title 2 · Black'
  goal-hero-number:
    note: 'SF Pro Rounded 56pt · Black, monospaced digits'
  amount-number:
    note: 'SF Pro Rounded 52pt · Black, monospaced digits'
  quick-check-in:
    note: 'iOS Subheadline · Heavy'
  capsule:
    note: 'iOS Body · Heavy'
rounded:
  tile: 24px
  week-block: 24px
  goal-hero: 28px
  celebration: 30px
  icon-cell: 14px
  pace-tile: 14px
  chart-bar: 8px
  dock-button: 18px
spacing:
  grid-gap: 10px
  tile-padding: 13px
  tile-min-height: 148px
  tile-wide-min-height: 104px
  bar-height-hero: 12px
  chart-height: 76px
components:
  week-block:
    background: '{colors.goal-ink}'
    text: '{colors.goal-page}'
    badge-background: '{colors.goal-lime}'
    badge-text: '{colors.goal-ink}'
    radius: '{rounded.week-block}'
  goal-tile:
    background: 'goal color (goal-mint … goal-rose)'
    text: '{colors.goal-ink}'
    secondary-text: '{colors.goal-ink-secondary}'
    radius: '{rounded.tile}'
    padding: '{spacing.tile-padding}'
    min-height: '{spacing.tile-min-height}'
    ring: '36pt, {colors.goal-ink} arc on 20% gray track'
    border-increased-contrast: '1pt {colors.goal-ink-secondary}'
  goal-tile-wide:
    span: 2 columns
    min-height: '{spacing.tile-wide-min-height}'
  goal-tile-reached:
    border: 'inset 2.5pt {colors.goal-ink}'
    badge-background: '{colors.goal-ink}'
    badge-text: '{colors.goal-page}'
  goal-tile-done:
    opacity: 0.6
  quick-check-in:
    background: '{colors.goal-ink}'
    text: '#FFFFFF'
    background-dark: '{colors.goal-lime}'
    text-dark: '{colors.goal-ink}'
    radius: 9999px
    height: 34px
    min-width: 46px
    hit-area: 44px
  new-goal-capsule:
    background: '{colors.goal-ink}'
    text: '#FFFFFF'
    plus-dot: '{colors.goal-lime}'
    background-dark: '{colors.goal-lime}'
    text-dark: '{colors.goal-ink}'
    radius: 9999px
    shadow: '0 10 24 rgba(24,32,26,0.35)'
  color-picker:
    swatch: '34pt circle'
    selected: '3pt page-colored gap + 2pt {colors.goal-ink} ring'
  icon-picker:
    grid: '6 columns × 3 rows'
    cell-radius: '{rounded.icon-cell}'
    cell-background: '{colors.surface-chip}'
    selected: 'goal color fill + inset 2pt {colors.goal-ink}'
  goal-hero:
    background: 'goal color'
    radius: '{rounded.goal-hero}'
    bar: '{spacing.bar-height-hero}, {colors.goal-ink} on 22% gray'
  pace-tile:
    background: 'white at 55% over the goal color'
    radius: '{rounded.pace-tile}'
  week-chart:
    bar: 'goal color with inset 1.5pt {colors.goal-ink} at 35%'
    bar-today: '{colors.goal-ink}'
    bar-zero: '{colors.surface-chip}, 4pt high'
    bar-radius: '{rounded.chart-bar}'
  check-in-dock:
    quick-background: 'goal color'
    main-background: '{colors.goal-ink}'
    main-text: '#FFFFFF'
    radius: '{rounded.dock-button}'
    height: 54px
  celebration-card:
    background: 'goal color'
    radius: '{rounded.celebration}'
    confetti: 'the six goal colors + {colors.goal-ink} + {colors.goal-lime}'
---

## Brand & Style

目标进度是 App 里最「打卡感」的一页，可以比日历和任务更活泼：每个目标是一块马卡龙色的方块，数字用圆体加粗，按钮是深色胶囊。年轻化只停留在这个 Tab，日历和任务页保持原来清新、低饱和的绿色风格。

骨架和另外两个 Tab 一致：内联顶栏（中间切换、右上一个次要操作），第一块是概览，新建在底部拇指区。用户换 Tab 时，按钮还在熟悉的位置，只是这一页的「皮肤」更亮。

视觉参考：[mockups/goal-bento.html](mockups/goal-bento.html)，依次是 ① 列表浅色、② 列表深色、③ 空状态、④ 新建面板、⑤ 编辑面板、⑥ 详情、⑦ 数量面板、⑧ 达成卡。本文件与原型冲突时以本文件为准。

## Colors

本 Tab 新增一组 `goal-*` token，其余（`surface-chip`、`scrim` 等）继承任务页 DESIGN.md。每个颜色都有 `-dark` 版本，写进 `ColorTokens`，下表的组合由 `ColorContrastTests` 验证。

- **目标颜色（6 种）**：薄荷 `{colors.goal-mint}`、蜜桃 `{colors.goal-peach}`、薰衣草 `{colors.goal-lavender}`、天蓝 `{colors.goal-sky}`、柠檬 `{colors.goal-lemon}`、玫瑰 `{colors.goal-rose}`。用户在新建时选，用作这个目标的方块、详情大卡、达成卡底色，以及数量面板和底部打卡栏的点缀。颜色只做区分和装饰，不表达状态。
- **墨色 `{colors.goal-ink}`**：方块上的正文、进度环、浅色模式下的「+N」和新目标胶囊、本周块底色。次要文字用 `{colors.goal-ink-secondary}`。
- **柠檬绿 `{colors.goal-lime}`**：本周块里的「N 个已达成」标签、新目标胶囊里的加号圆点，深色模式下的「+N」和新目标胶囊底色。不作为目标颜色。
- **页面底色 `{colors.goal-page}`**：本 Tab 的纯色底，替代任务页的绿色渐变，让马卡龙色更跳。

**对比度（WCAG 2.x 实测）：**

| 组合 | 目标 | 浅色 | 深色 |
|---|---|---|---|
| 正文，在 6 种目标颜色上 | 4.5 | 11.75 – 14.70 | 11.02 – 12.47 |
| 次要文字，在 6 种目标颜色上 | 4.5 | 5.69 – 7.12 | 7.32 – 8.29 |
| 白字在墨色（「+N」、胶囊、本周块） | 4.5 | 16.66 | — |
| 墨色字在柠檬绿（深色「+N」、标签） | 4.5 | 12.89 | 12.89 |

方块和页面底色只有 1.06 – 1.50，尤其柠檬几乎看不出边界。方块边界不承载信息；开启「增强对比度」时每个方块加 1pt `{colors.goal-ink-secondary}` 描边。

## Typography

系统字体，数字用 SF Pro Rounded（`.rounded` 设计）并等宽，支持动态字体。

- `{typography.tile-title}`：方块上的图标和名称。
- `{typography.tile-number}`：方块底部的「45 /100 本」。
- `{typography.week-headline}`：本周块的「打卡 12 次 🔥」。
- `{typography.goal-hero-number}`：详情大卡的累计数字。
- `{typography.amount-number}`：数量面板中间的数字。
- `{typography.quick-check-in}`、`{typography.capsule}`：「+N」和「新目标」胶囊。

## Layout & Spacing

列表是两列网格，列间距和行间距 `{spacing.grid-gap}`，页面左右边距 13pt。方块最小高度 `{spacing.tile-min-height}`，清单型方块横跨两列、最小高度 `{spacing.tile-wide-min-height}`。新目标胶囊悬浮在标签栏上方 10pt，网格底部留出胶囊高度加 16pt。辅助功能字号下网格改为单列。

## Elevation & Depth

本 Tab 的方块和本周块是平的，不加阴影，靠颜色块区分；只有新目标胶囊、底部打卡栏的主按钮、面板和达成卡有阴影。深色模式下去掉所有阴影。达成卡背后是 32% 墨色遮罩。

## Shapes

方块和本周块 `{rounded.tile}`，详情大卡 `{rounded.goal-hero}`，达成卡 `{rounded.celebration}`，图标格子 `{rounded.icon-cell}`，底部打卡栏按钮 `{rounded.dock-button}`。「+N」、新目标胶囊、色块和进度环都是全圆角。

## Components

- **本周块**：墨色底的横条，左边小字「本周」和大字「打卡 12 次 🔥」，右边柠檬绿标签「1 个已达成」。原型 ①。
- **目标方块**：左上图标加名称，右上 36pt 进度环，底部大数字和剩余文字，右下「+N」。已达成的方块加 2.5pt 墨色内描边，左下角一个墨色「已达成」小标签。已完成的方块整体 60% 不透明，没有「+N」，剩余文字换成完成日期。原型 ①②。
- **示例方块**：目标颜色 75% 不透明，2pt 虚线墨色描边（25%），只有图标、名称和「示例 · 轻点开始」。原型 ③。
- **新目标胶囊**：墨色胶囊，左边柠檬绿圆点里一个「+」，右边「新目标」。原型 ①。
- **新建面板**：顶部方块预览（用当前选择的颜色和图标渲染一行），然后名称、类型卡、总数和单位、颜色、图标。原型 ④ 里颜色和图标在前，以本文件为准。名称输入框聚焦时 2pt 墨色描边。原型 ④。
- **颜色选择**：6 个 34pt 色块一行，选中的外面加一圈页面色间隙和墨色圆环。
- **图标选择**：6 × 3 的 emoji 网格，选中格用目标颜色填充加墨色描边。
- **详情大卡**：整块目标颜色，右上一个 45% 白色的大圆作装饰；图标、名称、大数字、剩余文字、进度条，节奏两格是半透明白底。原型 ⑥。
- **7 天柱状图、打卡记录**：白色卡片，柱子按 `week-chart` 规格。
- **底部打卡栏**：左边目标颜色的「+N」方钮，右边墨色「打卡…」。原型 ⑥。
- **数量面板**：−/+ 圆钮和选中的快捷数量用目标颜色，主按钮墨色「打卡 +5 本」。原型 ⑦。
- **达成卡**：目标颜色底，大号目标图标，标题「跑步 达成了！」，两个按钮：半透明白「继续打卡」、墨色「完成目标」。原型 ⑧。
- **编辑面板**：任务页 `edit-panel` 外观，顶部色条换成目标颜色，新增颜色和图标两行。原型 ⑤。

## Do's and Don'ts

| Do | Don't |
|---|---|
| 年轻化视觉只用在目标进度 Tab | 把马卡龙色带进日历或任务页 |
| 方块上的字一律用墨色 token | 按底色深浅换白字 |
| 已达成用描边加「已达成」文字 | 只靠换颜色表示达成 |
| 数字用圆体、等宽 | 数字用默认字体导致跳动 |
| 深色模式用 `-dark` 版本的目标颜色 | 深色模式下直接用浅色马卡龙 |
| 图标可以不选，没图标时只显示名称 | 没图标时放占位符 |
| 「+N」和胶囊热区保持 44pt | 为了方块紧凑缩小热区 |
