# 验证报告 — 轻待办 · 任务页

- **DESIGN.md:** `/Users/polym/Work/QingTodo/.claude/worktrees/bmad-ux-task-interaction-1afa51/_bmad-output/planning-artifacts/ux-designs/ux-QingTodo-2026-11-15/DESIGN.md`
- **EXPERIENCE.md:** `/Users/polym/Work/QingTodo/.claude/worktrees/bmad-ux-task-interaction-1afa51/_bmad-output/planning-artifacts/ux-designs/ux-QingTodo-2026-11-15/EXPERIENCE.md`
- **生成时间:** 2026-11-15T17:02:38+08:00

## 总体结论

规范审查的结论：这对规范结构完整、章节顺序正确，主要决策（分段切换、浮起编辑面板、底部输入条、删除抽屉）都已落定，下游能看懂要做什么。但还不能直接交给 story-dev：收集箱和任务中心的查询口径与现有数据模型（startDate、目标清单）不一致，数据迁移范围没有排除隐藏的目标清单，编辑面板里的子任务和输入条里的“优先级 / 子任务”chip 没有行为规则，几组承载文字的颜色组合对比度不达标，深色模式色值缺失。

三位附加评审让问题更重。iOS 可行性评审发现两处会直接返工或丢数据的缺口：日历 Tab 仍依赖要删除的 TaskDetailView 和 QuickAddSheet；迁移按字面实现会触发级联删除、让垃圾桶任务不可见。无障碍评审指出编辑面板没有可见的关闭控件，辅助技术用户可能被困住。文案评审指出任务因改日期离开当前页面的情况有六七种，规范只覆盖一种，面板“缩回原卡片”和焦点回退都会落空。对比度、深色模式、迁移、收集箱定义这几项被多位评审重复提出，已合并。

去重后共 70 项：严重 6、高 16、中 24、低 24。建议先处理全部严重项和高项，再进入实现切片。

## 分类结论

- 流程覆盖 Flow coverage — 单薄 thin：两个 Key Flow 有人物、步骤和关键时刻，但不可逆的数据迁移没有流程，两个流程都没有失败路径，Flow 2 的日期逻辑自相矛盾。
- Token 完整性 Token completeness — 单薄 thin：浅色 token 基本齐全，但深色配对整组缺失，组件里有非法 token 引用和大量未入册的字面色，几组承载文字的颜色组合实测不达 AA。
- 组件覆盖 Component coverage — 单薄 thin：主要组件两侧都有条目，但输入条的“优先级 / 子任务”chip、编辑面板里的子任务区、徽章、完成环、Toast 等组件缺少行为或视觉规格。
- 状态覆盖 State coverage — 够用 adequate：空、逾期、编辑中、长内容等主要状态已覆盖。缺已结束任务的编辑、已完成分组折叠、跨午夜重算和几处零散状态。
- 视觉参考 Visual reference coverage — 够用 adequate：有一份可用原型，但只在文件开头整体链接，原型与规范之间的已知偏差没有点名。
- 冗余与过度规定 Bloat & overspecification — 扎实 strong：篇幅克制，没有过度规定。
- 继承纪律 Inheritance discipline — 单薄 thin：收集箱和任务中心的查询口径、迁移范围与现有模型（startDate、目标清单、级联删除）不一致；sources 不全；新旧术语没有对照。
- 结构契合 Shape fit — 够用 adequate：两份文件章节顺序和必备章节都正确。缺 Inspiration & Anti-patterns，[ASSUMPTION] 没有集中跟踪。

## 按严重程度列出的问题

每项标注所在章节和提出该问题的评审（规范审查、无障碍、iOS 可行性、文案）。多位评审提出的同一问题只列一次，取最高严重程度。

### 严重（6）

**C1 [Token｜提出：规范审查、无障碍、iOS 可行性]** — 深色模式的优先级色、tint、概览卡渐变、text-done 都没有定义（DESIGN.md · frontmatter colors；Colors 末尾 [OPEN]；EXPERIENCE.md · Open Questions）

priority-*、四个 *-tint、hero-center-*、hero-inbox-*、brand-check、text-done 都没有 -dark 值，page-top/page-bottom 只有单色 page-dark。App 已支持深色（ColorTokens.Dark），spec-subtasks US29 要求深色 AA。不定义的话，实现者只能临时决定，浅色下的对比度问题会在深色下重新出现且没有测试覆盖。三位评审都提到此项，规范审查定为 critical。

修复：进入卡片和概览卡切片前二选一并写明：（a）补齐 *-dark token（深色卡片 #1E211C 上描边 ≥ 3.0、标签字 ≥ 4.5、渐变两端配白字 ≥ 4.5），写进 ColorTokens.Dark 和 ColorContrastTests；（b）本版深色模式降级：卡片用 card-dark 纯色、不画 tint 渐变，优先级色只用于描边和标签并单独验证。不能留空。

**C2 [无障碍评审｜提出：无障碍]** — 编辑面板没有可见的关闭控件（EXPERIENCE.md · Component Patterns「编辑面板」、Interaction Primitives、Accessibility Floor；DESIGN.md · Components「编辑面板」；原型 .blur onclick 与 .hint）

收起面板只有点背景和下滑两种方式。Floor 要求背景对辅助功能隐藏，VoiceOver 用户点不到；下滑是自定义手势，VoiceOver 下没有对应操作；两指 Z 字知道的人很少。切换控制和语音控制用户找不到“空白处”这个目标，可能被困在面板里。面板里唯一的说明“点空白处收起”对这些用户没用，对比度也只有 2.68。

修复：面板顶部加可见的“完成”文字按钮（热区 44pt，accessibilityLabel“完成”，绑定 .cancelAction）。点背景、下滑、escape 保留为额外方式；下滑同时提供 .accessibilityAction(.escape) 和命名操作“收起”。Floor 补一条“编辑面板必须有可见的关闭按钮，不依赖手势”。

**C3 [iOS 可行性评审｜提出：iOS 可行性]** — 删除 TaskDetailView / QuickAddSheet 与日历 Tab 冲突（EXPERIENCE.md · Information Architecture 删除列表、「日历 Tab · 沿用现有页面」；App/Sources/Calendar/CalendarTab.swift:51-64、:156-158）

日历页正在用要删除的整页详情和快速添加 sheet。规范又规定后天及以后的任务只在日历里查看，日历是这些任务唯一的编辑入口。按规范删除会编译失败；只在任务 Tab 内删除，两个 Tab 的编辑方式又不一致。

修复：规范二选一并写明。方案 A（评审推荐）：编辑面板做成共享组件挂在 RootView，日历也用它，日历新建本期保留 QuickAddSheet，日历接入后再删 TaskDetailView。方案 B：本期只改任务 Tab，日历保留 TaskDetailView 和 QuickAddSheet，删除列表去掉这两项，在 Open Questions 记录不一致。

**C4 [继承纪律｜提出：iOS 可行性、规范审查]** — 清单合并迁移会触发级联删除、让垃圾桶任务“消失”、误伤目标清单（EXPERIENCE.md · Information Architecture「数据迁移」；Models.swift:29（cascade）、:112（deletedWithList）；TrashRules.swift:27-31；TaskStore.swift:224-267；QingTodoApp.swift:19）

（1）删除 TaskList 会级联删除仍挂在它下面的任务，顺序错或漏改关系会物理丢任务。（2）已删除清单里的任务带 deletedWithList = true，清单删掉后垃圾桶按 looseTasks 把它们过滤掉，30 天后被静默清理。（3）合并后 sortOrder 重复，“自定义”排序不可预测。（4）没说何时跑、跑几次；用 UserDefaults 标记“只跑一次”不兼容将来的 CloudKit 同步。（5）“所有用户清单”没对应到 ListKind，实现者若按“非收集箱清单”处理会把隐藏的目标清单（ListKind.goals）也合并删除，丢失目标数据。

修复：规范写明并在 TaskStoreTests 覆盖：新增 TaskStore.mergeUserListsIntoInbox，ensureInbox 之后每次启动检查“存在 kindRaw == user 的清单（含已删除）”，天然幂等；只处理 ListKind.user，收集箱和目标清单不动；按清单、任务 sortOrder 追加到收集箱末尾并重新编号；deletedWithList 改为 false、保留 deletedAt；save 后确认清单为空再删除并再 save；同一切片移除添加/管理/编辑/删除清单入口；新增 ADR 0005 说明这次物理删除空清单是一次性结构迁移。

**C5 [继承纪律｜提出：文案、规范审查、iOS 可行性]** — “收集箱”的定义前后矛盾，且与 startDate、目标、ADR 0004 不一致（EXPERIENCE.md · Information Architecture「收集箱」与「数据迁移」、Component Patterns「··· 菜单」、State Patterns「刚完成」；TodayQuery.swift:28、:94；docs/adr/0004-today-and-completed.md）

IA 说收集箱“只放没有截止日期的任务”（筛选视图），迁移段又把收集箱当作数据清单（带日期的任务“移到收集箱”后其实不在收集箱页面）。收集箱菜单有“显示/隐藏已完成”，但 IA 和原型里没有收集箱的已完成分组，“刚完成 → 移到已完成分组”也写成两个页面通用。规范只看 dueDate，而 TodayQuery 按 startDate 或 dueDate 判断今天/明天：只有 startDate 的任务会同时出现在两个页面；编辑面板又没有开始日期字段，这个值变成看不见、改不了却仍影响分组。收集箱查询还必须排除目标、生成任务和已放弃任务。ADR 0004 没有这条规则，按 BACKLOG 约定冲突时 loop 会停。

修复：加一句定义：“收集箱在数据上是唯一的清单；收集箱页面只显示其中未完成、未删除、kind == task、没有日期的任务。”迁移段改为“改为属于收集箱，日期和状态不变”。收集箱完成的任务沿用现有清单页的 hideCompleted 规则。“没有日期”是否包含 startDate、开始日期是否废弃需要定下来（推荐 dueDate == nil && startDate == nil，或迁移时把 startDate 转成 dueDate 后废弃）。规则放进 QingCore InboxQuery 配 swift test，并写 ADR 0005。

**C6 [文案评审｜提出：文案、无障碍、iOS 可行性]** — 任务离开当前页面时没有定义行为、动画落点、焦点和文案（EXPERIENCE.md · Component Patterns「编辑面板」「日期 chip」「底部输入条」；Key Flows Flow 2 第 3 步；Accessibility Floor「收起后焦点回到原来那张卡片」）

在收集箱设日期、在任务中心改到后天以后、再点已选日期 chip 清除日期、在任务中心输入条取消“今天”、按优先级排序时改优先级、在面板里勾选完成、放弃或删除，都会让卡片离开当前列表或换位置。规范只覆盖了输入条一种（且标 [ASSUMPTION]）。“面板缩回原卡片的位置”和“焦点回到原来那张卡片”此时都没有目标。改到后天以后的任务在整个任务 Tab 都看不到，最容易让用户以为任务丢了。短暂提示和撤销 Toast VoiceOver 用户可能听不到、来不及操作。

修复：在 Component Patterns 加一行“任务离开当前页面”统一规则：面板打开期间钉住这张卡（仿 fadingIDs 加 editingID），关闭后再离开；原卡片不在时面板淡出、不做缩回。提示文案：去今天/明天“已安排到明天”，后天及以后“已安排到 11月17日 周一，在日历中查看”，清除日期“已移到收集箱”；输入条、面板、左滑三种入口共用。提示同时作为 VoiceOver 公告。焦点回退：原卡片在就回原卡片，否则回同组下一张，没有就回概览卡。撤销 Toast 可聚焦，VoiceOver 开启时延长显示。提示是否带“撤销”按钮可选。

### 高（16）

**H1 [Token｜提出：规范审查、无障碍、iOS 可行性]** — 优先级标签和概览卡上的白字不达 AA，DESIGN 的对比度估算有误（DESIGN.md · Colors「优先级色」[ASSUMPTION]、「概览卡渐变」；frontmatter components.priority-tag、hero-card；原型 .tag、.c-hero、.ring::after）

标签是 11pt 白字，属于小字，要 4.5:1，DESIGN 却只写了图形 3:1。实测高 3.70、中 3.42、低 4.07（DESIGN 估 3.9 / 3.3 / 4.2）。概览卡渐变为 135deg，右侧完成环和换行文字落在终点色上：收集箱终点 #C99A4A 上白字 2.56（连大字 3:1 都不到），起点 #B9772A 上小字 3.66（加 0.85 透明度 3.10），收集箱环心 #BC8538 3.21，任务中心终点 #3E8C7A 4.01（85% 为 3.37）。完成环白弧对 25% 白轨道只有 2.69。中优先级描边在自身 tint 上 3.04，几乎踩线。这个标签又是“不只靠颜色”的依据，读不清就等于没有。

修复：加深色值（无障碍和 iOS 评审给出的候选值相近）：标签底色高 #CD4A43 / #E03127、中 #AB651A、低 #3776D0 / #2E74DB；收集箱渐变 #A46925 → #937036，任务中心终点 #3A8271，环心同步调整；概览卡小字去掉 0.85 透明度；完成环轨道不透明度提到约 0.45。在 Colors 里写明每组组合的目标（文字 4.5、图形 3.0），用实测值替换估算，全部写进 ColorTokens 和 ColorContrastTests（含描边在白底、tint、page-top 上 ≥ 3.0）。

**H2 [Token｜提出：规范审查、无障碍、iOS 可行性]** — 已完成标题、占位文字和面板提示对比度太低（DESIGN.md · Colors「已完成」、tokens text-done；原型 .c-card.done .ct、.comp 占位、.hint）

text-done #9AA096 在白底 2.68，在已完成卡（60% 白叠页面底色）上 2.57；占位文字和面板提示 2.68。已完成任务仍是用户要看、要点击恢复的内容，不属于 WCAG 豁免的“不可用控件”。

修复：text-done 加深到 #70756E（在已完成卡上 4.52）或 #71786C，区分已完成仍靠删除线、Regular 字重和去掉标签。占位文字用 text-secondary #6B7068 或系统 .placeholder，提示文字同样用 text-secondary。加进 ColorTokens 并写测试。

**H3 [Token｜提出：规范审查]** — 组件 token 里 {priority tint}、{priority color} 不是合法引用（DESIGN.md · frontmatter components.task-card.background、components.priority-tag.background）

解析器和开发者都无法把这两个引用落到具体值。

修复：拆成 task-card-high / -medium / -low / -none 变体，分别引用 {colors.priority-high-tint} 等；none 用 {colors.card}。或加 note 说明按优先级映射。

**H4 [流程覆盖｜提出：规范审查、文案]** — 数据迁移对用户不可见，没有流程、提示和失败回退（EXPERIENCE.md · Information Architecture「数据迁移」；Key Flows）

这是一次性、影响所有老用户的流程。老用户升级后自己建的清单全部消失，抽屉也没了，规范没有任何提示，用户可能以为数据丢了。迁移中途失败或部分完成时怎么办也没写。

修复：增加“升级后首次打开”流程。失败回退按 C4 的幂等规则（保留原清单，下次启动重试）。是否提示、用什么形式需要决定：例如仅对迁移前存在用户清单的用户显示一次“你的清单已合并到收集箱，任务都还在。”，形式可以是一次性横幅（带“知道了”）或约 4 秒的 Toast，或者不提示。

**H5 [流程覆盖｜提出：文案、规范审查]** — Flow 2 第 3 步与第 5 步日期矛盾，周日的“下周一”没有定义（EXPERIENCE.md · Key Flows Flow 2 第 3、5 步；Component Patterns「日期 chip」）

场景是“周日晚上”，按 QuickDate.nextMonday（严格晚于今天的下一个周一），周日点“下周一”就是明天。第 3 步却写“到了周日，它会出现在任务中心的‘明天’分组”，第 5 步又说立即看到明天分组多了新安排。周日时“明天”和“下周一”指同一天，截止日期为周一的任务哪个 chip 高亮、再点哪个算清除，也没写。

修复：第 3 步改为“点背景收起，这张卡片离开收集箱，输入条上方提示‘已安排到明天’，概览卡变成‘2 件待整理’”，删除“到了周日”一句。日期 chip 行写明“下周一 = 今天之后的第一个周一；与‘明天’是同一天时只高亮‘明天’，点‘下周一’等同于点‘明天’”。

**H6 [组件覆盖｜提出：规范审查、文案、iOS 可行性、无障碍]** — 底部输入条的 chip 行三处写法不同，“优先级”“子任务”chip 没有行为（DESIGN.md · Components「底部输入条」；EXPERIENCE.md · Component Patterns「日期 chip」「优先级 chip」「底部输入条」；原型第 3 台；spec-subtasks.md Out of Scope）

DESIGN 是今天、明天、下周一、优先级、子任务；EXPERIENCE 说日期 chip（含“选日期”）和高/中/低/无 都用在输入条；原型是今天、明天、下周一、⚑ 优先级、☑ 子任务。点“优先级”“子任务”后发生什么都没写，读法也没定义。“子任务”chip 与 spec-subtasks 的 Out of Scope（Quick Add 里直接输入子任务）冲突，又没标为范围变更；TaskStore.addTask 目前只收标题和日期。约 312pt 内容宽度下 6 个 13pt chip 放不进一行，换行会改变键盘上方的高度。

修复：以一处为准写全，两份文档同步。可选方向：“子任务”chip 本期去掉，或保留并标为对 spec-subtasks 的范围变更（如“添加后自动展开新任务并聚焦子任务输入框”，复用 expandAndFocus）；输入条是否提供“选日期”；“优先级”用 Menu 单选或原地替换为四个 chip。chip 行单行横向滚动、不换行。TaskStore.addTask 增加 priority 参数。

**H7 [组件覆盖｜提出：规范审查]** — 编辑面板里的子任务区没有视觉和行为规格（EXPERIENCE.md · Information Architecture「删除的内容」、Component Patterns「编辑面板」；spec-subtasks.md Implementation Decisions 第 74、79 行）

TaskDetailView 删除后，spec-subtasks 规定只在详情页做的改名、拖动排序、左滑删除、连续添加、父任务非 open 时只读，都要换地方承接，规范没说。

修复：在编辑面板行写明子任务区的完整操作集合（沿用 spec-subtasks 的规则），DESIGN.md Components 补视觉规格（复选框尺寸、行高、添加行）。

**H8 [iOS 可行性评审｜提出：iOS 可行性]** — 列表里的子任务内联展开和新卡片外观不兼容（EXPERIENCE.md · Component Patterns「任务卡 · 子任务展开箭头保留」；SubtaskViews.swift:79-114；spec-subtasks.md 第 79 行、US34）

现在每个子任务是独立的 List 行，所以能单独左滑。新卡片是一个圆角渐变块，独立行会把卡片切成几段；塞进同一行又失去单独左滑删除，违反子任务规范。原型没有画展开状态，DESIGN 的任务卡结构里也没有展开箭头。

修复：保留独立行，用 listRowBackground 画分段卡片：父任务行上圆角、子任务行无圆角同色背景、输入框行下圆角；渐变只画父任务行，阴影只加整组外框或展开时去掉。DESIGN 补任务卡结构里箭头的位置（建议在优先级标签右侧）和展开状态，原型补一张展开示意。

**H9 [无障碍评审｜提出：无障碍、iOS 可行性]** — 编辑面板盖不住标签栏和导航栏；matchedGeometryEffect 从 List 行做不可靠（EXPERIENCE.md · Accessibility Floor 第 1 条、State Patterns「编辑中」、Interaction Primitives；DESIGN.md · Elevation & Depth；TaskCenterView.swift:40-84、TaskListView.swift:46-73、RootView.swift:9-15）

原型里模糊遮罩盖住整个屏幕。SwiftUI 里挂在任务 Tab 内容上的 overlay 盖不住 TabView 的标签栏，也盖不住导航栏里的分段切换和 ···，VoiceOver 和全键盘用户仍能切分段、开菜单、换 Tab，面板进入未定义状态。fullScreenCover 能盖住，但 matchedGeometryEffect 不能跨 presentation 边界。List 行是复用单元，滚出、复用、左滑偏移、越界裁剪都会让 matchedGeometryEffect 拿不到正确位置。iOS 18 的 .navigationTransition(.zoom) 部署目标 iOS 17 用不上。

修复：面板做成共享组件，挂在 RootView 的 TabView 外层 overlay，状态放在 @Observable 的 EditPanelPresenter。卡片用 anchorPreference 或 GeometryReader 上报 frame，面板用 scaleEffect + offset 从该 frame 弹到中间，关闭时取不到 frame 就淡出。面板加 .accessibilityAddTraits(.isModal)，列表 .scrollDisabled(true)。UI 测试断言“面板打开时 VoiceOver 无法到达标签栏和分段切换”。转场和功能分两个切片，转场失败可单独回退。

**H10 [无障碍评审｜提出：无障碍、文案]** — 底部输入条添加后没有反馈，只能靠收起键盘来收起，收起状态没有标签（EXPERIENCE.md · Component Patterns「底部输入条」、Voice and Tone「不说‘任务已保存’」；原型 .comp、.comp.open）

提交后输入框清空、保持展开，VoiceOver 用户只感觉到输入框被清空，不知道是否添加成功。“键盘收起时输入条也收起”在 VoiceOver 下很难触发。收起状态的输入条应该是按钮，但没有标签。

修复：Voice and Tone 给辅助功能留一个例外：提交后播报“已添加：买牛奶，今天”，屏幕上不显示。收起状态 accessibilityLabel“新建任务”，hint 为占位文字。展开状态支持 escape 收起，并提供可见的“收起”按钮或键盘工具栏按钮。“添加”按钮输入为空时禁用并读出“不可用”，绑定 .defaultAction。展开后焦点直接进入输入框。

**H11 [无障碍评审｜提出：无障碍、iOS 可行性]** — 最大动态字体下输入条加键盘几乎占满屏幕，卡片和 chip 没有换行规则（EXPERIENCE.md · Accessibility Floor 最后一条、Responsive & Platform；DESIGN.md · Components「任务卡」「底部输入条」「编辑面板」）

AX5 下展开的输入条约 250pt 高，iPhone 14 上减去键盘和导航栏，列表只剩 100 到 150pt。任务卡横排的复选框、标题、标签会把标题挤到几个字，徽章行最多四个徽章没有换行规则。chip 需要流式换行布局，SwiftUI 没有现成组件。导航栏的“任务中心 4 / 收集箱 3”加 ··· 会截断。Floor 只写了概览卡。

修复：Floor 补规则：dynamicTypeSize.isAccessibilitySize 时，任务卡优先级标签移到标题下方与徽章同行，徽章行可换行；输入条 chip 单行横向滚动或收进“选项”按钮；编辑面板 chip 用自定义 Layout 换行；概览卡用 ViewThatFits 切换 HStack/VStack；分段切换验证截断并支持大内容查看器。在 iPhone 14 上用 AX5 跑一遍 Flow 1。

**H12 [iOS 可行性评审｜提出：iOS 可行性]** — 现有 UI 测试大面积失效，有一条与新规则直接冲突，新控件没有 accessibilityIdentifier（App/UITests/InboxUITests.swift:23-102；ModulesUITests.swift:43-51；SubtasksUITests.swift:35-53；GoalsUITests.swift:60,131,175）

去掉抽屉、FAB、Quick Add sheet、详情页后，几乎所有任务相关测试的 helper 都找不到元素。testTaskAddedFromTaskCenterAppearsInTaskCenterAndInbox 在新规则下必须反过来断言。导航栏中间换成分段控件后若去掉 navigationTitle，app.navigationBars["任务中心"] 也会失效。实现者只能猜标识符。

修复：EXPERIENCE.md 加一张标识符表（如 tasksSegment、segment.center / segment.inbox、tasksMore、menu.wontDo / menu.trash / menu.settings、composerField、composerSubmit、composerDate.<today|tomorrow|nextMonday>、editPanel、panelTitle、panelMore、heroCard；taskRow 等保留原值）。分段下仍设置 navigationTitle。每个切片删除旧入口时同步改测试。

**H13 [文案评审｜提出：文案、iOS 可行性]** — 编辑面板“放弃”“删除”后的撤销 Toast 文案未定义，且与左滑不一致（EXPERIENCE.md · Component Patterns「编辑面板」「任务卡」；TaskComponents.swift:107-134；CompletionFeedback）

规范写“操作后面板收起，并显示撤销 Toast”，没给文字。现有滑动删除、放弃直接执行、没有 Toast。CompletionFeedback 只有完成、子任务删除和目标相关的撤销，每个页面各有一个实例，挂在 RootView 的面板拿不到。

修复：文案：放弃“已放弃” + “撤销”；删除“已移到垃圾桶” + “撤销”（避免与子任务的“已删除”混淆）。CompletionFeedback 加 trash(_:)、markWontDo(_:)，面板通过 presenter 拿到打开它的页面的 feedback。左滑按“沿用现有规则”保持不变，或顺手统一走同一接口。

**H14 [文案评审｜提出：文案、iOS 可行性、规范审查]** — 收集箱的“排序方式”选项不成立，菜单内容三处不一致（EXPERIENCE.md · Component Patterns「··· 菜单」、Flow 2 第 4 步；DESIGN.md · Components「··· 菜单」；原型第 4 台；TaskSort.title；TaskListView.swift:117-155）

现有排序选项是“自定义 / 按截止日期 / 按优先级 / 按标题”，收集箱全是无日期任务，“按截止日期”没意义；“自定义”依赖拖动排序，新卡片下是否还能拖动没写。原型两个页面都有“排序方式、隐藏已完成”，EXPERIENCE 按页面区分，DESIGN 只说系统样式下拉菜单。

修复：EXPERIENCE 写成：收集箱下“排序方式（自定义 / 按优先级 / 按标题）、显示或隐藏已完成、分隔线、已放弃、垃圾桶、设置”；任务中心下“已放弃、垃圾桶、设置”。存储值 dueDate 映射回 manual（TaskSort(storedValue:) 已有兜底）。“自定义”沿用现有拖动排序。原型说明同步。

**H15 [文案评审｜提出：文案、iOS 可行性、无障碍]** — 分段切换：系统控件与自定义样式冲突，读法和计数口径不清（EXPERIENCE.md · Accessibility Floor 第 3 条、Component Patterns「分段切换」；DESIGN.md · segmented-switch、Components「分段切换」、Colors「品牌绿」）

EXPERIENCE 要求系统 Picker(.segmented)；DESIGN 要求自定义轨道 #E2EADB、全圆角、数字用次要文字色，Colors 又说分段切换用品牌绿强调。UISegmentedControl 段内文字不能分两种颜色，轨道和圆角只能全局粗调。系统控件默认读作“任务中心 4，已选中，2 项中的第 1 项”，不是 Floor 写的读法。原型里未选中段计数在轨道上只有 4.11:1。“各带未完成数”没说任务中心算不算明天。

修复：以 EXPERIENCE 为准用系统 Picker，DESIGN 改为系统外观，删去自定义轨道和“数字用次要文字色”，段标题“任务中心 4”整段同色。给每段 label 加 accessibilityLabel“任务中心，4 个未完成”并用 UI 测试确认实际读法。写明口径：任务中心 = 逾期 + 今天的未完成（不含明天，与现有 CountBadge 一致）；收集箱 = 没有日期的未完成任务。

**H16 [文案评审｜提出：文案]** — “降到 15% 透明度”会被读反（EXPERIENCE.md · State Patterns「编辑中」；DESIGN.md · Elevation & Depth 第 3 条）

“15% 透明度”字面意思是 85% 不透明，原型实际是 opacity: .15。

修复：两处都改为“原卡片的不透明度降到 15%”。

### 中（24）

**M1 [流程覆盖｜提出：规范审查]** — 两个流程都没有失败路径（EXPERIENCE.md · Key Flows Flow 1、Flow 2）

适用的失败情况有：输入条提交空白标题、编辑面板清空标题后收起、在面板 ··· 里误删后撤销。规则散在 Component Patterns 里，流程没有走到。

修复：每个流程末尾加一条“失败：”行，复用 Component Patterns 已有规则。

**M2 [Token｜提出：规范审查]** — 组件 token 和原型里有大量未入册的字面色（DESIGN.md · frontmatter components；mockups/task-page.html CSS）

segmented-switch.track #E2EADB、chip.background #F0F3EC、task-card-done rgba(255,255,255,0.6)、priority-tag.text #FFFFFF；原型另有徽章底 #EEF1EB、#E3EDDC，环心 #467F5E / #BC8538，chip 文字和分组标题 #3A3F37，备注底 #F6F8F3。都没有深色值。其中 text-secondary 在徽章底 #EEF1EB 上 4.45，差 0.05 不达标。

修复：升为具名 color token 并配深色值，components 只引用 token，徽章文字组合一并验证 4.5。

**M3 [Token｜提出：规范审查]** — 间距与 4pt 栅格冲突，标签圆角与 rounded.badge 不一致（DESIGN.md · Layout & Spacing；frontmatter components.hero-card、priority-tag）

页面边距 14pt、卡片间距 9pt、分组标题上方 14pt、概览卡 padding 16px 18px 不在 spacing 刻度上；priority-tag.radius 7px 与 rounded.badge 6px 不一致。

修复：改用刻度值（如 16 / 8 / 16）或新增具名 token（margin-page、gap-card），标签圆角改用 {rounded.badge}。

**M4 [组件覆盖｜提出：规范审查、iOS 可行性]** — 编辑面板内部交互不完整（DESIGN.md · Components「编辑面板」；EXPERIENCE.md · Component Patterns「编辑面板」「日期 chip」）

面板里点复选框完成后面板是否收起；标题、备注是否点一下就进入编辑并弹键盘；“选日期”展开的图形日历外观；备注是否有行数上限（现详情页 lineLimit(3...10)）都没写。

修复：在编辑面板行逐项补规则（iOS 评审建议：面板里勾选完成后面板保持打开，背后卡片按 fadingIDs 处理，关闭后再离开），DESIGN 补日历区规格。

**M5 [组件覆盖｜提出：规范审查、无障碍]** — chip 规格冲突，选中状态的读法和隐藏行为没有定义（DESIGN.md · frontmatter components.chip；EXPERIENCE.md · Component Patterns「日期 chip」「优先级 chip」；原型 .chip.sel、.chip.psel）

DESIGN 的 chip 选中态是品牌绿填充，原型的优先级 chip 选中态是优先级色描边加色点，两种 chip 在 DESIGN 中没有区分。选中的日期 chip 再点一次会清除日期，这个行为对 VoiceOver 用户不可见。优先级 chip 选中只靠描边和粗体（chip 底与白面板仅 1.12:1）。

修复：拆成 date-chip / priority-chip 两套 token。所有 chip 加 .isSelected，选中日期 chip 加 hint“再次轻点清除日期”；优先级 chip 选中时加对勾图标。

**M6 [组件覆盖｜提出：规范审查、文案、iOS 可行性、无障碍]** — 徽章、分组标题、完成分组头、完成环、撤销 Toast、“已安排”提示缺少规格（DESIGN.md · Components、Typography meta；EXPERIENCE.md · Component Patterns「任务卡」「底部输入条」；原型 meta()；TaskComponents.swift:89-101）

这些组件在用，但一侧或两侧没有规格。原型徽章用 ☑ 1/3、✎ 备注、◎ 目标 这类字符，开发不知是否照搬，也不知道用哪个 SF Symbol。撤销 Toast 写死 padding(.bottom, 96)，会和常驻的底部输入条重叠，两者位置关系没定。

修复：各补一行视觉和行为。徽章表：逾期仅文字；子任务 checklist + “1/3”；备注 note.text 仅图标；目标 scope + “目标”。输入条用 .safeAreaInset(edge: .bottom) 挂在列表上，Toast 显示在输入条上方。

**M7 [状态覆盖｜提出：规范审查]** — 已完成或已放弃的任务打开编辑面板时的状态没写（EXPERIENCE.md · State Patterns）

哪些字段可编辑没有定义。按 spec-subtasks US20，父任务非 open 时子任务只读。

修复：增加“编辑已完成 / 已放弃任务”一行。

**M8 [状态覆盖｜提出：规范审查、iOS 可行性]** — “今天已完成”分组的默认折叠规则缺失，原型画成展开（EXPERIENCE.md · Information Architecture「任务中心」、State Patterns「刚完成」；TaskCenterView.swift:17；ADR 0004）

ADR 0004 规定默认折叠并记住状态，代码 taskCenterCompletedCollapsed 默认 true，所以“移到已完成分组”实际上是卡片消失。原型却是展开的。

修复：写明沿用 ADR 0004 的默认折叠和记忆规则，原型标注“展开状态示意”。

**M9 [状态覆盖｜提出：规范审查]** — 跨午夜或回到前台时的重算没有覆盖（EXPERIENCE.md · State Patterns）

ADR 0004 要求日期变化时重新计算，涉及概览卡日期、逾期判定、今天/明天分组，以及编辑面板打开时跨日的情况。

修复：增加“日期变化”一行。

**M10 [视觉参考｜提出：规范审查]** — 原型引用不够具体（DESIGN.md · Brand & Style；EXPERIENCE.md · Foundation）

两份文件只在开头链接整个原型，没有指出四台手机分别对应什么（第 2 台编辑面板、第 3 台输入条展开、第 4 台收集箱 + ··· 菜单）。

修复：在 Components / Component Patterns 的对应行内链接并注明第几台。

**M11 [继承纪律｜提出：规范审查]** — sources 不完整（EXPERIENCE.md、DESIGN.md · frontmatter sources）

生成任务只读的规则来自 docs/spec-goal-progress.md（当前工作树里没有这个文件）；迁移的垃圾桶语义来自 docs/adr/0003-delete-and-status.md；DESIGN 的徽章含子任务进度，但没列 spec-subtasks.md。

修复：补齐 sources，并确认目标进度规格文件的位置。

**M12 [继承纪律｜提出：规范审查、文案]** — 新旧术语没有对照，两份文档的组件名单不对齐，“日期”与“截止日期”混用（EXPERIENCE.md · Information Architecture、Component Patterns；DESIGN.md · Components 与 frontmatter components）

spec 用“快速添加”“FAB”，代码用 QuickAdd、UndoToast，规范改叫“底部输入条”“撤销 Toast”，没有映射；收集箱定义从“没指定清单的任务”变为“没有截止日期的任务”，未声明取代。EXPERIENCE 有日期 chip、优先级 chip，DESIGN 只有通用 chip；DESIGN 有优先级标签、复选框，EXPERIENCE 没有对应条目；正文混用“底部输入条”和“输入条”；“DESIGN.md.Components”像字段路径。现有 App 用户可见说明里用“截止日期”，新文案“没有日期的任务都在这里”用“日期”。

修复：EXPERIENCE.md Foundation 加一张术语表（新名称、旧名称 / 代码类型、frontmatter 键），注明收集箱定义变更。两份文档用同一张组件名单。说明文字统一用“截止日期”，chip、按钮短标签可用“日期”；概览卡改为“没有截止日期的任务都在这里”。引用写成“DESIGN.md 的 Components 一节”。

**M13 [继承纪律｜提出：iOS 可行性、文案、无障碍、规范审查]** — 概览卡的计数口径、文案状态和读法没有定义（EXPERIENCE.md · Voice and Tone、State Patterns、Flow 1；DESIGN.md · Components「概览卡」；TodayQuery.swift:118-121；原型 .ring[data-t="2/6"]）

“已完成 2 件”是否包含目标生成的打卡任务？“今天已完成”包含今天完成的明天任务和收集箱任务，环的分母口径混杂。缺状态：今天无任务但明天有、全部完成时补充行和环显示什么、收集箱为空时环显示什么、为 0 的项是否省略。Flow 1 第 1 步的写法与 Voice and Tone 不一致。概览卡没有辅助功能标签，“2/6”可能读成“2月6日”，收集箱环里的数量与主数字重复。

修复：在 QingCore 加 TaskCenterSummary 并写清公式（建议剩余 = 逾期 + 今天；已完成 = 今天完成的非生成任务）。State Patterns 补概览卡文案表（今天有未完成 / 全部完成 / 今天无明天有 / 今天明天都没有 / 收集箱为空，为 0 的项省略）。整张概览卡合并为一个辅助功能元素，读作“11月15日 周日，还有 4 件事，已完成 2 件，逾期 1 件”，完成环对辅助功能隐藏，AX 字号时环内不显示文字。

**M14 [无障碍评审｜提出：无障碍]** — 降低透明度和增强对比度没有适配方案（DESIGN.md · Elevation & Depth、Components edit-panel backdrop、task-card-done）

模糊遮罩和半透明已完成卡都没有降低透明度下的方案。卡片与页面底色只有 1.02 到 1.12，面板与遮罩 1.84，完全靠阴影区分；增强对比度下阴影不够。

修复：accessibilityReduceTransparency 时遮罩改为不透明暗色（如 50% 黑、不模糊），已完成卡改用不透明 #F8FBF7。colorSchemeContrast == .increased 时卡片和面板加 1pt 描边，优先级色和 text-done 用加深版本。写进 Floor。

**M15 [无障碍评审｜提出：无障碍]** — 多处热区不足 44pt（原型 .iconbtn（36px）、.chip（约 29pt 高）、面板子任务复选框（17px）、输入条“添加”按钮（约 26pt）、“＋ 添加子任务”；EXPERIENCE.md · Accessibility Floor 第 5 条）

chip 之间只有 7pt 间距，用 contentShape 外扩热区会让上下两行重叠。Floor 没有覆盖子任务复选框、“添加”按钮和“添加子任务”。

修复：chip 最小高度直接做到 44pt（视觉胶囊可以小，行高要容纳 44pt 且不重叠）。··· 用系统 toolbar 按钮或 44pt frame。子任务复选框、“添加”、“添加子任务”写进 Floor。

**M16 [无障碍评审｜提出：无障碍、文案]** — 复选框标签不含任务名，Floor 对现有文案的描述与代码不符（EXPERIENCE.md · Accessibility Floor 第 4 条；TaskComponents.swift:200、:233-270）

现有代码里复选框标签只有“标记为完成”，优先级在行按钮的 accessibilityValue 里，不在复选框上。新卡片里复选框排在标题前，VoiceOver 先听到“标记为完成，按钮”。行的 hint 仍是“打开任务详情”，改版后已经不对。

修复：复选框标签改为“完成：交水电费”或“恢复：交水电费”。Floor 改为“任务卡的辅助功能值里带优先级，沿用现有文案‘优先级高’”。行 hint 改为“编辑任务”，生成任务改为“打开目标详情”。可考虑整卡合并为一个元素，删除、放弃、设置日期作为自定义操作。

**M17 [无障碍评审｜提出：无障碍、iOS 可行性]** — 浮卡要继续基于 List，否则左滑和 VoiceOver 操作会丢；系统左滑按钮观感有落差（EXPERIENCE.md · Component Patterns「任务卡 · 左滑、右滑沿用现有规则」；DESIGN.md · task-card；TaskComponents.swift:107-143）

如果用 ScrollView + LazyVStack 代替 List，.swipeActions 不生效，VoiceOver 转子里也没有删除、放弃、设置日期。保留 List 的话，左滑按钮占满整行并贴到屏幕边缘，不跟随卡片的 14pt 边距和 18pt 圆角。

修复：规范写明继续用 List（listRowBackground(.clear)、listRowInsets、listRowSeparator(.hidden)），接受系统左滑外观。卡片间距用 listRowInsets 上下边距，不用 listRowSpacing。

**M18 [无障碍评审｜提出：无障碍]** — 硬件键盘和全键盘控制没有定义（EXPERIENCE.md · Interaction Primitives）

没有定义 Esc 收起面板和输入条、Return 提交、Tab 键焦点顺序。

修复：面板和输入条响应 Esc（.keyboardShortcut(.cancelAction)），“添加”绑定 .defaultAction，“完成”绑定 .cancelAction。面板焦点顺序：完成、复选框、标题、···、备注、日期、优先级、子任务。

**M19 [iOS 可行性评审｜提出：iOS 可行性]** — “各自记住滚动位置”在 iOS 17 的 List 上要特殊处理（EXPERIENCE.md · Component Patterns「分段切换」；TasksTab.swift:102-116）

现在用 if/else 切换内容，切走的视图被销毁，滚动位置一定丢。iOS 17 的 List 没有可用的滚动位置 API。

修复：两个页面常驻，在 ZStack 里用 opacity、allowsHitTesting、accessibilityHidden 切换。

**M20 [iOS 可行性评审｜提出：iOS 可行性]** — 导航结构要重写，已放弃和垃圾桶是 push 还是 sheet 没写（TasksTab.swift:6-129；Drawer.swift:60-62）

TasksSelection 含 .list(UUID)，抽屉和左边缘手势都要删。规范只说已放弃、垃圾桶、设置在 ··· 菜单里，没说呈现方式和返回后停在哪一段。

修复：TasksSelection 换成 enum TasksSegment { case center, inbox }；已放弃、垃圾桶用 NavigationStack push（返回原来那一段），设置保持 sheet；push 进去的页面不显示输入条。删除 Drawer.swift、ListEditorSheet、ManageListsSheet，保留 ListKind.user 用于识别旧数据。

**M21 [iOS 可行性评审｜提出：iOS 可行性]** — 编辑面板的键盘、内部滚动和下滑收起互相冲突（EXPERIENCE.md · State Patterns「长内容」、Component Patterns「编辑面板」「日期 chip」）

下滑手势和面板内部滚动抢手势；图形 DatePicker 约 330pt 高，加键盘后 iPhone 14 上可视区很小；标题、备注、子任务三个输入框都会弹键盘，“正在编辑的字段保持可见”需要配合焦点滚动。

修复：下滑只在顶部色条和标题区生效，或只在内部滚动处于顶部时生效；展开日历时收起键盘；面板用 ScrollView + .scrollDismissesKeyboard(.interactively)，焦点变化时 scrollTo。

**M22 [文案评审｜提出：文案、iOS 可行性]** — 空状态里的旧说明会指向不存在的 + 按钮，实现方式也要变（EXPERIENCE.md · State Patterns「任务中心为空」「收集箱为空」；TaskCenterView.swift:33-38、TaskListView.swift:39-44）

现有空状态是“轻点 + 添加今天的任务”“轻点 + 添加任务”，新版去掉了 + 按钮。现有空状态用 ContentUnavailableView 替换整个 List，新设计里概览卡和输入条在空状态下仍要显示。

修复：删除“轻点 + ……”说明，改为“在下方输入框添加”或不显示。空状态改成 List 里只有概览卡一行，文案放进概览卡。

**M23 [文案评审｜提出：文案、无障碍]** — 新控件缺少辅助功能标签和提示（EXPERIENCE.md · Accessibility Floor）

任务卡 hint、输入条（收起）、“添加”按钮、日期 chip 的选中状态与清除规则、“选日期”（原型带 📅 emoji，不能进字符串）、“无”优先级、面板 ···、备注和目标徽章都没有给出文案。

修复：在 Floor 加一张标签表：任务卡 hint“编辑任务”；输入条“新建任务”；“添加”；“选择日期”（hint“展开日历”）；“高优先级 / 中优先级 / 低优先级 / 无优先级”；面板 ···“更多操作”；徽章并入卡片值“有备注”“来自目标”。

**M24 [文案评审｜提出：文案、无障碍]** — 编辑面板提示的用词、对象和展示时机（EXPERIENCE.md · Voice and Tone「编辑面板提示」、Component Patterns「编辑面板」、Interaction Primitives）

现有 App 统一用“轻点”，新提示用“点”；同一区域有“空白处”“背景”两种叫法；收起方式有两种，提示只说一种；是否每次都显示没写。对辅助技术用户，这条提示描述的操作他们做不到（见 C2）。

修复：改为“轻点空白处或下滑收起，改动会自动保存”，文档统一叫法，颜色用 text-secondary，对 VoiceOver 隐藏。加展示规则，例如“前 3 次打开面板时显示”。

### 低（24）

**L1 [流程覆盖｜提出：规范审查]** — 核心循环“勾选完成 → 撤销”没有独立流程（EXPERIENCE.md · Component Patterns「任务卡」）

沿用现有行为，影响有限。

修复：可在 Flow 1 加一步勾选完成，顺带覆盖 Toast 与输入条的位置关系。

**L2 [流程覆盖｜提出：规范审查、文案]** — 人物“小林”标为 [ASSUMPTION]，引导句措辞不像规范（EXPERIENCE.md · Key Flows 开头）

“根据你的反馈推断的，没有经过你的讲述，请修改”用第二人称且读不通；“高潮”不像规范用语。

修复：改为“[ASSUMPTION] 以下人物和场景是根据用户反馈推断的，用户尚未确认。”，“高潮”改为“关键时刻”；用户确认后去掉标记。

**L3 [Token｜提出：规范审查]** — 部分文字角色没有 typography token（DESIGN.md · Typography）

概览卡日期行和补充说明、输入条文字、chip 文字、备注正文没有对应角色。

修复：补 hero-caption、chip-label 等，或注明复用哪个角色。

**L4 [状态覆盖｜提出：规范审查]** — 零散状态缺口（EXPERIENCE.md · State Patterns、Component Patterns「··· 菜单」）

输入条提交空白标题的反应；“明天”为空时是否显示分组标题；收集箱“显示 / 隐藏已完成”的默认值。

修复：各补一句（空白标题沿用 QuickAdd 规则）。

**L5 [视觉参考｜提出：规范审查、无障碍、文案]** — 原型与规范的冲突没有点名，日期“周六”有误（mockups/task-page.html 第 4 台、.mx-note、顶部注释；EXPERIENCE.md · Voice and Tone 第一行）

原型任务中心的 ··· 菜单也有“排序方式 / 隐藏已完成”；底部说明把菜单写成统一列表；输入条没有“选日期”；顶部注释“Section accents: today #4F7243, tomorrow #3B7DDD …”与 DESIGN 的 Don't（不给分组再加一套颜色）冲突。“11月15日 · 周六”中 2026-11-15 实为周日。

修复：规范里列出已知偏差或更新原型；删除原型的分组颜色注释；文案示例改为“周日”。

**L6 [冗余与过度规定｜提出：规范审查]** — Foundation 复述了 memlog 里的三条用户反馈（EXPERIENCE.md · Foundation）

交代了改版原因，保留没问题。

修复：可选：缩为一句并指向 .memlog.md。

**L7 [结构契合｜提出：规范审查]** — 缺少 Inspiration & Anti-patterns（EXPERIENCE.md；.memlog.md）

memlog 里有明确取舍（方案 A 的半屏 sheet、方案 B 的原地展开和彩色分组、方案 C 的标题下拉被放弃），Interaction Primitives 的“不再使用”只列结果没写原因。

修复：补一个短章节，说明从 B、C 各拿了什么，放弃了什么、为什么。

**L8 [结构契合｜提出：规范审查]** — [ASSUMPTION] 没有集中跟踪（EXPERIENCE.md · Open Questions）

Open Questions 只收了 2 项，正文另有 6 处 [ASSUMPTION]（全部完成文案、收集箱空状态、任务中心不提供排序、收集箱选日期提示、垃圾桶清单迁移、人物）。

修复：汇总进 Open Questions，或注明哪些已可直接实现。

**L9 [无障碍评审｜提出：无障碍]** — 徽章里的字符和标签被重复朗读（原型 meta()、.tag）

☑、✎、◎ 会被读出字符名，“1/3”可能读成日期，卡片标签“高”和行值“优先级高”重复。

修复：图标用 SF Symbols 并对辅助功能隐藏，信息统一放进卡片值，子任务进度读作“3 个子任务完成 1 个”。

**L10 [无障碍评审｜提出：无障碍]** — 分组标题没有标题 trait（DESIGN.md · Typography section-label）

VoiceOver 无法用转子在分组间跳转，“·”可能被读成“点”。

修复：加 .accessibilityAddTraits(.isHeader)，标签设为“今天，4 件”。

**L11 [无障碍评审｜提出：无障碍、iOS 可行性]** — “减弱动态效果”只覆盖了面板（EXPERIENCE.md · Interaction Primitives）

输入条展开、完成环进度变化、卡片移到已完成分组的动画在减弱动态效果下怎么处理没写。

修复：统一规则：accessibilityReduceMotion 时位移和缩放改为淡入淡出或直接切换，完成环数值直接更新；symbolEffect 由系统处理。

**L12 [无障碍评审｜提出：无障碍]** — 高、中两种优先级色很难区分（DESIGN.md · Colors「优先级色」）

两者亮度比只有 1.08，红绿色弱用户基本分不出。卡片有文字标签影响不大，但面板色条和复选框描边只靠颜色。

修复：优先级 chip 选中保留文字和对勾，色条只作装饰；有余力时拉开中优先级的色相或亮度。

**L13 [无障碍评审｜提出：无障碍]** — docs/spec.md 第 9 节的控件标签清单会过期（docs/spec.md 第 9 节）

“打开清单导航”标签随抽屉删除而不存在，新控件的标签没有补上。

修复：改版落地时更新第 9 节（新建任务、完成、更多操作、各分段）。

**L14 [无障碍评审｜提出：无障碍]** — 清空标题后静默恢复原标题（EXPERIENCE.md · Component Patterns「编辑面板」）

用户不会知道清空没有生效。

修复：恢复时播报“标题不能为空，已恢复为：交水电费”。

**L15 [iOS 可行性评审｜提出：iOS 可行性]** — 复选框形状与 DESIGN 不符（TaskComponents.swift:188、:274-281）

现用 square / checkmark.square.fill，DESIGN 要 26pt 圆形、2.5pt 描边、选中色 brand-check。子任务复选框形状 DESIGN 没写，原型是圆角方形。

修复：改用 circle / checkmark.circle.fill，保留 .symbolEffect(.bounce)，priorityColor 改用新 token；DESIGN 写明子任务复选框形状。

**L16 [iOS 可行性评审｜提出：iOS 可行性]** — 清单名残留（ReminderScheduler.swift:31；CalendarTab.swift:158,175；SystemListViews.swift:20-30、:114-127）

合并后通知正文变成“今天截止 · 收集箱”，日历行下显示“收集箱”，已放弃页按清单分组只剩一组，垃圾桶“清单”分区成为死代码。

修复：统一去掉清单名展示，删除对应分组。

**L17 [iOS 可行性评审｜提出：iOS 可行性]** — 死代码清理范围（TaskStore、ListRules、ListEditorTarget）

需要明确删什么、留什么。

修复：可删 addList / updateList / deleteList / restoreList / purge(list) / moveUserLists、ListRules.iconChoices、ListEditorTarget；保留 ListKind.user、TaskList.folderId、sortModeRaw / hideCompleted / completedCollapsed。

**L18 [iOS 可行性评审｜提出：iOS 可行性]** — UI 测试的 UserDefaults 清理（QingTodoApp.swift:14）

只清理两个 key，新增的 @AppStorage 会让测试互相污染。

修复：规范说冷启动总是停在任务中心，分段选择直接用 @State，不持久化；如有新 key 加进清理列表。

**L19 [文案评审｜提出：文案]** — VoiceOver 手势名称不是 Apple 中文说法（EXPERIENCE.md · Accessibility Floor 第 2 条）

“轻扫两指 Z 字”不是 Apple 中文文档的说法。

修复：改为“支持 VoiceOver 的双指擦洗手势（用两指快速画 Z）收起，对应 accessibilityAction(.escape)”。

**L20 [文案评审｜提出：文案]** — 编辑面板逾期徽章措辞与日期格式（EXPERIENCE.md · Voice and Tone「逾期徽章（编辑面板）」）

“原定”指什么不够直接，跨年格式没写。

修复：改为“逾期 · 11月14日截止”；同年用“11月14日”，跨年用“2025年12月30日”，星期用“周六”。

**L21 [文案评审｜提出：文案]** — 状态名“编辑生成任务”与内容相反（EXPERIENCE.md · State Patterns）

生成任务是只读的，不能编辑。

修复：改为“点按目标生成的任务”。

**L22 [文案评审｜提出：文案]** — 填充句（EXPERIENCE.md · Voice and Tone 末段）

“保存是默认就会发生的事”没有增加信息。

修复：整段改为“改动不显示‘已保存’之类的确认。”

**L23 [文案评审｜提出：文案]** — 量词“件”和“个”混用（EXPERIENCE.md · Voice and Tone、Accessibility Floor 第 3 条）

屏幕用“4 件事”，辅助功能读“4 个未完成”。

修复：写明“辅助功能沿用现有‘N 个未完成’，屏幕文字用‘件’”。

**L24 [文案评审｜提出：文案]** — “颜色只承担两种含义”与实际不符（DESIGN.md · Brand & Style 第二段）

逾期徽章也是一种颜色含义，且收集箱暖棕和逾期暖色同系。

修复：改为“颜色只表示三件事：优先级、逾期、当前在任务中心还是收集箱”，并注明徽章（浅底深字）与概览卡（饱和渐变）的区分。

## 机械性检查

- frontmatter：两份文件都有 name、status: draft、updated、sources，4 个 source 路径都存在。DESIGN.md 有 description，EXPERIENCE.md 没有（非必需）。
- 无效引用：{priority tint}、{priority color}（见 H3）。
- 单位：token 用 px，正文用 pt。iOS 下建议统一写 pt，或注明 1px = 1pt。
- 名称不一致：日期 chip / 优先级 chip 对应 DESIGN 的单一 chip；撤销 Toast 对应代码 UndoToast；底部输入条对应 composer-bar 和 spec 的 Quick Add。
- 日期错误：“11月15日 · 周六”，2026-11-15 实为周日。
- “本文件与原型冲突时以本文件为准”在两份文件各出现一次，表述一致。
- 无 Mermaid 图。.working/ 下两个探索稿未被引用，符合预期。

## 评审文件

- `review-rubric.md`
- `review-accessibility.md`
- `review-ios-feasibility.md`
- `review-copy.md`
