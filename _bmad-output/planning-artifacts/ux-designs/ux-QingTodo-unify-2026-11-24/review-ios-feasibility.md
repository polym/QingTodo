# iOS 实现可行性评审：日历与任务统一风格（DESIGN.md / EXPERIENCE.md / mockups/calendar-tasks.html）

评审对象：本目录 `DESIGN.md`、`EXPERIENCE.md`、`mockups/calendar-tasks.html`
继承规范：`../ux-QingTodo-ideas-2026-11-20/`、`../ux-QingTodo-goals-2026-11-18/`、`../ux-QingTodo-2026-11-15/`
对照代码：`App/Sources/Calendar/*.swift`、`App/Sources/Tasks/*.swift`、`App/Sources/Ideas/{IdeaComposer,IdeaActionSheet,IdeaWall}.swift`、`App/Sources/Goals/{GoalsTab,GoalDetailView}.swift`、`App/Sources/Theme.swift`、`QingCore/Sources/QingCore/{ColorContrast,OverviewCard,CalendarReview}.swift`、`QingCore/Tests/QingCoreTests/{ColorContrastTests,TaskPageColorTests,OverviewCardTests}.swift`、`App/UITests/*.swift`、`project.yml`
平台：App 部署目标 iOS 17.0（`project.yml:5`），Swift 6，iPhone 竖屏。路径均相对仓库根目录。对比度用 `ColorContrast.ratio` 同一公式实算。

## 总体结论

**可行，不需要第三方库，也没有 iOS 17 做不到的 API。开工前要先改几处规格措辞。** 规范的 DESIGN 对比度表实算全部对得上（15.24 / 13.82 / 12.89 / 12.89 / 12.89 / 14.88，深色 12.97 / 8.59 / 5.01），热度 token 可以直接落地。

问题集中在三类：

1. **「原样复用闪念零件」在代码里不成立。** 闪念的概览块（`IdeasOverview`）、输入条（`IdeaComposer`）、操作面板（`IdeaActionSheet`）都把闪念的文案、标识符和 `Idea` 模型写死在里面，日历和任务拿不来直接用。最省事的做法是把任务页现有的 `OverviewCardRow`、`ComposerBar`、`EntrySheet` 原地改成同一个样子，而不是抽公共组件。规范应改成「视觉一致」，不写「同一个零件」。
2. **两处规格做不到或违反无障碍底线：** List 系统左右滑按钮没法改圆角；完成任务「整卡 55% 不透明」在浅色下标题只有 3.86:1，徽标约 2:1。
3. **UI 测试会成片失败：** 输入条收起后仍有输入框，`addTasks` 帮助函数里的 `XCTAssertFalse(field.exists)` 会让所有用到它的用例失败（约 12 个）；概览块合并成一个读屏元素后，`app.staticTexts["daySummary"]` / `["calendarMonthSummary"]` 查不到。

按严重程度统计：阻断 0，高 6，中 10，低 12。

---

## 高

### H1. 闪念 overview-block 没有可复用的组件，三份实现各写各的

- **位置**：DESIGN.md frontmatter `components.overview-block`（「闪念 overview-block 原样复用」）、「Components · 概览块」三条；EXPERIENCE.md「Component Patterns · 概览块」。
- **问题**：
  - 代码里有三份墨色/渐变概览块，彼此不共用：`IdeasOverview`（`App/Sources/Ideas/IdeaWall.swift:98-150`，文案直接调 `IdeaRules.overviewCaption/overviewHeadline`，按钮写死「开始整理 →」和 `startTriage` 标识符）、`WeekBlock`（`App/Sources/Goals/GoalsTab.swift:146-176`，`private`）、`OverviewCardRow`（`App/Sources/Tasks/TaskComponents.swift:762-806`，渐变底 + `ProgressRing`）。「原样复用闪念 overview-block」没有东西可以复用。
  - 日历的概览块要放进度环以外的第三种右侧内容（「还有 N 项 →」按钮），还要有三行文字（标题、大字、截止提示），`IdeasOverview` 只有两行。
- **修复**（最小改动）：
  - 把 `OverviewCardRow` 原地改成墨色块：`Color.goalInk` 底、`Color.goalPage` 字、圆角 24、`title2.weight(.black)`，`ProgressRing` 改成 56pt、柠檬绿弧（深色 `ColorTokens.Light.goalInk`）、去掉中间的 `center` 填充圆（`TaskComponents.swift:809-830`）。加一个可选的 `trailingButton: (title: String, label: String, id: String, action: () -> Void)?`，按钮样式照抄 `IdeaWall.swift:126-142`（固定色：浅色 lime 底墨字，深色 `goalPage` 底 lime 字）。
  - 日历直接用这个 `OverviewCardRow`（它的 `listRow*` 修饰符在 `ScrollView` 里无副作用）。日历文案放进 QingCore：在 `OverviewCard` 上加 `calendarDay(entries:planned:dueOpen:day:today:)` 和 `calendarMonth(counts:month:today:)` 两个工厂，和 `taskCenter`/`inbox` 一样有 `spoken`，配 `OverviewCardTests` 用例。
  - 闪念、目标的块不动（不在本次范围）。DESIGN.md 把「原样复用」改成「与闪念概览块同一视觉：颜色、圆角、字号、按钮样式」。

### H2. 任务输入条和闪念输入条不能「同一个零件」，合并的代价大于收益

- **位置**：DESIGN.md frontmatter `components.composer`、「Components · 输入条」；EXPERIENCE.md「Component Patterns · 输入条」；原型 ②。
- **问题**：
  - `IdeaComposer`（`App/Sources/Ideas/IdeaComposer.swift:6-72`）写死了占位文字、`sparkle` 图标、标识符 `ideaComposer`/`ideaSend`、读屏标签「记下」，而且依赖外部传入的 `AccessibilityFocusState`，没有展开状态。`ComposerBar`（`App/Sources/Tasks/ComposerBar.swift:7-191`）有收起/展开两态、按页面给默认截止日（`expand()`，166-173 行）、失焦 300ms 后自动收起且要躲开日期选择器（37-45 行）、内联图形日历（106-112 行）。两者合并要把这些全部参数化，还要回归闪念的 UITest（`IdeasUITests.swift:27-39`、`ModulesUITests.swift:42-63`），收益只是少几十行样式代码。
  - 收起态从 `Button`（49-65 行）变成真实的 `TextField` 后，展开逻辑要改成由焦点驱动：`onChange(of: focused)` 变 true 且未展开时调 `expand()`。收起态要 `lineLimit(1)`，展开态维持 `1...3`。
  - 规范没说内联图形日历（「选日期」chip 展开的 `DatePicker`）还在不在。闪念输入条没有它，原型 ② 也没画，照「原样复用」实现的人会把它删掉。
  - 规范写「展开后多一行日期 chip 和一行优先级 chip」，现在是一条横向 `ScrollView`（99-105 行）。两行在辅助功能字号下宽度不够，没说是换行还是横向滚动。
  - 「添加」文字胶囊（84-97 行）换成 36pt 箭头圆钮后，读屏标签要保留「添加」，规范没写。
- **修复**：
  - 不合并代码。原地改 `ComposerBar`：卡片圆角 22、阴影改 `IdeaComposer.swift:68` 同值，去掉 `plusMark`，发送钮照抄 `IdeaComposer.swift:41-55`，`accessibilityLabel("添加")`，保留 `composerSubmit`。可以把 36pt 发送圆钮抽成一个小 `SendButton`，两边共用，其余不动。
  - 规范补三句：内联日历保留，样式只换 tint（见 M4）；两行 chip 各自用 `FlowLayout`（同 `EditPanel.swift:278`）换行；发送钮读屏标签是「添加」。
  - 「同一个零件」改成「与闪念输入条同一视觉」。

### H3. UI 测试帮助函数在新输入条下必然失败，影响约 12 个用例

- **位置**：EXPERIENCE.md「测试标识符」最后一行（「收起态没有单独的『+』按钮，测试改为点 `composerField`」）。
- **问题**：
  - `App/UITests/UITestHelpers.swift:14` 点的是 `app.buttons["composer"]`。收起态不再是按钮，这一步查不到。
  - 更大的问题在 `UITestHelpers.swift:27-31`：靠 `field.exists == false` 判断输入条已收起。新设计收起后输入框还在，这个断言永远失败。用到 `addTasks` 的有 `CalendarUITests.swift:26`、`FocusUITests.swift:28`、`SubtasksUITests.swift:35,75`、`InboxUITests.swift:62,77,99,112,130,149,193,213`。
  - `InboxUITests.swift:169` 同样点 `app.buttons["composer"]`。
  - 规范说 `composer` 标识符「不变」，但收起态没有按钮了，它应该挂在哪个元素上没写。
- **修复**：
  - `UITestHelpers.swift:14` 和 `InboxUITests.swift:169` 改成 `app.textFields["composerField"].tap()`。
  - `UITestHelpers.swift:27-31` 改成等 chip 行消失：`app.buttons["composerDate.today"]` 不存在，或者等 `app.keyboards.firstMatch` 不存在。
  - 规范写明 `composer` 改挂在输入条容器上（`accessibilityElement(children: .contain)`），或者直接说这个标识符取消。

### H4. 完成任务「整卡 55% 不透明」达不到 AA

- **位置**：DESIGN.md frontmatter `components.task-card.done`（「整卡 55% 不透明，标题删除线」）；原型 `.task.done{opacity:.55}`。
- **问题**：浅色模式下，墨色标题按 55% 叠在白卡和 `goal-page` 上，实算 **3.86:1**（要求 4.5）。灰底徽标的文字约 **2.1:1**，深色约 2.7:1。现在的做法（`cardDone` 底 + `textDone` 字，`TaskComponents.swift:336,633`）有 `TaskPageColorTests.swift:37-38` 保证 AA。规范等于把一条已测过的组合换成不达标的组合，DESIGN 的对比度表里也没有列出这一项。
- **修复**：保留现在的 `textDone` 标题色 + 删除线，卡底改成 `Color.card`（白卡），只把勾选圈、优先级标签和徽标降到 55%（它们不是正文，或者有文字等价物）。DESIGN 的对比度表补一行「完成任务标题 `textDone` 在 `card` 上」（浅色 4.71、深色 5.24，在 `TaskPageColorTests.swift:37-38` 改成 `text(L.textDone, L.card)` / `text(D.textDone, D.card)`）。

### H5. List 系统滑动按钮无法改成 22pt 圆角

- **位置**：EXPERIENCE.md「Interaction Primitives」（「左滑、右滑露出的按钮区域圆角跟着改成 22pt」）。
- **问题**：任务卡的滑动用的是系统 `.swipeActions`（`TaskComponents.swift:239-259,264-268`、`SubtaskViews.swift:147`、`SystemListViews.swift:48,53,114,117,131,134`）。iOS 17 的 SwiftUI 不提供修改滑动按钮形状的 API，按钮总是矩形，贴着行的边缘。现在的代码也没有做圆角，「跟着改」没有可改的东西。要做到只能自己写滑动手势，代价是丢掉系统的全滑删除、读屏的「操作」转子和与 `List` 的手势协调。
- **修复**：删掉这句，改成「滑动按钮沿用系统样式」。

### H6. 概览块放在哪一层没写清楚，「展开整月时不显示当天列表」是行为变化

- **位置**：DESIGN.md「Layout & Spacing · 日历」；EXPERIENCE.md「Information Architecture」日历行、「State Patterns」「日历 · 展开整月 | 月统计 | 不显示当天列表」、「Foundation」（「页面、数据、手势……都不变」）。
- **问题**：
  - 现在的结构是 `FoldingCalendar` 固定在上，下面是横向分页的 `dayPager`，每页一个 `DayContent`，各自有纵向 `ScrollView`（`CalendarTab.swift:49-63,104-126`；`DayContent.swift:20-36`）。当天概览可以放进每一页（跟着左右滑、跟着列表上滚），也可以放在分页器外面固定不动（左右滑时内容原地切换，和下面的列表不同步）。规范没选。
  - 月统计不属于任何一天，只能放在分页器外面。
  - 现在展开月历时下面的当天列表还在。「不显示当天列表」是新行为，和 Foundation 里「页面、手势不变」矛盾。实现时如果用 `if !isOpen { dayPager }` 把分页器移出视图层级，收起时会重建约 25 个月的 `LazyHStack`，`scrollPosition(id: $visibleDay)` 要重新定位，容易闪一下回到第一页再跳回来。
  - 和 `FoldingCalendar` 的拖拽手势没有冲突：纵向 `DragGesture` 是挂在日历卡自己身上的 `simultaneousGesture`（`FoldingCalendar.swift:58-66`），概览块在卡外，不受影响。
- **修复**：
  - 规范写明：当天概览是每个 `DayContent` 的第一块，替换 `DayHeader`（`DayContent.swift:59-96`），跟着分页左右滑、跟着列表上滚。
  - 月统计块放在分页器外：`ZStack(alignment: .top) { dayPager.opacity(isOpen ? 0 : 1).allowsHitTesting(!isOpen).accessibilityHidden(isOpen); if isOpen { monthOverview } }`。分页器始终留在层级里，滚动位置不丢。
  - Foundation 那句改成「除展开整月时隐藏当天列表外，手势、数据不变」。

---

## 中

### M1. 概览块合并成一个读屏元素后，`daySummary`、`calendarMonthSummary` 不再是 staticText

- **位置**：EXPERIENCE.md「测试标识符」表；「Component Patterns · 概览块」。
- **问题**：沿用 `OverviewCardRow` / `IdeasOverview` 的写法，文字部分是 `.accessibilityElement(children: .ignore)`（`TaskComponents.swift:799-801`、`IdeaWall.swift:119-122`），里面单个 `Text` 的标识符会被吞掉，合并后的元素在 XCUITest 里是 `other`，不是 `staticText`。`CalendarUITests.swift:33` 的 `app.staticTexts["daySummary"]`、`:56,62` 的 `app.staticTexts["calendarMonthSummary"]` 都会查不到。另外现在的 `daySummary` 只在有记录时出现（`DayContent.swift:85-90`），改后概览块总在，规范说的「概览块大字」在无记录时也挂这个标识符，语义变了。
- **修复**：规范写明 `daySummary` / `calendarMonthSummary` 挂在概览块文字部分的合并元素上，`undoneHint` 挂在按钮上。测试改成 `app.descendants(matching: .any)["daySummary"]`。`CalendarUITests.swift:33` 只在有记录时断言，现在仍成立（该用例先完成了一件）。

### M2. `Chip` 也被目标打卡面板使用，改成墨色填充会波及目标页

- **位置**：DESIGN.md frontmatter `components.chip`（「selected: goal-action 底」、`radius: 12`）。
- **问题**：`Chip`（`ComposerBar.swift:195-236`）除了任务输入条和编辑面板，还被 `GoalDetailView.swift:779` 的打卡数量 chip 用（`selectedBorder: Color.goalInk`）。直接改 `Chip` 的选中样式和形状（Capsule → 圆角 12）会改掉目标页的样子，超出本次范围。另外优先级 chip 现在靠「彩色描边 + 对勾」表示选中（207-208、221-223 行），规范改成墨色填充 + 色点后，对勾去不去没写。
- **修复**：`Chip` 的无 `selectedBorder` 分支改墨色填充（`goalAction` / `onGoalAction`）；任务页的优先级 chip 不再传 `selectedBorder`；`selectedBorder` 分支保持原样给目标页用。形状改圆角 12 只在 `selectedBorder == nil` 时生效，或者在规范里明确「目标打卡 chip 一起改」。对勾可以去掉，填充色和底色的亮度差已经不只靠色相。

### M3. `heat-low-stroke` 没有深色值，深色模式下第一档和空白分不开

- **位置**：DESIGN.md frontmatter `heat-low-stroke`、「Colors · 日历热度」、Do's「热度第一档加细描边」。
- **问题**：`rgba(24,32,26,0.15)` 是墨色，叠在深色日历卡 `#1E211C` 上实算 **1.00:1**，完全看不见。深色 `heat-1-dark #262B1E` 对卡片只有 1.12:1，比浅色更需要描边。浅色下这个描边本身也只有 1.35:1（现在的 `heatLowStroke` 同样不达 3:1，`Theme.swift:64`，所以不算新问题）。
- **修复**：补 `heat-low-stroke-dark`，建议 `rgba(242,242,242,0.18)`（即 `goal-ink` 深色值的 18%）。`Theme.swift` 里 `heatLowStroke` 改成 `Color(light:dark:)` 两值。增强对比度下按 EXPERIENCE 用 `goalInkSecondary`，`HeatCell.swift:67-72` 对应改写。

### M4. 图形 `DatePicker` 的 tint 改成 `goal-action` 后，深色模式选中今天时白字落在柠檬绿上

- **位置**：DESIGN.md「Colors · 品牌绿退场」（选中态一律 `goal-action`）；涉及 `ComposerBar.swift:110`、`EditPanel.swift:309` 的 `.tint(Color.brand)`。
- **问题**：系统图形日历在「选中的是今天」时用 tint 实心圆 + 白字。深色 `goal-action` 是 `#C8F169`，白字实算 **1.29:1**。（现在深色 `brand #9CC28C` 上白字也只有 2.0:1，问题已经存在，只是换色后更明显。）
- **修复**：先在 iPhone 16 Pro 深色模式真机确认。如果确实是白字，tint 用 `Color(light: LT.goalInk, dark: 0x56702A)`（即 `heat-3-dark`，白字 5.6:1，对深色卡 2.91:1，接近 3:1），或者规范明确日期选择器 tint 不在本次范围、保留 `brand`。

### M5. 任务中心进度环的读屏文案和现有 `OverviewCard.spoken` 对不上

- **位置**：EXPERIENCE.md「Component Patterns · 概览块」（「读作『还有 4 件事，已完成 2 件，逾期 1 件，共 6 件完成 2 件』」）。
- **问题**：现在的 `spoken` 是「11月15日 周日，还有 3 件事，已完成 2 件，逾期 1 件」（`OverviewCard.swift:28`，`OverviewCardTests.swift:42`），开头有日期、结尾没有环。规范的示例去掉了日期、末尾加了「共 6 件完成 2 件」，和「已完成 2 件」重复。实现者不知道是要删日期、加环，还是示例只是省略。
- **修复**：建议保持现有 `spoken` 不变（环的信息就是「已完成 N 件」+「还有 M 件」，已经读到了），把这句改成「进度环不单独朗读，信息已在标签里」。如果确实要加，写出完整句子并同步改 `OverviewCardTests.swift:42,49`。

### M6. Flow 1 的数字在现有数据定义下不会对上

- **位置**：EXPERIENCE.md「Key Flows · Flow 1」第 1-3 步（日历「完成了 5 件事」「还有 3 项」→ 任务中心「还有 3 件事」「5/8」）。
- **问题**：日历的完成数来自 `CalendarReview.completed`，包含目标生成的任务（`CalendarReview.swift:28-37`）；任务中心的完成数排除生成任务（`OverviewCard.swift:36` `!$0.isGenerated`）。日历的「还有 N 项」是 `dueOpenCount`，只算今天截止（`CalendarReview.swift:50-55`）；任务中心的「还有 N 件」是逾期 + 今天（`OverviewCard.swift:34`）。有打卡或逾期任务时两边数字必然不同。Flow 里加粗的「同一块墨色、同一个位置」会被读成「同一个数」，测试或验收时会当成缺陷。
- **修复**：Flow 1 第 3 步去掉具体数字，或注明「两边口径不同：日历算今天截止，任务中心含逾期」。不改数据定义（YAGNI）。

### M7. 目标打卡的圆点颜色在深色下看不见，描边色没定

- **位置**：DESIGN.md frontmatter `components.entry-row.dot`（「目标打卡为目标颜色 + 描边」）。
- **问题**：目标颜色深色值（`ColorContrast.swift:125`，如 `#1F3A2E`）放在深色卡 `#1E211C` 上几乎同色；浅色值是马卡龙色，放在白卡上也很淡。描边颜色没写，原型用的是 `rgba(24,32,26,.4)`，深色下同样看不见。颜色来源倒是现成的：`TaskItem.goalColor`（`GoalsTab.swift:213-216`，internal，日历能直接用）。
- **修复**：描边写成 `goal-ink-secondary` 1.5pt（浅色对白卡 8.07:1，深色值 `#C4C9C0` 对深色卡同样够），填充 `Color.goal(goal.goalColor)`。`DayContent.swift:164-174` 的 `marker` 需要拿到来源目标，从 `CalendarEntryKind`（`CalendarEntry.swift:6-26`）取。

### M8. `ColorTokens` 和对比度测试要改的具体内容

- **位置**：DESIGN.md「Colors · 日历热度」「新增组合的对比度」。
- **问题与修复**：
  - `ColorContrast.swift:44` `Light.heat` 换成 `[0xF1F8DD, 0xE0F2A6, 0xC8F169, 0x18201A]`；`:89` `Dark.heat` 换成 `[0x262B1E, 0x3A4A22, 0x56702A, 0xC8F169]`。
  - 浅色第四档的数字色不再是 `textPrimary`，而是柠檬绿。现在 `Color.heatInk`（`Theme.swift:57-60`）浅色一律 `textPrimary`，`ColorContrastTests.swift:93-95` 也按 `textPrimary` 测。不改的话浅色第四档数字是墨色落在墨色上（约 1.0:1）。改法：在 `Light`、`Dark` 各加 `static func heatInk(level index: Int) -> UInt32`，浅色 `index == 3 ? goalLime : goalInk`，深色 `index == 3 ? Light.goalInk : Dark.goalInk`；`Theme.swift:57-60` 两边都调它；删掉 `Dark.heatInkDark`（`:92`）。
  - `heatEmptySelected`（`:46,90`）改用 `surfaceChip`，删除这两个常量。
  - `ColorContrastTests.heatNumbersMeetAA`（92-100 行）改成浅色、深色都按 `heatInk(level:)` 循环，空选中改测 `surfaceChip`（`TaskPageColorTests.swift:43-44` 已覆盖）。
  - 新增进度环测试：`ratio(L.goalLime, L.goalInk) >= graphicAA`、`ratio(L.goalInk, D.goalInk) >= graphicAA`。
  - `selectionRingMeetsGraphicAA`（108-112 行）改测新的选中描边：`goalInk` 对 `card`，浅色、深色各一条。
  - 逾期标签改墨色后的组合（`goalPage` 在 `goalInk` 上）已由 `ColorContrastTests.swift:36-37` 覆盖，不用新增。

### M9. 删 token 后会断的调用方，以及不能删的 token

- **位置**：DESIGN.md「Colors」前五条。
- **问题**：全仓 grep 结果如下。规范列出的删除项和实际可删项不一致：有的列了但别处还在用，有的变成死代码但没列。

  **规范要删、删后会断（需在本次一起改掉）：**
  | 符号 | 调用方 |
  |---|---|
  | `pageBackground()` / `Color.pageTop` / `pageBottom` | `CalendarTab.swift:64`、`SystemListViews.swift:65,147`、`TaskListView.swift:69`、`TaskCenterView.swift:84`；测试 `ColorContrastTests.swift:61,110`、`TaskPageColorTests.swift:21` |
  | `Color.hero(_:)` / `heroCenter` / `heroInbox` | `TaskComponents.swift:771`；测试 `TaskPageColorTests.swift:31-34`（整条删） |
  | `Color.priorityTint` / `priorityTints` | `TaskComponents.swift:636`；测试 `TaskPageColorTests.swift:18,20,24,26`（去掉 tint 那两行断言，保留对 `card` 的断言） |
  | `overdueBadgeText` / `overdueBadgeFill` | `TaskComponents.swift:662,665`、`EditPanel.swift:173,176`（编辑面板的「逾期 · 原定」标签也要换墨色，规范没提）；测试 `ColorContrastTests.swift:87-90` |
  | `todayTagText` / `brandDeep` / 日历里的 `brandTint` | `DayContent.swift:78,81`（随 `DayHeader` 一起删）；测试 `ColorContrastTests.swift:102-106` |

  **规范说「这两页不再出现」，但不能删（目标、专注页在用）：** `brand`（`GoalsTab.swift:656,670`）、`brandTint`（`FocusScreen.swift:79`、`GoalsTab.swift:624`、`GoalDetailView.swift:155`）、`badgeGoalFill`（`GoalsTab.swift:669`）、`surfaceNote`（`GoalDetailView.swift:585`）、`brandCheck`（只剩测试 `ColorContrastTests.swift:16-17` 引用，代码里不再有调用方，可删可留）。

  **两页要换掉 `brand` 的位置：** `CalendarTab.swift:155`、`FoldingCalendar.swift:78`、`HeatCell.swift:51,68,105`、`DayContent.swift:86,167,169,264`、`EntrySheet.swift:110`、`ComposerBar.swift:90,110,125,234`、`EditPanel.swift:256,309,393`、`TaskComponents.swift:403,408,449,453`；`brandCheck`：`TaskComponents.swift:478,480`、`SubtaskViews.swift:18,20`。

  **改完变成死代码、规范没列：** `Color.onBrand`（`Theme.swift:16`，调用方全在两页）、`stripBackground`（`Theme.swift:68-72`）、`heatSelectionShadow`（`Theme.swift:75-80`）、`badgeFill` / `badgeText`（`Badge` 默认值改 `surfaceChip` / `goalInkSecondary` 后）、`cardDone`（若采纳 H4 修复）。
- **修复**：DESIGN「Colors」改成两张表：「删除」（上面第一组 + 死代码组）和「只在这两页停用」（第二组）。

### M10. 完成记录面板不能复用 `IdeaActionSheet`，改成自定义面板要补几条行为

- **位置**：DESIGN.md frontmatter `components.entry-sheet`、「Components · 完成记录面板」；EXPERIENCE.md「Information Architecture」完成记录面板行。
- **问题**：
  - `IdeaActionSheet`（`App/Sources/Ideas/IdeaActionSheet.swift:6-180`）绑定 `Idea` 和 `IdeaAction`，原文块是可编辑的 `TextField`，按钮来自 `IdeaRules.actions`，日历用不了。可以照抄的只有自适应高度那一段（19-20、45-55、72-74 行；`onGeometryChange` 回溯到 iOS 16，iOS 17 可用）。
  - 现在的 `EntrySheet`（`EntrySheet.swift:23-50`）有导航栏和「完成」关闭按钮，改成闪念面板样式后没有关闭按钮，只剩下拉。读屏用户可以用双指 Z 手势关闭（系统 sheet 自带），但规范没写。
  - 原文块只写了普通任务的内容（标题、完成时间、截止日、子任务），`.checkIn`、`.goalCompletion`、`.orphanGoalTask` 三种（`EntrySheet.swift:63-69`）写什么没说。`orphanGoalTask` 没有按钮，面板只有一个原文块。
  - 按钮文字「在任务中打开 →」带箭头，读屏标签要去掉箭头，否则会读成「在任务中打开 右箭头」。`CalendarUITests.swift:36` 按标签找「标记为未完成」，标签必须保持原样。
  - 原型第 ⑤ 台的主按钮是固定 `#18201A`、危险按钮是固定 `#D70015`，规范要求 `goal-action` 和 `destructive-text`（深色 `#FF8A80`）。按规范实现即可，原型这里和规范冲突。
- **修复**：原地改写 `EntrySheet`：`ScrollView { VStack { quote; buttons } }`，套 `IdeaActionSheet.swift:45-55` 的自适应高度代码，主按钮 `goalAction` / `onGoalAction`，危险按钮 `surfaceChip` 底 `destructiveText` 字，每个按钮 `accessibilityLabel` 不带箭头。规范补：没有关闭按钮，靠下拉和系统手势；三种目标类条目的原文块沿用现在 `details(for:)` 的文字；`orphanGoalTask` 只有原文块。

---

## 低

### L1. 月统计的数据来源和年份

- **位置**：EXPERIENCE.md「Voice and Tone」第 2、3 行；DESIGN.md「Components · 概览块 · 日历当天」最后一句。
- **问题与修复**：数据现成：`CalendarTab.swift:41` 的 `counts` 字典，按 `visibleMonth`（不是 `selectedDay`）过滤；「最多一天 K 件」= `inMonth.values.max()`。现在的计算在 `FoldingCalendar.swift:164-169`，是 View 里的私有函数。建议挪进 QingCore（H1 里的 `OverviewCard.calendarMonth`），加用例：未开始的月、无记录的月、有记录的月。小字「11月」用 `CalendarFormat.monthTitle(_:now:)`（`CalendarEntry.swift:65`），翻到其他年份时会自动带年份，规范写一句即可。

### L2. 未来日期的「已安排 N 项」重复出现，颜色用的是系统色

- **位置**：DESIGN.md「Components · 完成记录行」；EXPERIENCE.md「State Patterns」未来有安排一行。
- **问题与修复**：概览块大字已经是「已安排 N 项」，`PlannedCard` 的同名小标题（`DayContent.swift:195-199`）要删掉或改成原型里的「已安排」。`PlannedRow` 的优先级颜色用的是系统 `.blue/.orange/.red`（`DayContent.swift:240-247`），改成 `Color.priority(_:)`；圆圈 14pt 改 18pt。

### L3. 页边距 16 改 13，有几处写死的常量要一起改

- **位置**：DESIGN.md「Layout & Spacing」。
- **问题与修复**：`TaskCardBackground` 的 `.padding(.horizontal, 16)`（`TaskComponents.swift:625`）、`taskCard` 的 `listRowInsets` leading 32 / trailing 28（`:650-652`）、`OverviewCardRow` 的 insets 16（`:804`），以及编辑面板放大动画的起点 `frame.insetBy(dx: -16, dy: -10)`（`:328`，依赖卡片内边距）要一起改，否则面板会从偏 3pt 的位置弹出。`DayContent` 里的 16/20 也要改。

### L4. 任务卡上几处颜色规范没写

- **位置**：DESIGN.md frontmatter `components.task-card`、`components.badge`。
- **问题与修复**：专注中倒计时胶囊（`TaskComponents.swift:443-449`，现在 `brand` 底）、子任务全部完成时徽标的 `tint: .brand`（`:403`）没有对应规则。建议倒计时胶囊用 `goalAction` / `onGoalAction`，子任务完成徽标用 `goalInk` 字。

### L5. 已放弃、垃圾桶的「清空」按钮用 `tint` 而不是 `foregroundStyle`

- **位置**：DESIGN.md「Components · 已放弃、垃圾桶」。
- **问题与修复**：工具栏按钮（`SystemListViews.swift:72-74,154-156`）在列表为空时是 `.disabled`。用 `.foregroundStyle(Color.destructiveText)` 会盖掉系统的禁用变灰，禁用时仍显示红色。改用 `.tint(Color.destructiveText)`。

### L6. 辅助功能字号下进度环放在文字上面，需要显式分支

- **位置**：EXPERIENCE.md「Accessibility Floor」第 1 条。
- **问题与修复**：`OverviewCardRow` 用 `AnyLayout` 切换横纵（`TaskComponents.swift:772-787`），子视图顺序固定，纵向时环在文字下面。`AnyLayout` 不能改顺序，要写成 `if isAccessibilitySize { VStack { ring; text; button } } else { HStack { text; ring 或 button } }`。现在辅助功能字号下环里的数字被隐藏（`showsText`，`:785`），规范没说是否保留，建议保留隐藏（数字已在标签里）。

### L7. 「还有 N 项 →」的读屏标签和重复的数字

- **位置**：DESIGN.md「Components · 概览块 · 日历当天」；EXPERIENCE.md「Component Patterns」「还有 N 项 →」。
- **问题与修复**：小字「今天截止的还有 3 项没做完」和按钮「还有 3 项 →」同一个数字连读两遍。按钮读屏标签建议「去任务中心」，数字只在文字部分读一次。现在的标签是「今天截止的还有 N 项没做完，去任务」（`DayContent.swift:274`），整句搬到概览块后要拆开。

### L8. 日历卡是否随页面滚动，原型和代码不一致

- **位置**：DESIGN.md「Layout & Spacing · 日历」；原型 ④。
- **问题与修复**：原型里日历卡放在可纵向滚动的 `.content` 里，会随列表上滚；代码里 `FoldingCalendar` 固定在顶部（`CalendarTab.swift:49-63`）。原型顶栏把月份和「今天」画成白色胶囊按钮，规范没提。建议规范写明「日历卡固定，不随列表滚动；顶栏样式不变」，以代码为准。

### L9. 选中格的外圈会压住「今天」圆点，间隙色应是卡片色

- **位置**：DESIGN.md frontmatter `components.heat-cell.selected` / `today`。
- **问题与修复**：34pt 格子放大 1.12 后约 38pt，再加 2pt 间隙 + 2pt 描边，外缘半径约 23pt，离格子中心 23pt；「今天」圆点在格子下方 3pt 处（`FoldingCalendar.swift:133-136`），离中心约 20pt，今天被选中时圆点会被外圈压住。可以在选中时把圆点下移 4pt，或者把 `rowHeight`（52）加到 56。外圈间隙规定为 `goal-page`，但格子在白色日历卡上，间隙应该用 `card`（深色下 `goal-page` 和卡片差 1.14:1，会多出一道暗圈）。

### L10. 日期写法不一致，去掉 `DayHeader` 后少了标题特性

- **位置**：DESIGN.md「Components」概览块任务中心与日历两条。
- **问题与修复**：任务中心小字是「11月24日 · 周二」（`OverviewCard.dayTitles`），日历是「11月24日 星期二 · 今天」（`CalendarFormat.dayTitle`）。这样定也可以，但规范要明确是有意为之。`DayHeader` 的日期有 `.isHeader` 特性（`DayContent.swift:74`），读屏用户靠标题转子在页面间跳；合并进概览块后建议给概览块加 `.accessibilityAddTraits(.isHeader)`。

### L11. 进度环深色填充写法前后不一

- **位置**：DESIGN.md frontmatter `progress-ring.fill`、「Colors」表格下一段。
- **问题与修复**：frontmatter 只写了 `fill: goal-lime`，正文才说深色用 `#18201A`。正文说「和闪念深色概览块的按钮同一处理」，但闪念按钮深色底是 `goalPage #121411`（`IdeaWall.swift:134`），不是 `#18201A`。两个值对 `#F2F2F2` 都够（14.88 / 16.54），统一成 `ColorTokens.Light.goalInk` 即可，frontmatter 补深色值。

### L12. 深色模式选中的优先级 chip 上色点几乎看不见

- **位置**：DESIGN.md frontmatter `components.chip.priority-dot`。
- **问题与修复**：深色选中 chip 是柠檬绿底，优先级深色值的色点对它只有 1.5-1.8:1（浅色墨底约 3.7:1）。色点是装饰（chip 有「高/中/低」文字），不违反规范；选中时可以隐藏色点，或者接受现状，写进规范即可。

---

## 不需要改的地方（核对过）

- DESIGN 对比度表五行、深浅两列实算全部吻合。
- 热度分档 `HeatLevel`（`CalendarReview.swift:4-21`）就是「0 / 1-2 / 3-4 / 5-7 / 8+」，「第四档 8 件以上」对得上，不用改 QingCore 逻辑。
- 「还有 N 项 →」的跳转用现有 `openTaskCenter` 环境值（`CalendarTab.swift:17,116`），不用新增导航。
- SF Pro Rounded 用 `.fontDesign(.rounded)` 或 `.system(design: .rounded)`，代码里已有先例（`IdeaWall.swift:78`、`GoalsTab.swift:398`），iOS 17 可用。
- `project.yml` 不用改。
