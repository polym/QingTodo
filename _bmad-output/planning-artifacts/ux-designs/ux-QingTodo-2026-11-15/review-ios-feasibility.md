# iOS 实现可行性评审：任务页改版（DESIGN.md / EXPERIENCE.md / mockups/task-page.html）

评审对象：`DESIGN.md`、`EXPERIENCE.md`、`.memlog.md`、`mockups/task-page.html`
对照代码：`App/Sources/Tasks/*`、`App/Sources/Models/*`、`App/Sources/Calendar/CalendarTab.swift`、`App/Sources/RootView.swift`、`QingCore/Sources/QingCore/*`、`App/UITests/*`、`docs/adr/*`、`BACKLOG.md`
平台：`project.yml` 部署目标 iOS 17.0，Swift 6，iPhone 竖屏。路径下文均相对仓库根目录。

## 总体结论

**有条件可行。** 视觉和交互方向都能用 SwiftUI 原生组件在 iOS 17 上做出来，不需要引入第三方库。但当前规范有两处会直接导致返工或数据问题，必须先改规范再开工：

1. 规范要删掉 `TaskDetailView` 和 `QuickAddSheet`，同时又说日历 Tab“沿用现有页面”，而日历页正依赖这两个组件；后天及以后的任务又只能在日历里看到，删掉后这些任务就没有地方编辑。
2. 数据迁移的描述没有覆盖 `TaskList.tasks` 的级联删除和 `deletedWithList` 标记，按字面实现会丢任务，或让垃圾桶里的任务变成不可见。

另外，“卡片从 List 行放大浮起到屏幕中间、背景模糊覆盖标签栏”这一条，用 `matchedGeometryEffect` 直接实现风险高。建议改成“记录卡片位置 + 自定义缩放转场”，并把面板放在 `RootView` 层，外观不变。

按严重程度统计：严重 2，高 5，中 11，低 7。

---

## 严重（Critical）

### C1. 删除 TaskDetailView / QuickAddSheet 与日历 Tab 冲突

- **位置**：EXPERIENCE.md「Information Architecture」删除列表、「日历 Tab · 沿用现有页面」；`App/Sources/Calendar/CalendarTab.swift:51-64`（`AddButton` + `QuickAddSheet` + `navigationDestination` 到 `TaskDetailView`），`:156-158`（`ExpandableTaskRows`、`listName`）。
- **问题**：日历页用的就是要删除的整页详情和快速添加 sheet。规范又规定后天及以后的任务只在日历里查看，所以日历是这些任务唯一的编辑入口。按规范删除会编译失败；只在任务 Tab 内删除，又会让两个 Tab 的编辑方式不一致，和“新建修改都要跳页面”这个原始问题矛盾。
- **修复**：在规范里二选一并写明。
  - 方案 A（推荐）：编辑面板做成共享组件，挂在 `RootView` 层，任务 Tab 和日历 Tab 都用它；日历的新建本期保留 `QuickAddSheet`（按选中日期），后续再换输入条。`TaskDetailView` 在日历接入面板后再删除。
  - 方案 B：本期只改任务 Tab，日历保留 `TaskDetailView` 和 `QuickAddSheet`，删除列表里去掉这两项，在 Open Questions 里记录不一致。

### C2. 清单合并迁移会触发级联删除，垃圾桶任务会“消失”

- **位置**：EXPERIENCE.md「数据迁移」；`App/Sources/Models/Models.swift:29`（`@Relationship(deleteRule: .cascade, inverse: \TaskItem.list)`）、`:112`（`deletedWithList`）；`QingCore/Sources/QingCore/TrashRules.swift:27-31`（`looseTasks` 排除 `deletedWithList == true`）；`App/Sources/Models/TaskStore.swift:224-243`（删除/恢复清单）、`:264-267`（按清单的 `deletedAt` 清理）；`App/Sources/QingTodoApp.swift:19`。
- **问题**：
  1. 删除 `TaskList` 会级联删除仍挂在它下面的任务。如果“移到收集箱”和“删除清单”顺序不对，或者某个任务漏改了关系，任务会被物理删除。
  2. 已删除清单里的任务带着 `deletedWithList = true`。清单删掉后，垃圾桶的“任务”分区仍然按 `looseTasks` 把它们过滤掉，于是这些任务在垃圾桶里看不到，30 天后被静默清理，用户无法恢复。
  3. 被合并任务的 `sortOrder` 是按原清单各自编号的，和收集箱现有任务会重复，“自定义”排序下的顺序不可预测。
  4. 规范没说迁移什么时候、跑几次。如果用 UserDefaults 标记“只跑一次”，以后开 CloudKit 同步时，其他设备传来的旧清单不会被合并（ADR 0002 要求模型为同步做好准备）。
  5. 只要“添加清单”入口还在，每次启动都跑的迁移会把用户新建的清单合并掉。
- **修复**（写进规范，并在 `App/Tests/TaskStoreTests.swift` 里覆盖）：
  - 新增 `TaskStore.mergeUserListsIntoInbox(in:)`，在 `QingTodoApp.init` 里 `ensureInbox` 之后调用。条件是“存在 `kindRaw == "user"` 的清单”（含已删除的），每次启动都检查，天然幂等，不用标记位。`kind == .goals` 的隐藏目标清单不能动。
  - 顺序：按清单 `sortOrder`、再按任务 `sortOrder`，把任务追加到收集箱末尾，重新编号 `sortOrder = inbox.max + 1...`；设 `task.list = inbox`；对 `deletedWithList == true` 的任务改成 `deletedWithList = false`，保留 `deletedAt`（这样它们作为单独删除的任务出现在垃圾桶，原删除时间不变，符合规范）；`context.save()`；再确认 `(list.tasks ?? []).isEmpty` 后才 `context.delete(list)`，最后再 save。
  - 物理删除空清单和 ADR 0002“删除一律软删除”字面冲突。清单已空，物理删除没有数据损失，但要在新 ADR 里写明这是一次性的结构迁移。
  - 迁移切片必须同时去掉“添加 / 管理 / 编辑 / 删除清单”入口（见切片 23）。
  - 测试用例：普通清单、已删除清单（含 `deletedWithList` 和单独删除的任务）、含子任务的任务、已完成和已放弃任务、目标清单不受影响、重复执行结果不变、合并后 `sortOrder` 唯一。

---

## 高（High）

### H1. 编辑面板：从 List 行做 matchedGeometryEffect 不可靠，且盖不住标签栏

- **位置**：EXPERIENCE.md「编辑面板」「编辑中」「Interaction Primitives」；DESIGN.md「Elevation & Depth」；`App/Sources/Tasks/TaskCenterView.swift:40-84`、`App/Sources/Tasks/TaskListView.swift:46-73`（都是 `List`）；`App/Sources/RootView.swift:9-15`。
- **问题**：
  1. List 行是 UICollectionView 的复用单元。行滚出屏幕或被复用时，`matchedGeometryEffect` 的源会消失或拿到错的位置；左滑露出按钮时行有偏移；部分配置下单元会裁剪越界内容，放大的过渡帧会被切掉。
  2. 原型里模糊层覆盖了整个屏幕，包括标签栏。挂在 `TasksTab` 内部的 overlay 盖不住 `TabView` 的系统标签栏。用 `fullScreenCover` 能盖住，但 `matchedGeometryEffect` 不能跨越 presentation 边界。
  3. “缩回原卡片的位置”在几种常见情况下没有目标：在收集箱里设了日期（任务离开收集箱）、在任务中心把日期改到后天（任务离开任务 Tab）、在“按优先级”排序下改了优先级（卡片换位置）、在面板里勾选完成（卡片移到已完成分组）。
  4. iOS 18 的 `.navigationTransition(.zoom)` 只适用于 push 和 sheet，并且部署目标是 iOS 17，用不上。
- **修复**：
  - 面板做成共享组件，挂在 `RootView` 的 `TabView` 外层 overlay（`ZStack`），这样能盖住标签栏。状态用一个 `@Observable` 的 `EditPanelPresenter` 放进 environment。
  - 卡片用 `.anchorPreference(key:value: .bounds)`（或 `onGeometryChange` 的 iOS 17 兼容写法 `GeometryReader` + `.global` frame）上报位置。打开时记下 frame，面板用 `scaleEffect` + `offset` 从这个 frame 弹到中间；关闭时再取一次当前 frame，取不到就淡出。外观和原型一致，但不依赖 `matchedGeometryEffect` 在复用单元里的行为。
  - 面板打开期间“钉住”这张卡：仿照 `CompletionFeedback.fadingIDs`（`TaskComponents.swift:12`）加一个 `editingID`，让查询在关闭前继续保留这一行；关闭动画结束后再让它离开，并按 C 节的提示规则给出“已安排到 11月16日”。
  - 列表 `.scrollDisabled(true)`，背景 `.blur(radius: 8)` 加暗色遮罩，或在 overlay 里用 `.ultraThinMaterial`。

### H2. 子任务内联展开和新卡片外观不兼容

- **位置**：EXPERIENCE.md「任务卡 · 子任务展开箭头保留」；原型没有画展开状态；`App/Sources/Tasks/SubtaskViews.swift:79-114`（子任务和输入框是 List 的独立行）；`docs/spec-subtasks.md` 第 79 行、用户故事 34（子任务行要能单独左滑删除）。
- **问题**：现在每个子任务是独立的 List 行，所以能单独左滑。新设计里卡片是一个圆角渐变块，独立行会把卡片切成几段，看起来像几张卡。把子任务塞进同一行又会失去单独左滑删除，违反子任务规范。
- **修复**：保留独立行，用 `listRowBackground` 画分段卡片：父任务行用上圆角，子任务行用无圆角的同色背景，输入框行用下圆角；渐变只画在父任务行，子任务行用白色或 tint 纯色。阴影只加在整组外框，或者展开时去掉阴影。这个视觉要补进 DESIGN.md，并补一张展开状态的原型。

### H3. “收集箱只放没有日期的任务”和 startDate、ADR 0004 冲突

- **位置**：EXPERIENCE.md「Information Architecture · 收集箱」；`QingCore/Sources/QingCore/TodayQuery.swift:28`、`:94`（今天和明天也看 `startDate`）；`App/Sources/Tasks/TaskDetailView.swift:28`（开始日期）；`docs/adr/0004-today-and-completed.md`；`App/Sources/Tasks/TaskListView.swift:22-27`。
- **问题**：
  1. 规范只说“截止日期”。一个只有 `startDate = 今天`、没有 `dueDate` 的任务，会同时出现在任务中心和收集箱；只有未来 `startDate` 的任务会出现在收集箱，到日子后又同时出现在两边。
  2. 编辑面板的字段列表里没有开始日期。现有数据里的 `startDate` 变成看不见也改不了，却仍然影响任务中心的分组。
  3. ADR 0004 写的是“清单页”和今天规则，没有“收集箱只放无日期任务”的规则，按 BACKLOG 工作约定第 4 条，与 ADR 冲突时 loop 会停下。
- **修复**：先定规则再开工，推荐“无日期 = `dueDate == nil && startDate == nil`”，或者明确废弃开始日期（面板不显示，迁移时把只有 `startDate` 的任务的 `startDate` 转成 `dueDate` 或清空）。规则放进 QingCore（例如 `InboxQuery.isInInbox(_:)`，排除 `isGoal`），配 `swift test`。新增 ADR 0005 记录：取消用户清单、收集箱的定义、开始日期的去留，并更新 ADR 0003 中“删除清单”相关条目的状态。

### H4. 新颜色达不到项目已有的 AA 标准

- **位置**：DESIGN.md「Colors」「Components · priority-tag / hero-card」；`QingCore/Sources/QingCore/ColorContrast.swift:27-52`（项目约定：token 放 QingCore，不达 AA 就加深）。
- **问题**（用 `ColorContrast.ratio` 的同一公式计算）：
  - 优先级标签是 11pt 白字放在优先级色上：高 `#E5534B` 3.70，中 `#C9771F` 3.42，低 `#3B7DDD` 4.07，都低于正文 4.5。
  - 复选框描边在卡片渐变起点（tint）上：中 `#C9771F` 对 `#FCF0E1` 只有 3.04，几乎踩线；无优先级 `#8A9384` 对白 3.19。
  - 概览卡 12.5pt 白字（原型还加了 0.85 透明度）：`#C99A4A` 2.56，`#3E8C7A` 4.01，`#B9772A` 3.66，都不够。
  - 已完成标题 `#9AA096` 对白 2.68。
  - 次要文字 `#6B7068` 在 tint 上约 4.38 到 4.44，徽章文字略低于 4.5。
- **修复**：标签文字用 4.5 作为门槛。按同一公式算出的候选值：高 `#E03127`（4.53）、中 `#AA651A`（4.58）、低 `#2E74DB`（4.53）、收集箱渐变 `#A26825` → `#956E2C`、任务中心渐变终点 `#398171`；概览卡白字去掉透明度；已完成标题沿用 `textSecondary`（或 `#71786C`，4.56）。这些值要交设计确认后写进 `ColorTokens`，并在 `ColorContrastTests` 里加断言。

### H5. 现有 UI 测试大面积失效，且有一条和新规则直接冲突

- **位置**：`App/UITests/InboxUITests.swift:23-46`（`addTask`、`quickAddField`、`openDrawer`、`drawer.<名称>`）、`:71-81`（`detailTitle` + 导航返回）、`:91-102`；`App/UITests/ModulesUITests.swift:43-51`（`openDrawer`、`openSettings`）；`App/UITests/SubtasksUITests.swift:35-53`；`App/UITests/GoalsUITests.swift:60,131,175`（`navigationBars.buttons.element(boundBy: 0)` 返回）。
- **问题**：
  - 去掉抽屉、FAB、Quick Add sheet、详情页后，几乎所有任务相关测试的 helper 都找不到元素。
  - `testTaskAddedFromTaskCenterAppearsInTaskCenterAndInbox` 断言“任务中心新建的任务也出现在收集箱”，新规则下必须反过来断言它不在收集箱。
  - 导航栏中间换成分段控件后，如果去掉 `navigationTitle`，`app.navigationBars["任务中心"]` 这类断言也会失效。
  - 规范没有给任何新控件的 accessibilityIdentifier，实现者只能猜。
- **修复**：在 EXPERIENCE.md 加一张标识符表，例如 `tasksSegment`（两段用 `segment.center` / `segment.inbox`）、`tasksMore`、`menu.wontDo` / `menu.trash` / `menu.settings`、`composerField`、`composerSubmit`、`composerDate.<today|tomorrow|nextMonday>`、`editPanel`、`panelTitle`、`panelMore`、`heroCard`；`taskRow` / `completedTaskRow` / `completedHeader` / `openCount` / `undo` 保留原值。分段下仍设置 `navigationTitle`（被 principal 控件挡住，但导航栏标识和 VoiceOver 仍可用）。每个切片在删除旧入口时同步改测试，不要攒到最后。

---

## 中（Medium）

### M1. 系统分段控件做不出 DESIGN 里的样式

- **位置**：DESIGN.md「segmented-switch」（`#E2EADB` 轨道、白色胶囊、数字用次要文字色）；EXPERIENCE.md「Accessibility Floor」（要求系统 `Picker(.segmented)`）。
- **问题**：`Picker(.segmented)` 底层是 `UISegmentedControl`，段内文字不能分两种颜色，轨道和圆角只能通过全局 `UISegmentedControl.appearance()` 粗调，而且会影响 App 里其他分段控件。两份文档互相矛盾。
- **修复**：推荐用系统控件，接受“任务中心 4”整段同色，DESIGN 改成系统外观。若坚持自定义胶囊，就自己写一个控件并补齐 `.isSelected` trait、`accessibilityValue`、调整 trait，规范里删掉“用系统 Picker”的说法。

### M2. “各自记住滚动位置”在 iOS 17 的 List 上要特殊处理

- **位置**：EXPERIENCE.md「分段切换」；`App/Sources/Tasks/TasksTab.swift:102-116`（`if/else` 切换内容，切走的视图被销毁）。
- **问题**：用 `if/else` 切换，滚动位置一定丢。`List` 在 iOS 17 没有可用的滚动位置 API（`scrollPosition(id:)` 只用于 `ScrollView`）。
- **修复**：两个页面都常驻，在 `ZStack` 里用 `opacity`、`allowsHitTesting`、`accessibilityHidden` 切换。注意两页各有 `@Query`，成本可接受。

### M3. TasksSelection 和导航结构要重写

- **位置**：`App/Sources/Tasks/TasksTab.swift:6-11`（`TasksSelection` 含 `.list(UUID)`）、`:30-41`、`:44-77`（抽屉）、`:57`、`:118-129`（左边缘手势）；`App/Sources/Tasks/Drawer.swift:60-62`（设置是 sheet）。
- **问题**：规范只说“已放弃、垃圾桶、设置在 ··· 菜单里”，没说它们是 push 还是 sheet，返回后停在哪一段。
- **修复**：`TasksSelection` 换成 `enum TasksSegment { case center, inbox }`；已放弃和垃圾桶用 `NavigationStack` push（返回回到原来那一段），设置保持 sheet（`ModulesUITests` 的关闭断言可以沿用）。`Drawer.swift` 整个删除，`ListEditorSheet`、`ManageListsSheet` 随之删除。`ListKind.user` 保留，用于识别旧数据。push 进去的页面不显示输入条。

### M4. 计数口径没有定义

- **位置**：EXPERIENCE.md「分段切换 · 各带未完成数」「Voice and Tone · 概览卡」；原型 `任务中心 4`、`2/6` 环；`QingCore/Sources/QingCore/TodayQuery.swift:118-121`（“今天已完成”不看日期）；`App/Sources/Tasks/TaskCenterView.swift:90`（现有计数只算逾期 + 今天）。
- **问题**：任务中心的数字算不算明天？“已完成 2 件”是否包含目标生成的打卡任务（它们一定是今天完成的，会抬高完成率）？“今天已完成”包含了今天完成的明天任务和收集箱任务，环的分母（剩余 + 已完成）口径混在一起。“今天的事都做完了”和“今天和明天都没有安排”什么时候显示哪个也没定。
- **修复**：在 QingCore 加 `TaskCenterSummary`（剩余、已完成、逾期、进度），在规范里写清公式。建议：剩余 = 逾期 + 今天；已完成 = 今天完成的非生成任务；分段数字 = 剩余；全部完成文案在“剩余 0 且已完成 > 0”时显示；空文案在“今天、明天、已完成都为空”时显示。

### M5. 编辑面板的键盘、滚动和下滑收起有冲突

- **位置**：EXPERIENCE.md「长内容」「编辑面板 · 下滑收起」「日期 chip · 选日期在面板内展开图形日历」。
- **问题**：面板内是可滚动内容，下滑手势和内部滚动抢手势；图形 `DatePicker` 约 330pt 高，加上键盘后在 iPhone 14 上面板只剩很小的可视区域；标题、备注、子任务三个输入框都会弹键盘，“正在编辑的字段保持可见”需要 `ScrollViewReader` 配合焦点滚动。
- **修复**：下滑只在顶部色条和标题区域生效，或只在内部滚动处于顶部时生效；展开日历时收起键盘；面板用 `ScrollView` + `.scrollDismissesKeyboard(.interactively)`，焦点变化时 `scrollTo`。无障碍按规范做：`.accessibilityAddTraits(.isModal)`、`.accessibilityAction(.escape)`、`@AccessibilityFocusState` 聚焦标题；卡片已离开列表时，焦点回到列表第一项，并写进规范。

### M6. 底部输入条的细节缺口

- **位置**：EXPERIENCE.md「底部输入条」；DESIGN.md「Layout & Spacing」；`App/Sources/Tasks/TaskComponents.swift:89-101`（Toast 写死 `padding(.bottom, 96)`）、`:312-331`、`:353-384`；`App/Sources/Models/TaskStore.swift:307-321`。
- **问题**：
  - 输入条里的“优先级”和“子任务” chip 点了做什么没写（弹菜单？展开一行？新建时就能加子任务？`TaskStore.addTask` 目前只收标题和日期）。
  - “键盘收起时输入条也收起”：点 chip 不会让输入框失焦，但从 Toast 点“撤销”、或切换分段时会，需要定义。
  - 撤销 Toast 的位置会和输入条重叠。
- **修复**：输入条用 `.safeAreaInset(edge: .bottom)` 挂在两页的列表上，它天然位于标签栏上方，键盘弹出时随键盘上移，列表底部留白也由系统处理，不用手算。Toast 改为在输入条上方显示（同样用 inset 或读取输入条高度）。规范补充：优先级 chip 用 `Menu` 单选；“子任务” chip 本期去掉，或定义为“添加后自动展开新任务并聚焦子任务输入框”（可复用 `SubtaskViews.swift:116-125` 的 `expandAndFocus`）。`TaskStore.addTask` 增加 `priority` 参数。

### M7. 完成动画和“今天已完成”分组的默认状态不清楚

- **位置**：EXPERIENCE.md「刚完成 · 移到已完成分组」；原型里已完成卡片是展开显示的；`App/Sources/Tasks/TaskCenterView.swift:17`（`taskCenterCompletedCollapsed` 默认 `true`）；ADR 0004（默认折叠）；`App/Sources/Tasks/TaskComponents.swift:17-26`（300ms）。
- **问题**：已完成分组默认折叠，所以“移到已完成分组”实际上是卡片消失。原型画的是展开状态，实现者不知道该改默认值还是保留。在面板里勾选完成后面板是否收起也没写。
- **修复**：规范写明沿用 ADR 0004 的默认折叠（推荐），原型标注“展开状态示意”。面板里勾选完成：面板保持打开，背后卡片按 `fadingIDs` 流程处理，关闭面板后再离开。

### M8. 放弃、删除的撤销需要新接口，左滑和面板行为不一致

- **位置**：EXPERIENCE.md「编辑面板 · ··· 里有放弃、删除……显示撤销 Toast」；`App/Sources/Tasks/TaskComponents.swift:107-134`（左滑删除、放弃没有撤销）；`App/Sources/Tasks/TaskDetailView.swift:11,43-52`（详情页有自己的 `CompletionFeedback`）。
- **问题**：`CompletionFeedback` 目前只有完成、子任务删除和目标相关的撤销。面板的撤销 Toast 应该显示在所在页面上，而现在每个页面各有一个 `feedback` 实例；面板挂在 RootView 后拿不到页面的实例。同样的放弃和删除，面板里能撤销，左滑却不能。
- **修复**：给 `CompletionFeedback` 加 `trash(_:)`、`markWontDo(_:)`（撤销分别调用 `restore()`、`reopen()`）；面板通过 presenter 拿到打开它的那个页面的 `feedback`。顺手让左滑也走这两个方法，规范里写成统一规则。

### M9. 卡片样式套在 List 行上的左滑观感

- **位置**：EXPERIENCE.md「任务卡 · 左滑、右滑沿用现有规则」；DESIGN.md「task-card」；`App/Sources/Tasks/TaskComponents.swift:107-143`。
- **问题**：卡片要靠 `listRowBackground(Color.clear)`、`listRowInsets`、`listRowSeparator(.hidden)` 加内部圆角背景实现。左滑按钮占满整行高度并贴到屏幕边缘，不跟随卡片的 14pt 边距和 18pt 圆角，和卡片外观会有落差。改用 `ScrollView` + `LazyVStack` 可以完全自定义，但要自己重写左滑，代价太大。
- **修复**：保留 `List`，接受系统左滑按钮的外观，在规范里写明。卡片间距 9pt 用 `listRowInsets` 的上下边距实现，不要用 `listRowSpacing`（它对 plain 样式的分组行为不一致）。复选框保持 44pt 热区（`TaskComponents.swift:194` 的做法）。

### M10. 收集箱的排序菜单和左滑“设置日期”需要调整

- **位置**：EXPERIENCE.md「··· 菜单」「底部输入条 · 已安排到」；`App/Sources/Tasks/TaskListView.swift:117-143`、`:146-155`；`App/Sources/Tasks/TaskComponents.swift:146-159`。
- **问题**：收集箱全是无日期任务，“按截止日期”排序没有意义。在收集箱里左滑“设置日期”后任务会立即消失，但只有输入条定义了“已安排到”提示。“清除日期”这个 preset 在收集箱里没有意义，在任务中心里点了会把任务送回收集箱。
- **修复**：收集箱的排序选项去掉“按截止日期”（存储值 `dueDate` 映射回 `manual`，`TaskSort(storedValue:)` 已经有兜底）。规定任何让任务离开当前页面的操作（输入条、面板、左滑）都显示同一种提示“已安排到 X月X日”或“已移到收集箱”。

### M11. 深色模式没有定义

- **位置**：DESIGN.md「Colors · [OPEN]」、Open Questions；`QingCore/Sources/QingCore/ColorContrast.swift:43-52`；BACKLOG 切片 15 已支持深色模式。
- **问题**：卡片渐变终点写死为白色，概览卡渐变、优先级 tint 都只有浅色值。实现者只能自己猜，或者让深色模式下出现白色卡片。
- **修复**：卡片和概览卡切片开始前补齐深色 token。最低要求：深色下卡片背景用 `card-dark` 纯色，不画 tint 渐变；优先级色只用在复选框描边和标签上，并单独验证对比度。

---

## 低（Low）

### L1. 复选框形状
`App/Sources/Tasks/TaskComponents.swift:188` 用的是 `square` / `checkmark.square.fill`，DESIGN 要 26pt 圆形、2.5pt 描边、选中色 `brand-check`。改用 `circle` / `checkmark.circle.fill` 并保留 `.symbolEffect(.bounce)`，`priorityColor`（`:274-281`）改用新 token。子任务复选框是否改圆角方形，DESIGN 没写，原型是圆角方形。

### L2. 清单名残留
清单合并后，`App/Sources/Models/ReminderScheduler.swift:31` 的通知正文会变成“今天截止 · 收集箱”，`CalendarTab.swift:158,175` 的行下会显示“收集箱”，`SystemListViews.swift:20-30` 的已放弃页按清单分组只剩一组，`SystemListViews.swift:114-127` 垃圾桶的“清单”分区成为死代码。统一去掉清单名展示，并删除对应分组。

### L3. 死代码清理范围
可删：`TaskStore.addList / updateList / deleteList / restoreList / purge(list) / moveUserLists`、`ListRules.iconChoices`、`ListEditorTarget`。保留：`ListKind.user`（迁移识别旧数据）、`TaskList.folderId`（ADR 0002 预留）、`TaskList.sortModeRaw / hideCompleted / completedCollapsed`（收集箱仍在用）。

### L4. UI 测试的 UserDefaults 清理
`App/Sources/QingTodoApp.swift:14` 只清理两个 key。如果分段选择或输入条状态用 `@AppStorage` 保存，要加进列表；规范说“冷启动总是停在任务中心”，那就干脆用 `@State`，不要持久化。

### L5. 概览卡的动态字体
“完成环移到文字下方”用 `ViewThatFits` 或 `dynamicTypeSize >= .accessibility1` 时切换 `HStack` / `VStack`。概览卡在 List 里作为第一行，不吸顶，`listRowBackground(.clear)`。

### L6. 减弱动态效果
用 `@Environment(\.accessibilityReduceMotion)` 把面板的缩放转场换成 `.opacity`，规范已写，只需补上卡片完成回弹在减弱动态效果下是否保留（`symbolEffect` 系统会自动处理）。

### L7. 空状态实现方式变化
`TaskCenterView.swift:33-38` 和 `TaskListView.swift:39-44` 空时用 `ContentUnavailableView` 替换整个 List。新设计里概览卡和输入条在空状态下仍要显示，所以空状态要改成 List 里只有概览卡一行，文案放进概览卡。

---

## 规范需要补充的内容（实现者否则只能猜）

- 日历 Tab 本期是否接入面板，是否保留 `TaskDetailView` 和 `QuickAddSheet`（C1）。
- 收集箱的“无日期”是否包含 `startDate`，开始日期是否废弃（H3）。
- 迁移的触发条件、顺序、`deletedWithList` 和 `sortOrder` 处理（C2）。
- 面板打开期间任务离开当前列表时，关闭动画落到哪里，焦点回到哪里（H1、M5）。
- 子任务展开状态在卡片里的样子（H2）。
- 计数、完成环、两种空文案的公式（M4）。
- 输入条“优先级”“子任务” chip 的行为（M6）。
- 已完成分组默认折叠还是展开（M7）。
- 全部新控件的 accessibilityIdentifier（H5）。
- 深色模式 token（M11）。
- 已放弃、垃圾桶是 push 还是 sheet（M3）。
- 面板里是否还能编辑开始日期、备注是否支持多行上限（现详情页 `lineLimit(3...10)`）。

---

## 切片建议

沿用 BACKLOG 约定：从 23 开始编号，分支 `feat/<编号>-<短名>`，先写失败测试，领域逻辑进 QingCore 用 `swift test` 验证，每片 `scripts/test.sh` 全绿后提交，删旧入口的同一片里改 UI 测试。开工前先把上面“规范需要补充的内容”定下来，并写 ADR 0005。

- [ ] **23 清单合并迁移**：`TaskStore.mergeUserListsIntoInbox`（启动时幂等执行，C2 的全部规则）；移除添加 / 管理 / 编辑 / 删除清单入口和抽屉里的用户清单分组；`TaskStoreTests` 覆盖全部迁移场景；ADR 0005 初稿（取消用户清单）。
- [ ] **24 收集箱只放无日期任务**：QingCore `InboxQuery` + 测试；`TaskListView` 过滤与计数；排序菜单去掉“按截止日期”；离开当前页面时的统一提示；改写 `testTaskAddedFromTaskCenterAppearsInTaskCenterAndInbox`；ADR 0005 补充收集箱定义和开始日期的去留，更新 ADR 0004。
- [ ] **25 分段切换替换抽屉**：`TasksSegment`；导航栏中间分段控件和右侧 ··· 菜单（按页面不同的菜单项）；已放弃、垃圾桶 push，设置 sheet；两页常驻保留滚动位置；删除 `Drawer.swift` 和左边缘手势；UI 测试 helper 改为分段和菜单标识符。
- [ ] **26 颜色 token**：优先级色、tint、概览卡渐变、已完成文字色（浅色和深色）写进 `ColorTokens`，`ColorContrastTests` 断言达到 4.5（文字）和 3.0（图形）。
- [ ] **27 任务卡样式**：`TaskRow` 卡片外观（圆形复选框、优先级标签、徽章行、已完成样式），List 行背景和间距；展开子任务的分段卡片；日历页是否同步换样式按 C1 的决定处理。
- [ ] **28 概览卡与空状态**：QingCore `TaskCenterSummary` + 测试；两种概览卡；空状态改成概览卡文案；动态字体换行。
- [ ] **29 底部输入条**：`safeAreaInset` 输入条，日期和优先级 chip，连续添加，键盘收起时收起并保留文字；Toast 上移；移除任务 Tab 的 FAB 和 `QuickAddSheet`；改写 `addTasks` 测试 helper。
- [ ] **30 编辑面板（功能）**：RootView 层的面板和 presenter；全部字段即时写入、空标题恢复、面板内图形日历、子任务；··· 放弃和删除带撤销（`CompletionFeedback` 新接口，左滑同步使用）；编辑期间钉住卡片；VoiceOver 模态、escape、焦点；任务 Tab 不再 push `TaskDetailView`；改写 `detailTitle` 相关测试。转场先用淡入淡出。
- [ ] **31 编辑面板（转场）**：记录卡片位置，从原位放大和缩回，卡片 15% 透明度，取不到位置时淡出；减弱动态效果下改为淡入淡出；在 iPhone 14 和 iPhone 16 Pro 上手动检查键盘场景。
- [ ] **32 日历接入面板（按 C1 方案 A）**：日历当天列表点任务打开面板，删除 `TaskDetailView`；日历新建是否换输入条另行决定。

第 30 和 31 片分开，是为了把风险最高的动效和功能解耦：功能先可用、可测，转场失败时可以只回退 31。
