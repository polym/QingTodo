---
name: 轻待办 · 闪念
description: 闪念 Tab 的视觉规范：两列马卡龙色便签墙、墨色概览块、整理模式的大卡片。沿用目标进度便当格的调色板和骨架。
status: final
updated: 2026-11-20
extends: ../ux-QingTodo-goals-2026-11-18/DESIGN.md
sources:
  - ../ux-QingTodo-goals-2026-11-18/DESIGN.md
  - ../ux-QingTodo-2026-11-15/DESIGN.md
  - docs/spec-ideas.md
colors:
  goal-action: '#18201A'
  goal-action-dark: '#C8F169'
  on-goal-action: '#FFFFFF'
  on-goal-action-dark: '#18201A'
  action-caption: '#C4C9C0'
  action-caption-dark: '#44542E'
  destructive-text: '#D70015'
  destructive-text-dark: '#FF8A80'
  overview-button-dark: '#121411'
typography:
  idea-text:
    note: 'iOS Subheadline · Bold, line height 1.45'
  idea-meta:
    note: 'iOS Caption 1, SF Pro Rounded, monospaced digits, {colors.goal-ink-secondary}'
  triage-text:
    note: 'iOS Title 2 · Black, line height 1.4'
  overview-headline:
    note: 'iOS Title 2 · Black, same as week-headline'
rounded:
  idea-note: 22px
  overview-block: 24px
  action-sheet: 26px
  action-button: 16px
  triage-card: 30px
  triage-button: 18px
  composer: 22px
spacing:
  wall-gap: 10px
  note-padding: 13px
  page-margin: 13px
  triage-button-height: 58px
components:
  overview-block:
    background: '{colors.goal-ink}'
    text: '{colors.goal-page}'
    button-background: '{colors.goal-lime}'
    button-text: '#18201A (fixed, not the adaptive goal-ink)'
    button-background-dark: '{colors.overview-button-dark}'
    button-text-dark: '{colors.goal-lime}'
    radius: '{rounded.overview-block}'
  idea-note:
    background: 'note color (goal-mint … goal-rose, rotated)'
    text: '{colors.goal-ink}'
    meta-text: '{colors.goal-ink-secondary}'
    radius: '{rounded.idea-note}'
    padding: '{spacing.note-padding}'
    border-increased-contrast: '1pt {colors.goal-ink-secondary}'
  converted-badge:
    background: '{colors.goal-ink}'
    text: '{colors.goal-page}'
    radius: 8px
  composer:
    background: '{colors.card}'
    radius: '{rounded.composer}'
    placeholder: '{colors.text-secondary}'
    send: '36pt circle in a 44pt hit area, {colors.goal-action} with {colors.on-goal-action} glyph'
    send-disabled-opacity: 0.25
    border-increased-contrast: '1pt {colors.goal-ink-secondary}'
  action-sheet:
    radius: '{rounded.action-sheet}'
    quote: 'note color block, {rounded.idea-note}'
    main-button: '{colors.goal-action} with {colors.on-goal-action} text and {colors.action-caption} caption, spans 2 columns'
    secondary-button: '{colors.surface-chip}'
    secondary-border-increased-contrast: '1pt {colors.goal-ink-secondary}'
    delete-text: '{colors.destructive-text}, Button role .destructive'
  triage-card:
    background: 'note color'
    radius: '{rounded.triage-card}'
    next-card: 'scale 0.94, offset 14pt, 70% opacity, no text, hidden from accessibility; Reduce Transparency: opaque note color'
  triage-buttons:
    min-height: '{spacing.triage-button-height}'
    radius: '{rounded.triage-button}'
    main: '{colors.goal-action} with {colors.on-goal-action} text'
    secondary: '{colors.card}'
    secondary-border-increased-contrast: '1pt {colors.goal-ink-secondary}'
    icons: 'SF Symbols pin, tray.and.arrow.down, trash'
  triage-progress:
    track: '{colors.surface-chip}'
    fill: '{colors.goal-ink}'
    height: 6px
  scrim:
    note: 'system sheet dimming only; no extra ink scrim'
---

## Brand & Style

闪念是「先记下，回头再说」的地方，气质和目标进度一样轻快：每条念头是一张马卡龙色便签，贴在两列的墙上。整理模式把便签放大成一张卡片，一次只看一条。

骨架和目标进度一致：内联顶栏（中间分段、右上 ···），第一块是墨色概览，输入在底部拇指区。年轻化视觉扩展到闪念 Tab，日历和任务页仍不变。

视觉参考：[mockups/ideas.html](mockups/ideas.html)，依次是 ① 列表浅色、② 列表深色、③ 打开就能打字、④ 锁屏控件、⑤ 操作面板、⑥ 整理模式、⑦ 空状态、⑧ 已整理分段。备选方案（时间线列表）留在 [.working/ideas-options.html](.working/ideas-options.html)，不实现。本文件与原型冲突时以本文件为准。

## Colors

便签直接用目标进度的 6 种 `goal-*` 颜色及其 `-dark` 版本，对比度沿用目标进度 DESIGN.md 的表格（正文 ≥ 11.02，次要文字 ≥ 5.69）。

- **便签颜色**：新建时按已有闪念数在 `GoalColor` 顺序里轮换，存进数据，之后不变。用户不选颜色。颜色只做区分，不表达状态。
- **墨色 `{colors.goal-ink}`**：便签文字、概览块底色、「已转任务」标签。它是自适应 token，深色下是 `#F2F2F2`，所以**按钮不用它**。
- **按钮色 `{colors.goal-action}` / `{colors.on-goal-action}`**：操作面板和整理模式的主按钮「转入收集箱」、发送按钮。浅色是墨色底白字，深色是柠檬绿底墨色字。代码里已有 `Color.goalAction` / `Color.onGoalAction`，直接复用。主按钮的说明小字用 `{colors.action-caption}`。
- **柠檬绿 `{colors.goal-lime}`**：浅色下「开始整理」按钮的底色，文字固定用 `#18201A`。深色下概览块变成浅色块，按钮改成 `{colors.overview-button-dark}` 底、柠檬绿字。
- **页面底色 `{colors.goal-page}`**：本 Tab 的纯色底。
- **删除文字**用 `{colors.destructive-text}`，按钮仍设 `role: .destructive` 给 VoiceOver 语义。系统红在 `surface-chip` 上只有 3.16，不够。

**闪念新增组合的对比度（WCAG 2.x 实测，写进 `ColorContrastTests`）：**

| 组合 | 目标 | 浅色 | 深色 |
|---|---|---|---|
| `on-goal-action` 在 `goal-action` 上（主按钮、发送） | 4.5 | 16.66 | 12.89 |
| `action-caption` 在 `goal-action` 上（主按钮说明） | 4.5 | 9.89 | 6.36 |
| 「开始整理」文字在按钮底上 | 4.5 | 12.89（`#18201A` / 柠檬绿） | 14.32（柠檬绿 / `#121411`） |
| 「开始整理」按钮和概览块的边界 | 3.0 | 12.89 | 16.54 |
| `destructive-text` 在 `surface-chip` 上 | 4.5 | 4.80 | 6.06 |
| 增强对比度描边 `goal-ink-secondary` 在 `card` 上 | 3.0 | 8.07 | 9.66 |

## Typography

系统字体，支持动态字体。数字和时间用 SF Pro Rounded 等宽。

- `{typography.idea-text}`：便签正文，完整显示，不截断。
- `{typography.idea-meta}`：便签底部的时间。
- `{typography.overview-headline}`：概览块的「待整理 5 条」。
- `{typography.triage-text}`：整理模式卡片上的正文。

## Layout & Spacing

两列瀑布流（一个自定义 `Layout`），列间距和行间距 `{spacing.wall-gap}`，页面左右边距 `{spacing.page-margin}`。每条便签按真实高度放进当前较矮的一列，所以两列底部大致对齐。网格底部留出输入条和标签栏的高度。辅助功能字号下改为单列。

整理模式全屏：顶部一行（✕、标题、「2 / 5」）和 6pt 进度条，中间卡片占满剩余高度，底部三个按钮一行。卡片内容放在 `ScrollView` 里，文字超出时可以滚动。按钮最小高度 58pt，随文字增高。辅助功能字号下三个按钮上下排列，卡片上的时间移到正文上方，不显示后面露出的下一张。

## Elevation & Depth

便签和概览块是平的，没有阴影。输入条、操作面板、整理模式的按钮有阴影。深色模式去掉所有阴影。操作面板只用系统 sheet 自带的调暗，不再叠墨色遮罩（深色下墨色是浅色，会把背景提亮）。

## Shapes

便签 `{rounded.idea-note}`，概览块 `{rounded.overview-block}`，操作面板顶部 `{rounded.action-sheet}`，面板按钮 `{rounded.action-button}`，整理卡片 `{rounded.triage-card}`，整理按钮 `{rounded.triage-button}`，输入条 `{rounded.composer}`。发送按钮和「开始整理」都是全圆角。

## Components

- **概览块**：墨色横条。左边小字「今天记了 3 条」，下面大字「待整理 5 条」；右边「开始整理 →」按钮，待整理为 0 时不显示。辅助功能字号下改为上下排列，按钮在文字下面、整行宽。原型 ①②。
- **便签**：便签颜色底，正文，底部左边是时间（「刚刚」「10:24」「昨天」「11月3日」），已转任务的右边加墨色「✓ 已转任务」标签。已留存的便签没有标签。原型 ①⑧。
- **输入条**：白色圆角条，左边 ✦（对辅助功能隐藏），占位文字「记下一闪而过的念头」用 `{colors.text-secondary}`，右边 36pt 发送按钮（热区 44pt），没有文字时 25% 不透明且设为禁用。键盘弹出时，发送按钮左边多一个「收起」按钮（`chevron.down`，44pt），和任务页输入条一致。增强对比度下加 1pt 描边。没有日期和优先级 chip。键盘弹出时贴在键盘上方，标签栏被盖住。原型 ①③。
- **锁屏控件**：系统 `ControlWidgetButton`，标题「闪念」，图标 `lightbulb`。外观由系统绘制。原型 ④。
- **操作面板**：底部面板，显示拖动条。内容放在 `ScrollView` 里，辅助功能字号下按钮改为单列。最上面是原文块（便签颜色，下方小字「今天 09:51 · 轻点文字可以修改」），下面两列按钮：整行墨色主按钮「转入收集箱」，再一行「留着」和「删除」，每个按钮带一行说明。原型 ⑤。
- **整理模式**：全屏页面，用页面底色。当前卡片是便签颜色的大卡，下一张在它后面露出一点（不显示文字）。底部三个按钮，图标用 SF Symbol：「留着」（`pin`）、「转入收集箱」（`tray.and.arrow.down`，`goal-action` 底，较宽）、「删除」（`trash`）。顶栏 ✕ 右侧在做过操作后显示「撤销」文字按钮。处理完显示 🌿「都整理好了」、本次统计、「撤销」和「完成」。原型 ⑥。
- **撤销 Toast**：沿用任务页的样式，在输入条上方；整理模式里在按钮上方。

## Do's and Don'ts

| Do | Don't |
|---|---|
| 便签颜色自动轮换，记录时只打字 | 让用户在记录时选颜色 |
| 便签正文完整显示 | 截断成一行或两行 |
| 已转任务用墨色文字标签表示 | 只靠颜色或透明度区分状态 |
| 便签文字一律用墨色 token | 按底色深浅换白字 |
| 深色模式用 `-dark` 版本的便签颜色 | 深色模式下直接用浅色马卡龙 |
| 发送按钮、操作按钮、整理按钮热区不小于 44pt | 为了好看缩小热区 |
