# 无障碍评审：闪念 Tab（DESIGN.md / EXPERIENCE.md / mockups/ideas.html）

评审范围：两列便签墙、墨色概览块、底部输入条和进入 Tab 自动聚焦、操作面板、整理模式、撤销 Toast、锁屏控件；VoiceOver、切换控制、动态字体、对比度、仅靠颜色、减弱动态效果、降低透明度、增强对比度、热区、硬件键盘、撤销和数据丢失。对比度按 WCAG 2.x 公式自行计算（与 `QingCore/Sources/QingCore/ColorContrast.swift` 同一公式），半透明色先与实际底色混合再算。token 实际值取自 `ColorTokens.Light` / `ColorTokens.Dark` 和 `App/Sources/Theme.swift`。

## 总体结论

**暂不通过，改完一处阻断和五处高优先级问题后可以进入实现。** 结构方向是对的：便签是单个按钮元素、状态写进 value、操作同时做成自定义操作、整理模式是模态并支持 escape、颜色不承载信息，这些都已经写进 Accessibility Floor。

阻断问题在深色模式：DESIGN.md 用 `{colors.goal-ink}` 写死了「墨底白字」和「柠檬绿底墨字」，而 `goal-ink` 在深色下是 `#F2F2F2`。照写实现，操作面板和整理模式的主按钮「转入收集箱」是 1.12:1，概览块的「开始整理」和深色发送按钮的箭头是 1.15:1，等于看不见。代码里已经有现成的 `goalAction` / `onGoalAction`，规范没有引用。

高优先级问题集中在三处。第一，进入 Tab 自动弹键盘：键盘盖住标签栏，收起键盘只能靠滚动或点空白处，VoiceOver 和切换控制用户走不完 Flow 2 第 6 步。第二，整理模式的撤销只有一层，最后一张和关闭时的撤销去向没有定义，而删除的闪念只能从 Toast 找回。第三，Toast 抢焦点和「焦点移到新卡片」冲突。另外，操作面板「高度贴合内容」和整理模式的固定三段布局在最大辅助功能字号下放不下。

继承 token 检查：`card`、`surface-chip`、`scrim`、全部 `goal-*` 都在任务页和目标进度 DESIGN.md 里有定义，也都在 `ColorTokens` 里，没有缺失。问题出在引用方式上，见 B1。

### 实测对比度汇总

| 组合 | 浅色 | 深色 | 要求 | 结果 |
|---|---|---|---|---|
| 便签正文 `goal-ink` / 6 种便签色 | 11.75 – 14.70 | 11.02 – 12.47 | 4.5 | 通过 |
| 便签时间、面板原文下小字、整理卡时间 `goal-ink-secondary` / 便签色 | 5.69 – 7.12 | 7.32 – 8.29 | 4.5 | 通过 |
| 原型「已留存」便签 85% 不透明：正文 | 7.87 – 9.48 | 8.70 – 9.59 | 4.5 | 通过 |
| 原型「已留存」便签 85% 不透明：时间 | **4.05 – 4.87** | 5.89 – 6.50 | 4.5 | 浅色部分颜色不通过（规范未定义此效果，见 L3） |
| 整理模式下一张卡 70% 不透明：正文 | 4.89 – 5.70 | 6.46 – 7.05 | 4.5 | 通过（过渡中可见） |
| 整理模式下一张卡 70% 不透明：时间 | **2.94 – 3.43** | 4.54 – 4.95 | 4.5 | 浅色不通过；应作装饰并对辅助功能隐藏（M2） |
| 下一张卡 70% / 页面底色（边缘） | 1.04 – 1.22 | — | 无硬性要求 | 只是装饰 |
| 便签 / 页面底色（边界） | 1.06 – 1.33 | 1.33 – 1.50 | 无硬性要求 | 边界不承载信息；增强对比度加描边 |
| 增强对比度描边 `goal-ink-secondary` / 页面底色 | 7.57 | 10.99 | 图形 3.0 | 通过 |
| 概览块文字 `goal-page` / `goal-ink` | 15.62 | 16.54 | 4.5 | 通过 |
| 概览块小字「今天记了」70% 不透明（原型；代码 WeekBlock 用 75%） | 8.22（75%：9.26） | 6.52 | 4.5 | 通过 |
| 「开始整理」文字 `#18201A` / `goal-lime` | 12.89 | 12.89 | 4.5 | 通过 |
| 「开始整理」按规范写的 `goal-ink` 字 / `goal-lime` | 12.89 | **1.15** | 4.5 | **深色不通过（B1）** |
| 「开始整理」按钮 `goal-lime` / 概览块底 `goal-ink`（按钮边界） | 12.89 | **1.15** | 图形 3.0 | **深色不通过（B1）** |
| 白字 / `goal-ink`（面板主按钮、整理主按钮、浅色发送箭头） | 16.66 | **1.12** | 4.5 | **深色不通过（B1）** |
| 面板主按钮说明小字 `#C4C9C0` / `#18201A`（原型） | 9.89 | 若用 `goal-ink-secondary` / `goal-ink`：**1.51** | 4.5 | 深色不通过（B1） |
| 深色发送按钮箭头 `#18201A` / `goal-lime` | — | 12.89 | 图形 3.0 | 通过 |
| 深色发送按钮箭头按规范写的 `goal-ink` / `goal-lime` | — | **1.15** | 图形 3.0 | **不通过（B1）** |
| 发送按钮 / 输入条底 `card` | 16.66 | 12.60（柠檬绿） | 图形 3.0 | 通过 |
| 发送按钮 25% 不透明：箭头 / 按钮 | 1.70 | 2.04 | 禁用态豁免 | 豁免，但不能只靠透明度表达（L2） |
| 发送按钮 25% 不透明：按钮 / 输入条 | 1.70 | 2.03 | 禁用态豁免 | 同上 |
| 输入条 `card` / 页面底色 | 1.07 | 1.14 | 无硬性要求 | 增强对比度要加描边（M7） |
| 系统占位文字 `placeholderText` / `card` | **1.74** | **2.49** | 4.5 | 不通过，规范未指定占位色（L1） |
| 面板次要按钮文字 `goal-ink` / `surface-chip` | 14.87 | 12.35 | 4.5 | 通过 |
| 面板按钮说明 `text-secondary` / `surface-chip` | 4.52 | 5.70 | 4.5 | 通过（浅色余量 0.02） |
| 面板按钮说明 `text-secondary` / 原型 `#E6E9E2` | **4.13** | — | 4.5 | 原型不通过，以规范的 `surface-chip` 为准 |
| 「删除」系统红 `#FF3B30` / `surface-chip` | **3.16** | 4.06（`#FF453A` / `#2A2E27`） | 4.5 | **两种模式都不通过（M3）** |
| 「删除」原型 `#CD4A43` / `surface-chip` | **4.02** | — | 4.5 | 不通过 |
| 「删除」增强对比度系统红 `#D70015` / `surface-chip` | 4.80 | — | 4.5 | 通过 |
| 整理按钮文字 `goal-ink` / `card` | 16.66 | 14.55 | 4.5 | 通过 |
| 整理顶栏「2 / 5」`text-secondary` / `goal-page` | 4.75 | 7.64 | 4.5 | 通过 |
| 整理进度条填充 `goal-ink` / 轨道 `surface-chip` | 14.87 | 12.35 | 图形 3.0 | 通过（轨道 / 页面 1.05，进度另有「2 / 5」文字） |
| 「✓ 已转任务」标签文字 `goal-page` / `goal-ink` | 15.62 | 16.54 | 4.5 | 通过（深色是浅底深字，可接受） |
| 撤销 Toast 白字 / 85% 黑（叠在页面底色上） | 15.33 | 20.62 | 4.5 | 通过 |
| Toast 边界 / 深色页面底色 | — | 1.11 | 无硬性要求 | 靠文字内容识别 |
| 面板背后 32% 墨色遮罩：浅色 `#18201A`；深色按 token 是 `#F2F2F2` | 白面板 / 遮罩后页面 2.12 | 深色遮罩变成**提亮** | — | 深色用错 token（M4） |

---

## 阻断

### B1 深色模式下主按钮、「开始整理」和发送箭头不可读
- **位置**：DESIGN.md · front matter `components.overview-block`（`button-text: '{colors.goal-ink}'`）、`components.composer.send`（深色「`{colors.goal-ink}` glyph」）、`components.action-sheet.main-button`（「`{colors.goal-ink}` with white text」）、`components.triage-buttons.main`（同上）；Colors 一节「墨色 `{colors.goal-ink}`：……操作面板和整理模式的主按钮」。原型 ② 深色列表的概览块；原型没有画深色的操作面板和整理模式，所以问题没被看到。
- **问题**：`goal-ink` 是自适应 token，`Theme.swift` 里 `goalInk = Color(light: 0x18201A, dark: 0xF2F2F2)`。照规范实现：
  - 操作面板和整理模式的「转入收集箱」在深色下是 `#F2F2F2` 底白字，**1.12:1**。这是两个界面里最重要的按钮，Flow 2 每一步都要按它。主按钮说明小字如果用 `goal-ink-secondary`，是 **1.51:1**。
  - 概览块在深色下变成 `#F2F2F2` 浅色块，「开始整理」柠檬绿按钮和它只差 **1.15:1**，按钮轮廓消失；按钮文字写的是 `goal-ink`，同样 **1.15:1**。
  - 深色发送按钮写成「柠檬绿底、`goal-ink` 箭头」，**1.15:1**。
  目标进度 DESIGN.md 的对比度表里「墨色字在柠檬绿 12.89（深色）」默认墨色是固定的 `#18201A`，代码也是这样做的（`WeekBlock` 的标签和 `onGoalAction` 都写死 `ColorTokens.Light.goalInk`）。闪念 DESIGN.md 只写 token 名，实现者照 token 取值就会出错。
- **修复**：
  1. 新增两个语义 token 并在 DESIGN.md front matter 里用它们，不再直接写 `goal-ink` 加白字：`goal-action`（浅色 `#18201A`，深色 `#C8F169`）和 `on-goal-action`（浅色 `#FFFFFF`，深色 `#18201A`）。代码里已经有同名的 `Color.goalAction` / `Color.onGoalAction`，直接复用。面板主按钮、整理主按钮、发送按钮都改成 `goal-action` 底、`on-goal-action` 字，深色实测 12.89。
  2. 主按钮说明小字：浅色 `#C4C9C0`（9.89），深色用 `#18201A` 的 70%（叠在柠檬绿上，先算再定，目标 ≥ 4.5），写成 token。
  3. 概览块在深色下保持深色：底色用固定 `#18201A`（或 `card-dark` `#1E211C`）、文字 `#F2F2F2`，这样柠檬绿按钮和块的对比是 12.89 / 12.60；或者深色下按钮改成 `goal-page-dark` 底配柠檬绿字。二选一后写进 front matter，并同步修改原型 ② 的概览块。
  4. 在 DESIGN.md Colors 一节补一张闪念自己的对比度表（上面汇总表里 B1 涉及的行），并在 `ColorContrastTests` 加断言：`onGoalAction` / `goalAction` 两种模式 ≥ 4.5，柠檬绿按钮 / 概览块底两种模式 ≥ 3.0。
  5. 原型补画深色的操作面板和整理模式，评审时能直接看到。

---

## 高

### H1 进入 Tab 自动弹键盘：盖住标签栏，辅助技术用户收不起键盘
- **位置**：EXPERIENCE.md · Component Patterns「输入条」（「进入闪念 Tab 时自动获得焦点」「滚动便签墙时键盘交互式收起，轻点空白处也收起」）、Interaction Primitives「硬件键盘」、Key Flows Flow 2 第 6 步；DESIGN.md · Components「输入条」（「键盘弹出时贴在键盘上方，标签栏被盖住」）；原型 ③。
- **问题**：
  - 收起键盘只有三种方式：交互式滚动、点空白处、硬件键盘 Esc。VoiceOver 下三指滚动不会触发交互式收起；VoiceOver、切换控制、语音控制都没有「空白处」这个目标。规范里没有任何可见的收起按钮。
  - 键盘盖住标签栏，VoiceOver 和切换控制用户要离开闪念 Tab 时找不到标签栏（键盘窗口遮住的元素能否被扫描到，要实机确认，不能当作可用）。Flow 2 第 6 步「切到任务 Tab」正好卡在这里：整理模式「完成」回到列表时，如果按「进入 Tab」处理又弹一次键盘，就走不下去。
  - 每次进入 Tab 都弹键盘。在 iPhone 14 上键盘约 336pt，最大辅助功能字号下输入条和概览块各占两三行，剩下的空间可能一张便签都放不下。用户切进来是想整理时，每次都要先收键盘。
  - VoiceOver 开启时，键盘弹出不等于 VoiceOver 焦点到了输入框。规范没说焦点落在哪。
- **修复**：
  1. 键盘上方加系统工具栏的「完成」按钮（`ToolbarItemGroup(placement: .keyboard)`，`accessibilityLabel("收起键盘")`）。这是 VoiceOver、切换控制和语音控制都能用的收起方式，写进 Component Patterns 和 Accessibility Floor。
  2. 写清楚「进入 Tab」的范围：只有从标签栏切过来、锁屏控件、Siri 和快捷指令算；关闭操作面板、退出整理模式、从后台回到前台不算，不重新弹键盘。
  3. `UIAccessibility.isVoiceOverRunning` 或 `isSwitchControlRunning` 时不自动弹键盘，改为用 `AccessibilityFocusState` 把 VoiceOver 焦点放到输入框（读「记下一闪而过的念头，文本框，轻点两下编辑」），由用户决定是否开始打字。锁屏控件和 Siri 入口仍然弹键盘，因为用户的意图是明确的。
  4. 在 Responsive & Platform 里加一条实机验收：iPhone 14、最大辅助功能字号、键盘弹出时，至少能看到概览块和一张便签；看不到的话，辅助功能字号下进入 Tab 也不自动弹键盘。

### H2 整理模式撤销只有一层，最后一张和退出时的撤销没有去处
- **位置**：EXPERIENCE.md · Component Patterns「整理模式」（「每次处理后，按钮上方出现撤销 Toast」「轻点 ✕ 随时退出」「队列处理完显示结束页」）、State Patterns 最后一行；DESIGN.md · Components「撤销 Toast」（「整理模式里在按钮上方」）；`docs/spec-ideas.md` · Implementation Decisions「删除……只能通过撤销 Toast 找回，不进垃圾桶界面」。
- **问题**：
  - 软删除的闪念只有 Toast 一条找回路径。整理模式按钮固定在同一位置，连续处理时，用户很容易在发现删错前已经点了下一张，Toast 被替换，上一条就找不回来了。
  - 最后一张处理完立刻进结束页，结束页没有按钮区，规范没说 Toast 显示在哪。删错最后一条可能没有任何撤销入口。
  - Toast 还在时点 ✕ 或「完成」，Toast 跟着 `fullScreenCover` 一起消失。
  - VoiceOver 用户在整理模式里操作慢，8 秒 Toast 加上焦点冲突（H3），更容易错过。
  - 卡片飞出约 350ms，期间如果按钮还能点，一次双击会处理两张，只能撤销后一张（见 M8）。
- **修复**：
  1. 整理模式维护本轮的操作栈（只在内存里，退出即清），Toast 的「撤销」每次撤销最近一步，可以连续撤销到第一张。QingCore 的整理队列一起提供并单测。
  2. 结束页加一个文字按钮「撤销上一步」（44pt），点了回到最后一张卡片。
  3. 有未过期的撤销时点 ✕ 或「完成」，把最后一步的撤销 Toast 带到列表页的输入条上方继续显示，剩余时间不重置。
  4. 删除改成「整理模式里的删除在退出整理模式时才提交 `deletedAt`」也可以，但实现更重；优先用 1 到 3。

### H3 整理模式里 Toast 抢焦点，和「焦点移到新卡片」冲突
- **位置**：EXPERIENCE.md · Accessibility Floor（「每张新卡片出现时，焦点移到卡片正文」「撤销 Toast 可以被聚焦」）、Component Patterns「整理模式」；现有实现 `App/Sources/Tasks/TaskComponents.swift` 的 `ToastView`（VoiceOver 开启时 500ms 后把焦点移到「撤销」）。
- **问题**：每处理一张，新卡片要拿焦点，`ToastView` 在 500ms 后又把焦点抢到「撤销」。结果要么用户听不到新卡片，要么听不到撤销。撤销后焦点去哪也没写：留在已经消失的 Toast 上，VoiceOver 会跳回屏幕顶部的 ✕。
- **修复**：
  1. 整理模式里的 Toast 不抢焦点（给 `ToastView` 加参数，整理模式传 `movesFocus: false`）。改为焦点移到新卡片，同时发一条播报「已删除。下一条：……」，卡片上加自定义操作「撤销上一步」，和 Toast 按钮效果相同。
  2. 撤销后焦点回到被撤销的那张卡片，value 更新为它的「第 N 条，共 M 条」。
  3. 结束页出现时焦点移到「都整理好了」（设为 `.isHeader`），读出统计。点「完成」回到列表后焦点放在概览块上。
  4. 写进 Accessibility Floor，并在 Flow 2 的 VoiceOver 验收里覆盖「删除 → 撤销 → 留着」这一步。

### H4 操作面板在大字号下放不下
- **位置**：EXPERIENCE.md · Component Patterns「操作面板」（「系统 sheet，高度贴合内容」）；DESIGN.md · Components「操作面板」（「两列按钮：整行主按钮，再一行留着和删除，每个按钮带一行说明」）；原型 ⑤。
- **问题**：面板里是完整原文（不截断）、一行时间说明、三个带说明的按钮。最大辅助功能字号下，一条长念头加三个按钮会超过屏幕高度；「高度贴合内容」的 detent 被系统限制在屏幕内，下半部分的按钮被裁掉，又没有说可以滚动。「留着」和「删除」并排时每格只有一半宽，说明文字会被挤成很多行。编辑原文时键盘再盖住按钮。
- **修复**：
  1. 面板内容放进 `ScrollView`；detent 用计算出的内容高度，超过屏幕时退回 `.large`。
  2. 辅助功能字号下按钮改为单列，顺序：转入收集箱、留着（或改回待整理）、删除。
  3. 编辑原文时，按钮区随键盘上移或可以滚动到。
  4. Accessibility Floor 的验收加一条：最大辅助功能字号下打开一条 3 行以上的便签，三个操作都能点到。

### H5 整理模式在大字号下卡片正文放不下
- **位置**：DESIGN.md · Layout & Spacing「整理模式全屏」（「中间卡片占满剩余高度」）、front matter `typography.triage-text`（Title 2 · Black）、`spacing.triage-button-height`（58px）；EXPERIENCE.md · Accessibility Floor「整理模式的三个按钮改为上下排列」。
- **问题**：Title 2 在最大辅助功能字号下约 58pt 一行。三个按钮上下排列后（按 58pt 固定高度还会截断按钮文字），加上顶栏和进度条，iPhone 14 上留给卡片的高度大约只有 300pt，一条四五十字的念头放不下，规范没说溢出怎么办。按钮高度写死 58pt，大字号下文字会被裁掉。验收只要求用最大字号走 Flow 1，没有覆盖整理模式。
- **修复**：
  1. 卡片内容放进 `ScrollView`，超出时可以滚动，VoiceOver 读正文不受影响。
  2. 按钮高度改为最小 58pt（`minHeight`），随文字增高。
  3. 辅助功能字号下卡片时间移到正文上方，避免被推到看不见的位置；下一张卡片的露出效果去掉。
  4. 验收改成：最大辅助功能字号下 Flow 1 和 Flow 2 都走一遍，VoiceOver 下 Flow 1 和 Flow 2 也都走一遍。

---

## 中

### M1 两列瀑布流的 VoiceOver 顺序写得不够具体
- **位置**：EXPERIENCE.md · Accessibility Floor（「两列布局要给便签设 `accessibilitySortPriority`」）；`docs/spec-ideas.md` · IdeasTab「两列便签墙」。
- **问题**：`accessibilitySortPriority` 只在同一个辅助功能容器里生效。两列各是一个 `VStack` 的话，不给外层设容器，VoiceOver 仍然先读完左列再读右列。如果列用 `LazyVStack`，屏幕外的便签还没创建，排序会断。新便签插到最前面后，所有优先级都要重算。
- **修复**：写明做法：外层 `HStack` 设 `.accessibilityElement(children: .contain)`；每张便签的优先级是「总数 − 按创建时间倒序的序号」；两列用普通 `VStack`（闪念数量不大），或改为由 QingCore 的列分配结果生成一个单一的按时间排序的列表供辅助功能使用。UI 测试断言前三个元素按时间倒序。

### M2 下一张卡片要对辅助功能隐藏，并处理降低透明度
- **位置**：DESIGN.md · front matter `triage-card.next-card`（「scale 0.94, offset 14pt, 70% opacity」）、Components「整理模式」。
- **问题**：后面那张卡是装饰，但规范没说对 VoiceOver 隐藏。不隐藏的话，VoiceOver 会在当前卡片后面接着读下一条的全文，用户分不清现在处理的是哪条。卡片切换时下一张的时间文字在浅色下是 2.94 – 3.43。降低透明度开启时，70% 不透明的叠卡没有说明。
- **修复**：下一张卡片 `.accessibilityHidden(true)`。降低透明度开启时，下一张改成不透明的便签色，只露出底边，不显示文字。

### M3 「删除」用系统红，浅色只有 3.16
- **位置**：DESIGN.md · Colors「删除文字用系统的 destructive 红」、front matter `action-sheet.delete-text`；原型 `.acts .del`（`#CD4A43`）。
- **问题**：「删除」是 14.5pt 的按钮文字，按正文要求 4.5。系统红 `#FF3B30` 在 `surface-chip` 上 3.16，深色 `#FF453A` 在 `#2A2E27` 上 4.06，都不通过。原型的 `#CD4A43` 是 4.02，也不通过。
- **修复**：「删除」按钮保留 `role: .destructive`（给 VoiceOver 的语义），文字色用新 token `destructive-text`：浅色 `#D70015`（4.80，这也是系统红的高对比度值），深色先算后定（在 `#2A2E27` 上 ≥ 4.5，`#FF8A80` 是现有 `priority-high-dark`，可以复用并实测）。加进 `ColorContrastTests`。

### M4 深色模式的遮罩用 `goal-ink` 会提亮背景
- **位置**：DESIGN.md · Elevation & Depth（「操作面板背后是 32% 墨色遮罩」）。
- **问题**：深色下 `goal-ink` 是 `#F2F2F2`，32% 遮罩会把页面变灰白，和 sheet 的深色底混在一起。另外操作面板是系统 sheet，自带调暗，再叠一层会重复。降低透明度下怎么处理也没写。
- **修复**：操作面板用系统 sheet 自带的调暗，删掉这句；如果确实要自定义，浅色用 `scrim`，深色用 `scrim-dark`（`#000000`），降低透明度下按任务页规则改 60%。

### M5 列表页处理便签后焦点去向没写
- **位置**：EXPERIENCE.md · Component Patterns「操作面板」（「执行任一操作后面板关闭，再显示撤销 Toast」）、Accessibility Floor「便签……自定义操作」。
- **问题**：在「待整理」分段，留着、转入、删除都会让便签从墙上消失。面板关闭后焦点回到原便签，但原便签已经不在；用自定义操作时也一样。Toast 消失后焦点会跳到屏幕顶部，用户要从头找位置。关闭面板如果又触发输入框自动聚焦（H1），焦点再被键盘抢走。
- **修复**：写明：Toast 出现时焦点在「撤销」（沿用）；Toast 消失或被撤销后，焦点放到原位置的下一张便签，没有下一张就放到上一张，墙空了就放到概览块。撤销后焦点回到复原的那张便签。

### M6 概览块在大字号下的排列没写
- **位置**：DESIGN.md · Components「概览块」（左文字、右按钮的横条）；EXPERIENCE.md · Accessibility Floor「概览块合并成一个元素」。
- **问题**：辅助功能字号下「待整理 5 条」（Title 2 · Black）和「开始整理 →」并排，按钮会把文字挤成一字一行。任务页概览卡写了「辅助功能字号下改成上下排列」，这里没有。
- **修复**：辅助功能字号下改为上下排列，按钮在文字下面、整行宽，最小高度 44pt。按钮 `accessibilityLabel("开始整理")`，不读出箭头。

### M7 增强对比度只给便签加了描边
- **位置**：DESIGN.md · front matter `idea-note.border-increased-contrast`；EXPERIENCE.md · Accessibility Floor「开启增强对比度时便签加 1pt 描边」。
- **问题**：输入条（`card` / 页面底色 1.07）、整理模式的「留着」「删除」白底按钮（1.07）、面板次要按钮（`surface-chip` / 白 1.07）在增强对比度下也没有边界。任务页的规则是任务卡、面板、输入条都加描边，闪念没有继承。
- **修复**：增强对比度时，输入条、整理模式次要按钮、面板次要按钮都加 1pt `goal-ink-secondary` 描边（浅色 7.57，深色 10.99）。写进 front matter。

### M8 卡片飞出期间按钮还能点
- **位置**：EXPERIENCE.md · Component Patterns「整理模式」、Interaction Primitives「整理卡片飞出约 350ms」。
- **问题**：动画期间连续点击（包括切换控制的重复选择和手抖）会连续处理两张卡片，撤销只能撤后一张（H2 改完之前）。
- **修复**：飞出动画期间禁用三个按钮，或按顺序排队；减弱动态效果下的淡出同样处理。QingCore 的队列以「当前卡片 id」为参数执行操作，id 不匹配时忽略。

### M9 操作面板的关闭方式和原文编辑没写辅助功能细节
- **位置**：EXPERIENCE.md · Component Patterns「操作面板」、Interaction Primitives「操作面板 Esc 关闭」；DESIGN.md · Components「操作面板」（「轻点文字可以修改」）。
- **问题**：系统 sheet 支持 VoiceOver escape，但切换控制和语音控制用户需要一个可见目标。原型画了拖动条，规范没写要显示。原文是「轻点进入编辑」，规范没说它在 VoiceOver 里是什么元素；「轻点文字可以修改」读给 VoiceOver 用户没有意义。「清空后关闭会恢复原文」是静默的。
- **修复**：`.presentationDragIndicator(.visible)`（系统会给拖动条提供「关闭」操作）。原文直接用多行 `TextField`，标签「闪念内容」；「今天 09:51」作为 value，「轻点文字可以修改」只给视觉用户，对 VoiceOver 隐藏。清空后恢复原文时播报「内容不能为空，已恢复」。

---

## 低

### L1 输入条占位文字颜色没指定
- **位置**：DESIGN.md · Components「输入条」。
- **问题**：系统默认 `placeholderText` 在白底上 1.74，深色 2.49。任务页规定占位文字用 `text-secondary`，闪念没写。
- **修复**：占位文字用 `text-secondary`（白底 5.07，深色 `card-dark` 上 6.10 以上），写进 front matter。

### L2 发送按钮的禁用状态只靠透明度
- **位置**：DESIGN.md · front matter `composer.send-disabled-opacity: 0.25`；EXPERIENCE.md · Key Flows Flow 1 失败情况。
- **修复**：发送按钮用 `.disabled(text.isEmpty)`，让 VoiceOver 读「变暗」；`accessibilityLabel("记下")`，不读「上箭头」。热区写成 `frame(minWidth: 44, minHeight: 44)` 加 `contentShape`，视觉仍是 36pt。

### L3 原型的「已留存」便签有 85% 不透明
- **位置**：原型 `.idea.kept{opacity:.85}`；DESIGN.md · Do's and Don'ts「只靠颜色或透明度区分状态」。
- **问题**：规范没有这个效果，Don't 也禁止。照原型实现时，浅色时间文字只有 4.05 – 4.87，部分颜色不通过。
- **修复**：删掉原型里的 `.kept` 透明度，或在原型说明里标注「不实现」。

### L4 emoji 和符号会被 VoiceOver 读出来
- **位置**：DESIGN.md · Components「整理模式」（「📌 留着」「📥 转入收集箱」「🗑 删除」、🌿）；EXPERIENCE.md · Voice and Tone（「开始整理 →」「✓ 已转任务」）。
- **修复**：按钮和标签的 `accessibilityLabel` 只写文字；🌿 设 `accessibilityHidden`；「✓ 已转任务」标签对 VoiceOver 隐藏（状态已经在便签 value 里）。整理按钮的 emoji 改用 SF Symbol（`pin`、`tray.and.arrow.down`、`trash`），和任务页「徽章用 SF Symbol」的规则一致。

### L5 硬件键盘在整理模式里没有快捷键
- **位置**：EXPERIENCE.md · Interaction Primitives「硬件键盘」。
- **修复**：整理模式加 `keyboardShortcut`：Esc 退出、⌘Z 撤销上一步，三个按钮可选加 1 / 2 / 3。列表页 Toast 存在时 ⌘Z 撤销。全键盘控制下三个按钮的焦点顺序和视觉顺序一致。

### L6 「已记下」播报可能被打断
- **位置**：EXPERIENCE.md · Accessibility Floor「记下一条后播报」。
- **问题**：提交后输入框清空、便签插入列表，VoiceOver 可能先读文本框变化，把播报挤掉。
- **修复**：用 iOS 17 的 `AccessibilityNotification.Announcement`，设 `accessibilitySpeechAnnouncementPriority = .high`，延迟约 100ms 发出。UI 测试不验证播报，靠手动 VoiceOver 验收覆盖。

### L7 锁屏控件和 App Intent 的边缘情况
- **位置**：DESIGN.md · Components「锁屏控件」；EXPERIENCE.md · Responsive & Platform；`docs/spec-ideas.md` · 锁屏入口。
- **问题**：控件只写了标题和图标，没有给 VoiceOver 的动作说明。App 已经打开且正在显示操作面板或整理模式时点控件，规范说这两种情况不聚焦输入框，用户会落在整理模式里而不是输入框。
- **修复**：控件加 `.controlWidgetActionHint("记一条闪念")`。Intent 执行时先关闭操作面板（保存已编辑的文字）；整理模式打开时也退出（已处理的保留，未过期的撤销按 H2 带到列表页），再聚焦输入框。VoiceOver 开启时从锁屏进入，焦点放到输入框。

### L8 语音控制下便签的名字太长
- **位置**：EXPERIENCE.md · Accessibility Floor「标签是正文」。
- **修复**：给便签加 `accessibilityInputLabels`，取正文前 8 个字左右，语音控制用户可以说「轻点 周末带爸妈」。
