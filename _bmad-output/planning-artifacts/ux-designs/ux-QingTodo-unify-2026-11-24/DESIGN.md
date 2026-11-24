---
name: 轻待办 · 日历与任务统一风格
description: 把日历和任务两个 Tab 换到目标进度、闪念的骨架上：纯色 goal-page 底、墨色概览块、墨色主按钮、圆体数字。任务卡仍是白卡，日历热度改成柠檬绿到墨色五档。
status: final
updated: 2026-11-24
extends: ../ux-QingTodo-ideas-2026-11-20/DESIGN.md
sources:
  - ../ux-QingTodo-ideas-2026-11-20/DESIGN.md
  - ../ux-QingTodo-goals-2026-11-18/DESIGN.md
  - ../ux-QingTodo-2026-11-15/DESIGN.md
  - App/Sources/Theme.swift
  - QingCore/Sources/QingCore/ColorContrast.swift
colors:
  heat-1: '#E0F2A6'
  heat-2: '#B2DC4E'
  heat-3: '#80A532'
  heat-4: '#18201A'
  heat-ink: '#18201A'
  heat-4-ink: '#C8F169'
  heat-1-dark: '#262B1E'
  heat-2-dark: '#3A4A22'
  heat-3-dark: '#56702A'
  heat-4-dark: '#C8F169'
  heat-ink-dark: '#F2F2F2'
  heat-4-ink-dark: '#18201A'
  heat-low-stroke: 'rgba(24,32,26,0.30)'
  heat-low-stroke-dark: 'rgba(242,242,242,0.35)'
  heat-empty-selected: '{colors.surface-chip}'
  ring-fill: '{colors.goal-lime}'
  ring-fill-dark: '#18201A'
typography:
  overview-headline:
    note: 'iOS Title 2 · Black，同闪念 overview-headline'
  task-title:
    note: 'iOS Subheadline · Bold；完成后 Regular + 删除线 + {colors.text-done}'
  badge:
    note: 'iOS Caption 1，数字用 SF Pro Rounded 等宽'
  day-number:
    note: 'iOS Subheadline · Semibold，SF Pro Rounded'
rounded:
  overview-block: 24px
  task-card: 22px
  calendar-card: 24px
  heat-cell: 11px
  entry-row: 18px
  edit-panel: 28px
  badge: 8px
  chip: 12px
  composer: 22px
spacing:
  page-margin: 13px
  card-gap: 8px
components:
  overview-block:
    note: '与闪念概览块同一视觉（颜色、圆角、字号、按钮样式），代码上原地改 OverviewCardRow，不复用 IdeasOverview'
    background: '{colors.goal-ink}'
    text: '{colors.goal-page}'
    button: '浅色 {colors.goal-lime} 底 #18201A 字；深色 {colors.overview-button-dark} 底 {colors.goal-lime} 字'
    radius: '{rounded.overview-block}'
  progress-ring:
    size: 56pt
    track: 'white 18%（深色模式 #18201A 18%）'
    fill: '{colors.ring-fill}，深色 {colors.ring-fill-dark}'
    label: 'done/total，SF Pro Rounded，颜色同概览块文字；辅助功能字号下隐藏'
  task-card:
    background: '{colors.card}'
    radius: '{rounded.task-card}'
    checkbox: '24pt 圆，2.5pt 描边，颜色 priority-*；完成后 {colors.goal-action} 实心 + {colors.on-goal-action} 对勾'
    priority-tag: 'priority-* 底，{colors.on-priority} 字，radius 7'
    focus-button: '30pt 圆，{colors.surface-chip} 底，{colors.goal-ink} 字形；专注中变 {colors.goal-action} 胶囊显示倒计时'
    done: '卡底不变，标题用 {typography.task-title} 的完成态，徽标原色，不降透明度'
    shadow: none
  badge:
    default: '{colors.surface-chip} 底，{colors.goal-ink-secondary} 字'
    subtasks-complete: '同 default，字改 {colors.goal-ink}'
    overdue: '{colors.goal-ink} 底，{colors.goal-page} 字，Bold；编辑面板的「逾期 · 原定」同样'
    goal: '{colors.goal-lime} 底，#18201A 字（固定）'
    radius: '{rounded.badge}'
  composer:
    note: '与闪念输入条同一视觉，代码上原地改 ComposerBar；只共用 36pt 发送圆钮'
    send: '36pt 圆，44pt 热区，{colors.goal-action} 底 {colors.on-goal-action} 箭头'
    chips: '日期一行、优先级一行，各自换行（FlowLayout），不横向滚动'
    inline-date-picker: '保留，tint 仍是 brand（本次不改）'
  chip:
    note: '只改 Chip 的无 selectedBorder 分支；目标打卡面板传 selectedBorder 的分支保持原样'
    background: '{colors.surface-chip}'
    selected: '{colors.goal-action} 底，{colors.on-goal-action} 字，不再画对勾'
    priority-dot: '7pt 圆，priority-*；选中时隐藏'
    radius: '{rounded.chip}'
  edit-panel:
    radius: '{rounded.edit-panel}'
    stripe: none
    done-button: '{colors.goal-action} 胶囊'
    focus-box: '{colors.surface-chip} 底，开始专注按钮 {colors.goal-action}'
    field: '{colors.surface-chip}'
  calendar-card:
    background: '{colors.card}'
    radius: '{rounded.calendar-card}'
    shadow: '0 3 12 black 4%，深色模式无'
    position: '固定在顶栏下方，不随列表滚动'
    footer: '展开时底部保留现有的月统计一行，下面是图例'
  heat-cell:
    size: 36pt
    radius: '{rounded.heat-cell}'
    fill: 'heat-1 … heat-4；数字 heat-ink，第四档 heat-4-ink'
    low-stroke: '第一档 1pt 内描边 {colors.heat-low-stroke}'
    selected: '变圆，放大 1.12，外圈 2pt {colors.card} 间隙 + 2pt {colors.goal-ink} 描边'
    today: '5pt {colors.goal-ink} 圆点，离格子底边 8pt'
    due: '未来日期右上角 5pt {colors.text-secondary} 圆点'
  entry-row:
    background: '{colors.card}'
    radius: '{rounded.entry-row}'
    dot: '10pt；任务 {colors.goal-ink} 实心；目标打卡填目标颜色 + 1.5pt {colors.goal-ink-secondary} 描边'
  entry-sheet:
    note: '与闪念操作面板同一视觉，代码上原地改写 EntrySheet'
    quote: '{colors.surface-chip} 底，{rounded.idea-note}'
    main-button: '{colors.goal-action} 底 {colors.on-goal-action} 字，整行'
    destructive-button: '{colors.surface-chip} 底 {colors.destructive-text} 字，整行'
---

## Brand & Style

日历和任务原来是全 App 唯一还用绿色渐变的两页。这次把它们换到目标进度和闪念的骨架上，五个 Tab 共用一张纸、一种概览块、一种主按钮：

- 纯色 `{colors.goal-page}` 底，去掉 `pageBackground` 渐变。
- 第一块是墨色概览块。任务中心和收集箱不再用绿色、琥珀色两张渐变卡区分页面，靠分段控件和概览块标题区分。日历每一天的内容也以同款概览块开头。
- 主按钮和选中态一律用 `{colors.goal-action}`（浅色墨色，深色柠檬绿）。
- 数字用 SF Pro Rounded。

任务卡保持白卡，优先级只出现在圆圈描边和「高/中/低」标签上。马卡龙色不铺到任务卡上，留给目标和闪念。

「同一视觉」指颜色、圆角、字号、按钮样式一致，不指同一份代码。闪念的 `IdeasOverview`、`IdeaComposer`、`IdeaActionSheet` 都绑定闪念的文案和模型，这次原地改任务页已有的 `OverviewCardRow`、`ComposerBar`、`EntrySheet`。

视觉参考：[mockups/calendar-tasks.html](mockups/calendar-tasks.html)，依次是 ① 任务中心浅色与深色、② 收集箱与展开的输入条、③ 编辑面板、④ 日历当天与展开整月、⑤ 未来一天、完成记录面板、深色日历。并排的备选方案在 [.working/calendar-tasks-options.html](.working/calendar-tasks-options.html)，不实现。本文件与原型冲突时以本文件为准。评审结论见 [validation-report.html](validation-report.html)。

本文件推翻目标进度 DESIGN.md 里「年轻化视觉只用在目标进度 Tab」和「不把马卡龙色带进日历或任务页」两条，以及闪念 DESIGN.md 里「日历和任务页仍不变」。

## Colors

除热度和进度环外不新增颜色，全部复用目标、闪念和任务页已有的 token。

- **底色**：两个 Tab 都改成 `{colors.goal-page}`。
- **概览块**：`{colors.goal-ink}` 底。
- **主按钮和选中态**：勾选、添加、开始专注、完成、选中 chip、专注倒计时胶囊都改用 `{colors.goal-action}` / `{colors.on-goal-action}`。标签栏是系统 `TabView`，选中色不在本次范围。图形日期选择器的 tint 也保留 `brand`，因为深色下改成柠檬绿可能让选中的今天变成白字落在柠檬绿上。
- **优先级色**：`priority-*` 及 `-dark` 原样保留，只用在圆圈描边、优先级标签和未选中 chip 的色点上。
- **逾期**：墨色标签，`{colors.goal-ink}` 底 `{colors.goal-page}` 字。
- **完成态**：标题用 `{colors.text-done}`，卡底不变，不降整卡透明度。
- **日历热度**：`heat-1 … heat-4` 替换现有 `ColorTokens.*.heat`。浅色按亮度拉开，依次是浅柠檬、柠檬绿、橄榄绿和墨色。前三档日期数字用 `{colors.heat-ink}`；第四档（8 件以上）反色，浅色墨底柠檬绿字，深色柠檬绿底墨色字。第一档加 1pt 内描边，深色用 `{colors.heat-low-stroke-dark}`。
- **进度环**：浅色用 `{colors.ring-fill}`。深色概览块是浅色块，填充用 `{colors.ring-fill-dark}`。

**要删的 token**（改完后没有调用方）：`pageBackground()`、`pageTop`、`pageBottom`、`hero(_:)` 与 `heroCenter`/`heroInbox`、`priorityTint` 与 `priorityTints`、`overdueBadgeText`/`overdueBadgeFill`、`todayTagText`/`brandDeep`、`heatEmptySelected`、`heatInkDark`、`onBrand`、`stripBackground`、`heatSelectionShadow`、`badgeFill`/`badgeText`、`cardDone`、`brandCheck`。

**只在这两页停用、不能删**（目标、专注页还在用）：`brand`、`brandTint`、`badgeGoalFill`、`surfaceNote`。

**新增组合的对比度（WCAG 2.x 实测，写进 `ColorContrastTests`）：**

| 组合 | 目标 | 浅色 | 深色 |
|---|---|---|---|
| 日期数字在 `heat-1` 上 | 4.5 | 13.82 | 12.97 |
| 日期数字在 `heat-2` 上 | 4.5 | 10.51 | 8.59 |
| 日期数字在 `heat-3` 上 | 4.5 | 5.83 | 5.01 |
| 日期数字在 `heat-4` 上 | 4.5 | 12.89 | 12.89 |
| 热度相邻档：卡片→1→2→3→4 | 1.2（下限） | 1.21 / 1.32 / 1.80 / 5.83 | 1.12 / 1.51 / 1.72 / 4.33 |
| 第一档描边在 `card` 上 | 2.0 | 2.07 | 3.3 |
| 选中描边 `goal-ink` 在 `card` 上 | 3.0 | 16.66 | 14.55 |
| 进度环填充在概览块上 | 3.0 | 12.89 | 14.88 |
| 概览块按钮文字 | 4.5 | 12.89 | 14.32 |
| 概览块按钮边界 | 3.0 | 12.89 | 16.54 |
| 逾期标签 `goal-page` 在 `goal-ink` 上 | 4.5 | 15.62 | 16.54 |
| 目标标签 `#18201A` 在 `goal-lime` 上 | 4.5 | 12.89 | 12.89 |
| 选中 chip 文字 | 4.5 | 16.66 | 12.89 |
| 完成标题 `text-done` 在 `card` 上 | 4.5 | 4.71 | 5.24 |
| 优先级标签白字（高 / 中 / 低），压线，单独断言 | 4.5 | 4.51 / 4.56 / 4.50 | 8.11 / 9.63 / 8.41 |
| `text-secondary` 在 `surface-chip` 上（编辑面板），压线，单独断言 | 4.5 | 4.52 | 5.70 |

深色第一档和卡片只差 1.12，靠描边区分。热度本身只是颜色。整月视图里每天的完成数，靠热度格的读屏标签、大内容查看器和「不以颜色区分」下格子里的数字兜底（见 EXPERIENCE.md）。

## Typography

- `{typography.overview-headline}`：「还有 4 件事」「完成了 5 件事」「4 件待整理」。
- `{typography.task-title}`：任务卡标题，从现在的 Semibold 改成 Bold，和便签正文一致。
- `{typography.badge}`：徽标和完成记录的时间。
- `{typography.day-number}`：日历格子里的日期。

## Layout & Spacing

页面左右边距从 16pt 改成 `{spacing.page-margin}`，卡片间距 `{spacing.card-gap}`，和目标、闪念对齐。`TaskCardBackground`、`taskCard` 的 `listRowInsets`、`OverviewCardRow` 的 insets、编辑面板放大动画的起点和 `DayContent` 里写死的 16/20 要一起改，否则编辑面板会从偏几 pt 的位置弹出。

日历的白色日历卡固定在顶栏下方，不随列表滚动。顶栏样式不变，原型里的白色胶囊只是示意。日历卡下面是横向分页的每一天，每页第一块是这一天的墨色概览块（替换现在的 `DayHeader`），跟着左右翻页、跟着列表上滚。

## Elevation & Depth

任务卡、完成记录行、概览块都是平的，去掉现在任务卡的绿色阴影。日历卡、输入条、编辑面板保留阴影。深色模式去掉所有阴影。

## Shapes

任务卡 `{rounded.task-card}`（原 18），日历卡 `{rounded.calendar-card}`，热度格 `{rounded.heat-cell}`（原 10），完成记录行 `{rounded.entry-row}`（原来是一张 12 圆角的白色分组卡，现在每条一张），编辑面板 `{rounded.edit-panel}`（原 26）。左右滑露出的按钮是系统 `.swipeActions`，形状不变。

## Components

- **概览块 · 任务中心**：左边小字「11月24日 · 周二」，大字和小字沿用现在 `OverviewCard` 的四种状态文案，右边是进度环。原型 ①。
- **概览块 · 收集箱**：小字「收集箱」，大字「N 件待整理」，没有进度环。原型 ②。
- **概览块 · 日历**：小字「11月24日 星期二 · 今天」，大字「完成了 N 件事」。
  - 日期写法沿用 `CalendarFormat.dayTitle`，和任务中心的「· 周二」不同，这是有意的。
  - 今天还有没做完的截止任务时，小字加一行「今天截止的还有 N 项没做完」，右边按钮「还有 N 项」带 `arrow.right` 图标，替代现在列表底部的「去任务 ›」。
  - 未来日期的大字是「已安排 N 项」，下面的已安排列表不再重复这个标题。
  - 日历文案放进 QingCore，在 `OverviewCard` 上加日历的工厂方法。
  - 原型 ④⑤。
- **任务卡**：见 frontmatter `task-card`。徽标顺序和内容不变，只换颜色。原型 ①。
- **输入条**：卡片圆角 22，去掉左边的绿色「+」圆，「添加」文字胶囊换成 36pt 发送圆钮。展开后日期 chip 一行、优先级 chip 一行，内联图形日历保留。原型 ②。
- **编辑面板**：去掉顶部的优先级色条。「完成」「开始专注」改成 `{colors.goal-action}` 胶囊，备注框和专注框用 `{colors.surface-chip}` 底，「逾期 · 原定」标签换成墨色。子任务的方形勾选框完成后填 `{colors.goal-action}`。原型 ③。
- **日历卡**：周标题一行，选中日所在列加粗；折叠时一行，展开时整月。展开后底部是现有的月统计一行和「少 ▢▢▢■ 多」图例，最下面是拖动条。原型 ④。
- **完成记录行**：每条一张白色圆角卡，依次是时间、圆点、标题，下面一行说明。未来日期的「已安排」行用 18pt 优先级描边圆圈，颜色用 `Color.priority(_:)`，不再用系统蓝橙红；这些行只读。原型 ④⑤。
- **完成记录面板**：原地改写 `EntrySheet`，去掉导航栏，自适应高度照 `IdeaActionSheet` 的写法。原型 ⑤。
  - 原文块写标题、完成时间，以及现在 `details(for:)` 的说明文字，四种条目都沿用。
  - 下面是一个整行主按钮「在任务中打开」或「在目标中打开」（带 `arrow.right` 图标），和一个整行危险按钮「标记为未完成」「撤销这次打卡」或「恢复目标为进行中」。
  - 来源目标已删除的条目只有原文块。
- **已放弃、垃圾桶**：沿用系统 `List`，只把背景换成 `{colors.goal-page}`。「清空」按钮用 `.tint(Color.destructiveText)`，禁用时照常变灰。没有原型。

## Do's and Don'ts

| Do | Don't |
|---|---|
| 主按钮、选中态用 `goal-action` | 继续用品牌绿，或用自适应的 `goal-ink` 做按钮底 |
| 任务卡保持白卡，优先级只在圆圈和标签上 | 按优先级给整张卡铺色 |
| 完成态只换标题颜色、加删除线 | 给整张卡降透明度 |
| 用分段控件和概览块标题区分任务中心和收集箱 | 用两种颜色的概览块区分页面 |
| 热度按亮度分档，第一档加细描边 | 让相邻两档，或最浅一档和「没有记录」，看不出区别 |
| 日历热度最高档反色（墨底柠檬字 / 柠檬底墨字） | 最高档在深色模式下用暗色底 |
| 原地改任务页已有组件 | 为了「同一个零件」把闪念组件抽成公共组件 |
