---
name: 轻待办 · 日历简化
description: 日历格子只留热度和今天外圈，选中和安排共用格子下方一个位置；习惯打卡月历跟日历 Tab 用同一种格子。配色、字体、卡片沿用纸感与日落橘。
status: final
updated: 2026-11-27
extends: ../ux-QingTodo-palette-2026-11-24/DESIGN.md
sources:
  - App/Sources/Calendar/HeatCell.swift
  - App/Sources/Calendar/FoldingCalendar.swift
  - App/Sources/Calendar/CalendarTab.swift
  - App/Sources/Habits/HabitDetailView.swift
  - App/Sources/Tasks/EditPanel.swift
  - App/Sources/Tasks/ComposerBar.swift
  - App/Sources/Goals/GoalDetailView.swift
components:
  heat-cell:
    size: '36 × 36pt，圆角 11pt continuous'
    fills: '沿用 {colors.heat-1} … {colors.heat-4}，未来日期无填充'
    number: 'Subheadline 圆体等宽，Regular；前三档 {colors.ink}，第四档 {colors.heat-4-ink}。粗体文本或不以颜色区分开启时，选中日和今天的数字加粗（现有 legibilityWeight 逻辑保留）'
    today: '格子外圈 2pt {colors.card} 间隙 + 2pt {colors.accent} 描边（不变）'
    under-slot: '格子下方 4pt 一个位置，只放一样东西：选中时 16 × 3.5pt {colors.accent} 短线（增强对比度下 20 × 4pt {colors.accent-text}）；没选中且未来有安排时 5pt {colors.ink-secondary} 圆点；其他时候空'
    removed: '右上角安排圆点、周标题整列 {colors.accent-text} 加粗、默认状态下选中和今天的数字加粗'
  calendar-card:
    background: '{components.paper-card}，圆角 20pt'
    rows: '周标题一行（Caption 2 {colors.ink-secondary}，不高亮）+ 格子行，每行 52pt'
    footer: '展开时只留一行月统计，Footnote {colors.ink-secondary}；底边 8pt 留白'
    removed: '底部 36 × 5pt 拖动小横条、「少▢▢▢■多」图例'
  calendar-title:
    text: 'Headline，今年「11月」，往年「2025年11月」'
    chevron: '标题右边的 chevron.down 保留，展开时转 180°，颜色不变'
    removed: '展开时标题两侧的月份箭头'
  habit-cell:
    shape: '同 {components.heat-cell} 的尺寸、圆角和字号上限，不用圆形'
    checked: '{colors.heat-4} 填充，{colors.heat-4-ink} 数字'
    unchecked: '无填充，{colors.ink} 数字；不能打卡的未来日期 {colors.ink-secondary}'
    today: '同 {components.heat-cell}.today'
    row: '按钮最小高度 44pt，行间距 6pt（沿用现有）'
    title: '同 {components.calendar-title}.text；去掉左右箭头'
  completed-at:
    text: 'Subheadline {colors.ink-secondary}，「完成于 11月27日 周五 09:12」'
    place: '编辑面板截止日期一节的上方，和其他行左对齐，不可点，没有图标'
  date-picker:
    style: '系统图形日历，不自己画'
    tint: '{colors.accent-text}（浅色 #B83A15，深色 #FF8A5C），也就是现在 Color.brand 的值；编辑面板、输入条、改打卡时间面板三处一致'
---

## Brand & Style

沿用 [纸感与日落橘](../ux-QingTodo-palette-2026-11-24/DESIGN.md)。这一版只做减法：一个格子上一种状态只用一个标记，橙色只用来表示热度、今天和选中。

## Colors

不新增颜色。安排圆点在代码里从 `Color.textSecondary` 改用 `Color.goalInkSecondary`，两者取值相同，只为名字和 `{colors.ink-secondary}` 对上。

日期选择器不用 `{colors.accent}`：系统会用 tint 写今天的数字、月份标题和选中日，`{colors.accent}` 写字只有 3.29，父规范不允许。

## Layout & Spacing

日历卡少了小横条，底边改为 8pt 留白。格子行高仍是 52pt，格子下方的位置在 52pt 内，展开和收起时高度不跳。标题两侧不再有箭头，标题位置固定。

## Components

- **日历格子**：见 frontmatter `heat-cell`。今天被选中时，外圈和短线同时出现。今天之后的日期有安排时显示灰点，被选中时短线代替灰点，因为这时下方概览块已经写了「已安排 N 项」。
- **月历卡**：见 `calendar-card`。
- **标题**：见 `calendar-title`。
- **习惯打卡月历**：见 `habit-cell`，和日历 Tab 是同一种格子，打卡用最深一档填充。
- **完成于**：见 `completed-at`，只在已完成任务的编辑面板里出现。
- **日期选择器**：见 `date-picker`，深色模式的已知问题见 EXPERIENCE.md Open Questions。
- **提示**：沿用现有 `ToastView`，不改样式。

视觉参考：[mockups/calendar-compare.html](mockups/calendar-compare.html)，右边是新方案，左边是现状不要照做。原型做于评审之前，提示按钮和日期选择器颜色以本文件为准。

## Do's and Don'ts

| Do | Don't |
|---|---|
| 格子里只放热度和今天外圈 | 在格子上叠加粗、角标、整列高亮 |
| 选中和安排共用格子下方一个位置 | 同一个格子同时画短线和灰点 |
| 习惯、日历 Tab 用同一种格子 | 某一处单独用圆形格子 |
| 日期选择器用 `{colors.accent-text}` | 用 `{colors.accent}` 当系统控件的 tint |
