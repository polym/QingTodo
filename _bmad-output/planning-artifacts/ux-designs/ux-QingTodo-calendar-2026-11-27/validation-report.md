# 验证报告 — 轻待办 · 日历交互统一

- **DESIGN.md:** `/Users/polym/Work/QingTodo/.claude/worktrees/calendar-interaction-ux-256b5d/_bmad-output/planning-artifacts/ux-designs/ux-QingTodo-calendar-2026-11-27/DESIGN.md`
- **EXPERIENCE.md:** `/Users/polym/Work/QingTodo/.claude/worktrees/calendar-interaction-ux-256b5d/_bmad-output/planning-artifacts/ux-designs/ux-QingTodo-calendar-2026-11-27/EXPERIENCE.md`
- **生成时间:** 2026-11-27T19:25

## 总体结论
四个评审都认为方向对：去掉小横条和箭头、整月点日期不收起、任务统一走编辑面板、格子减标记，都是实在的简化。规范结构完整，继承链和代码引用都能解析。
但现在还不能交给开发。问题集中在三处：编辑面板里改完成状态和改日期之后的提示没想透（时机、按钮、时长、完成时间被改写）；去掉箭头后，语音控制和习惯月历没有可用的翻页方式；日期选择器换成 accent 后浅色对比度不达标。另有四项需要你拍板（D1–D4），其余都有明确的修法。

## 各类结论
- 流程覆盖 — adequate
- Token 完整 — adequate
- 组件覆盖 — thin
- 状态覆盖 — thin
- 视觉参考 — strong
- 冗余和过度规定 — adequate
- 继承纪律 — adequate
- 形状 — strong

### 高（11）

**[交互 · 可行性 · 结构]** 改日期后的提示按钮各不相同，现有提示组件只支持「撤销」（EXPERIENCE › Voice and Tone；TaskComponents ToastView）
查看 / 去任务 / 撤销三种按钮，最容易误触的「改到今天」反而不能撤销；ToastView 按钮文字写死为撤销。
修复：待定 D1：统一用「撤销」，或给 CompletionFeedback 加自定义按钮。

**[交互 · 可行性 · 结构]** 面板里勾选、取消勾选的提示时机没定，勾完成会弹两次（EXPERIENCE › Voice and Tone；EditPanel header）
feedback.complete 点下就弹「已完成 · 撤销」，规范又要关面板时再弹一次；取消勾选现在没有提示也没有撤销。
修复：沿用任务 Tab：状态提示在点的那一刻出现，取消勾选改走 feedback.reopen；关面板只出日期类提示。

**[交互 · 可行性]** 取消完成再勾回，完成时间被改成现在（EditPanel.swift:208-213）
reopen 清空 completedAt，再勾选按 now 记，昨天的记录跑到今天，和「不能改完成日期」矛盾。
修复：面板打开时记下 completedAt，勾回时恢复原时间，不提示。两个 Tab 都改。

**[交互]** 取消完成后去哪，用户无法预判（EXPERIENCE › 编辑面板里的已完成任务；Flow 2）
去向取决于原截止日期，但面板把截止日期藏了，提示只写「已标记为未完成」。
修复：待定 D3：保留截止日期，或改成只读「原定 X」。

**[交互]** 斜向拖动会同时翻页和展开（EXPERIENCE › Interaction Primitives；FoldingCalendar simultaneousGesture）
方向在拖动结束时才判，分页 ScrollView 和竖向拖动同时生效；收起态开放横滑后几乎每次都会碰到。
修复：在最初 10–12pt 位移时锁定方向，另一方向取消。

**[无障碍 · 可行性]** 语音控制翻不了月，input label 用法是错的（EXPERIENCE › Accessibility Floor；CalendarTab.titleControl）
说「上个月」触发的是标题的展开收起；语音控制也触发不了 adjustable。
修复：待定 D2：保留轻量箭头，或改成标题上的自定义动作。

**[无障碍 · 可行性]** 「月历卡加 adjustable 翻周」在 SwiftUI 里做不成（EXPERIENCE › Accessibility Floor）
容器可调就要合并成一个元素，7 个格子按钮会被吞掉。
修复：只在标题放一个可调元素：收起翻周、展开翻月，值写当前范围；加 accessibilityScrollAction。

**[无障碍 · 结构 · 交互 · 可行性]** 习惯月历去掉箭头后没有替代，横滑还会碰到返回手势（EXPERIENCE › 习惯打卡月历；HabitDetailView）
读屏、切换控制、语音控制都回不到上个月补打卡；页面是 push 进来的，左边缘右滑会返回。
修复：随 D2 一起定；横滑只在格子区域、避开左边缘。

**[无障碍 · 结构]** 日期选择器 tint 换成 accent，浅色对比度不达标（DESIGN › date-picker.tint）
tint 文字 5.66 → 3.29，选中日约 4.51 → 2.77；父规范禁止 accent 写小字和橙底白字。
修复：tint 用 accent-text（浅 #B83A15、深 #FF8A5C），也就是保持现在的 brand；改打卡时间面板同样处理。

**[结构 · 交互 · 无障碍 · 可行性]** 提示时长和现有机制冲突，范围不清（EXPERIENCE › Accessibility Floor；UndoToast.swift）
现有撤销 3 秒、离开提示 2 秒、辅助技术开启 30 秒；规范另写 5 秒、读屏不消失，没说只改日历还是全 App。
修复：沿用现有 UndoToast 时长，不新立规则。

**[可行性]** 加 TaskPage.calendar 会让 TasksTab 编译失败（EXPERIENCE › Component Patterns；TasksTab.swift:38）
switch 不再穷尽；LeaveHint 会走任务中心分支。
修复：不加 TaskPage case：EditPanelPresenter.open 带打开时快照和关闭回调，去向判断写成 QingCore 纯函数并配单测。

### 中（24）

**[交互]** 同一屏横滑有三种步长，按周滑会改选中日（EXPERIENCE › Interaction Primitives）
周条只有 52pt 高，紧挨列表，用户分不清在滑周还是滑天。
修复：写明这个取舍：按周滑会改选中日；Flow 1 体现。

**[交互]** 整月不收起后，iPhone 14 上列表只剩约 3 行（EXPERIENCE › 整月里点一天）
规范只写不收起，没写何时收起。
修复：待定 D4：列表往上滚时收起，或一直不收起。

**[交互]** 「查看」「今天」会收起月历，点日期却不收起（EXPERIENCE › Voice and Tone；今天按钮）
同样是跳到某天，行为不一致。
修复：跳转保持当前展开状态，展开时翻到目标月。

**[交互 · 可行性 · 结构]** 一次编辑多处改动时用哪条提示没有优先级（EXPERIENCE › Voice and Tone）
取消完成又改日期、改日期再删除等组合没写。
修复：删除 / 放弃 > 状态变化 > 日期变化，只出一条。

**[交互]** 和任务 Tab 的离开提示说法不一致（EXPERIENCE › Voice and Tone；父规范 2026-11-15）
任务 Tab 用「已安排到」，日历用「已移到」；任务 Tab 取消完成没有提示。
修复：动词沿用 LeaveHint 现有写法；去掉「在日历中查看」后缀。

**[交互]** 隐藏已完成任务的截止日期，和父规范「所有字段可编辑」冲突（EXPERIENCE › IA；父规范 2026-11-15）
两份规范互相矛盾。
修复：随 D3 一起定。

**[交互]** 过去日和今天的按钮文字不一致（EXPERIENCE › Voice and Tone）
今天「还有 N 项」，过去「去任务」；数字口径没写。
修复：两处都用「还有 N 项」，写明只算当天截止、到现在没做完的。

**[交互]** Flow 3「看看哪天落下了」只能一天天点（EXPERIENCE › Flow 3）
过去日格子上没有任何过期标记。
修复：不加标记，改写 Flow 3，写明日历不负责找漏项。

**[交互]** 目标打卡在两个 Tab 的路径不同（EXPERIENCE › 任务行）
日历先弹只读卡片，任务 Tab 直接进目标详情。
修复：写明这是例外：日历里需要「撤销这次打卡」。

**[交互 · 可行性 · 结构]** 改到过去或超出 12 个月时文案和跳转出错（EXPERIENCE › Voice and Tone）
选上周三会提示「已移到今天」；超出范围的「查看」跳不过去。
修复：文案写实际日期，过去的加「已逾期」；按钮统一撤销后跳转问题消失。

**[可行性]** 「打卡改时间」和「不支持改完成日期」冲突（EXPERIENCE › IA；main 2c3a029）
计数目标的打卡已能在目标详情改到别的日子，日历记录会悄悄换一天。
修复：把「不支持改完成日期」限定为普通任务；返回日历不提示，写成已知行为。

**[可行性]** 编辑面板接入日历缺 sourceFrame 和冻结（DayContent.swift；CalendarTab.swift）
面板开着时改动会让背后那行立刻消失，缩回动画没有落点；PlannedRow 不是按钮。
修复：照 TaskRow 记行位置；面板打开时冻结当天内容；PlannedRow 改成按钮。

**[可行性 · 交互]** 按周滑不跟手，边界规则不完整（EXPERIENCE › 月历卡）
实现上松手后整周换掉；同一星期几超出范围时怎么办没写。
修复：松手后用 push 过渡滑入；超出范围选范围内最近的一天。

**[可行性]** 展开时按天滑跨月，月历不跟着翻（CalendarTab.swift followSelectedMonth）
以前点日期就收起所以没问题，现在会看不到选中日。
修复：展开时月历跟着翻。

**[可行性 · 无障碍]** 「减少动态效果」的淡入淡出只能用于程序触发的翻页（EXPERIENCE › Accessibility Floor）
手指拖动的分页滚动没法换成淡入淡出。
修复：写明手指拖动保持跟手，程序触发的翻页才淡入淡出。

**[无障碍]** 翻周、翻月后播报什么、焦点落在哪没写（EXPERIENCE › Accessibility Floor）
读屏用户不知道换到了哪天。
修复：可调元素的值随翻页更新，焦点留在元素上；到边界时值不变。

**[无障碍]** 编辑面板里取消完成没有播报，勾选框没有状态值（EXPERIENCE › 编辑面板里的已完成任务）
「恢复」「标记为未完成」「取消完成」三种说法。
修复：勾选框值为已完成 / 未完成；点后播报；「完成于」合成一个静态元素。

**[无障碍]** 选中态只剩一条细短线，增强对比度和粗体文本下没有加强（DESIGN › heat-cell）
浅色 3.29，刚过 3:1。
修复：增强对比度时短线用 accent-text、20 × 4pt；粗体文本或不以颜色区分时保留选中日数字加粗。

**[无障碍]** 习惯格没有字号上限，热区不够 44pt（DESIGN › habit-cell）
CheckInCell 用不受限的 subheadline，行高 40pt。
修复：复用 HeatCell 的字号上限和大内容查看器；最小高度 44pt；标签带「今天」。

**[无障碍]** 深色选择器「今天且选中」白字只有 2.32（EXPERIENCE › Open Questions）
现在就存在，规范没给判断标准。
修复：真机确认后接受系统限制，在选择器上方加一行当前选中日期文字。

**[无障碍]** 提示的焦点和按钮标签（ToastView）
有按钮时会抢焦点，和「关面板后焦点回到原卡片」冲突。
修复：沿用现有 ToastView 行为；按钮统一撤销后标签自明。

**[可行性]** 测试标识符表说「不用改」，有几条会失败（EXPERIENCE › 测试标识符）
ModulesUITests:33 等「今天」按钮；CalendarUITests:62、:64；GoalsUITests:474。
修复：表里补上这些用例和改法。

**[结构]** 「完成于」没有视觉规格；组件名一处叫日历卡、一处叫月历卡（DESIGN › Components；EXPERIENCE）
下游不知道字体颜色；名字对不上。
修复：DESIGN 补「完成于」一行；统一叫「月历卡（calendar-card）」。

**[结构]** 几种去向和习惯补打卡没有流程（EXPERIENCE › Key Flows）
只有改到未来日和取消完成有流程。
修复：Flow 1 加撤销分支；加一个习惯补打卡流程。

### 低（15）
- DESIGN 里 {colors.textSecondary}、brand 是代码名，不是 token（结构）
- LeaveHint.dayLabel 是 internal，App 层调不到；日期格式在三处重复（结构 · 可行性）
- 删除 TaskDetailView 后要一起清的死代码：CalendarRoute.task、EntrySheetAction.openTask 等（可行性）
- 习惯格直接用 HeatCell 需要加填充档位覆盖和变暗参数（可行性）
- 安排灰点保持 5pt，不缩到 4pt（无障碍）
- 「今天」按钮隐藏后读屏焦点没有落点（交互）
- 「日期没变不提示」要写明以打开面板时的值为准（交互）
- 过期任务后来完成，记在完成那天，过去那天的提示会消失（交互）
- 不能改完成日期，补记的事无路可走，留作 Open Question（交互）
- 空的未来日没有引导去任务 Tab（交互）
- 过去日有过期任务时，空态「休息也是一种安排。」和提示打架（交互 · 可行性）
- 标题的展开状态只写在 hint 里，应写进 value（无障碍）
- 原型和规范「完成于」写法不同；DESIGN 的原型链接没说左边是现状（结构）
- 提示按钮标识符没定，新测试用「下周一」会依赖星期几（可行性）
- 父规范里被取代的条款没逐条列出（交互）

## 评审文件
- `review-rubric.md`
- `review-interaction.md`
- `review-accessibility.md`
- `review-ios-feasibility.md`
