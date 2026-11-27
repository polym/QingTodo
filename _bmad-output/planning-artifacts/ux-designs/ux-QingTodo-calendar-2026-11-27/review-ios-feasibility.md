# iOS 可行性评审：日历交互统一（DESIGN.md / EXPERIENCE.md）

评审基于分支 `claude/calendar-interaction-ux-256b5d`（已 rebase 到含 2c3a029 的 main）。部署目标 iOS 17.0（`project.yml:5`），Widget 扩展 18.0。路径都相对仓库根。

## 总体结论

规范可以在现有代码上实现，不需要换架构。但有 5 条要先在规范里定下来、或者照规范的写法做不出来：

1. 带「查看」「去任务」按钮的离开提示，现有的 `LeaveHint`（只返回字符串）、`showHint`（没有按钮）、`EditPanelPresenter.close`（只给未完成任务出提示）都撑不住。规范写的「给 `TaskPage` 加 `.calendar`」解决不了这个问题，反而会让 `TasksTab` 编译失败。
2. 面板里先取消完成、再勾回来，`completedAt` 会被改成现在，过去那天的记录悄悄跑到今天。
3. 面板里勾选和取消勾选：什么时候出提示、现在取消勾选没有撤销，规范和代码对不上。
4. 读屏「月历卡加 adjustable 翻周」做不成：卡片要变成单个读屏元素，里面每个格子的读屏信息就没了。
5. 把「上个月」「下个月」写成标题的 `accessibilityInputLabels`，语音控制喊「上个月」实际会展开或收起月历。

工作量估计：月历和格子 1 天，编辑面板接入和提示 1.5 天，习惯月历 0.5 天，测试 1 天。

| 严重度 | 数量 |
|---|---|
| 阻断 | 0 |
| 高 | 5 |
| 中 | 10 |
| 低 | 11 |

---

## 高

### H1 带按钮的离开提示：现有机制撑不住，`TaskPage.calendar` 方案有问题

- 位置：EXPERIENCE.md:43-54、:68；`QingCore/Sources/QingCore/LeaveHint.swift:4-7, 13-37`；`App/Sources/Tasks/EditPanel.swift:15-35`；`App/Sources/Tasks/TaskComponents.swift:16, 160-187, 212-238, 678-711`；`App/Sources/Tasks/TasksTab.swift:38-45`
- 问题：
  - `CompletionFeedback` 只有两种提示：`pendingUndo` 加固定的「撤销」，或者 `showHint` 不带按钮。`ToastSlot` 和 `UndoToastOverlay` 都把按钮文字写死成 `canUndo ? "撤销" : nil`。「查看」「去任务」没地方放。
  - `EditPanelPresenter.close` 只在 `task.status == .open` 时调 `LeaveHint.afterEdit`。规范表里「勾完成」「取消完成」这两行，前一行关面板时状态是 completed，后一行到期日没变（`afterEdit` 返回 nil），所以都不会出提示。presenter 只存了 `originalDue`，没存打开时的状态和 `completedAt`。
  - 「查看」要调 `CalendarTab` 的私有方法 `select(_:)` 和 `setOpen(false)`，presenter 拿不到。
  - 给 `TaskPage` 加 `.calendar` 后：`TasksTab.swift:38` 的 `switch page` 不再穷尽，编译失败；`LeaveHint.message` 里 `.calendar` 会走 task center 的分支，返回「在日历中查看」；`TaskPage` 本身写的是「任务 Tab 的两个页面」，还被 `ComposerBar` 和 `ComposerRules.defaultDue` 用着。
- 最小修复：
  1. `CompletionFeedback`：把 `pendingUndo` 换成 `pendingAction: (title: String, run: () -> Void)?`，新增 `show(_:action:)`；`canUndo` 改成 `actionTitle != nil`。两个 toast 视图改用 `feedback.actionTitle`。`CalendarTab.swift:81-83` 的「撤销」读屏动作只在按钮是撤销时生效。
  2. 不加 `TaskPage.calendar`。给 `EditPanelPresenter.open` 加一个可选参数 `onClose: ((Snapshot) -> Void)?`，`Snapshot` 记打开时的 status、dueDate、completedAt。日历在这个回调里决定出哪条提示，presenter 的 `LeaveHint` 分支只在没传回调时走。
  3. 去向判断放进 QingCore，写成纯函数 `CalendarLeaveHint.after(from:to:now:) -> Kind?`（moved(day) / toTaskCenter / toInbox / completedToday / reopened），配一个单测文件。文案和按钮在 App 层拼。
- 规范要改的：EXPERIENCE.md:68 不要写死「`TaskPage` 加 `.calendar`」，改成「日历自己决定关闭后的提示」。

### H2 先取消完成、再勾回来，会覆盖原来的完成时间

- 位置：EXPERIENCE.md:70、Flow 2（:130-133）；`App/Sources/Tasks/EditPanel.swift:208-213`；`QingCore/Sources/QingCore/TaskRecord.swift:43-62`；`App/Sources/Tasks/TaskComponents.swift:18-22`
- 问题：取消勾选调 `task.reopen()`，`completedAt = nil`。再勾选走 `feedback.complete`，也就是 `complete(at: .now)`。结果昨天的记录跑到今天，关面板时状态和打开时一样，没有任何提示。任务 Tab 也是同一段代码，但那里只能打开「今天已完成」的任务，影响小；日历能翻到任意过去的日子，这种误点会真实发生。
- 最小修复：presenter 记下打开时的 `completedAt`。面板里勾选时，如果任务打开时就是已完成，用 `task.complete(at: original)` 恢复原时间，不用 now。规范补一句：「面板里取消再勾回，仍记在原来那天，不出提示」。

### H3 面板里勾选、取消勾选：提示时机没定，取消勾选现在没有撤销

- 位置：EXPERIENCE.md:43、:50-51、:116、:132；`App/Sources/Tasks/EditPanel.swift:111, 208-213`；`App/Sources/Tasks/TaskComponents.swift:18-22, 79-87`
- 问题：
  - 规范说「关闭编辑面板时」才出提示。但勾完成现在会马上出「已完成 · 撤销」，显示在面板自己的 `ToastSlot` 里。按规范，关面板后还要再出一条「完成了，记在今天 · 撤销」，一次操作两条提示。
  - 取消勾选是直接 `task.reopen()`，没有 toast，也没有撤销。现成的 `feedback.reopen(task)`（`CalendarUndoTests` 已测过撤销能恢复原时间）没用上。
  - 测试表（:116）写的是「点勾选框 → 点 `panelDone` → 再找撤销提示」，没说撤销提示是在面板里出现还是关掉后出现。
- 最小修复：规范二选一。
  - A：日历里点勾选框时什么都不提示，关面板时按 H1 的快照出一条提示。
  - B：点勾选框时马上出提示（取消勾选改走 `feedback.reopen`，勾选文案改成「完成了，记在今天」），关面板时不再重复。

  B 改动更小，也和任务 Tab 一致。选 B 的话，EXPERIENCE.md:43 改成「勾选和取消勾选的提示在点的那一刻出现」。

### H4 「收起时月历卡加 adjustable 翻周」做不成

- 位置：EXPERIENCE.md:104；`App/Sources/Calendar/FoldingCalendar.swift:24-74, 138-157`
- 问题：`accessibilityAdjustableAction` 只对读屏能聚焦的单个元素生效。月历卡是一个容器，里面每个格子都是独立按钮，带 `calendarDay` 标识、「已安排 N 项」的值和选中状态。要让卡片能调整，就得把它合成一个元素，这样格子的读屏信息（规范 :106 要求保留）没了，UI 测试也找不到 `calendarDay`。
- 最小修复：adjustable 只放在标题上，按状态切换：收起时上滑、下滑翻周，展开时翻月。读屏读出来的值跟着变（「11月第4周」/「11月」）。:103 和 :104 合成一条。

### H5 把「上个月」「下个月」写成标题的输入标签，语音控制会触发展开或收起

- 位置：EXPERIENCE.md:103；`App/Sources/Calendar/CalendarTab.swift:150-162`
- 问题：`accessibilityInputLabels` 只是给元素起别的名字，语音控制喊「轻点上个月」会执行标题按钮本身的动作，也就是展开或收起。语音控制也没法触发 adjustable。箭头去掉以后，语音控制和切换控制没有明确的翻月办法。
- 最小修复：标题上加两个自定义动作 `.accessibilityAction(named: "上个月")` 和 `.accessibilityAction(named: "下个月")`。读屏的动作转子和切换控制菜单都能用。不加这两个 input label。

---

## 中

### M1 编辑面板接入日历：没有冻结当天内容，行也没传 `sourceFrame`

- 位置：EXPERIENCE.md:82；`App/Sources/Calendar/DayContent.swift:72-203`；`App/Sources/Calendar/CalendarTab.swift:104-126`；对照 `App/Sources/Tasks/TaskComponents.swift:339-341, 392-398`、`App/Sources/Tasks/TaskCenterView.swift:130-132, 164-167`
- 能直接用的：`EditPanelPresenter` 在 `RootView.swift:9, 25, 34` 注入，盖在 `TabView` 外面，日历 Tab 本来就在它的环境里（`FocusController` 也在）。它是 overlay，不是 presentation，所以和日历的 `.sheet(item:)`、`NavigationStack` 不冲突。日历 Tab 只需要 `@Environment(EditPanelPresenter.self)`，然后 `open(task, …, feedback: feedback)` 传日历自己的 `feedback`。这样关面板后，提示由日历的 `UndoToastOverlay` 显示。
- 问题：
  - `EntryRow` 和 `PlannedRow` 都没量自己的位置，`sourceFrame` 是 nil，面板只会淡入淡出，没有从卡片放大的效果。
  - 日历直接从 `@Query` 实时算每天的内容。面板开着时改了日期或者取消完成，背后那一行马上消失；关面板时缩回去的目标位置已经空了。任务 Tab 用 `frozenGroups` 冻结列表，避免了这个问题。
  - `PlannedRow` 现在不能点：不是按钮，没有读屏提示。
- 最小修复：照 `TaskRow` 的写法，用 `GeometryReader` 记下行在全局坐标里的位置，点的时候写进 `editPanel.sourceFrame`。`CalendarTab` 在打开面板时存一份当天 entries/planned 的快照，`editPanel.task?.id` 变成 nil 时清掉。`PlannedRow` 改成 Button，加读屏提示「打开详情」，正在编辑的行降到 15% 不透明度。

### M2 收起时按周横滑：规范没说要不要跟手，边界规则不完整

- 位置：EXPERIENCE.md:62、:90-95；`App/Sources/Calendar/FoldingCalendar.swift:28-42, 65-72`；原型 `calendar-compare.html:489`
- 分析：原型的做法是把选中日 ±7 天，不是按周分页滚动。最省事的实现也是这样：在现有的 `DragGesture.onEnded` 里加一个横向分支，只在 `!isOpen` 时生效，横向位移大于竖向且超过 30pt 时调 `onSelect(selectedDay ± 7)`。收起时月份的 `ScrollView` 是 `scrollDisabled` 的，横向拖动不会被它抢走，和下面按天分页的 `ScrollView` 也不重叠。展开时横向滑动还是交给按月分页的 `ScrollView`，所以要加 `!isOpen` 判断，防止同一次滑动既翻月又翻周。方向都在拖动结束时判断，和现在的竖向逻辑一致，不冲突。
- 问题：这样做手指拖动时周条不跟着动，松手后周条直接换掉。要跟手，就得在收起时换成一个按周排的分页 `ScrollView`（约 110 页），还要和 `visibleMonth` 双向同步，工作量大约多一倍。另外，规范只说「到 12 个月边界就停住」，没说下一周只有一部分在范围内、但同一个星期几超出范围时怎么办。
- 最小修复：规范写明「松手后整周换掉，用 `.transition(.push(from:))` 滑入（iOS 17 可用）；减少动态效果时淡入淡出；同一个星期几超出范围就不动」。

### M3 月历展开时，按天滑动跨月后月历不跟着翻

- 位置：EXPERIENCE.md:63-65；`App/Sources/Calendar/CalendarTab.swift:89-93, 206-215`
- 问题：`followSelectedMonth` 里有 `guard !isOpen`。以前点一下日期月历就收起，所以没问题。现在月历会一直开着，用户在下面按天滑到下个月 1 号，上面还停在本月，选中的日子在月历上看不到。
- 最小修复：规范二选一：「展开时按天滑动跨月，月历跟着翻（有动画）」，或者「不跟」。建议跟，代码上就是去掉这个 guard，展开时加动画。

### M4 减少动态效果时「翻月淡入淡出」，分页 ScrollView 做不到

- 位置：EXPERIENCE.md:107；`App/Sources/Calendar/FoldingCalendar.swift:37-38`
- 问题：手指滑动翻月，用的是系统分页滚动，跟着手指走，没法换成淡入淡出。
- 最小修复：规范限定范围：只有程序触发的翻页（读屏 adjustable、「查看」「今天」）用 ≤0.2s 淡入淡出，手指拖动保持系统行为（HIG 允许，因为是用户直接操作）。

### M5 「改到今天或更早」的文案写死「今天」

- 位置：EXPERIENCE.md:48；`App/Sources/Tasks/EditPanel.swift:301-305`
- 问题：面板里的 `DatePicker` 没有限制范围，可以选过去的日期，这时提示「已移到今天」是错的。
- 最小修复：改成「已移到 {dayLabel}，在任务中处理」，今天时用「今天」；或者在日历里打开的面板把日期限制为 `in: today...`。

### M6 同一次编辑里几种变化叠加时，提示怎么选没写

- 位置：EXPERIENCE.md:45-54
- 问题：取消完成后又改了截止日期（Flow 2 之后很自然的一步）；勾完成之前先改了日期；改日期之后又删除。这些情况规范的表里都没有。
- 最小修复：加一条优先级：删除或放弃 > 状态变化（完成、取消完成）> 日期变化。H1 的纯函数按这个顺序判断，并补单测。

### M7 提示显示时长和现有常量冲突，适用范围不清

- 位置：EXPERIENCE.md:108；`QingCore/Sources/QingCore/UndoToast.swift:6-10`；`App/Sources/Tasks/TaskComponents.swift:178-208`
- 问题：现在撤销提示 3 秒，离开提示 2 秒，读屏或切换控制开着时 30 秒。规范要 5 秒，并且「读屏开着时不自动消失」，但没说只在日历，还是全 App。2 秒放一个「查看」按钮也太短。
- 最小修复：规范写明「带按钮的提示 5 秒，只在日历」，或者「全 App 统一」。实现上给 `UndoToast` 加一个 `withActionDuration = 5`。「不自动消失」需要在 `dismissWhenExpired` 里加分支，并且和父规范 30 秒的条款对齐。

### M8 新能力「打卡改时间」和「不支持改完成日期」的说法冲突，日历没有衔接

- 位置：EXPERIENCE.md:34、:39、:69；DESIGN.md:32-34；`App/Sources/Goals/GoalDetailView.swift`（2c3a029 新增的 `CheckInTimeSheet`，`.sheet(item: $movingCheckIn)`）；`App/Sources/Models/TaskStore.swift` 里的 `moveCheckIn`（会同时改生成任务的 `completedAt` 和 `dueDate`）；`docs/spec-goal-progress.md:35-36`
- 问题：
  1. 「不支持改完成日期」现在只对普通任务成立。计数目标的打卡可以从 完成记录面板 →「在目标中打开」→ 左滑「改时间」改到别的日子，日历上那条记录就换了一天。规范要写清楚范围。
  2. 从日历推进去的目标详情里改了时间，撤销提示属于 `GoalDetailView` 自己的 `feedback`。返回日历后，当天那条记录直接没了，没有任何提示说它去了哪天。
  3. `CheckInTimeSheet` 的图形日期选择器没设 tint，用的是 `AccentColor` 资源（浅色 `#B83A15`，深色 `#FF8A5C`），跟规范要统一的 accent（浅色 `#F25A2C`）不是同一个橙色。DESIGN.md:34 只列了编辑面板和输入条两处。
- 最小修复：规范 :39 改成「普通任务不支持改完成日期；目标打卡改时间在目标详情里改」。`date-picker.tint` 补上「改打卡时间」面板，代码加 `.tint(Color.goalAction)`。返回日历后不提示，算可以接受的已知行为，写进规范。（可选，不在本次范围：完成记录面板直接给「改时间」，复用 `CheckInTimeSheet`，保存后出「已改到 X · 查看」。）

### M9 习惯月历：去掉箭头后没有读屏替代，手势放在 List 里要小心

- 位置：DESIGN.md:26-31；EXPERIENCE.md:37、:71；`App/Sources/Habits/HabitDetailView.swift:36-41, 77-90, 126-129`
- 问题：
  - Accessibility Floor 只给日历 Tab 的标题加了 adjustable，习惯月历去掉箭头后，读屏和切换控制都没法翻月。
  - 月历在 `List` 的一行里，又在 `NavigationStack` 中：用 `.gesture` 会抢走竖向滚动；往右滑从屏幕左边缘开始，会被系统当成返回手势。
  - 规范没写最早能翻到哪个月（现在不限）。
- 最小修复：标题加 adjustable 和「上个月」「下个月」自定义动作（同 H5）。手势用 `.simultaneousGesture(DragGesture(minimumDistance: 20).onEnded { … })`，只在横向位移占主导时调现有的 `shiftMonth`，不改成分页 ScrollView，这样不需要定下限。标题改用 `CalendarFormat.monthTitle`。

### M10 测试标识符表说「不用改」，但有些测试会失败

- 位置：EXPERIENCE.md:110-117
- 问题：
  - `App/UITests/ModulesUITests.swift:33`：在等 `calendarToday` 出现。按 :66，刚启动时选中的就是今天、看的也是本月，「今天」按钮是隐藏的，这条测试会失败。
  - `App/UITests/CalendarUITests.swift:57`：找「上个月」按钮，箭头已删（表里写了）。
  - `CalendarUITests.swift:62`：断言点了日期后月历收起，新行为正好相反（表里没写）。
  - `CalendarUITests.swift:64`：点「今天」按钮，这时它是隐藏的，会失败（表里没写）。
  - `CalendarUITests.swift:35-38`：「标记为未完成」按钮不存在了（表里写了）。新流程里勾选框的读屏标签是「恢复：交物业费」（`TaskComponents.swift:506`）。
- 最小修复：
  - `ModulesUITests` 改成等 `calendarTitle`。
  - `testUnfoldMonthAndPickADayFoldsItBack` 改名为 `…KeepsItOpen`：点日期后断言 `calendarMonthSummary` 还在；对月历卡 `swipeLeft()` 后，断言 `calendarTitle` 的 label 变了，这时「今天」出现，点它之后断言月历收起并选中今天。
  - 表里的「对 `calendarTitle` 做 adjustable」去掉。XCUITest 在 iOS 上没有稳定触发 adjustable 的接口，用横向滑动代替。

---

## 低

| # | 位置 | 问题 | 最小修复 |
|---|---|---|---|
| L1 | DESIGN.md:43；`QingCore/Sources/QingCore/ColorContrast.swift:36, 97` | `textSecondary` 本来就等于 `goalInkSecondary`，「统一到 ink-secondary」实际不用改代码 | 规范注明不用改，代码里改用 `goalInkSecondary` 只是为了名字一致 |
| L2 | EXPERIENCE.md:54、:70；`LeaveHint.swift:40`；`EntrySheet.swift:57`；`TaskComponents.swift:137-138` | `LeaveHint.dayLabel` 不是 public，App 层用不了。「完成于」在完成记录面板里没有星期（`CalendarFormat.dateTime`），面板里却要带「周五」。`CompletionFeedback.move` 里又手写了一遍带星期的格式 | 在 `CalendarFormat` 加 `dayLabel(_:)`（"12月3日 周四"）和 `dayLabelTime`，三处共用；完成记录面板要不要也加星期，规范定一下 |
| L3 | DESIGN.md:26-30；`HeatCell.swift:20, 30-33, 72-76` | 习惯月历直接用 `HeatCell` 不合适：未来日期的数字用 ink 而不是 ink-secondary；「区分颜色」打开时会多显示一个数量；去掉加粗后 `isSelected` 参数没用了 | 给 `HeatCell` 加 `level` 覆盖参数和 `isDimmed`，删掉 `isSelected`；习惯打卡传 `.top` |
| L4 | DESIGN.md:34、:54；`EditPanel.swift:307-308`；`ComposerBar.swift:107`；`Theme.swift:206` | 系统日期选择器选中日用白字。`Theme.swift:206` 的注释写着白字在 accent 上对比度只有 2.85，浅色模式也要检查，规范的开放问题只提了深色 | 开放问题补上浅色模式；删掉 `EditPanel.swift:307` 的 ponytail 注释 |
| L5 | `App/UITests/GoalsUITests.swift:474` | 删掉 `TaskDetailView` 后，`detailTitle` 永远不存在，这条断言什么都测不到 | 改成断言 `editPanel` 不存在 |
| L6 | `CalendarTab.swift:5-8, 73-80, 243-252`；`EntrySheet.swift:6-10, 68-75, 88-90` | 删掉 `TaskDetailView` 后会留下死代码：`CalendarRoute.task`、`EntrySheetAction.openTask`、完成记录面板里 `.task` 的详情和按钮、`runPendingAction` 里撤销的 `.task` 分支。`OptionalDateRow` 是 private 的，只在 `TaskDetailView.swift` 里，可以一起删。`SubtaskSection` 还被 `GoalDetailView.swift:57` 用着，要保留 | 一起删；`docs/spec-subtasks.md:74` 和 `BACKLOG.md:51` 是历史记录，不用改 |
| L7 | `QingCore/Sources/QingCore/OverviewCard.swift:95-112`；`App/Sources/Calendar/DayContent.swift:49-59`；`QingCore/Tests/QingCoreTests/OverviewCardTests.swift:152-153` | 过去日子的过期提示：`CalendarReview.dueOpenCount` 不用改，注释已经写了「过去和今天」。要改 `OverviewCard.swift:109`，过去的日子出「当天截止的还有 N 项没做完」；`DayContent` 的 guard 改成 `!isFuture`，过去日子的按钮文字用「去任务」。`OverviewCardTests:153` 会失败 | 按上面改，并把测试 :153 改成断言新文案；规范 sources 里 `CalendarReview` 只作参考 |
| L8 | EXPERIENCE.md:78 | 过去的日子有过期任务、又没有完成记录时，列表写「休息也是一种安排。」，和上面「还有 N 项没做完」语气冲突 | 这种情况不显示空状态文案，或者换一句 |
| L9 | EXPERIENCE.md:47 | 「查看」跳到超出 12 个月范围的日子时，按天分页里没有那一页，选中的日子和显示的页对不上 | 超出范围时不带「查看」按钮 |
| L10 | EXPERIENCE.md:117；`ToastView`（`TaskComponents.swift:691, 697`） | 提示按钮的标识符统一叫 `undo`；文字的标识符在没按钮时叫 `leaveHint`，有按钮时叫 `toastMessage`。新测试找「查看」按钮时，规范没给标识符 | 规范定下来：按钮叫 `toastAction`，现有的 `undo` 保留给撤销 |
| L11 | EXPERIENCE.md:117；`TaskActions.swift:49-55` | 新的改日期 UI 测试如果用「下周一」：周日跑的时候下周一就是明天，结果取决于哪天跑 | 测试先设成「明天」，再改成「下周一」，用代码算出预期文案；周日跳过或换个预设 |

---

## 逐项核对结论

- **编辑面板从日历打开**：注入和环境都现成，和日历的 sheet、NavigationStack、UndoToastOverlay 不冲突。要补的是 `sourceFrame`、冻结当天内容、`PlannedRow` 能点（M1），以及 H1 说的关闭回调。
- **离开提示**：见 H1、H3、M5-M7、L10。估计改动：`CompletionFeedback` 和两个 toast 视图约 30 行，QingCore 新增纯函数和测试约 80 行，日历接入约 60 行。
- **已完成任务显示「完成于」**：在 `EditPanel.dateSection` 外面加 `if isOpenTask { dateSection } else { 完成于那一行 }`。`@Bindable` 会让取消勾选后截止日期那一节自动出现。任务 Tab 里会打开已完成任务的地方：`TaskCenterView` 的「今天已完成」（约 :78）和收集箱 `TaskListView.openPanel`。`completedAt` 的问题见 H2。
- **删除 `TaskDetailView` 和 `OptionalDateRow`**：除了 `CalendarTab.swift:76` 没有别的代码引用。附带要清的死代码见 L6，失去意义的测试见 L5。
- **月历**：按周滑见 M2，展开状态跟随见 M3，点格子不收起就是删掉 `CalendarTab.swift:190-197` 里的 sleep 和收起；箭头、小横条、图例直接删；格子下方共用一个位置，就是把 `SelectionBar` 换成一个同时管短线和灰点的视图，再删掉 `HeatCell.swift:41-49` 的角标；读屏见 H4、H5。
- **习惯月历**：见 M9、L3。
- **DatePicker tint**：要改三处（编辑面板、输入条、改打卡时间面板），见 M8、L4。
- **测试**：UI 测试见 M10、L5、L11；单测要改 `OverviewCardTests:153`，新增日历提示纯函数的测试，`CalendarUndoTests` 不用改。
