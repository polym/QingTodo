---
name: 轻待办 · 任务页
description: 任务 Tab 的视觉规范：品牌绿底色上的彩色浮卡，用优先级给任务上色，顶部概览卡给出当天进度。
status: final
updated: 2026-11-15
sources:
  - docs/spec.md
  - docs/spec-subtasks.md
  - docs/adr/0004-today-and-completed.md
  - QingCore/Sources/QingCore/ColorContrast.swift
colors:
  page-top: '#F2F8EE'
  page-bottom: '#EEF4EA'
  card: '#FFFFFF'
  card-done: '#F8FBF7'
  surface-chip: '#F0F3EC'
  surface-note: '#F6F8F3'
  badge-fill: '#EEF1EB'
  badge-text: '#666B63'
  badge-goal-fill: '#E3EDDC'
  brand: '#4F7243'
  brand-tint: '#D3E3C8'
  brand-check: '#6E9A5E'
  on-brand: '#FFFFFF'
  text-primary: '#1C1C1C'
  text-secondary: '#6B7068'
  text-done: '#70756E'
  overdue-text: '#7A5418'
  overdue-fill: '#F5E9D6'
  priority-high: '#CD4A43'
  priority-high-tint: '#FDECEB'
  priority-medium: '#AB651A'
  priority-medium-tint: '#FCF0E1'
  priority-low: '#3776D0'
  priority-low-tint: '#E7EFFC'
  priority-none: '#7C8577'
  on-priority: '#FFFFFF'
  hero-center-start: '#4F7243'
  hero-center-end: '#3A8271'
  hero-inbox-start: '#A46925'
  hero-inbox-end: '#937036'
  scrim: '#1E281C'
  page-dark: '#121411'
  card-dark: '#1E211C'
  card-done-dark: '#191C18'
  surface-chip-dark: '#2A2E27'
  surface-note-dark: '#252922'
  badge-fill-dark: '#2A2E27'
  badge-text-dark: '#A3A89F'
  badge-goal-fill-dark: '#2C3A27'
  brand-dark: '#9CC28C'
  brand-tint-dark: '#34442D'
  brand-check-dark: '#9CC28C'
  on-brand-dark: '#121411'
  text-primary-dark: '#F2F2F2'
  text-secondary-dark: '#A3A89F'
  text-done-dark: '#8E948A'
  overdue-text-dark: '#E8C48A'
  overdue-fill-dark: '#3A2E1C'
  priority-high-dark: '#FF8A80'
  priority-high-tint-dark: '#3A2422'
  priority-medium-dark: '#F0AE5E'
  priority-medium-tint-dark: '#3A2E1C'
  priority-low-dark: '#7EB0FF'
  priority-low-tint-dark: '#1F2B3D'
  priority-none-dark: '#8E9689'
  on-priority-dark: '#121411'
  hero-center-start-dark: '#2F4A28'
  hero-center-end-dark: '#2A5E52'
  hero-inbox-start-dark: '#6B4517'
  hero-inbox-end-dark: '#6A5225'
  scrim-dark: '#000000'
typography:
  hero-number:
    note: 'iOS Title 2 · Bold'
  card-title:
    note: 'iOS Body · Semibold'
  section-label:
    note: 'iOS Footnote · Bold'
  meta:
    note: 'iOS Caption 1 · Medium'
  panel-title:
    note: 'iOS Title 3 · Bold'
  chip:
    note: 'iOS Subheadline · Regular'
rounded:
  badge: 6px
  card: 18px
  hero: 22px
  panel: 26px
  full: 9999px
spacing:
  '1': 4px
  '2': 8px
  '3': 12px
  '4': 16px
  '5': 20px
  '6': 24px
  margin-page: 16px
  gap-card: 8px
  gap-section: 16px
  hit-min: 44px
components:
  task-card:
    radius: '{rounded.card}'
    padding: '{spacing.4}'
    shadow: '0 6 18 rgba(40,70,30,0.12)'
  task-card-high:
    background: 'linear-gradient(120deg, {colors.priority-high-tint}, {colors.card} 85%)'
    accent: '{colors.priority-high}'
  task-card-medium:
    background: 'linear-gradient(120deg, {colors.priority-medium-tint}, {colors.card} 85%)'
    accent: '{colors.priority-medium}'
  task-card-low:
    background: 'linear-gradient(120deg, {colors.priority-low-tint}, {colors.card} 85%)'
    accent: '{colors.priority-low}'
  task-card-none:
    background: '{colors.card}'
    accent: '{colors.priority-none}'
  task-card-done:
    background: '{colors.card-done}'
    title-color: '{colors.text-done}'
    shadow: none
  checkbox:
    size: 26px
    stroke: 2.5px
    hit-area: '{spacing.hit-min}'
    checked-fill: '{colors.brand-check}'
  subtask-checkbox:
    size: 17px
    radius: 5px
    hit-area: '{spacing.hit-min}'
  priority-tag:
    background: 'task-card-*.accent'
    text: '{colors.on-priority}'
    radius: '{rounded.badge}'
  badge:
    background: '{colors.badge-fill}'
    text: '{colors.badge-text}'
    radius: '{rounded.badge}'
  badge-goal:
    background: '{colors.badge-goal-fill}'
    text: '{colors.brand}'
  badge-overdue:
    background: '{colors.overdue-fill}'
    text: '{colors.overdue-text}'
  hero-card:
    radius: '{rounded.hero}'
    padding: '{spacing.4}'
    ring-size: 58px
    ring-track: 'rgba(255,255,255,0.45)'
    ring-center: 'hero-*-end'
  edit-panel:
    background: '{colors.card}'
    radius: '{rounded.panel}'
    shadow: '0 24 60 rgba(0,0,0,0.25)'
    backdrop: 'blur 8 + {colors.scrim} at 25%'
    backdrop-reduced-transparency: '{colors.scrim} at 60%, no blur'
  note-field:
    background: '{colors.surface-note}'
    radius: 10px
  composer-bar:
    background: '{colors.card}'
    radius: '{rounded.hero}'
    shadow: '0 6 20 rgba(40,70,30,0.18)'
  date-chip:
    background: '{colors.surface-chip}'
    text: '{colors.text-primary}'
    selected-background: '{colors.brand}'
    selected-text: '{colors.on-brand}'
    radius: '{rounded.full}'
    min-height: '{spacing.hit-min}'
  priority-chip:
    background: '{colors.surface-chip}'
    text: '{colors.text-primary}'
    dot: 'task-card-*.accent'
    selected-background: '{colors.card}'
    selected-border: '2px task-card-*.accent'
    selected-icon: 'checkmark'
    radius: '{rounded.full}'
    min-height: '{spacing.hit-min}'
  toast:
    note: 'Existing ToastView: black 85% capsule, white text'
---

## Brand & Style

轻待办原本的基调是“清新、低饱和、柔和”（spec 8.1）。这次改版保留淡绿底色和品牌绿，但把任务本身做得更醒目：每个任务是一张有阴影、有底色的浮卡，颜色告诉用户这件事有多重要。页面顶部的概览卡用一块饱和的渐变色，回答“今天还剩多少”。

整体仍然是一个安静的工具。颜色只承担两种含义：优先级，以及当前在任务中心还是收集箱。除此之外不加装饰色。

视觉参考：[mockups/task-page.html](mockups/task-page.html)，四台手机依次是：① 任务中心，② 编辑面板，③ 底部输入条展开，④ 收集箱加 ··· 菜单。原型里“今天已完成”画成展开状态，只是为了展示样式；实际默认折叠（见 EXPERIENCE.md）。本文件与原型冲突时以本文件为准。

## Colors

每个颜色都有浅色和深色两个值，深色值是同名 token 加 `-dark` 后缀。所有颜色都写进 `ColorTokens.Light` / `ColorTokens.Dark`，下表里的组合都由 `ColorContrastTests` 验证。组件只引用 token，不写字面色。

- **页面底色 `{colors.page-top}` → `{colors.page-bottom}`**：沿用现有纵向渐变。深色下是纯色 `{colors.page-dark}`。
- **品牌绿 `{colors.brand}`**：选中的日期 chip、输入条里的“+”和“添加”按钮、分段切换的选中色。已勾选复选框用 `{colors.brand-check}`。
- **优先级色**：高 `{colors.priority-high}`、中 `{colors.priority-medium}`、低 `{colors.priority-low}`、无 `{colors.priority-none}`。用在复选框描边、优先级标签底色、优先级 chip 的色点和选中描边、编辑面板顶部色条。每种有一个 tint，作为卡片渐变的起点。无优先级的卡片是纯白（深色下是 `{colors.card-dark}`）。
- **优先级标签上的文字**：浅色用 `{colors.on-priority}`（白），深色用 `{colors.on-priority-dark}`（深底色字）。
- **概览卡渐变**：任务中心 `{colors.hero-center-start}` → `{colors.hero-center-end}`，收集箱 `{colors.hero-inbox-start}` → `{colors.hero-inbox-end}`。卡上文字一律白色、不透明。完成环的环心用渐变终点色。只有概览卡用饱和渐变。
- **逾期**：暖色徽章 `{colors.overdue-text}` 配 `{colors.overdue-fill}`，不用红色，避免和高优先级混淆。
- **已完成**：卡片底色是不透明的 `{colors.card-done}`，标题用 `{colors.text-done}` 加删除线，去掉优先级标签。
- **辅助表面**：chip 底 `{colors.surface-chip}`，备注底 `{colors.surface-note}`，徽章底 `{colors.badge-fill}` 配字 `{colors.badge-text}`，目标徽章底 `{colors.badge-goal-fill}` 配品牌绿字。
- **占位文字和次要说明**：`{colors.text-secondary}`。
- **遮罩**：`{colors.scrim}`，透明度见 Elevation & Depth。

**对比度目标与实测值（WCAG 2.x）：**

| 组合 | 目标 | 浅色 | 深色 |
|---|---|---|---|
| 优先级标签文字（高 / 中 / 低） | 4.5 | 4.51 / 4.56 / 4.50 | 8.11 / 9.63 / 8.41 |
| 优先级描边，在卡片底色上（高 / 中 / 低 / 无） | 3.0 | 4.51 / 4.56 / 4.50 / 3.83 | 7.13 / 8.47 / 7.40 / 5.33 |
| 优先级描边，在自身 tint 上（高 / 中 / 低） | 3.0 | 3.95 / 4.06 / 3.89 | 6.32 / 6.88 / 6.49 |
| 白字在任务中心概览卡（起点 / 终点） | 4.5 | 5.50 / 4.55 | 9.85 / 7.44 |
| 白字在收集箱概览卡（起点 / 终点） | 4.5 | 4.54 / 4.55 | 8.44 / 7.38 |
| 已完成标题，在已完成卡片上 | 4.5 | 4.52 | 5.53 |
| 徽章文字，在徽章底上 | 4.5 | 4.79 | 5.70 |
| 目标徽章文字，在目标徽章底上 | 4.5 | 4.56 | 6.03 |
| chip 文字，在 chip 底上 | 4.5 | 15.21 | 12.35 |
| 选中日期 chip 文字，在品牌绿上 | 4.5 | 5.50 | 9.27 |
| 次要文字，在白底和备注底上 | 4.5 | 5.07 / 4.74 | 6.10（备注底） |

完成环的白色进度弧画在 45% 白色轨道上；进度另有文字（如“2/6”），弧本身不单独承担信息。

**增强对比度：** 系统开启“增强对比度”时，任务卡、编辑面板、输入条加 1pt 描边（浅色 `{colors.text-secondary}`，深色 `{colors.text-secondary-dark}`），不再只靠阴影和页面底色区分。

## Typography

全部使用系统字体（PingFang SC / SF Pro），支持动态字体。

- `{typography.hero-number}`：概览卡里的“还有 4 件事”。
- `{typography.card-title}`：任务标题。已完成的任务改为 Regular 字重。
- `{typography.section-label}`：分组标题“今天 · 4”，颜色 `{colors.text-primary}`。
- `{typography.meta}`：徽章和优先级标签。
- `{typography.chip}`：日期 chip 和优先级 chip。
- `{typography.panel-title}`：编辑面板里的任务标题。

## Layout & Spacing

沿用 4pt 栅格。页面左右边距 `{spacing.margin-page}`，卡片之间 `{spacing.gap-card}`，分组标题上方 `{spacing.gap-section}`。底部输入条悬浮在标签栏上方，列表底部留出输入条高度加 `{spacing.4}` 的空白，让最后一张卡片能滚到输入条上方。

chip 之间横向间距 `{spacing.2}`。chip 的视觉胶囊约 30pt 高，但每个 chip 的点击区域和行高都是 `{spacing.hit-min}`，多行 chip 之间不重叠。

## Elevation & Depth

一共三层：

1. 页面底色。
2. 任务卡、概览卡、输入条：带柔和的绿色调阴影。深色下去掉阴影，靠卡片底色和页面底色的明度差区分。
3. 编辑面板：最重的阴影，背后是模糊加 25% 遮罩，遮罩覆盖整个屏幕，包括导航栏和标签栏。面板打开时，原卡片的不透明度降到 15%，表示它“浮起来了”。

开启“降低透明度”时，遮罩改成 60% 不透明、不做模糊。已完成卡片本来就是不透明底色，不受影响。

已完成的卡片没有阴影，贴在底色上。

## Shapes

徽章和优先级标签 `{rounded.badge}`，任务卡 `{rounded.card}`，概览卡和输入条 `{rounded.hero}`，编辑面板 `{rounded.panel}`。chip、复选框都是全圆角，子任务复选框是 5pt 圆角方形。

## Components

- **任务卡**：左边是 26pt 圆形复选框，描边是优先级色。中间是标题，标题下面是徽章行。右边依次是优先级标签（无优先级时不显示）和子任务展开箭头（有子任务时才显示）。背景按优先级用 `task-card-high` / `-medium` / `-low` / `-none`。原型 ①。
- **徽章**：都在标题下的一行里，顺序固定。

  | 徽章 | 图标（SF Symbol） | 文字 | token |
  |---|---|---|---|
  | 逾期 | 无 | “逾期” | `badge-overdue` |
  | 子任务进度 | `checklist` | “1/3” | `badge`；全部完成时文字用品牌绿 |
  | 有备注 | `note.text` | 无 | `badge` |
  | 来自目标 | `scope` | “目标” | `badge-goal` |

- **任务卡展开子任务**：父任务和每个子任务各占一行，拼成一张分段卡片。父任务行只有上方圆角，子任务行和“添加子任务”行用白色（深色下是 card-dark）无圆角背景，最后一行只有下方圆角。渐变只画在父任务行。展开时整组只保留一个外阴影。子任务复选框用 `subtask-checkbox`。
- **分组标题**：“今天 · 4”“明天 · 2”，`{typography.section-label}`，没有底色。
- **“今天已完成”分组头**：沿用现有样式，文字“今天已完成 2”加右侧箭头，折叠时箭头向右，展开时向下，颜色 `{colors.text-secondary}`。
- **概览卡**：左边是日期、主数字、一行补充说明，右边是 58pt 的完成环，环心写进度文字。收集箱的概览卡不画环。辅助功能字号下改成上下排列，环在文字下面，环内不显示文字。
- **编辑面板**：从上到下依次是：6pt 优先级色条；标题行（复选框、标题、··· 按钮、“完成”文字按钮）；逾期徽章；备注（`note-field`，最多显示 10 行，超出在面板内滚动）；截止日期 chip；“选日期”展开后的系统图形日历（`DatePicker(.graphical)`，选中色品牌绿）；优先级 chip；子任务列表（行样式同上面的展开子任务）。原型 ②。
- **日期 chip**：未选中是 `surface-chip` 底，选中是品牌绿底白字。“选日期”用 SF Symbol `calendar` 加文字。
- **优先级 chip**：未选中是 `surface-chip` 底加优先级色点。选中时底色变白，加 2pt 优先级色描边，文字前加 `checkmark` 图标，不只靠描边表示选中。
- **底部输入条**：收起时是一行占位文字加绿色“+”。展开后是输入框加“添加”按钮（高度 `{spacing.hit-min}`），下面一行 chip：今天、明天、下周一、选日期，然后是四个优先级 chip。chip 行单行，放不下时横向滚动。原型 ③。
- **分段切换**：在导航栏中间，用系统分段控件的默认外观，只把选中色设成品牌绿。段标题“任务中心 4”“收集箱 3”整段同一颜色。原型 ④。
- **··· 菜单**：在导航栏右侧，系统 toolbar 按钮和系统下拉菜单。原型 ④。
- **撤销 Toast 和离开提示**：都用现有 `ToastView` 样式（85% 黑色胶囊、白字），显示在底部输入条正上方，间距 `{spacing.2}`。两者同时出现时，新的替换旧的。

## Do's and Don'ts

| Do | Don't |
|---|---|
| 颜色只用来表示优先级和当前所在视图 | 给分组（今天/明天）再加一套颜色 |
| 组件只引用颜色 token | 在组件里写字面色值 |
| 逾期用暖色徽章 | 逾期用红色，和高优先级撞色 |
| 已完成的卡片去掉阴影和优先级色 | 已完成的卡片仍然保持彩色 |
| 饱和渐变只用在概览卡 | 在任务卡上用饱和底色 |
| 概览卡上的白字保持不透明 | 用透明度把白字调淡 |
| 徽章用 SF Symbol | 照搬原型里的 ☑ ✎ ◎ 📅 字符 |
| 复选框、chip 热区保持 44pt | 为了好看缩小热区 |
