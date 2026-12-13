# Backlog

需求：[docs/spec.md](docs/spec.md)、[docs/spec-modules.md](docs/spec-modules.md)、[docs/spec-goal-progress.md](docs/spec-goal-progress.md)、[docs/spec-ideas.md](docs/spec-ideas.md)。决策：[docs/adr/](docs/adr/)。

## 工作约定（loop 每轮遵守）

1. 取下面第一个未勾选的切片，在 `feat/<切片编号>-<短名>` 分支上实现。
2. 先写失败的测试，再写实现。领域逻辑进 `QingCore` 并用 `swift test` 验证；UI 只在验收标准要求时加 UI 测试。
3. `scripts/test.sh`（iPhone 16 Pro）全部通过后提交（commit message 英文），把切片勾选为完成。合并回 main 前再跑 `scripts/test-matrix.sh`，iPhone 14 和 iPhone 16 Pro 两个机型依次跑，都要通过。中断或部分失败后直接重跑，已在同一份 App 代码上通过的机型会跳过；`--fresh` 全部重跑。运行时由 `scripts/devices.sh` 自动选择（需同时支持这两个机型，目前是 iOS 27.0）；不要用 iPhone Duo 或只支持新机型的 iOS 27.1。失败的测试自动重试一次，两次都失败才算失败。
4. 遇到需求不清、与 ADR 冲突，或同一问题修了 2 次仍失败：写进 `BLOCKED.md`，停止 loop，不要猜。
5. 不做本文件“暂不做”里的内容。

## 切片

- [x] 00 骨架：XcodeGen 工程、`QingCore` Package、五个 Tab 的空壳、`scripts/test.sh`（跑 `swift test` 和 `xcodebuild test`）
- [x] 01 收集箱：SwiftData 模型（List、Task）、Quick Add 连续添加、勾选完成、撤销 Toast、未完成计数
- [x] 02 用户清单与抽屉：新建/重命名/改 Emoji/删除清单、抽屉三分组、选中高亮、拖拽排序
- [x] 03 已完成分组：底部可折叠，取消完成后回到未完成，折叠状态按清单记住
- [x] 04 任务详情与左滑：编辑标题、备注、开始日期、截止日期、优先级；左滑删除、放弃、设置日期
- [x] 05 今天：逾期置顶分组 + 今天分组、计数、跨午夜刷新（ADR 0004）
- [x] 06 已放弃与垃圾桶：恢复、30 天清理、一键清空、删除/恢复清单联动（ADR 0003）
- [x] 07 “更多”菜单：排序方式（自定义/日期/优先级/标题）、显示/隐藏已完成、编辑和删除清单
- [x] 08 截止提醒：本地通知、通知权限请求
- [x] 09 日历：月视图、圆点标记、当天任务列表、按选中日期新建任务
- [x] 10 专注：番茄钟计时（时间戳驱动）、关联任务、结束通知、FocusSession 记录
- [x] 11 专注统计：今天、最近 7 天、按任务汇总
- [x] 12 习惯：增删改、打卡/取消、连续天数
- [x] 13 习惯详情：本月日历、补打卡、最长连续、归档
- [x] 14 设置：外观、一周起始日、番茄钟时长、通知开关、关于
- [x] 15 视觉与无障碍打磨：对照 spec 第 8、9 节，动态字体、VoiceOver 标签、深色模式
- [x] 16 子任务：轻量检查项、详情页增删改排序与勾选、任务行进度与展开、随父任务进垃圾桶（[docs/spec-subtasks.md](docs/spec-subtasks.md)）

切片 17 到 22 的需求与交互见 [docs/spec-goal-progress.md](docs/spec-goal-progress.md)，原型见 [docs/prototype-goal-progress.html](docs/prototype-goal-progress.html)。

- [x] 17 导航调整：底部 Tab 改为日历、任务、目标进度、闪念（默认任务）；闪念占位页；设置移到抽屉底部；移除专注和习惯入口，保留其数据和代码
- [x] 18 任务中心：替换「今天」成为任务 Tab 默认首页；今天（含逾期，逾期在前带「逾期」徽章）、明天、今天已完成三组；精简行（不显示清单名和日期）；Quick Add 默认今天；空状态；更新 ADR 0004
- [x] 19 目标模型与目标列表：TaskItem 的 kind、goalType、goalTarget 等字段；隐藏的「目标」清单；新建目标 sheet（类型创建后锁定）；目标列表行与已完成分组；目标不进清单计数、任务中心和专注关联任务
- [x] 20 计数型打卡：GoalCheckIn 模型；打卡面板（默认上次数量）；每次打卡生成已完成任务「目标名 +数量」；打卡与生成任务双向联动和撤销 Toast；详情页倒序记录；修改总数
- [x] 21 清单型目标：复用 Subtask 作为检查项；全部勾完时的提示条；手动完成目标生成同名已完成任务，恢复时删除，取消勾选该任务时目标恢复；完成后检查项只读
- [x] 22 目标详情菜单与删除：「···」菜单（改名、改总数、完成/恢复、删除）；删除目标时保留已生成任务并清空关联；生成任务只读，点击跳转目标详情

切片 23 到 31 是任务 Tab 改版，视觉规范见 [DESIGN.md](_bmad-output/planning-artifacts/ux-designs/ux-QingTodo-2026-11-15/DESIGN.md)，交互规范见 [EXPERIENCE.md](_bmad-output/planning-artifacts/ux-designs/ux-QingTodo-2026-11-15/EXPERIENCE.md)，原型见 [mockups/task-page.html](_bmad-output/planning-artifacts/ux-designs/ux-QingTodo-2026-11-15/mockups/task-page.html)。规范与原型冲突时以规范为准。

- [x] 23 清单合并与废弃开始日期：`TaskStore.mergeUserListsIntoInbox`，启动时幂等执行（EXPERIENCE.md「数据迁移」7 步：只处理 `kind == user`、先移任务再删清单、垃圾桶任务取消随清单删除标记并保留删除时间、重排 sortOrder）；开始日期迁移（无截止日期时改作截止日期，否则清空），日历详情页去掉「开始日期」；移除添加/管理/编辑/删除清单入口和抽屉里的用户清单分组；`TaskStoreTests` 覆盖全部迁移场景；新增 ADR 0005（取消用户清单、废弃开始日期）
- [x] 24 收集箱只放无截止日期任务：QingCore `InboxQuery` + 测试（排除目标、生成任务和已放弃）；收集箱页面过滤与计数；排序菜单去掉「按截止日期」（旧值按「自定义」处理）；离开提示（「已安排到明天」等，同时 VoiceOver 播报）；改写 `testTaskAddedFromTaskCenterAppearsInTaskCenterAndInbox` 为反向断言；ADR 0005 补收集箱定义，更新 ADR 0004
- [x] 25 分段切换替换抽屉：`TasksSegment { center, inbox }`；导航栏中间系统分段控件、右侧 ··· 菜单（两页菜单项不同）；已放弃、垃圾桶 push，设置 sheet；两页常驻以保留滚动位置；删除 `Drawer.swift`、`ListEditorSheet`、`ManageListsSheet` 和左边缘手势；UI 测试 helper 改用 EXPERIENCE.md「测试标识符」
- [x] 26 颜色 token：DESIGN.md frontmatter 里的全部颜色（浅色和深色）写进 `ColorTokens`；`ColorContrastTests` 覆盖 DESIGN.md 对比度表里的每一组（文字 4.5、图形 3.0）
- [x] 27 任务卡样式：`TaskRow` 卡片外观（26pt 圆形复选框、优先级标签、徽章行用 SF Symbol、已完成样式），继续用 `List`（透明行背景、隐藏分隔线、行内边距做间距）；展开子任务的分段卡片；增强对比度描边；辅助功能字号下标签换行；复选框标签改为「完成：标题」
- [x] 28 概览卡与空状态：QingCore `TaskCenterSummary` + 测试（剩余 = 逾期 + 今天，已完成不含生成任务）；任务中心和收集箱两种概览卡及 6 种文案；空状态改为只剩概览卡，去掉「轻点 + 添加」；合并为一个辅助功能元素；辅助功能字号改上下排列
- [x] 29 底部输入条：`safeAreaInset` 输入条，日期 chip 和优先级 chip（无子任务 chip），连续添加，Return 提交、Esc 收起，收起后保留文字；VoiceOver 播报添加结果；撤销 Toast 移到输入条上方；移除任务 Tab 的 FAB 和 `QuickAddSheet` 用法；`TaskStore.addTask` 增加 priority 参数；改写 `addTasks` 测试 helper
- [x] 30 编辑面板（功能）：`RootView` 层的面板和 presenter，盖住导航栏和标签栏；字段即时写入、空标题恢复、面板内图形日历、子任务全部操作；「完成」按钮、点背景、下滑、Esc 都能关闭；··· 放弃和删除带撤销（`CompletionFeedback` 新接口）；编辑期间钉住卡片；VoiceOver 模态、焦点顺序与回退；降低透明度下不模糊；任务 Tab 不再 push `TaskDetailView`；改写 `detailTitle` 相关测试。转场先用淡入淡出
- [x] 31 编辑面板（转场）：卡片上报位置，从原位放大和缩回，原卡片不透明度降到 15%，取不到位置时淡出；减弱动态效果下改为淡入淡出；在 iPhone 14 和 iPhone 16 Pro 上手动检查键盘场景，用最大辅助功能字号和 VoiceOver 各走一遍 Flow 1

切片 32 到 39 是目标进度改版，视觉规范见 [DESIGN.md](_bmad-output/planning-artifacts/ux-designs/ux-QingTodo-goals-2026-11-18/DESIGN.md)，交互规范见 [EXPERIENCE.md](_bmad-output/planning-artifacts/ux-designs/ux-QingTodo-goals-2026-11-18/EXPERIENCE.md)，原型见 [mockups/goal-progress.html](_bmad-output/planning-artifacts/ux-designs/ux-QingTodo-goals-2026-11-18/mockups/goal-progress.html)。规范与原型冲突时以规范为准。切片按顺序依赖，32 先做。

- [x] 32 打卡反馈与撤销：所有打卡入口（列表、详情、`CheckInSheet`）改为经过页面的 `CompletionFeedback`；打卡 Toast「已打卡 读书 +5 · 撤销」，撤销同时删除生成任务；轻触感反馈；进度条约 500ms 动画，减弱动态效果下直接跳到新值；VoiceOver 播报「已打卡 5，共 50」；UI 测试覆盖列表打卡后撤销
- [x] 33 一键打卡与数量面板：列表目标卡的「+N」按上次数量直接打卡（N 来自 `CheckInRules.defaultAmount`），按钮回弹和飘字；长按 0.4 秒和 VoiceOver 自定义操作「输入数量」打开数量面板；面板打开时不弹键盘，快捷 chip 1 / 5 / 10 / 20，预览「打卡后 45 → 50，还差 50」，按钮「打卡 +5」；轻点数字弹出键盘并切到 `.large`，按钮保持可见；Return 打卡、Esc 关闭；在 iPhone 14 上手动确认键盘场景
- [x] 34 计数型达成：`GoalRules.suggestsCompletion` 放开计数型（进行中且累计 ≥ 总数）；QingCore 新增「本次打卡是否跨过总数」判断 + 测试（撤销后再跨过要再触发，修改总数不触发）；已达成卡片样式和达成提示条（列表和详情）；超额显示「超出 N」；达成卡（模态、焦点到标题、escape 等于继续打卡、成功触感、彩纸 2 秒，减弱动态效果下不放彩纸、改为淡入），达成卡关闭后再显示打卡 Toast
- [x] 35 目标列表改版：目标卡样式（`goal-card`，继续用 `List`）；第三行「45 / 100」和「还差 55」；QingCore `GoalsSummary` + 测试（本周打卡次数按设置的一周起始日、完成环 = 已达成的进行中计数型 / 进行中）；目标概览卡与空状态（只剩概览卡，去掉 `ContentUnavailableView`）；FAB 改为导航栏右上「+」；已完成卡片显示完成日期、灰色进度条；辅助功能字号布局；补 `ColorContrastTests`（已完成进度条在轨道上 ≥ 3.0）
- [x] 36 目标详情改版与编辑面板：详情大卡显示「还差」、开始或完成日期，去掉「计数型 / 清单型」；进行中计数型目标的底部打卡栏（「+N」和「打卡…」）；··· 改为打开编辑面板（复用任务编辑面板外观和关闭方式），名称、总数即时写入，清空名称或无效总数关闭时恢复原值，类型只读，面板内完成 / 恢复 / 删除；删除改名和改总数的两个 alert 及其测试标识符，同步改 `GoalsUITests`
- [x] 37 新建目标类型卡：分段 Picker 换成两张类型卡（累计数量、完成检查项，各带一句说明和例子），默认累计数量；文案按 EXPERIENCE.md Voice and Tone；`goalType.counter`、`goalType.checklist` 标识符
- [x] 38 单位：`TaskItem.goalUnit: String?`（轻量迁移，旧目标为 nil）；新建和编辑面板的单位输入，最多 4 个字，可以不填；列表、详情、数量面板、Toast、达成卡、VoiceOver 文案都带单位，没有单位时只写数字；清单型固定「项」；`CheckInRules.generatedTitle` 带单位（「读书 +5 本」）+ 测试，已生成的旧任务标题不改
- [x] 39 节奏、7 天柱状图、记录按天分组：QingCore 按天汇总、日均（累计 / 从第一次打卡到今天的天数，含首尾，保留一位小数）、预计达成日期（有打卡的天数少于 3 天、已达成或已完成时不给）+ 测试（含跨午夜）；详情页节奏卡和最近 7 天柱状图（只用于计数型，没有打卡时不显示）；打卡记录按天分组，组头显示当天合计，左滑删除沿用；辅助功能：柱状图和节奏卡各合并成一个元素；补 `ColorContrastTests`（柱子在卡片底上 ≥ 3.0）

切片 40 到 44 是目标进度的便当格改版（方案 B），规范同上（[DESIGN.md](_bmad-output/planning-artifacts/ux-designs/ux-QingTodo-goals-2026-11-18/DESIGN.md)、[EXPERIENCE.md](_bmad-output/planning-artifacts/ux-designs/ux-QingTodo-goals-2026-11-18/EXPERIENCE.md)），原型见 [mockups/goal-bento.html](_bmad-output/planning-artifacts/ux-designs/ux-QingTodo-goals-2026-11-18/mockups/goal-bento.html)。年轻化视觉只用于目标进度 Tab，日历和任务页不动。切片按顺序依赖。

- [x] 40 目标颜色与图标数据：`TaskItem` 新增 `goalColorRaw: String?`、`goalIcon: String?`（轻量迁移，旧目标为 nil）；QingCore `GoalPalette` + 测试（6 色键 mint、peach、lavender、sky、lemon、rose 的顺序，新建默认色按已有目标数轮换，颜色为 nil 的旧目标按创建顺序轮换显示且不写回，18 个图标备选）；DESIGN.md 的全部 `goal-*` 颜色（浅色和深色）写进 `ColorTokens`；`ColorContrastTests` 覆盖对比度表的每一组；`TaskStore.addGoal` 增加颜色和图标参数
- [x] 41 目标页骨架：去掉大标题和导航栏「+」，顶栏中间分段「进行中 N | 已完成 N」（`goalsSegment`）、右上 ···（只有设置）；本周块替换概览卡（`OverviewCard.goals` 去掉完成环，保留「N 个已达成」）；标签栏上方居中的新目标胶囊（`addGoal`），网格底部留白；删除列表底部的已完成折叠分组和 `goalsCompletedCollapsed`；页面底色改为 `goal-page`；改写 `GoalsUITests` 里打开已完成目标的步骤
- [x] 42 便当格方块：`ScrollView` + 两列 `LazyVGrid`；方块（目标颜色底、图标和名称、进度环、圆体大数字、剩余文字、右下「+N」）、清单型整行方块、已达成描边和标签、已完成样式；轻点「+N」时整块回弹；深色模式用 `-dark` 颜色、「+N」和胶囊改柠檬绿；空状态三块示例方块（`goalExample.*`）；辅助功能字号改单列；增强对比度加描边；方块的辅助功能标签带图标
- [x] 43 新建与编辑面板的颜色和图标：新建面板顶部方块预览、颜色选择（`goalColor.*`）、图标选择（`goalIcon.*`，再点取消）；点示例方块打开新建面板并预填；编辑面板新增颜色和图标两行、顶部色条换成目标颜色；UI 测试覆盖新建时选色选图标、编辑时改色
- [x] 44 详情与面板换皮：详情大卡整块目标颜色并显示图标、节奏两格放进大卡、柱状图柱子用目标颜色、底部打卡栏「+N」用目标颜色；数量面板的 −/+ 和选中 chip 用目标颜色；达成卡底色和大图标用目标颜色和图标（无图标时 🏅）、彩纸用调色板；减弱动态效果和降低透明度下的表现沿用；在 iPhone 14 和 iPhone 16 Pro 真机上用深色模式和最大辅助功能字号各走一遍 Flow 1

切片 45 到 50 是闪念模块，需求见 [docs/spec-ideas.md](docs/spec-ideas.md)，视觉规范见 [DESIGN.md](_bmad-output/planning-artifacts/ux-designs/ux-QingTodo-ideas-2026-11-20/DESIGN.md)，交互规范见 [EXPERIENCE.md](_bmad-output/planning-artifacts/ux-designs/ux-QingTodo-ideas-2026-11-20/EXPERIENCE.md)，原型见 [mockups/ideas.html](_bmad-output/planning-artifacts/ux-designs/ux-QingTodo-ideas-2026-11-20/mockups/ideas.html)。规范与原型冲突时以规范为准。年轻化视觉扩展到闪念 Tab，沿用目标进度的 `goal-*` token。切片按顺序依赖。

- [x] 45 闪念模型与捕获：`Idea` 模型（`statusRaw` 三种状态、`colorRaw` 用 `GoalPalette.defaultColor` 轮换、`task` 关系 nullify 且只在 `Idea.task` 一侧写 inverse，加进 `TaskStore.modelTypes`）；QingCore `IdeaRecord` 和 `IdeaRules` + 测试（状态转换只看状态、converted 不能再转、未知状态按 pending、相对时间）；`IdeasTab` 替换占位页（页面底色 `goal-page`）；新写 `IdeaComposer`（竖向 `TextField` 换行提交、发送和「收起」按钮）；`RootView` 发出 `ideasComposerRequest`，只验收从标签栏进入时聚焦（VoiceOver、切换控制和辅助功能字号下只移焦点不弹键盘）；VoiceOver 播报「已记下」；改写 `ModulesUITests` 的占位页断言
- [x] 46 便签墙：顶栏分段「待整理 N | 已整理 N」和 ···；墨色概览块（辅助功能字号上下排列）；`MasonryLayout` + QingCore 列分配 + 测试（视图顺序即阅读顺序，辅助功能字号单列）；便签颜色、相对时间按分钟刷新、新便签下落动画；空状态；深色模式和增强对比度描边；UI 测试断言前三张便签按时间倒序
- [x] 47 操作面板：轻点便签打开 sheet（拖动条、量内容高度的 detent、编辑时 `.large`、可编辑原文）；按状态的操作：留着、改回待整理（撤销时接回原任务）、删除带撤销；accessibilityActions；处理后焦点去向（QingCore 邻居规则）；软删除，清空垃圾桶和 30 天清理覆盖闪念；打开前取消输入框焦点
- [x] 48 转入收集箱：操作面板的「转入收集箱」生成无日期任务并关联、撤销 Toast（同 `undoCheckIn` 直接删除任务并复原状态）、「✓ 已转任务」标签；改回待整理时清空关联、可以再转；任务彻底删除时关联自动清空；Store 测试和闪念到收集箱的 UI 测试
- [x] 49 整理模式：概览块「开始整理 →」（待整理为 0 时隐藏）打开 `fullScreenCover`；QingCore 整理队列（createdAt 正序快照、按当前卡片 id 执行）、操作栈和结束统计 + 测试；卡片、进度条、留着 / 转入收集箱 / 删除三个按钮和飞出动画（`completionCriteria` 结束前按钮禁用，减弱动态效果下淡入淡出）；顶栏常驻「撤销」可以连续撤销；退出时用新增的 `CompletionFeedback.adopt` 把未过期的 Toast 交给列表页；✕ 和 escape 退出；结束页「都整理好了」；`ToastView` 加 `autoFocus` 参数，先播报动作再移焦点到卡片；硬件键盘 Esc、⌘Z、1 / 2 / 3；辅助功能字号按钮上下排列、卡片可滚动；UI 测试走完一轮含撤销
- [x] 50 锁屏和 Siri 入口：`App/Shared` 的 `LaunchRoute` 和 `OpenIdeasIntent`（两个 target 共用）；XcodeGen 新增 widget extension（部署版本 iOS 18.0），`ControlWidgetButton` 可放锁屏和控制中心；`RootView` 处理路由时先关闭所有面板和覆盖层，再切到闪念 Tab 并聚焦（这两个入口照常弹键盘）；`AppShortcutsProvider` 中文短语，`developmentLanguage: zh-Hans`；Intent 单元测试；在 iPhone 14 和 iPhone 16 Pro 上手动检查
- [x] 51 番茄钟入口与目标进度：`FocusController` 全局一个专注会话（时间戳驱动，沿用 `focusTimerState`，新增 `focusTarget`）；专注页改为全屏打开，写明番茄记到哪里，收起后标签栏上方留倒计时条（iOS 26.1+ 用 `tabViewBottomAccessory`）；任务卡片右侧 ▶、编辑面板「专注」一行、卡片 🍅 计数；新目标第三种类型「专注时长」（`goalMeasureRaw`，计数型、单位固定分钟），方块和详情底栏换成「开始专注」和「补记」，每完成一个番茄自动打卡；锁屏实时活动和灵动岛（只支持 iOS 18，放进现有 widget 扩展），暂停 / 继续 / 放弃走 `LiveActivityIntent`；QingCore `FocusRules` 测试、`FocusControllerTests`、`FocusUITests`

切片 52 是日历与任务换皮，视觉规范见 [DESIGN.md](_bmad-output/planning-artifacts/ux-designs/ux-QingTodo-unify-2026-11-24/DESIGN.md)，交互规范见 [EXPERIENCE.md](_bmad-output/planning-artifacts/ux-designs/ux-QingTodo-unify-2026-11-24/EXPERIENCE.md)，原型见 [mockups/calendar-tasks.html](_bmad-output/planning-artifacts/ux-designs/ux-QingTodo-unify-2026-11-24/mockups/calendar-tasks.html)。规范与原型冲突时以规范为准。

- [x] 52 日历与任务换皮：两页改 `goal-page` 底；`OverviewCardRow` 原地改成墨色概览块（柠檬绿进度环、可选按钮），任务中心、收集箱和日历每天共用；QingCore `OverviewCard.calendarDay` + 测试；任务卡白卡去阴影和优先级渐变，完成态只换标题色；勾选、chip 选中、发送钮、编辑面板按钮改 `goal-action`；输入条换闪念外观（收起态仍是按钮）；日历白色日历卡、热度按亮度新五档 + `heatInk(level:)` + 相邻档对比度测试、墨色选中圈、月图例；完成记录逐条白卡、`EntrySheet` 改操作面板样式；删掉绿色渐变、hero、优先级 tint、旧逾期色等 token；改 `CalendarUITests` 的 `daySummary` 查询

切片 53 是全 App 换成纸感加日落橘一套配色，视觉规范见 [DESIGN.md](_bmad-output/planning-artifacts/ux-designs/ux-QingTodo-palette-2026-11-24/DESIGN.md)，交互规范见 [EXPERIENCE.md](_bmad-output/planning-artifacts/ux-designs/ux-QingTodo-palette-2026-11-24/EXPERIENCE.md)，原型见 [mockups/paper.html](_bmad-output/planning-artifacts/ux-designs/ux-QingTodo-palette-2026-11-24/mockups/paper.html) 和 [mockups/goals.html](_bmad-output/planning-artifacts/ux-designs/ux-QingTodo-palette-2026-11-24/mockups/goals.html)。规范与原型冲突时以规范为准。

- [x] 53 纸感与日落橘：`ColorTokens` 换成暖纸色加一个橙色（按钮墨色字，`accentText` 写橙色文字）+ `PaperPaletteTests`；`paperCard` 两层阴影和顶部高光、纸纹底（增强对比度和降低透明度下去掉）、橙色渐变主按钮 `paperAction`、描边次要按钮、`StatusTag`；概览块改纸卡和「大数字 + 单位」（`OverviewCard.number/unit`），目标本周块小字改「N 个进行中 · 今天打卡 M 次」；任务卡只有「高」用橙色；热度四档橙色；目标方块改版（QingCore `GoalTileStatus`：剩余、本周增量、今天已打卡、快完成、已达成），去掉目标的颜色选择；闪念便签、整理卡、操作面板改纸卡；「今天的事都做完了」庆祝页（QingCore `AllDoneCelebration`，一天一次，UI 测试下不弹）；任务中心和收集箱空状态插画；实时活动换配色；`AccentColor` 改橙色

- [x] 54 统计块锚点：每页的概览块（任务中心、收集箱、日历每天、目标本周块、闪念概览）改成唯一的暖棕锚点 `anchorCard`（浅色最深，深色比卡片亮一档、靠投影浮起），橙色大数字 `anchorNumber`、浅色文字、半透明进度环轨道、锚点上的状态标签；其余卡片仍是纸卡；`PaperPaletteTests` 覆盖锚点渐变两端的对比度（标签按 24% 橙叠色计算）；原型 [mockups/anchor.html](_bmad-output/planning-artifacts/ux-designs/ux-QingTodo-palette-2026-11-24/mockups/anchor.html)

- [x] 55 日历选中日：选中的那天用格子下方的橙色短线 `SelectionBar` 表示，格子不变圆、不放大、不换底色；今天改成格子外圈一道橙色描边（替换墨色小圆点）；周标题选中列 `accentText` 加粗；行高 62 → 52；原型 [mockups/selected-day.html](_bmad-output/planning-artifacts/ux-designs/ux-QingTodo-palette-2026-11-24/mockups/selected-day.html)、[mockups/selected-day-month.html](_bmad-output/planning-artifacts/ux-designs/ux-QingTodo-palette-2026-11-24/mockups/selected-day-month.html)

切片 56 是打卡记录改时间，需求见 [docs/spec-goal-progress.md](docs/spec-goal-progress.md)。

- [x] 56 打卡记录改时间：`TaskStore` 改打卡时间操作（同时改生成任务的 `completedAt` 和 `dueDate`，返回原时间供撤销）；QingCore `CheckInRules` 可选范围（目标创建当天到现在，已完成目标不晚于完成时间）和可改判断（排除已删除和按专注计量）+ 测试；目标详情记录行左滑「改时间」（在「删除」旁，专注计量目标没有）打开改时间面板（图形日历 + 时刻滚轮）；`CompletionFeedback` 改时间 Toast「已改到 … · 撤销」；`TaskStoreTests` 和一个 `GoalsUITests`

切片 57 是任务改完成时间，需求见 [docs/spec-completion-time.md](docs/spec-completion-time.md)。

- [ ] 57 任务改完成时间：`TaskStore` 改任务完成时间操作（只改 `completedAt`，截止日期不变，返回原时间；拒绝未完成、已放弃、已删除、目标和生成任务）；`CheckInRules` 里的 `moveDate`、范围和“晚于现在”文案移到中性的 QingCore 类型共用，新增芯片写入时间和芯片选中规则 + 测试；`LeaveHint` / `CalendarLeaveHint` 增加已完成任务按完成日的离开提示 + 测试；编辑面板的只读「完成于」换成「完成时间」分区（今天、昨天、前天、选日期芯片加时刻芯片，点了就写入，选中芯片浅粉底和截止日期区分，日历和时刻滚轮行内展开、一次只展开一个），重新勾选沿用最后写入的完成时间，关闭时离开页面的提示带撤销；同步日历 EXPERIENCE.md；`TaskStoreTests` 和一个 UI 测试

## 暂不做

重复任务、自然语言识别日期、拖到其他清单、清单文件夹 UI、iCloud 同步、会员与付费、协作共享、日历 Tab 接入编辑面板和底部输入条、任务中心「以后」分组、新建时直接输入子任务、目标拖动排序、目标截止日期、目标页底部输入条、系统 emoji 键盘选目标图标。
