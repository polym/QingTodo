# 闪念规格

状态：ready-for-agent（对应 BACKLOG 切片 45 到 50）

视觉规范见 [DESIGN.md](_bmad-output/planning-artifacts/ux-designs/ux-QingTodo-ideas-2026-11-20/DESIGN.md)，交互规范见 [EXPERIENCE.md](_bmad-output/planning-artifacts/ux-designs/ux-QingTodo-ideas-2026-11-20/EXPERIENCE.md)，原型见 [mockups/ideas.html](_bmad-output/planning-artifacts/ux-designs/ux-QingTodo-ideas-2026-11-20/mockups/ideas.html)。界面细节以这两份规范为准。

## Problem Statement

脑子里的念头常常一闪而过，几秒没记下就忘了。现在唯一能记东西的地方是任务 Tab 的底部输入条，记下的东西直接变成收集箱里的任务。可很多念头还说不上是任务：有的过会儿再看就不想做了，有的只是值得留着的想法，永远不会变成待办。这些都塞进收集箱的话，收集箱就不再是“决定要做、还没排日期”的地方（ADR 0005），计数也跟着失真。闪念 Tab 目前只有一个“闪念即将推出”的占位页。

## Solution

闪念是收集箱前面的一层，存还没决定要不要做的念头。用户打开闪念 Tab，键盘马上弹出，打字后回车就记下一条，可以接着记下一条。也可以在锁屏或控制中心点一个控件，直接打开到这个输入框。之后用户再回来整理，可以点开单条处理，也可以进入整理模式一张张过：值得做的“转入收集箱”，变成一条无截止日期的任务，闪念本身保留并标记“已转任务”；有价值但不是任务的选择“留着”；没用的删除。什么时候开始做，在收集箱里设截止日期，走现有流程。

完整流程：

```
闪念（待整理） ──转入收集箱──▶ 收集箱（无日期任务） ──设截止日期──▶ 任务中心
      ├──留着──▶ 已留存
      └──删除
```

## User Stories

1. 作为用户，我想打开闪念 Tab 时输入框已经获得焦点、键盘已经弹出，这样念头不会在我找输入框的时候溜走。开着 VoiceOver 时只把焦点放到输入框，不自动弹键盘。
2. 作为用户，我想回车就记下一条闪念，输入框清空后继续保留焦点，这样可以一口气记好几条。
3. 作为用户，我想提交空白或纯空格的内容时什么都不发生，这样不会误记空行。
4. 作为用户，我想闪念前后的空格被自动去掉，规则和任务标题一致。
5. 作为用户，我想每条闪念自动记下创建时间，这样整理时知道是什么时候想到的。
6. 作为用户，我想用键盘上的听写按钮说出念头，这样手不方便时也能记。
7. 作为用户，我想在锁屏上点一个控件就打开到闪念输入框，这样不用先解锁找 App 再找 Tab。
8. 作为用户，我想把同一个控件放进控制中心。
9. 作为用户，我想通过 Siri 或快捷指令打开闪念输入框。
10. 作为用户，我想新记的闪念出现在“待整理”分段最前面，按时间倒序排列。
11. 作为用户，我想看到还有几条待整理，这样知道该不该整理了。
12. 作为用户，我想把一条闪念“转入收集箱”，生成一条同样文字、没有截止日期的任务。
13. 作为用户，我想转入后出现“已转入收集箱 · 撤销”提示，撤销后任务消失，闪念回到待整理。
14. 作为用户，我想转入后闪念留在列表里，并带“已转任务”标记，这样回头看得出哪些念头已经落地。
15. 作为用户，我想已转任务的闪念不再显示“转入收集箱”，这样不会重复生成任务；改回待整理后才能再转。
16. 作为用户，我想把有价值但不是任务的闪念标为“留着”，这样它离开待整理，但不会被删除。
17. 作为用户，我想把已留存或已转任务的闪念改回待整理，这样可以重新考虑。
18. 作为用户，我想编辑闪念的文字，空白时恢复原文字，规则和任务标题一致。
19. 作为用户，我想编辑已转任务的闪念时，生成的任务不会跟着变，这样两边互不干扰。
20. 作为用户，我想点开一条闪念后删除它，并可以撤销。
21. 作为用户，我想删除一条已转任务的闪念时，生成的任务不受影响。
22. 作为用户，我想生成的任务被彻底删除后，闪念仍保留“已转任务”标记。
23. 作为用户，我想已留存和已转任务的闪念放在顶栏“已整理”分段里，这样待整理的念头不被淹没。
24. 作为用户，我想没有任何闪念时看到一句简短的空状态说明，输入框仍然可用。
25. 作为用户，我想闪念不出现在任务中心、收集箱、日历和任何任务计数里，转入之后才算任务。
26. 作为 VoiceOver 用户，我想记下一条后听到“已记下：文字”。
27. 作为 VoiceOver 用户，我想闪念行读出文字、创建时间和状态（“已留存”或“已转任务”）。
28. 作为 VoiceOver 用户，我想“转入收集箱”“留着”“改回待整理”“删除”都能通过自定义操作完成，不依赖操作面板。
29. 作为使用大号动态字体的用户，我想便签和输入条跟着放大，文字换行不截断，辅助功能字号下便签墙改为单列。
30. 作为深色模式用户，我想闪念页面的颜色满足 AA 对比度，沿用现有颜色 token。
31. 作为用户，我想攒了很多条之后进入整理模式，一次只看一条，从最早的开始，这样能一口气清空待整理。
32. 作为用户，我想在整理模式里用一个按钮处理当前这条：留着、转入收集箱或删除。
33. 作为用户，我想在整理模式里处理错了能撤销，而且能连续撤销好几步，那条闪念回到当前卡片。
34. 作为用户，我想随时退出整理模式，已经处理的保留，没处理的还在待整理。
35. 作为用户，我想全部处理完看到“都整理好了”和这次转入、留着、删除各几条。
36. 作为 VoiceOver 用户，我想整理模式里每张新卡片出现时焦点自动移到正文，并听到“第 2 条，共 5 条”。

## Implementation Decisions

- 闪念是独立的实体，不是任务的一种。不用 `TaskItem.kind`：转入后闪念要保留，用 kind 区分的话，转换时要么闪念消失，要么复制一份。独立模型还有一个好处：`InboxQuery`、`TodayQuery`、日历、计数都不需要改。
- 新增 SwiftData 模型 `Idea`，字段：id（UUID）、text、createdAt、status、colorRaw、deletedAt，以及指向 TaskItem 的可选关系 `task`。`TaskItem` 新增反向关系 `sourceIdea`，删除规则为 nullify，所以生成的任务被彻底删除时，关联会自动清空。所有字段有默认值或可选，满足 ADR 0002。
- `colorRaw` 是便签颜色，存 `GoalColor` 的原始值。新建时取 `GoalPalette.defaultColor(existingGoalCount:)`，参数是已有闪念数，之后不变；为 nil 时按创建顺序轮换显示，不写回。
- `status` 有三个值：`pending`（待整理）、`kept`（已留存）、`converted`（已转任务）。以字符串原始值存储，未知值按 `pending` 处理。
- 状态转换（放在 QingCore，由测试锁定）：
  - pending → kept：留着。
  - 规则只看状态，不看关联：可以转入收集箱，当且仅当状态是 pending 或 kept。converted 本身就挡住了重复转换。
  - pending 或 kept → converted：转入收集箱。
  - kept 或 converted → pending：改回待整理。converted 改回 pending 时不删除已生成的任务，并清空 `task` 关联，之后可以重新转入，生成第二条任务。
  - converted 的撤销：直接删除刚生成的任务（同 `TaskStore.undoCheckIn`，撤销窗口内不走垃圾桶，不算违反 ADR 0002），状态回到转换前的值。
  - 「改回待整理」的撤销：状态回到 converted；原任务还在（`task.modelContext != nil`）就把关联接回去，做法同 `TaskStore.restoreGoal(_:links:)`。
  - 生成的任务被彻底删除后，闪念仍是 converted，不能再转入；要重新转入，先改回待整理。
- 一条闪念最多对应一个任务。拆成多个任务不在本期范围内。
- 转入收集箱：调用 `TaskStore.addTask` 在收集箱新建任务，标题为规范化后的闪念文字，没有截止日期、没有优先级、排在收集箱最后。之后两边的文字各自独立。
- 删除遵守 ADR 0002：设置 deletedAt，界面隐藏，只能通过撤销 Toast 找回，不进垃圾桶界面。清空垃圾桶和 30 天清理（`TaskStore.purgeExpired`）要彻底删除过期的闪念，做法同子任务。
- 文字规范化复用 `QuickAdd.title`（去掉首尾空白，空白视为无效）。
- QingCore 新增：
  - `IdeaRecord` 协议（text、createdAt、status、deletedAt），和 `SubtaskRecord` 一样，SwiftData 模型实现它，测试用普通类实现。
  - `IdeaRules`：可见闪念、待整理和已整理两组（各自按 createdAt 倒序）、待整理计数、各状态下可用的操作、状态转换、VoiceOver 文案（“已记下：文字”和行的 accessibilityValue）。
- 新增 `IdeaStore`（或放进 `TaskStore`，由实现时按文件大小决定）：添加（空白时返回 nil）、编辑、改状态、转入收集箱及撤销、删除及撤销。
- `IdeasTab` 替换占位页：
  - 骨架同目标进度：顶栏中间分段“待整理 N | 已整理 N”、右上 ···（只有设置）；第一块是墨色概览块（“今天记了 N 条 / 待整理 N 条”和“开始整理 →”）；页面底色 `goal-page`。分段每次进入 Tab 都回到待整理，在已整理分段记下新闪念时自动切回待整理。
  - 两列便签墙：`ScrollView` 里一个自定义 `MasonryLayout: Layout`，所有便签按创建时间倒序放在同一个 `ForEach` 里，Layout 量真实高度后交给 QingCore 的分配函数（每条放进较矮的一列），QingCore 提供分配规则和测试。视图顺序就是 VoiceOver 的阅读顺序。辅助功能字号下列数为 1。
  - 底部输入条沿用切片 29 的 `safeAreaInset` 写法和样式，不带日期和优先级 chip，占位文字“记下一闪而过的念头”。Return 提交，提交后保留焦点。
  - 从标签栏切到闪念 Tab、锁屏控件、Siri 和快捷指令进入时，输入框获得焦点并弹出键盘；关闭面板、退出整理模式、回到前台不重新弹。开着 VoiceOver 或切换控制时，从标签栏进入只把辅助功能焦点放到输入框，不弹键盘。键盘工具栏有「完成」按钮可以收起键盘。
  - 便签用 `colorRaw` 的颜色，显示完整文字和相对创建时间（“刚刚”“10:24”“昨天”“11月3日”）。已转任务的便签带“✓ 已转任务”标签，已留存的不带标签。标签不可点击。
  - 轻点便签打开操作面板（系统 sheet）：原文可以直接编辑，规则同任务标题；下面是按状态可用的操作，待整理有“转入收集箱”“留着”“删除”，已留存有“转入收集箱”“改回待整理”“删除”，已转任务有“改回待整理”“删除”。不用左滑，也不用长按菜单。同样的操作作为 accessibilityActions 提供。
  - 撤销 Toast 复用 `UndoToast` 和 `CompletionFeedback`，显示在输入条上方，文案“已转入收集箱”“已留着”“已改回待整理”“已删除”。
- 整理模式：
  - 概览块的“开始整理 →”进入，待整理为 0 时不显示这个按钮。`fullScreenCover` 全屏显示。
  - 进入时把待整理闪念按 createdAt 正序定成固定队列（QingCore 提供），之后新记的不加入本轮。
  - 一次一张卡片，三个按钮：留着、转入收集箱、删除，效果和操作面板相同。不能编辑文字，卡片不支持拖动。
  - 每处理一张出现撤销 Toast。本轮操作记在内存里的栈中，可以连续撤销到第一张；结束页有「撤销上一步」；退出时未过期的撤销 Toast 带到列表页。卡片飞出期间按钮禁用，操作按当前卡片 id 执行。
  - ✕ 和 escape 随时退出，已处理的保留。处理完显示结束页（“都整理好了”和转入、留着、删除各几条），“完成”回到列表。统计由 QingCore 提供。
  - 减弱动态效果下卡片飞出改为淡入淡出。
- 锁屏入口：
  - 新增 widget extension target（XcodeGen），提供一个 `ControlWidgetButton`，标题“闪念”，图标 `lightbulb`，可以放在锁屏和控制中心。ControlWidget 要求 iOS 18，所以 extension 的部署版本是 18.0，App 仍然是 17.0。
  - 控件运行一个 App Intent（`openAppWhenRun = true`），打开 App 后切到闪念 Tab，并让输入框获得焦点。同一个 Intent 通过 `AppShortcutsProvider` 提供给 Siri 和快捷指令。
  - Intent 在视图树之外执行，拿不到 `AppNavigation` 的环境。新增 `App/Shared/LaunchRoute.swift`（`@MainActor @Observable`，`static let shared`，`pending: Request?`）和 `App/Shared/OpenIdeasIntent.swift`，App 和 extension 都编译 `App/Shared`。`perform()` 只设 `pending`；`RootView` 观察它，先关闭所有面板和覆盖层（编辑面板 `close()`，再对 key window 的根控制器 `dismiss`），然后切到闪念 Tab 并发出聚焦请求，最后把 `pending` 置 nil。冷启动时请求不会丢。不新增 URL scheme，不需要 App Group。
  - `AppShortcutsProvider` 放在 App target，中文短语至少两条，`project.yml` 设 `developmentLanguage: zh-Hans`。
  - XcodeGen：extension 是 `type: app-extension`、`deploymentTarget: "18.0"`，用 `info:` 写 `NSExtensionPointIdentifier: com.apple.widgetkit-extension`；App target 的 `dependencies` 加上它。
- 闪念不触发通知，也不提醒用户整理。

## Testing Decisions

- 好的测试只验证外部行为：给定输入和状态，断言输出和状态变化，不断言内部实现。
- 主测试接缝是 QingCore，用 Swift Testing 加普通类测试替身，通过 `swift test` 运行。覆盖：分组和排序、两列分配、相对时间（「刚刚」是 1 分钟内）、处理后焦点的邻居规则、整理模式的操作栈和连续撤销、整理队列（正序快照）和结束统计、待整理计数（不算软删除项）、各状态下可用的操作、全部合法和非法的状态转换、converted 不能再转、converted → pending → converted 生成第二条任务、任务彻底删除后仍是 converted 且不能转、未知状态按 pending 处理、相对时间文案、VoiceOver 文案。参考 `SubtaskRules` 的测试。
- 次测试接缝是 Store，用内存 ModelContainer 测试。覆盖：添加（空白不添加）、转入收集箱后收集箱多一条无日期任务且 `InboxQuery` 能查到、撤销转换后任务被删除且状态复原、任务被彻底删除后闪念关联清空但状态仍是 converted、删除闪念不影响已生成的任务、清空垃圾桶和 30 天清理会处理闪念。参考 `TaskStoreTests`。
- UI 测试改写 `ModulesUITests` 里断言“闪念即将推出”的那条：打开闪念 Tab，不点击直接输入并回车，连续记两条；把第一条转入收集箱；切到任务 Tab 的收集箱，能看到这条任务；回到闪念 Tab，切到“已整理”分段，这条闪念带“已转任务”标记。
- 整理模式的 UI 测试：记三条，开始整理，依次转入、留着、删除，删除后撤销再留着；结束页统计正确，回到列表后待整理为 0。
- UI 测试里竖向输入框是 `textViews`，不是 `textFields`；「不点击直接输入」之前先等输入框 `hasKeyboardFocus == true`，否则慢模拟器上会丢字。
- 单元测试：`OpenIdeasIntent().perform()` 之后 `LaunchRoute.shared.pending == .ideasComposer`。
- 锁屏控件只做手动检查：在 iPhone 14 和 iPhone 16 Pro 上把控件加到锁屏，点击后进入闪念 Tab 且键盘已弹出。
- 按 BACKLOG 约定：先写失败的测试；`scripts/test.sh` 全部通过后才能提交；合并前跑 `scripts/test-matrix.sh`。

## Out of Scope

- 一条闪念拆成多个任务。
- 转入时直接设截止日期或优先级，跳过收集箱。
- 闪念和生成任务之间的文字同步，以及从徽章跳到任务。
- 整理提醒或通知。
- 标签、图片、录音、链接预览、搜索。
- 主屏幕和锁屏的 WidgetKit 小组件（只做控件）、不打开 App 直接记录的 Intent。
- 闪念进垃圾桶界面。

## Further Notes

- 切片 17 留下了闪念占位页和 `ideasPlaceholder` 标识符，切片 45 替换它。测试标识符见 EXPERIENCE.md。
- 备选的单列时间线方案没有采用，原型留在 UX 工作区的 `.working/ideas-options.html`。
- 以后如果要做“不打开 App 直接记录”（Intent 带文字参数），模型不需要改，只需要让 extension 能访问共享的 SwiftData 存储（App Group）。
- 以后打开 iCloud 同步时，`Idea` 已经满足 CloudKit 约束。
