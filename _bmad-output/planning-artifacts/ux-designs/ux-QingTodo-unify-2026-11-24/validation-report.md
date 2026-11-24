# 验证报告 — 轻待办 · 日历与任务统一风格

- **DESIGN.md:** `/Users/polym/Work/QingTodo/.claude/worktrees/bmad-ux-task-interaction-1afa51/_bmad-output/planning-artifacts/ux-designs/ux-QingTodo-unify-2026-11-24/DESIGN.md`
- **EXPERIENCE.md:** `/Users/polym/Work/QingTodo/.claude/worktrees/bmad-ux-task-interaction-1afa51/_bmad-output/planning-artifacts/ux-designs/ux-QingTodo-unify-2026-11-24/EXPERIENCE.md`
- **运行时间:** 2026-11-24T11:39:07+08:00

## 总体结论

两个评审都认为可以实现，没有阻断问题，DESIGN.md 对比度表里的数字两边都实算复核一致。问题出在规范没写到的地方：表里漏掉的组合、几处只给了视觉没写行为，以及「原样复用闪念零件」在代码里不成立。

两边独立指出的同一批问题：完成态整卡 55% 不透明低于 AA；深色模式热度第一档描边看不见；日历概览块放在哪一层没写清；概览块的读屏标签和按钮没写；深色模式下概览块按钮、选中 chip 色点、目标打卡圆点看不见。无障碍评审另外指出浅色热度前三档几乎分不出来；iOS 评审另外指出系统滑动按钮改不了圆角、约 12 个 UI 测试会因输入条收起态变化失败、几个 token 目标页还在用不能删。

没有跑 rubric 评审，所以下面没有分类结论，只有两位评审各自的发现。

## 分类结论

未运行 rubric 评审。

## 按严重度列出的发现

### Critical (0)

### High (8)

**[无障碍]** 浅色热度前三档几乎分不出来，整月视图只剩颜色（DESIGN.md § Colors 日历热度）  
前三档和白卡 1.09/1.21/1.29，相邻档 1.10/1.07，比现有热度色（相邻 1.20–1.60）还弱。整月视图没有逐日文字，「颜色不是唯一信息」不成立。  
修复：按亮度重排：heat-1 #E0F2A6、heat-2 #B2DC4E、heat-3 #80A532、heat-4 #18201A（相邻 1.21/1.32/1.80/5.83）；把「不以颜色区分」显示数字写进规范；相邻档对比度进测试，下限 1.2。

**[无障碍]** 完成态整卡 55% 不透明，文字掉到 AA 以下（DESIGN.md frontmatter task-card.done）  
浅色标题 3.86、徽标 2.51、目标标签 3.32，深色徽标 3.58。现实现 textDone 是 4.52/5.53，这是倒退。  
修复：去掉整卡透明度；标题 text-done + Regular + 删除线，徽标原色，勾选圆 goal-action 实心。

**[iOS 可行性]** 闪念概览块没有可复用组件（DESIGN.md components.overview-block）  
IdeasOverview、WeekBlock、OverviewCardRow 三份各写各的，闪念那份写死文案和标识符。  
修复：原地把 OverviewCardRow 改成墨色块并加可选按钮；日历文案进 QingCore OverviewCard；规范改成「同一视觉」。

**[iOS 可行性]** 任务输入条和闪念输入条不能是同一个零件（DESIGN.md components.composer）  
ComposerBar 有收起展开、默认日期、内联日历、失焦收起；合并代价大于收益。规范没说内联日历和发送钮标签。  
修复：原地改 ComposerBar，只共用一个 SendButton；补：内联日历保留、chip 用 FlowLayout 换行、发送钮标签「添加」。

**[iOS 可行性]** UI 测试帮助函数在新输入条下必挂，约 12 个用例（EXPERIENCE.md § 测试标识符）  
UITestHelpers 点 buttons["composer"]，又用 field.exists == false 判断收起。  
修复：改点 composerField，收起判断改等 chip 行消失；规范写明 composer 挂在容器上。

**[iOS 可行性]** 完成态整卡 55% 不透明达不到 AA（DESIGN.md task-card.done）  
同无障碍 H2。  
修复：保留 textDone + 删除线，卡底白卡。

**[iOS 可行性]** 系统滑动按钮不能改 22pt 圆角（EXPERIENCE.md § Interaction Primitives）  
.swipeActions 在 iOS 17 没有改形状的 API。  
修复：删掉这句，滑动按钮沿用系统样式。

**[iOS 可行性]** 概览块放在哪一层没写清，展开整月隐藏当天列表是行为变化（EXPERIENCE.md § State Patterns、Foundation）  
和「手势不变」矛盾；把分页器移出层级会丢滚动位置。  
修复：当天概览替换 DayHeader，放进每页；月统计在分页器外，分页器用透明度隐藏。

### Medium (16)

**[无障碍]** 深色模式热度第一档描边看不见（DESIGN.md heat-low-stroke）  
描边只有浅色墨色值，深色下 1.09，违反本文件自己的 Don't。  
修复：新增 heat-low-stroke-dark rgba(242,242,242,0.35)；浅色描边提到 30%。

**[无障碍]** 增强对比度只写了热度第一档（EXPERIENCE.md § Accessibility Floor）  
现有代码在增强对比度下给所有热度档、任务卡、概览卡加描边，照新规范字面实现会丢。  
修复：写成一张表：所有热度档、图例、任务卡、完成记录行、日历卡、输入条、未选中 chip 加 1pt goal-ink-secondary；概览块小字 100%。

**[无障碍]** 日历概览块的读屏标签、按钮和标题层级没写（EXPERIENCE.md § Component Patterns）  
DayHeader 原来是 isHeader，挪进概览块后丢失；整体合并会吞掉按钮；按钮文字带箭头。  
修复：文字部分合并加 isHeader，给出三种读法；按钮独立元素，标签「还有 3 项，去任务中心」，inputLabels，保留 undoneHint。

**[无障碍]** 日历概览块放在哪里没写清楚（DESIGN.md § Layout & Spacing）  
固定在日历卡下面时，辅助功能字号下展开整月放不下。  
修复：当天概览是每一页滚动内容的第一行；月统计放在可滚动区域。

**[无障碍]** 深色概览块按钮写法有歧义（DESIGN.md § Components 概览块 · 日历当天）  
写「柠檬绿按钮」，深色照字面是柠檬绿底，和浅色块边界 1.15。  
修复：浅色 goal-lime 底 #18201A 字；深色 overview-button-dark 底 goal-lime 字，同闪念。

**[无障碍]** 减少动态效果没写新增动画（EXPERIENCE.md § Accessibility Floor）  
概览块位移、内容切换、选中格变形、进度环动画都没写。  
修复：减少动态效果下不缩放不变形，位移改淡入淡出 ≤0.2s，进度环直接跳值。

**[iOS 可行性]** daySummary、calendarMonthSummary 合并后不再是 staticText（EXPERIENCE.md § 测试标识符）  
UI 测试用 staticTexts 查询会失败。  
修复：标识符挂在合并元素上，测试改 descendants(matching: .any)。

**[iOS 可行性]** Chip 也被目标打卡面板用（DESIGN.md components.chip）  
直接改选中样式会波及目标页。  
修复：只改无 selectedBorder 分支；目标页保持原样。

**[iOS 可行性]** heat-low-stroke 没有深色值（DESIGN.md heat-low-stroke）  
同无障碍 M1。  
修复：补深色值。

**[iOS 可行性]** DatePicker tint 改 goal-action 后深色选中今天白字落在柠檬绿上（DESIGN.md § Colors）  
可能 1.29:1，需真机确认。  
修复：日期选择器 tint 不在本次范围，保留 brand；或真机确认后再换。

**[iOS 可行性]** 任务中心进度环读屏文案和 OverviewCard.spoken 对不上（EXPERIENCE.md § Component Patterns）  
示例去掉日期、重复完成数。  
修复：保持现有 spoken 不变。

**[iOS 可行性]** Flow 1 的数字在现有口径下对不上（EXPERIENCE.md § Key Flows）  
日历算今天截止且含生成任务；任务中心含逾期、排除生成任务。  
修复：Flow 去掉具体数字或注明口径不同。

**[iOS 可行性]** 目标打卡圆点描边色没定（DESIGN.md entry-row.dot）  
同无障碍 L3。  
修复：描边 goal-ink-secondary 1.5pt，填充目标颜色。

**[iOS 可行性]** ColorTokens 和对比度测试要改的具体内容（DESIGN.md § Colors）  
浅色第四档数字要改柠檬绿，否则墨色落在墨色上。  
修复：heatInk(level:) 两套；heatEmptySelected 换 surfaceChip；补测试。

**[iOS 可行性]** 删 token 后会断的调用方，以及不能删的 token（DESIGN.md § Colors）  
brand、brandTint、badgeGoalFill、surfaceNote 目标或专注页还在用；onBrand、stripBackground 等会变死代码。  
修复：Colors 改成「删除」和「只在两页停用」两张表。

**[iOS 可行性]** 完成记录面板不能复用 IdeaActionSheet（DESIGN.md entry-sheet）  
绑定 Idea 模型；没有关闭按钮；三种目标类条目没写。  
修复：原地改写 EntrySheet；补关闭方式和各类条目内容。

### Low (21)

**[无障碍]** 今天被选中时圆点被描边盖住（DESIGN.md heat-cell）  
放大后外圈压住下方 3pt 的今天圆点。  
修复：圆点间距 ≥8pt 或选中时画在描边外。

**[无障碍]** 深色选中 chip 里优先级色点看不见（DESIGN.md chip）  
柠檬绿底上 1.49–1.77。  
修复：选中时隐藏色点或加 on-goal-action 外圈。

**[无障碍]** 深色目标打卡圆点看不见（DESIGN.md entry-row.dot）  
40% 墨色描边在深色下 1.07–1.16。  
修复：描边改 goal-ink-secondary 1.5pt。

**[无障碍]** 按钮文字里的「→」会被读出来（DESIGN.md § Components 完成记录面板）  
读成「右箭头」。  
修复：箭头用隐藏的 SF Symbol，或覆盖读屏标签。

**[无障碍]** 降低透明度没写（DESIGN.md progress-ring / heat-low-stroke）  
新增多处半透明元素。  
修复：降低透明度下换成混合后的实色。

**[无障碍]** 「不以颜色区分」下 34pt 格子放不下两行（DESIGN.md heat-cell.size）  
格子从 36 缩到 34，xxxLarge 两行约 48pt。  
修复：格子保持 36pt，或两行时字号上限 xLarge。

**[无障碍]** 输入条收起态没写读屏标签（EXPERIENCE.md § Component Patterns 输入条）  
只有占位文字，用户不知道是新建任务。  
修复：composerField 标签「新建任务」，占位文字作提示。

**[无障碍]** 任务中心概览块合并标签重复（EXPERIENCE.md § Component Patterns 概览块）  
「完成 2 件」读两遍，漏了日期。  
修复：保持现有 OverviewCard.spoken。

**[无障碍]** 对比度表漏了多组新组合，有几组压线（DESIGN.md § Colors）  
优先级标签白字 4.50–4.56、编辑面板灰字 4.52 压线。  
修复：补全表格，压线组单独断言。

**[iOS 可行性]** 月统计数据来源和年份（EXPERIENCE.md § Voice and Tone）  
计算在 View 私有函数里。  
修复：挪进 QingCore，月份用 CalendarFormat.monthTitle。

**[iOS 可行性]** 未来日期「已安排 N 项」重复，用系统色（DESIGN.md 完成记录行）  
PlannedRow 用 .blue/.orange/.red。  
修复：删重复标题，改 Color.priority。

**[iOS 可行性]** 页边距 16→13 有几处写死常量（DESIGN.md § Layout & Spacing）  
编辑面板放大起点依赖卡片内边距。  
修复：一起改。

**[iOS 可行性]** 专注倒计时胶囊和子任务完成徽标颜色没写（DESIGN.md task-card）  
现在用 brand。  
修复：倒计时 goal-action，完成徽标 goal-ink。

**[iOS 可行性]** 「清空」按钮应用 tint（DESIGN.md 已放弃、垃圾桶）  
foregroundStyle 会盖掉禁用变灰。  
修复：用 .tint(destructiveText)。

**[iOS 可行性]** 辅助功能字号下进度环在上需要显式分支（EXPERIENCE.md § Accessibility Floor）  
AnyLayout 不能改顺序。  
修复：写 if/else 两种布局，环内数字保持隐藏。

**[iOS 可行性]** 「还有 N 项 →」数字连读两遍（EXPERIENCE.md 按钮）  
小字和按钮同一个数。  
修复：按钮标签「去任务中心」。

**[iOS 可行性]** 日历卡是否随页面滚动，原型和代码不一致（DESIGN.md § Layout & Spacing）  
原型随列表滚动，代码固定在顶部；原型顶栏是白色胶囊。  
修复：日历卡固定，顶栏样式不变，以代码为准。

**[iOS 可行性]** 选中外圈压住今天圆点，间隙色应是卡片色（DESIGN.md heat-cell.selected）  
同无障碍 L1；间隙用 goal-page 在深色下多一道暗圈。  
修复：间隙用 card。

**[iOS 可行性]** 日期写法不一致，去掉 DayHeader 后少了标题特性（DESIGN.md § Components）  
两种日期格式。  
修复：明确有意为之，概览块加 isHeader。

**[iOS 可行性]** 进度环深色填充写法前后不一（DESIGN.md progress-ring）  
frontmatter 只写 goal-lime。  
修复：frontmatter 补深色值 #18201A。

**[iOS 可行性]** 深色选中优先级 chip 色点看不见（DESIGN.md chip）  
同无障碍 L2。  
修复：选中时隐藏色点。

## 评审文件

- `review-accessibility.md`
- `review-ios-feasibility.md`
