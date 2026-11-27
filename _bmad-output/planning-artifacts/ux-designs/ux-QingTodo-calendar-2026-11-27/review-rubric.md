# 规范结构评审 — QingTodo 日历交互统一

## 总体结论

这对增量规范形状完整，继承链和 12 个 sources 全部能解析，引用的代码符号（`LeaveHint.dayLabel`、`EditPanelPresenter`、`TaskPage`、`OptionalDateRow`、`DayAccessibility`、220ms 自动收起、测试标识符）都在代码里找到了，下游大部分可以直接照做。主要缺口有三处：日历离开提示要带「查看」「去任务」按钮，但现有 `ToastView` 只支持「撤销」，规范没给这个提示组件的视觉和行为规格；日期选择器 tint 换成 `accent` 后，系统会在橙底上画白字，违反父规范的对比度禁令；习惯月历去掉箭头后，读屏用户没有翻月办法。另外，提示时长「5 秒、读屏开着不消失」会改动全 App 共用的 toast 时长，作用范围没说清。

## 1. 流程覆盖 — adequate

三个 Key Flow 都有具名主角（小林）、具体时间、编号步骤和加粗的高潮一步，日期也自洽（2026-11-27 是周五，「12月4日 周五」「12月3日 周四」都对）。缺的是失败或分支路径，另外 memlog 里有几条已拍板的决定没有流程落地。

### 发现
- **[medium]** 改日期的五种去向（EXPERIENCE.md Voice and Tone 表，memlog 第 11 行）只有「改到另一个未来日」（Flow 1）和「取消完成」（Flow 2）有流程。「改到今天或更早 → 去任务」「清空日期 → 收集箱 + 撤销」「在面板里勾完成 → 记在今天」三种都没有流程，而它们正是跨 Tab 跳转和撤销最容易出错的地方。*修复：* 在 Flow 1 后加一个分支，例如「3a. 她改成今天 → 提示『已移到今天，在任务中处理』→ 点『去任务』落在任务中心」，再加一条撤销分支（清空日期后点撤销，任务回到下周四）。
- **[medium]** 习惯打卡月历统一（memlog 第 8、17 行，EXPERIENCE.md IA 第 37 行）没有流程：左右滑翻月、翻到本月停住、往回翻的边界、点格子打卡都只写在 Component Patterns 里。*修复：* 加一个短流程「在习惯详情里补打上个月漏掉的一天」，高潮是滑到上月、点格子变成 `heat-4` 填充。
- **[low]** Flow 1–3 都没有失败路径。最自然的一种是 Flow 1 第 4 步：点「查看」时提示已经消失（非读屏 5 秒）。*修复：* 写一句「提示消失后，新日期的格子下仍有灰点，可以手动滑过去」。
- **[low]** 「今天」按钮的隐藏规则（Component Patterns 第 66 行）和展开整月后竖向拖动收起（第 61 行）没有在任何流程里出现。Flow 3 结尾可以顺带收起月历，把这两条带进去。*修复：* 可选，在 Flow 3 末尾补一步。

## 2. Token 完整 — adequate

DESIGN.md frontmatter 引用的 `{colors.ink}`、`{colors.heat-4}`、`{colors.heat-4-ink}`、`{colors.card}`、`{colors.accent}`、`{colors.accent-text}`、`{colors.ink-secondary}`、`{components.paper-card}` 都在父 DESIGN.md 里有定义。`{components.heat-cell}` 和 `{components.heat-cell}.today` 指向本文件。不新增颜色。

### 发现
- **[low]** DESIGN.md Colors 第 1 段写「安排圆点从 `{colors.textSecondary}` 统一到 `{colors.ink-secondary}`」。`textSecondary` 是 `Theme.swift` 里的 Swift 属性名，不是任何 DESIGN.md 里的 token，用花括号 token 语法写它，token 解析器会把它当成断链。*修复：* 改成「从代码里的 `Color.textSecondary` 统一到 `{colors.ink-secondary}`」。`date-picker.tint` 里的 `brand` 同理，写成 `Color.brand`。
- **[low]** `heat-cell.fills` 写的是「沿用 heat-1 … heat-4」，没加花括号，和同一块里其他引用写法不一致。*修复：* 写成 `{colors.heat-1}` … `{colors.heat-4}`。

## 3. 组件覆盖 — thin

| 组件 | DESIGN.md 视觉 | EXPERIENCE.md 行为 |
|---|---|---|
| 日历格子 `heat-cell` | 有 | 有（点按选中，Interaction Primitives；读屏值，Accessibility Floor） |
| 日历卡 / 月历卡 `calendar-card` | 有 | 有（名字不一致，见第 7 类） |
| 习惯打卡月历 `habit-cell` | 有 | 有，但缺读屏翻月 |
| 日期选择器 `date-picker` | 有 | 系统组件，行为不变，可以接受 |
| 日历离开提示（带「查看」「去任务」按钮） | **无** | 有文案和时长，没有组件规格 |
| 编辑面板「完成于」一行 | **无** | 有 |
| 概览块过期小字 +「去任务」按钮 | 继承父 `overview.button` | 有 |
| 当天列表、「今天」按钮、任务行 | 没有视觉变化，继承即可 | 有 |

### 发现
- **[high]** Voice and Tone 表（EXPERIENCE.md 第 45–52 行）要求提示带「查看」「去任务」两种按钮。现有提示只能带「撤销」：`ToastView(actionTitle: feedback.canUndo ? "撤销" : nil)`（`App/Sources/Tasks/TaskComponents.swift` 第 207、220 行），`showHint` 还会把 `pendingUndo` 清空（第 153 行）。下游要新建一种「带自定义动作的提示」，但规范没写它的视觉（按钮样式是否和「撤销」一样）、行为（点「查看」后提示是否立即消失，「去任务」切 Tab 后提示是否跟着走），也没写它是改 `CompletionFeedback` 还是只在日历里用。*修复：* 在 DESIGN.md Components 加一行「日历提示：沿用 `ToastView`，按钮文字换成『查看』或『去任务』，样式同『撤销』」；在 EXPERIENCE.md Component Patterns 加「提示」一项，写清点按钮后提示立即消失，以及「去任务」的落点。
- **[high]** 习惯详情去掉左右箭头后（DESIGN.md `habit-cell.title`，EXPERIENCE.md 第 71 行），现有的读屏标签「上个月」「下个月」（`HabitDetailView.swift` 第 80、85 行）跟着消失。Accessibility Floor 只给日历 Tab 的标题加了 adjustable，习惯月历没有替代方案，读屏用户在习惯详情里翻不了月。*修复：* Accessibility Floor 加一行「习惯月份标题加 adjustable action，上滑下个月、下滑上个月，到本月停住；`accessibilityInputLabels` 保留『上个月』『下个月』」。
- **[medium]** 编辑面板「完成于 11月27日 周五 09:12」这一行（EXPERIENCE.md 第 70 行）在 DESIGN.md 里没有视觉规格：字体、颜色、有没有图标、占的位置是否和截止日期那一节一样高。*修复：* DESIGN.md Components 加一句，例如「完成于：Subheadline `{colors.ink-secondary}`，占原截止日期那一节的位置，不可点」。
- **[low]** `habit-cell` 只写了格子尺寸，没写行高。日历 Tab 的行高是 52pt，因为格子下方有短线位置；习惯月历没有选中态，现有代码行高是 40pt 加 6pt 间距（`HabitDetailView.swift` 第 120–123 行）。*修复：* 写明习惯月历行高，或写「沿用现有间距」。

## 4. 状态覆盖 — thin

State Patterns 表覆盖了日历一天的五种主要状态和提示显示中的状态，空状态文案和代码一致（`DayContent.swift` 第 65、67 行，`OverviewCard.swift` 第 104 行）。没覆盖的是组合操作、边界和时序。

### 发现
- **[high]** 在面板里勾完成时，现有 `feedback.complete(task)` 会立即弹「已完成 · 撤销」（`TaskComponents.swift` 第 18–22 行），而 `EditPanelPresenter.close` 只给 `status == .open` 的任务算离开提示（`EditPanel.swift` 第 33 行），所以按现有代码，「完成了，记在今天」和「已标记为未完成」这两行都不会出现。规范没说这两条提示是勾选时立即出现还是关面板时出现，也没说要不要替换掉「已完成」。*修复：* 在 Voice and Tone 表下加一句「状态类提示在关闭面板时出现，取代勾选时的『已完成』提示」，或者反过来写，总之要拍板。
- **[medium]** 一次打开面板做了多种改动（先改日期再勾完成，或取消完成后又改了截止日期）时，提示用哪一条没有优先级。*修复：* 加一条规则，例如「状态变化优先于日期变化，只显示一条」。
- **[medium]** 「已完成的任务取消完成」只有一种提示「已标记为未完成」，并假定任务「回到任务 Tab」（原型第 208 行）。如果它的截止日期在未来，取消完成后它会作为已安排任务出现在日历的那一天；如果截止日期在过去，它会变成那一天的过期计数。Flow 2 第 4 步「在逾期分组里」也只对过去截止日成立。*修复：* 在表里按截止日期细分，或者写明「提示统一为『已标记为未完成』，格子和概览块按 State Patterns 更新」。
- **[medium]** 改到另一个未来日后点「查看」（第 47 行），如果新日期超出前后 12 个月的范围（Foundation 第 25 行），日历里没有那一天可以跳。系统日期选择器不限制范围。*修复：* 写明超出范围时提示不带「查看」，或者把日期选择器的范围限制在 12 个月内。
- **[low]** 习惯月历「最远到本月」写了向后的边界，向前的边界没写（习惯创建那个月？前 12 个月？现有代码不限制）。*修复：* 补一句向前的边界。
- **[low]** State Patterns 缺「过去，没有记录，没有过期任务」这一行（应是「休息也是一种安排。」，父规范可能已有）。*修复：* 补一行，或写明「其余状态沿用 unify 规范」。

## 5. 视觉参考 — strong

`mockups/` 里只有 `calendar-compare.html`，两份规范都内联链接了它（DESIGN.md Components 末尾，EXPERIENCE.md Foundation 第 25 行），EXPERIENCE.md 说明了用途（左边现状、右边新方案、都能操作），两份都声明了「规范和原型冲突时以规范为准」。

### 发现
- **[low]** DESIGN.md 的链接没说明原型左半边是现状、不能照做，只读 DESIGN.md 的人可能照着左边画。*修复：* 链接后加「右边是新方案」。
- **[low]** 原型里「完成于」的写法是「完成于 11月27日 09:12」（原型第 209 行），规范写的是「完成于 11月27日 周五 09:12」。规范优先，可以不改，但原型最好同步，免得测试按原型断言。

## 6. 冗余和过度规定 — adequate

没有过度规定。测试标识符一节把 UI 测试要改的地方列清楚了，对下游有用。重复的地方不多。

### 发现
- **[low]** 深色模式日期选择器要真机确认这件事写了两次（DESIGN.md Components「日期选择器」和 EXPERIENCE.md Open Questions），「规范优先」也写了两次。*修复：* DESIGN.md 那句改成指向 Open Questions，或者保留现状。
- **[low]** DESIGN.md Components 第一条把 frontmatter `under-slot` 的规则又用文字说了一遍（「被选中时短线代替灰点」）。这里加了理由（概览块已写「已安排 N 项」），有价值，可以保留。

## 7. 继承纪律 — adequate

`extends` 三个路径都能解析，12 个 sources 都存在。DESIGN.md 对父规范 `heat-cell.selected`（周标题列加粗）和 `heat-cell.today`（数字加粗）的覆盖用 `removed` 写明了。EXPERIENCE.md 没用 token 引用，只链接 DESIGN.md，没有对不上的问题。

### 发现
- **[high]** DESIGN.md `date-picker.tint` 设为 `{colors.accent}`。系统图形日历用 tint 画选中日的实心圆，上面是白字；未选中的今天直接用 tint 色写数字。父规范明确禁止这两种用法：「在橙色上放白字（2.85）」（父 DESIGN.md Do's and Don'ts），「`{colors.accent}` 直接当文字在卡片上只有 3.29，小字不够」（父 DESIGN.md Colors）。Open Questions 只提了深色模式，浅色模式的对比度问题没提。*修复：* tint 改用 `{colors.accent-text}`（白字和卡片上都能过 4.5，需在 `ColorContrastTests` 实测），或者在 Open Questions 里写明浅色也要实测，并给出不达标时的退路。
- **[high]** Accessibility Floor 写「提示出现时……5 秒后消失，读屏开着时不自动消失」（EXPERIENCE.md 第 108 行）。现有共用的 toast 时长是撤销 3 秒、离开提示 2 秒、辅助技术开启时 30 秒（`QingCore/Sources/QingCore/UndoToast.swift` 第 6–10 行），这条规则和它们都不一样。规范没说是只改日历提示，还是改全 App 的 `UndoToast`；如果改全 App，就是在增量规范里改了父规范的行为。*修复：* 写明范围，例如「仅日历提示：5 秒，读屏开着时沿用 30 秒」，或者明确声明这是全 App 的变更。
- **[medium]** 同一个组件两份文件叫法不一样：DESIGN.md 叫「日历卡」（`calendar-card`），EXPERIENCE.md 叫「月历卡」（第 60、89–91、104 行）。DESIGN.md 的「日历格子」在 EXPERIENCE.md 里叫「格子」。*修复：* 统一成一个名字，并在 EXPERIENCE.md 第一次出现时带上 frontmatter key，例如「月历卡（`calendar-card`）」。
- **[low]** DESIGN.md `calendar-card.removed` 把「标题两侧的月份箭头」算在日历卡里，但箭头实际在导航栏 toolbar 里（`CalendarTab.swift` 第 143–163 行），不在卡片上。标题旁边的 `chevron.down` 还在用 `Color.goalInk`，规范没提它。*修复：* 把箭头挪到单独的「标题」条目下，并说明 chevron 留不留、用什么颜色。

## 8. 形状 — strong

DESIGN.md 章节是 Brand & Style → Colors → Layout & Spacing → Components → Do's and Don'ts，省略了 Typography、Elevation & Depth、Shapes，顺序没错。EXPERIENCE.md 八个必需章节都在，顺序合理，另外加了「测试标识符」和「Open Questions」，不影响阅读。

### 发现
- 无。

## 机械问题

- 解析通过：`extends`（3 个）、`sources`（DESIGN.md 5 个、EXPERIENCE.md 10 个，去重后 12 个）、`mockups/calendar-compare.html` 链接、父 DESIGN.md 中所有被引用的 token。
- 代码符号核对通过：`LeaveHint.dayLabel`（`LeaveHint.swift` 第 40 行）、`EditPanelPresenter`（`EditPanel.swift` 第 9 行）、`TaskPage`（`LeaveHint.swift` 第 4 行）、`OptionalDateRow`（`TaskDetailView.swift` 第 74 行）、`TaskDetailView` 只被日历使用（`CalendarTab.swift` 第 76 行，IA 的说法成立）、`DayAccessibility.value` 已返回「已安排 N 项」、220ms 自动收起（`CalendarTab.swift` 第 194 行）、表中所有测试标识符和 `app.buttons["上个月"]`、`app.buttons["标记为未完成"]`。
- `LeaveHint.dayLabel` 是 QingCore 里的 `internal static`，App 模块调用不到。日历提示的逻辑要么写在 QingCore 里，要么把它改成 `public`。建议在 Component Patterns「任务行」那条注明。
- 测试标识符表第 116 行写「点编辑面板的勾选框」，没给标识符。现有的是 `taskCheckbox`（`TaskComponents.swift` 第 497 行），可以直接写上。
- `{colors.textSecondary}`、`brand` 用了 token 写法，实际是代码名，见第 2 类。
