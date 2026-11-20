# iOS 实现可行性评审：闪念（DESIGN.md / EXPERIENCE.md / mockups/ideas.html / docs/spec-ideas.md / BACKLOG 45-49）

评审对象：本目录 `DESIGN.md`、`EXPERIENCE.md`、`mockups/ideas.html`，`docs/spec-ideas.md`，`BACKLOG.md` 切片 45-49
对照代码：`App/Sources/RootView.swift`、`App/Sources/AppNavigation.swift`、`App/Sources/QingTodoApp.swift`、`App/Sources/Ideas/IdeasTab.swift`、`App/Sources/Models/Models.swift`、`App/Sources/Models/TaskStore.swift`、`App/Sources/Tasks/ComposerBar.swift`、`App/Sources/Tasks/TaskComponents.swift`（`CompletionFeedback`、`ToastSlot`、`ToastView`）、`App/Sources/Tasks/TasksTab.swift`、`App/Sources/Goals/GoalsTab.swift`、`App/Sources/Goals/GoalDetailView.swift`（`CheckInSheet`）、`QingCore/Sources/QingCore/{UndoToast,GoalPalette,QuickAdd,AppTab}.swift`、`project.yml`、`docs/adr/0002-cloudkit-ready-model.md`、`App/UITests/ModulesUITests.swift`
平台：App 部署目标 iOS 17.0，Swift 6，iPhone 竖屏；测试运行时 iOS 27.0，iPhone 14 / iPhone 16 Pro。路径均相对仓库根目录。

## 总体结论

**可行，但开工前要先改规格。** 便签墙、操作面板、整理模式、锁屏控件都能用系统 API 在 iOS 17（控件 iOS 18）上做出来，不需要第三方库，也不需要 App Group。问题集中在三处：

1. 状态转换规则自相矛盾（「从未转换过才能转」和「改回待整理后可以重新转入」），切片 45 就要用测试锁定这条规则，按 BACKLOG 工作约定第 4 条，loop 会直接停在这里。
2. 两列 `VStack` + `accessibilitySortPriority` 的写法能让 VoiceOver 顺序正确，但新便签插到最前面时大部分便签会换列，两个 `VStack` 之间换列等于删除再插入，下落动画会变成整面墙闪一下。改成一个自定义 `Layout` 能同时解决动画、阅读顺序和单列切换。
3. 锁屏控件 / Siri 的跳转链路比规格写的长：App Intent 拿不到 SwiftUI 环境，`AppNavigation` 现在只是环境里的闭包；而且其他 Tab 上开着的 sheet 会盖在闪念 Tab 上面，规格只处理了闪念自己的面板和整理模式。

按严重程度统计：阻断 1，高 5，中 10，低 8。

---

## 阻断

### B1. 「只能转换一次」和「改回待整理后可以重新转入」矛盾

- **位置**：`docs/spec-ideas.md`「Implementation Decisions · 状态转换」第 2、3 条，User Stories 15、17，「Testing Decisions」（「只能转换一次、改回待整理后可以重新转换」）；BACKLOG 切片 45（「全部状态转换、只能转换一次」）。
- **问题**：
  - 第 2 条写「只有 `task` 为空**且从未转换过**时可以执行」，第 3 条写 converted 改回 pending 时清空 `task`，「之后可以重新转入」。如果「从未转换过」是一个独立条件，就需要一个持久化的标记（模型字段里没有），而且重新转入永远不会成立；如果不是独立条件，这半句就是多余的。测试用例 「只能转换一次」和「改回待整理后可以重新转换」二者必有一个写不出来。
  - 另外 `task == nil` 这个条件本身也不对：任务被彻底删除后 `task` 自动变成 nil、状态仍是 converted（规格要求保留「已转任务」），按「task 为空即可转」会让它重新出现「转入收集箱」，和「已转任务的操作只有改回待整理、删除」冲突。
  - converted → pending 会清空 `task`，但这一步的撤销没写：撤销后要不要把关联接回去？不接回，撤销后的闪念是「已转任务」但没有任务，和真正转过的闪念不一致。
- **修复**：把规则改成只看状态，不看关联：
  - 可转入 ⇔ `status ∈ {pending, kept}`。converted 本身就挡住重复转换，不需要「从未转换过」，也不需要 `hasTask` 参与判断（`IdeaRecord.hasTask` 只用于显示，或者直接删掉）。
  - 改回待整理的撤销：状态回到 converted，若原任务仍在（`task.modelContext != nil`）就把关联接回，做法同 `TaskStore.restoreGoal(_:links:)`。
  - 测试用例相应改为「converted 不能再转」「converted → pending → converted 生成第二条任务」「任务彻底删除后仍是 converted、不能转」。

---

## 高

### H1. 两列 VStack 会让插入动画和阅读顺序都变复杂，改用一个自定义 `Layout`

- **位置**：EXPERIENCE.md「Component Patterns · 便签墙」「Accessibility Floor」第 2 条；DESIGN.md「Layout & Spacing」；spec「IdeasTab 替换占位页 · 两列便签墙」；BACKLOG 46。
- **问题**：
  - 问题本身是对的：`VStack` 不是辅助功能容器，外层 `HStack` 加 `.accessibilityElement(children: .contain)` 后，两列的便签会被摊平成同一容器的子元素，`accessibilitySortPriority` 在这个容器内生效，VoiceOver 能按时间倒序读。
  - 但「放进较矮的一列」是贪心分配，新便签插在最前面以后，后面每一张的落列都要重算，通常一半以上的便签会换列。两个 `VStack` 里的 `ForEach` 是两个不同的父视图，换列的便签在 SwiftUI 看来是「左列删除 + 右列插入」，只能做 transition，不能做位置动画。450ms 的下落动画会伴随整面墙的淡出淡入。
  - XCUITest 的 `app.buttons.matching(identifier: "ideaNote")` 返回顺序跟视图层级走，不保证跟 `accessibilitySortPriority` 一致，「UI 测试断言前三个元素按时间倒序」可能在两台机型上表现不同。
  - 「高度按文字估算」在中文 + 动态字体下误差很大，两列底部会明显不齐。
- **修复**：写一个 `MasonryLayout: Layout`（iOS 16+，代码里已有 `FlowLayout: Layout` 可参照），子视图按创建时间倒序作为同一个 `ForEach` 传进去：
  - `sizeThatFits` / `placeSubviews` 里用 `subview.sizeThatFits(.init(width: columnWidth, height: nil))` 量真实高度，交给 QingCore 的分配函数（输入高度数组和列数，输出每项的列号和 y），QingCore 照样可以单测。
  - 同一个父视图、同一个 `id`，换列时 `withAnimation` 会直接做位置动画；新便签用 `.transition(.move(edge: .top).combined(with: .opacity))`，减弱动态效果下改 `.opacity`。
  - 视图顺序就是数据顺序，VoiceOver 和 XCUITest 都按时间倒序，不需要 `accessibilitySortPriority`，也不需要每次插入重算优先级。
  - 列数作为参数，`dynamicTypeSize.isAccessibilitySize` 时传 1，单列切换不用另写一套视图。
  - 规格里把「两列用普通 VStack」和「accessibilitySortPriority = 总数 − 序号」两句删掉，改为「一个自定义 Layout，视图顺序即阅读顺序」。

### H2. App Intent 到不了现有的 `AppNavigation`，需要一个 App 级的路由对象

- **位置**：spec「锁屏入口」（「跳转经过现有的 `AppNavigation`，不新增 URL scheme」）；BACKLOG 49；`App/Sources/AppNavigation.swift`、`App/Sources/RootView.swift:5-25`。
- **问题**：
  - `AppNavigation.swift` 只是两个 `EnvironmentKey`，`selection` 是 `RootView` 的 `@State`。`AppIntent.perform()` 在视图树之外执行，读不到环境，也改不了 `@State`。
  - 冷启动时 `perform()` 可能在 `RootView` 出现之前就执行完了，一次性的「事件」会丢，必须是一个「待处理请求」，界面出现并且 scene 变成 active 时再消费。
  - 控件要能打开 App，Intent 类型必须同时编进 App 和 widget extension 两个 target（extension 里只用来声明控件，`perform` 在 App 进程里跑）。如果 `perform` 直接引用 App 里的类型，extension 编译不过。
  - Swift 6 下 `static var openAppWhenRun: Bool = true`、`static var title` 这种可变静态属性会报并发安全错误。
- **修复**：
  - 新增 `App/Shared/OpenIdeasIntent.swift` 和 `App/Shared/LaunchRoute.swift`，`project.yml` 里两个 target 的 `sources` 都列上 `App/Shared`。`LaunchRoute` 是 `@MainActor @Observable final class`，带一个 `static let shared` 和 `var pending: Request?`（只有 `.ideasComposer` 一种）。Intent 的 `perform()` 标 `@MainActor`，只做 `LaunchRoute.shared.pending = .ideasComposer`。
  - 静态属性写成 `static let title: LocalizedStringResource = "记一条闪念"`、`static let openAppWhenRun = true`；运行时是 iOS 27，再加 `@available(iOS 26, *) static let supportedModes: IntentModes = .foreground`，避免弃用警告。
  - `RootView` 读 `LaunchRoute.shared`，`onChange(of: route.pending)` 时切 `selection = .ideas` 并发出聚焦请求（见 M1），消费后置 nil。把 `AppNavigation.swift` 里的 `taskCenterRequest` 模式扩展一个 `ideasComposerRequest: Int` 即可，不用重写导航。
  - 规格这句改成「跳转经过 App 级的 `LaunchRoute`，再由 `RootView` 转成现有的环境请求」。
  - 补一条单元测试：`try await OpenIdeasIntent().perform()` 后 `LaunchRoute.shared.pending == .ideasComposer`。这是锁屏入口唯一能自动化的部分。

### H3. 锁屏 / Siri 进入时，别的 Tab 上开着的面板会盖住闪念输入框

- **位置**：EXPERIENCE.md「State Patterns」最后一行（只写了整理模式和操作面板）；`App/Sources/RootView.swift:19`（`EditPanelOverlay`）、`App/Sources/Goals/GoalsTab.swift:80-96`（`NewGoalSheet`、`SettingsView`、`CheckInSheet` 三个 sheet、`CelebrationOverlay`）、`App/Sources/Tasks/TasksTab.swift:61`（设置 sheet）。
- **问题**：从 `TabView` 子视图弹出的 sheet 挂在窗口上，切换 `selection` 不会关掉它。用户在目标进度开着新建目标面板、锁屏后点控件，App 切到闪念 Tab，但新建面板还在最上面，`@FocusState` 设到被盖住的输入框上，键盘要么不弹，要么弹给面板里的字段。`RootView` 层的任务编辑面板（`EditPanelOverlay`）同理。
- **修复**：
  - 规格补一条：通过锁屏、Siri 进入时，先关闭所有正在显示的面板和覆盖层，未保存的输入按各自「关闭」的规则处理（编辑面板即时写入，新建目标面板丢弃草稿），然后再切 Tab 聚焦。
  - 实现：`RootView` 处理路由请求时先 `editPanel.close()`，再用 `UIApplication.shared.connectedScenes` 拿到 key window 的 `rootViewController`，调用 `dismiss(animated: true) { … }`，在完成回调里切 `selection` 并发聚焦请求。这是一处统一出口，比在每个 Tab 里各自监听路由少写很多代码。
  - 闪念自己的整理模式也走这个出口；「未过期的撤销带到列表页」需要整理模式在 `onDisappear` 里交出 Toast（见 M7），不依赖由谁关掉它。

### H4. VoiceOver 下 Toast 显示 8 秒，和现有代码的 30 秒冲突

- **位置**：EXPERIENCE.md「Accessibility Floor」（「VoiceOver 开启时显示 8 秒」）；`QingCore/Sources/QingCore/UndoToast.swift:10`（`assistedDuration = 30`，注释写明 WCAG 2.2.1 要求 10 倍）、`App/Sources/Tasks/TaskComponents.swift:176-189`（`dismissWhenExpired` 同时覆盖切换控制）。
- **问题**：规格和全 App 统一的规则不一致，也比现有规则宽松（8 秒不满足注释里引用的 10 倍）。按 BACKLOG 工作约定第 4 条，这属于需求冲突，loop 会停下。
- **修复**：删掉「8 秒」，改为「沿用 `UndoToast.assistedDuration`（VoiceOver 和切换控制下 30 秒）」。整理模式和列表页都不新增时长常量。

### H5. 切片 45 依赖切片 49 才有的入口，切片 46 太大

- **位置**：BACKLOG 切片 45（「底部输入条在标签栏、锁屏控件、Siri 进入时自动聚焦」）、46、49。
- **问题**：
  - 45 的验收包含「锁屏控件、Siri 进入时自动聚焦」，但控件、Intent、`AppShortcutsProvider` 都在 49。loop 做 45 时要么提前做 49 的 extension，要么无法验收。
  - 46 同时包含分段、概览块、瀑布流 Layout、下落动画、操作面板（含可编辑多行文字、内容高度 detent）、自定义操作、软删除和两处清理、空状态、深色和增强对比度，是这五个切片里最大的一个，失败重试两次就会进 `BLOCKED.md`。
- **修复**：
  - 45 只验收「从标签栏进入时聚焦」和「聚焦请求接口」（`ideasComposerRequest`），锁屏和 Siri 的那半句移到 49。
  - 46 拆成 46a「分段、概览块、便签墙（Layout + 分配规则 + 动画 + 单列）、空状态、配色」和 46b「操作面板、留着 / 改回待整理 / 删除和撤销、自定义操作、软删除和清理」。
  - 模型里的 `task` / `sourceIdea` 关系仍在 45 一次加好，避免 47 再迁移一次，这点规格已经写对。

---

## 中

### M1. 「进入 Tab」只能用显式请求判断，不能用 `onAppear`

- **位置**：EXPERIENCE.md「Component Patterns · 输入条」第 1、2 条；spec「IdeasTab 替换占位页」第 4 条。
- **问题**：
  - `TabView` 里子视图的 `onAppear` 在切 Tab 时触发，但关闭 `fullScreenCover` 后，呈现它的视图也会再触发一次 `onAppear`，冷启动也会触发。用 `onAppear` 判断「进入 Tab」会让退出整理模式重新弹键盘，正好违反规格。
  - 切 Tab 动画还没完成时设 `@FocusState`，键盘经常不弹；App 从锁屏被 Intent 拉起时，scene 还没 active 就设焦点也会失败。
- **修复**：
  - `RootView` 里 `.onChange(of: selection) { _, new in if new == .ideas { ideasComposerRequest += 1 } }`，路由请求（H2）也加 1。`IdeasTab` 只在 `onChange(of: ideasComposerRequest)` 里聚焦，和 `TasksTab` 处理 `taskCenterRequest` 的写法一致。
  - 聚焦放到 `Task { @MainActor in try? await Task.sleep(for: .milliseconds(350)); … }`，冷启动时等 `scenePhase == .active` 后再执行。
  - 区分辅助技术：`UIAccessibility.isVoiceOverRunning || UIAccessibility.isSwitchControlRunning`（`dismissWhenExpired` 已经这样用）。标签栏入口且辅助技术开启时只设 `@AccessibilityFocusState`（同样延迟约 500ms，参照 `ToastView`），VoiceOver 焦点落在 `TextField` 上不会弹键盘，符合规格。请求里带上来源（`.tabBar` / `.intent`），Intent 来源照常设 `@FocusState`。

### M2. 关闭操作面板或整理模式后，系统可能把键盘还给输入框

- **位置**：EXPERIENCE.md「输入条」第 1 条（「关闭操作面板、退出整理模式……不重新弹键盘」）。
- **问题**：输入框有焦点时轻点便签打开 sheet，UIKit 会让输入框失去第一响应者；sheet 关闭后，UIKit 可能把原来的第一响应者恢复回去，键盘自己又弹起来。这不是代码主动聚焦，靠「不设焦点」挡不住。
- **修复**：打开操作面板和整理模式之前先 `composerFocused = false`，再设 `selectedIdea` / `isTriaging`。在 iPhone 14 上手动确认一次 sheet 关闭后键盘不回来。

### M3. 输入条：Return 保留焦点要用现有的竖向 TextField 写法；键盘「完成」建议放进输入条

- **位置**：EXPERIENCE.md「输入条」第 3、4 条，「Interaction Primitives · 硬件键盘」；spec「底部输入条沿用切片 29」；`App/Sources/Tasks/ComposerBar.swift:72-80`、`:91-100`。
- **问题**：
  - 单行 `TextField` 的 `.onSubmit` 会结束编辑、收起键盘，再设回焦点会有一次键盘闪动。`ComposerBar` 用 `TextField(axis: .vertical)` 加「检测到换行就提交」绕开了这个问题，闪念输入条要照搬，不能用 `.onSubmit`。
  - `ToolbarItemGroup(placement: .keyboard)` 只在 `NavigationStack` 内、且 `TextField` 获得焦点时出现；放在 `safeAreaInset` 里的字段、多个 Tab 各自有 `NavigationStack` 时，iOS 17 上有工具栏不出现或重复出现的已知问题，iOS 26 以后键盘外观也变了。切片 29 的任务输入条用的是条内的「收起」按钮（`chevron.down`，`.keyboardShortcut(.cancelAction)`，44pt），已经通过两台机型的测试。
  - `ComposerBar` 本身和任务页绑得很紧（`page`、日期和优先级 chip、折叠态），不适合加参数复用。
- **修复**：新写一个小的 `IdeaComposer`（约 60 行），照搬竖向 `TextField` + 换行提交、44pt 发送按钮（`.keyboardShortcut(.defaultAction)`）、条内「收起键盘」按钮（`.keyboardShortcut(.cancelAction)`，`accessibilityLabel("收起键盘")`，标识符 `keyboardDone`）。规格把「键盘上方的系统工具栏」改成「输入条右侧的收起按钮，键盘弹出时显示」。如果一定要系统工具栏，至少在两台机型上先做一个 spike 确认。

### M4. 列表页 ⌘Z 和输入框的文字撤销冲突

- **位置**：EXPERIENCE.md「Interaction Primitives · 硬件键盘」（「列表页有撤销 Toast 时 ⌘Z 撤销」）。
- **问题**：闪念页的输入框几乎一直有焦点。第一响应者是文本框时，⌘Z 先被它的 `undoManager` 处理（撤销刚打的字），按钮上的 `.keyboardShortcut("z", modifiers: .command)` 收不到，或者行为取决于系统版本。
- **修复**：规格改为「输入框没有焦点、且有撤销 Toast 时 ⌘Z 撤销」，或者干脆去掉列表页的 ⌘Z（Toast 上的按钮已经可以用 Tab 键和 VoiceOver 到达）。整理模式里没有文本框，⌘Z 没有冲突。

### M5. 操作面板的内容高度 detent 要量内部内容，编辑时切到 `.large`

- **位置**：EXPERIENCE.md「Component Patterns · 操作面板」；DESIGN.md「Components · 操作面板」。
- **问题**：`ScrollView` 会占满给它的高度，量 `ScrollView` 本身得不到内容高度。动态替换 `presentationDetents` 的集合时（比如编辑时文字变多），sheet 会跳动。键盘弹出后，`.height(h)` 的 sheet 只会上移，不会变高。
- **修复**：
  - 在 `ScrollView` 里面的 `VStack` 上用 `onGeometryChange(for: CGFloat.self) { $0.size.height }`（iOS 16 起可用，已向后部署）量高度，加上拖动条和安全区后作为 `.height(min(h, 屏幕高 * 0.9))`。
  - 写成 `.presentationDetents([.height(h), .large], selection: $detent)`，原文 `TextField` 获得焦点时 `detent = .large`，和 `CheckInSheet`（`GoalDetailView.swift:724-727`）一样。量到的高度只在 sheet 出现前和动态字体变化时更新，编辑过程中不改集合。
  - 多行原文用 `TextField(axis: .vertical)`，提交规则照 `EditPanel`：`onChange` 里规范化后写入，关闭时 `QuickAdd.title(from:)` 为 nil 就恢复原文并播报。规格没说 Return 在原文里是换行还是结束编辑，建议和任务标题一致（换行被去掉、结束编辑）。
  - `.presentationDragIndicator(.visible)` 在 iOS 16 起可用，没有问题。

### M6. 整理模式的播报和焦点移动会互相打断，读两遍正文

- **位置**：EXPERIENCE.md「Accessibility Floor · 整理模式」第 1、2 条；`App/Sources/Tasks/TaskComponents.swift:170-174`（`show` 固定播报「……，可撤销」）。
- **问题**：每处理一张，规格既要播报「已删除。下一条：正文」，又要把焦点移到新卡片正文（读出正文和「第 2 条，共 5 条」）。VoiceOver 焦点变化会打断普通优先级的播报，结果要么只听到半句，要么正文读两遍。直接用 `CompletionFeedback.show` 还会多一句「，可撤销」。
- **修复**：播报只说动作，「已删除」，用 iOS 17 的 `AttributedString` + `accessibilitySpeechAnnouncementPriority = .high`；正文由焦点移动读出。顺序是先播报，约 300ms 后再设 `@AccessibilityFocusState`。在 iPhone 14 上用 VoiceOver 实听确认。

### M7. 多步撤销和 Toast 带回列表页，需要给 `CompletionFeedback` 加一个入口

- **位置**：EXPERIENCE.md「整理模式」第 5-7 条；spec「整理模式」第 4 条；`App/Sources/Tasks/TaskComponents.swift:11-190`。
- **问题**：`CompletionFeedback` 只有一个 `pendingUndo`，`show` 是 private 的，外面没法放进一条「已经过了一半时间」的 Toast。整理模式的操作栈是另一回事，不应该塞进 `CompletionFeedback`。
- **修复**：
  - 操作栈放在整理模式自己的 `@State`（每步存 `(ideaID, previousStatus, createdTask?)`），QingCore 的队列负责索引和统计。撤销一步：kept → 改回原状态；converted → `context.delete(task)` 并改回原状态；deleted → 清 `deletedAt`。
  - `CompletionFeedback` 新增 `func adopt(_ toast: UndoToast, undo: @escaping () -> Void)`，直接赋值 `toast` 和 `pendingUndo`，不重新计时、不播报。`dismissWhenExpired` 按 `expiresAt` 算剩余时间，不需要改。整理模式在 `onDisappear` 里如果最后一条 Toast 未过期，就把它和「撤销栈顶这一步」的闭包交给列表页的 `feedback`。
  - `ToastView` 加 `var autoFocus = true`，在 `.task` 里多判断一次。这条规格写得对，改动很小。
  - 撤销按钮在卡片飞出期间也要禁用，否则 350ms 内点撤销会和正在提交的那一步交错。

### M8. 明眼用户「连续撤销到第一张」没有入口

- **位置**：EXPERIENCE.md「整理模式」第 5、6 条，「State Patterns · 整理模式第一张」。
- **问题**：Toast 3 秒后消失，结束页之前只有 VoiceOver 的自定义操作「撤销上一步」和硬件键盘 ⌘Z。普通用户在中途想撤销两步之前的操作，按规格没有地方点。也没写点了 Toast 的「撤销」之后，要不要为更早的那一步再显示一条 Toast。
- **修复**：二选一写进规格。推荐：栈非空时，顶栏 ✕ 右侧常驻一个「撤销」文字按钮（44pt，标识符 `triageUndo` 复用），结束页的「撤销上一步」是同一个按钮；Toast 只用来提示刚做了什么。另一种：撤销后为新的栈顶再显示一条 Toast，但这样 Toast 会一直在。

### M9. 「做不到的话不自动弹键盘」需要现在就定

- **位置**：EXPERIENCE.md「Responsive & Platform」第 2 句。
- **问题**：这是一个要等实现后再决定的条件需求，loop 无法自动判断「是否做得到」。按 iPhone 14（844pt）粗算：状态栏 47、导航栏 44、键盘约 336、最大辅助功能字号下输入条约 100，剩下约 300pt，而辅助功能字号下上下排列的概览块本身就接近这个高度，基本做不到「概览块加一张便签」。
- **修复**：直接定为「`dynamicTypeSize.isAccessibilitySize` 时从标签栏进入不自动弹键盘，只聚焦（同 VoiceOver 的处理）；锁屏和 Siri 入口照常弹」。真机检查改为验证这条规则。

### M10. Siri 和快捷指令的中文短语需要中文本地化

- **位置**：spec「锁屏入口」第 2 条；`project.yml`（没有设置 `developmentLanguage`，XcodeGen 默认 `en`）。
- **问题**：`AppShortcutsProvider` 里的短语按 App 的本地化表匹配。开发语言是英文、又没有 zh-Hans 本地化时，Siri 语言设为中文的用户说「用轻待办记一条闪念」可能匹配不上；短语还必须包含 `\(.applicationName)`。
- **修复**：`project.yml` 的 `options` 加 `developmentLanguage: zh-Hans`（App 里所有文字本来就是中文），或者新增 `App/Resources/AppShortcuts.xcstrings` 并提供 zh-Hans。短语至少两条：「用\(.applicationName)记一条闪念」「\(.applicationName)闪念」。`AppShortcutsProvider` 放在 App target（iOS 16 起可用），不进 extension。

---

## 低

### L1. XcodeGen 新增 extension 的具体设置

- **位置**：spec「锁屏入口」第 1 条；`project.yml`。
- **说明**：方向没问题。App 是 iOS 17、extension 是 iOS 18 可以共存，iOS 17 设备上系统不加载这个 extension；只打开 App 不需要 App Group。需要注意的设置：`type: app-extension`、`deploymentTarget: "18.0"`、`PRODUCT_BUNDLE_IDENTIFIER: io.github.polym.qingtodo.IdeasControl`；`GENERATE_INFOPLIST_FILE` 不会生成 `NSExtension`，要用 XcodeGen 的 `info:` 写 `NSExtensionPointIdentifier: com.apple.widgetkit-extension`；App target 的 `dependencies` 加 `- target: IdeasControl`（默认 embed）。`ControlWidget` 和 `@main WidgetBundle` 只放 extension。`xcodebuild test` 会多编一个 target，iOS 27 模拟器上没有影响，测试 target 不用改。`.controlWidgetActionHint` 是 iOS 18 API，只在 extension 里用，没问题。

### L2. SwiftData 模型和迁移没有问题，注意几个写法

- **位置**：spec「Implementation Decisions」第 2-4 条；`App/Sources/Models/Models.swift`、`App/Sources/Models/TaskStore.swift:8-10`。
- **说明**：新增实体和 `TaskItem` 上一个可选的对一关系，属于自动轻量迁移，之前切片加字段也都没写 `SchemaMigrationPlan`，可以照旧。注意：`@Relationship(deleteRule: .nullify, inverse: \TaskItem.sourceIdea)` 只写在 `Idea.task` 一侧，两侧都写 `inverse` 会报循环引用；`Idea` 要加进 `TaskStore.modelTypes`；状态字段沿用 `statusRaw: String` 命名。`colorRaw` 的参数「含已软删除的闪念数」用 `context.fetchCount(FetchDescriptor<Idea>())` 即可。`emptyTrash` 和 `purgeExpired` 各加一段「`deletedAt != nil` 的 Idea」，做法同 `deletedSubtasks`，可以。

### L3. 撤销转换会物理删除任务

- **位置**：spec「状态转换 · converted 的撤销」；ADR 0002（「彻底删除只发生在垃圾桶清理时」）。
- **说明**：字面上和 ADR 0002 不一致，但 `TaskStore.undoCheckIn` 已经对生成任务用 `context.delete`，有先例，撤销窗口内用户也来不及对这条任务做别的。可以照做，建议在 spec 里注明「同 `undoCheckIn`，撤销时直接删除生成的任务」，免得 loop 当成冲突。

### L4. 相对时间和「今天记了」需要定时刷新

- **位置**：EXPERIENCE.md「State Patterns · 跨午夜」，「Voice and Tone · 便签时间」。
- **说明**：「刚刚」变「10:24」要按分钟刷新，跨午夜要重算。照 `TasksTab` 的做法：`@State now`，`scenePhase == .active` 和 `significantTimeChangeNotification` 时更新，墙外面套 `TimelineView(.everyMinute)`。「刚刚」的阈值规格没写，建议定为 1 分钟内，写进 QingCore 的相对时间函数并测试。

### L5. 整理模式的按钮禁用和键盘快捷键

- **位置**：EXPERIENCE.md「整理模式」第 4 条，「Interaction Primitives · 硬件键盘」。
- **说明**：飞出期间禁用用 iOS 17 的 `withAnimation(_:completionCriteria:_:completion:)`，在 completion 里解除；减弱动态效果下的淡入淡出也走同一个 completion。QingCore 按当前卡片 id 执行作为第二道保险，可以。`.keyboardShortcut("1", modifiers: [])` 这类无修饰键快捷键 iPhone 外接键盘支持；✕ 用 `.keyboardShortcut(.cancelAction)` 加 `.accessibilityAction(.escape)`。VoiceOver 开着单键快速导航时数字键会被它拿走，属于系统行为，可以接受。

### L6. Toast 消失后的焦点去向可以做，用一个按 id 的焦点状态

- **位置**：EXPERIENCE.md「Accessibility Floor」第 6 条。
- **说明**：墙上用一个 `@AccessibilityFocusState private var focusedNote: UUID?`，每张便签 `.accessibilityFocused($focusedNote, equals: idea.id)`；概览块用另一个 Bool。QingCore 提供「删除项的下一张、否则上一张、否则 nil」的邻居函数并测试。成本比看起来高一点，但不需要新 API。

### L7. 不懒加载的墙有上限

- **位置**：EXPERIENCE.md「便签墙」（「闪念数量不大，不用 Lazy」）。
- **说明**：待整理确实不多，但「已整理」分段只增不减（留着的闪念永远在）。自定义 `Layout` 也是一次量完所有子视图，几百条没有问题，上千条首帧会慢。本期可以接受，实现时在 Layout 上留一句 `ponytail:` 注释写明上限，超过时改成按月分段或分页。

### L8. UI 测试的两处细节

- **位置**：spec「Testing Decisions」第 4、5 条；`App/UITests/ModulesUITests.swift:38-39`。
- **说明**：竖向 `TextField` 在 XCUITest 里是 `textViews`，不是 `textFields`，查 `ideaComposer` 时要用 `app.textViews["ideaComposer"]` 或 `descendants(matching: .any)`。「不点击直接输入」依赖延迟聚焦，测试要先等输入框 `hasKeyboardFocus == true`（`NSPredicate(format: "hasKeyboardFocus == true")` + `XCTNSPredicateExpectation`），否则在慢模拟器上会丢字。改用 H1 的 Layout 后，「前三个元素按时间倒序」按 `ideaNote` 的查询顺序断言就是可靠的。

---

## 确认没有问题的部分

- `.scrollDismissesKeyboard(.interactively)`（iOS 16）、`.sensoryFeedback(.impact(weight: .light))` 和 `.success`（iOS 17）、`accessibilityAction(named:)`、`accessibilityInputLabels`、`@Environment(\.accessibilityReduceMotion)` / `accessibilityReduceTransparency`，都在部署目标内，项目里已有用法。
- 输入条 `safeAreaInset` 贴键盘、盖住标签栏，切片 29 在 iOS 27 两台机型上已经验证过同样的结构。
- 颜色全部复用 `Color.goal(_:)`、`goalAction`、`onGoalAction`、`goalPage`，`Theme.swift` 里都已存在；新增的对比度组合可以照现有方式写进 `ColorContrastTests`。
- 闪念作为独立实体、不进 `InboxQuery` / `TodayQuery`，转入收集箱复用 `TaskStore.addTask`，设计合理，现有查询不用改。
- 不需要 App Group，不需要 URL scheme，不需要第三方库。
