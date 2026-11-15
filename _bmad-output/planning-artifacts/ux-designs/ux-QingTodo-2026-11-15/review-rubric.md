# 规范对审查 — 轻待办 · 任务页

## 总体结论

这对规范结构完整、章节顺序正确，主要决策（分段切换、浮起编辑面板、底部输入条、删除抽屉）都已落定，下游能看懂要做什么。但还不能直接交给 story-dev：收集箱和任务中心的查询口径与现有数据模型（`startDate` / 目标清单）不一致，数据迁移范围没有排除隐藏的目标清单，编辑面板里的子任务和输入条里的“优先级 / 子任务”chip 没有行为规则，几组承载文字的颜色组合对比度不达标，深色模式色值缺失。这些补齐后可以进入实现。

## 1. Flow coverage — thin

检查内容：从 `docs/spec.md`（6.2 任务操作、6.5 空状态、7 状态机）、`docs/spec-subtasks.md`（User Stories 1–40）、`docs/adr/0004-today-and-completed.md` 和 `.memlog.md` 三条用户反馈中提取本次改版涉及的需求，对照 EXPERIENCE.md.Key Flows 的两个流程：人物、编号步骤、高潮、失败路径。

### Findings

- **high** 数据迁移是一次性、不可逆、影响所有老用户的流程，但没有 Key Flow，也没有用户可见的状态：首次启动时用户是否会被告知“清单已合并到收集箱”？迁移中途失败或部分完成时如何处理？（EXPERIENCE.md · Information Architecture“数据迁移”；Key Flows）。*Fix:* 增加“升级后首次打开”流程，写明是否提示、提示文案、失败时的回退（保留原清单、下次启动重试）。
- **medium** 两个流程都没有失败路径。适用的失败情况包括：输入条提交空白标题、编辑面板清空标题后收起（规则在 Component Patterns 里，但流程没走到）、在面板 ··· 里误删后撤销（EXPERIENCE.md · Key Flows Flow 1、Flow 2）。*Fix:* 每个流程末尾加一条 `失败：` 行，复用 Component Patterns 已有的规则。
- **medium** Flow 2 第 3 步的日期逻辑自相矛盾：场景是“周日晚上”，选“下周一”就是明天，任务应当立刻出现在“明天”分组（第 5 步也是这么写的），“到了周日，它会出现在……”多余且误导。同时“下周一”在周日当天指明天还是 8 天后，日期 chip 行没有定义（EXPERIENCE.md · Key Flows Flow 2 第 3 步；Component Patterns“日期 chip”）。*Fix:* 删掉“到了周日”一句；在日期 chip 行写明“下周一 = 今天之后的第一个周一”。
- **low** 核心循环“勾选完成 → 撤销”没有独立流程，只在任务卡行写了“沿用撤销 Toast”。因为沿用现有行为，影响有限（EXPERIENCE.md · Component Patterns“任务卡”）。*Fix:* 可在 Flow 1 加一步勾选完成，顺带覆盖 Toast 与输入条的位置关系。
- **low** 人物“小林”标为 [ASSUMPTION]，属已知事项（EXPERIENCE.md · Key Flows 开头）。*Fix:* 用户确认或改写后去掉标记。

## 2. Token completeness — thin

检查内容：DESIGN.md frontmatter 中全部 `colors` / `typography` / `rounded` / `spacing` / `components` 键，正文和 components 中的 `{...}` 引用，light/dark 配对，以及承载内容的颜色组合的对比度（按 `ColorContrast.swift` 的 WCAG 公式实算）。

### Findings

- **critical** 深色模式配对缺失：`priority-high/medium/low/none`、四个 `*-tint`、`hero-center-*`、`hero-inbox-*`、`brand-check`、`text-done` 都没有 `-dark` 值；`page-top/page-bottom` 只有单色 `page-dark`。现有 App 已支持深色（`ColorTokens.Dark`），`spec-subtasks.md` US29 也要求深色 AA。这是已知 [OPEN] 项，但按规则下游代码无法镜像（DESIGN.md · frontmatter `colors`；Colors 末尾 [OPEN]）。*Fix:* 在进入实现前补齐 `*-dark` token，并写入 `ColorTokens.Dark`。
- **high** `components.task-card.background` 里的 `{priority tint}` 和 `components.priority-tag.background` 里的 `{priority color}` 不是合法 token 路径，解析器和开发者都无法落到具体值（DESIGN.md · frontmatter `components`）。*Fix:* 拆成 `task-card-high` / `-medium` / `-low` / `-none` 变体分别引用 `{colors.priority-high-tint}` 等，或加 `note` 说明按优先级映射，并写明 none 用 `{colors.card}`。
- **high** 承载文字的组合没有对比度目标，实算不达标：
  - 优先级标签白字（11pt 粗体，属小字）：高 3.70:1、中 3.42:1、低 4.07:1，均低于 4.5:1。无障碍层把这个文字标签当作“不只靠颜色”的依据，所以它必须可读。
  - 概览卡白字：收集箱渐变终点 `#C99A4A` 上 2.56:1，连大字 3:1 都不到；任务中心终点 `#3E8C7A` 上 4.01:1，日期行和补充说明（小字）不达标。
  - 已完成标题 `text-done` `#9AA096` 在白底 2.68:1。
  （DESIGN.md · Colors；frontmatter `components.priority-tag`、`hero-card`）。*Fix:* 加深这几个色值或改标签为浅底深字，并在 Colors 里写明每组组合的目标（文字 4.5:1、图形 3:1），纳入 `ColorContrastTests`。
- **medium** 组件 token 和原型里有大量未入册的字面色：`segmented-switch.track #E2EADB`、`chip.background #F0F3EC`、`task-card-done rgba(255,255,255,0.6)`、`priority-tag.text #FFFFFF`；原型另有徽章底色 `#EEF1EB`、`#E3EDDC`，完成环内圈 `#467F5E` / `#BC8538`，chip 文字和分组标题 `#3A3F37`，备注底色 `#F6F8F3`。这些都没有深色值（DESIGN.md · frontmatter `components`；mockups/task-page.html CSS）。*Fix:* 升为具名 color token 并配深色值，components 只引用 token。
- **medium** 间距与声明的 4pt 栅格冲突：页面边距 14pt、卡片间距 9pt、分组标题上方 14pt、概览卡 padding `16px 18px` 都不在 `spacing` 刻度上；`priority-tag.radius 7px` 与 `rounded.badge 6px` 不一致（DESIGN.md · Layout & Spacing；frontmatter `components.hero-card`、`priority-tag`）。*Fix:* 改用刻度值（如 16 / 8 / 16）或新增具名 token（`margin-page`、`gap-card`），标签圆角改用 `{rounded.badge}`。
- **low** 对比度估算值与实算不符：文中写高约 3.9、中约 3.3、低约 4.2，实算为 3.70、3.42、4.07（都过 3:1）；复选框描边落在自身 tint 上时只有 3.24（高）和 3.04（中），接近下限（DESIGN.md · Colors [ASSUMPTION]）。*Fix:* 用实算值替换估算，并把“描边在 tint 上”列为测试组合。
- **low** 部分文字角色没有 typography token：概览卡日期行和补充说明、输入条文字、chip 文字、备注正文（DESIGN.md · Typography）。*Fix:* 补 `hero-caption`、`chip-label` 等，或注明复用哪个角色。

## 3. Component coverage — thin

检查内容：两份文件中出现的全部组件名，是否同时在 DESIGN.md.Components（视觉）和 EXPERIENCE.md.Component Patterns（行为）有实质规则。

### Findings

- **high** 输入条里的“优先级”和“子任务”chip 没有任何行为：点了是弹菜单、展开选项还是切换？“子任务”chip 还与 `spec-subtasks.md` Out of Scope“Quick Add 里直接输入子任务”冲突，且没有标注为新范围（DESIGN.md · Components“底部输入条”；EXPERIENCE.md · Component Patterns“底部输入条”）。*Fix:* 明确两个 chip 的交互；若子任务进入新建流程，标记为对 spec-subtasks 的范围变更并写规则，否则删掉该 chip。
- **high** 编辑面板里的子任务列表没有视觉和行为规格。`TaskDetailView` 被删除后，spec-subtasks 规定只在详情页做的改名、拖动排序、左滑删除、连续添加、父任务非 open 时只读，必须换个地方承接，规范没说（EXPERIENCE.md · Information Architecture“删除的内容”、Component Patterns“编辑面板”；spec-subtasks.md · Implementation Decisions 第 74、79 行）。*Fix:* 在编辑面板行写明子任务区的完整操作集合，并在 DESIGN.md.Components 补视觉规格（复选框尺寸、行高、添加行）。
- **medium** 编辑面板的内部交互不完整：面板里点复选框完成后面板是否收起；标题、备注是点一下就进入编辑并弹键盘吗；“选日期”展开的图形日历外观（DESIGN.md · Components“编辑面板”；EXPERIENCE.md · Component Patterns“编辑面板”、“日期 chip”）。*Fix:* 在编辑面板行逐项补规则，DESIGN 补日历区规格。
- **medium** chip 规格冲突：DESIGN 的 `chip` token 选中态是品牌绿填充，原型里优先级 chip 选中态是优先级色描边加色点；日期 chip 与优先级 chip 在 DESIGN 中没有区分。另外 EXPERIENCE 说日期 chip（含“选日期”）用于输入条，DESIGN 和原型的输入条只有今天 / 明天 / 下周一（DESIGN.md · frontmatter `components.chip`、Components“底部输入条”；EXPERIENCE.md · Component Patterns“日期 chip”；mockups/task-page.html `.chip.psel`）。*Fix:* 拆成 `date-chip` / `priority-chip` 两套 token，统一输入条是否提供“选日期”。
- **medium** 多个使用中的组件只在一侧或两侧都没有规格：徽章（逾期、子任务进度、备注、目标）的配色、分组标题、“今天已完成”分组头（折叠）、完成环（环内文字“2/6”）、撤销 Toast、“已安排到 11月16日”提示。撤销 Toast 原本在固定位置，现在底部有悬浮输入条，两者的位置关系没定（DESIGN.md · Components；EXPERIENCE.md · Component Patterns“任务卡”、“底部输入条”）。*Fix:* 为这些组件各补一行视觉和行为，并写明 Toast 出现在输入条上方。

## 4. State coverage — adequate

检查内容：逐个 IA 页面（任务中心、收集箱、编辑面板、底部输入条、··· 菜单）列出应有状态：空、全部完成、逾期、编辑中、长内容、键盘、减弱动效、日期切换、已结束任务、空提交。

### Findings

- **medium** 已完成或已放弃的任务打开编辑面板时的状态没写：哪些字段可编辑？按 spec-subtasks US20，父任务非 open 时子任务只读（EXPERIENCE.md · State Patterns）。*Fix:* 增加“编辑已完成 / 已放弃任务”一行。
- **medium** “今天已完成”分组的折叠规则缺失。ADR 0004 规定默认折叠并记住状态，现有代码 `TaskCenterView.swift` 用 `taskCenterCompletedCollapsed` 默认折叠；原型却是展开的（EXPERIENCE.md · Information Architecture“任务中心”、State Patterns）。*Fix:* 写明沿用默认折叠和记忆规则。
- **medium** 跨午夜或回到前台时的重算没有覆盖。ADR 0004 要求日期变化时重新计算，涉及概览卡日期、逾期判定、今天 / 明天分组，以及编辑面板打开时跨日的情况（EXPERIENCE.md · State Patterns）。*Fix:* 增加“日期变化”一行。
- **low** 零散缺口：输入条提交空白标题的反应（沿用 QuickAdd 规则即可，但要写明）；“明天”为空时是否显示分组标题；收集箱“显示 / 隐藏已完成”的默认值；收集箱为空时完成环显示什么（EXPERIENCE.md · State Patterns、Component Patterns“··· 菜单”）。*Fix:* 各补一句。

## 5. Visual reference coverage — adequate

检查内容：`mockups/`（1 个文件）、`imports/`（空）、`wireframes/`（不存在）；引用位置、说明内容、冲突声明。

### Findings

- **medium** 引用不够具体：两份文件都只在开头链接整个 `mockups/task-page.html`，没在相关章节指出原型里的四台手机分别对应什么（第 2 台 = 编辑面板，第 3 台 = 输入条展开，第 4 台 = 收集箱 + ··· 菜单）（DESIGN.md · Brand & Style；EXPERIENCE.md · Foundation）。*Fix:* 在 Components / Component Patterns 的对应行内链接并注明是第几台。
- **low** 原型与规范的冲突没有点名，下游容易照抄原型：任务中心的 ··· 菜单也显示“排序方式 / 隐藏已完成”（规范说任务中心没有）；原型底部说明把菜单写成一份统一列表；输入条没有“选日期”；日期写“11月15日 · 周六”，而 2026-11-15 是周日（mockups/task-page.html 第 4 台、`.mx-note`；EXPERIENCE.md · Voice and Tone 第一行同样写“周六”）。*Fix:* 规范里列出已知偏差，或更新原型；文案示例改为“周日”或换日期。

## 6. Bloat & overspecification — strong

### Findings

- **low** EXPERIENCE.md.Foundation 复述了 memlog 里的三条用户反馈。它交代了改版原因，下游会读，保留没问题，篇幅可再压缩（EXPERIENCE.md · Foundation）。*Fix:* 可选，缩为一句并指向 `.memlog.md`。

## 7. Inheritance discipline — thin

检查内容：frontmatter `sources` 是否可解析；术语与源文档、代码是否一致；两份文件之间组件名是否一致；派生规则是否与 ADR 和 QingCore 一致。

### Findings

- **high** 收集箱和任务中心的查询口径与现有模型不一致。规范只用“截止日期”判断，但 spec.md 4 节、ADR 0004 和 `QingCore/Sources/QingCore/TodayQuery.swift` 都按 `startDate` 或 `dueDate` 判断“今天 / 明天”。只有 `startDate` 没有 `dueDate` 的任务会同时出现在收集箱和任务中心。收集箱查询还必须排除目标清单里的目标和生成任务（它们没有截止日期），以及已放弃的任务。分段切换上“任务中心 4”算的是今天加逾期还是也含明天，也没写（EXPERIENCE.md · Information Architecture“收集箱”、Component Patterns“分段切换”）。*Fix:* 用字段级规则写明收集箱 = `kind == task`、`status == open`、未删除、`dueDate == nil` 且 `startDate == nil`（或给出别的明确口径），并写明两个计数的公式。
- **high** 迁移范围“所有用户清单”没有对应到代码里的清单类型。`TaskStore.swift` 有隐藏的“目标”清单（`ListKind.goals`），实现者如果按“非收集箱的清单”处理，会把目标搬进收集箱并删掉目标清单，造成目标数据丢失（EXPERIENCE.md · Information Architecture“数据迁移”）。*Fix:* 写明只处理 `ListKind.user`，收集箱和目标清单不动；同时说明迁移后任务的 `sortOrder` 如何合并。
- **medium** sources 不完整：生成任务只读、跳转目标详情的规则来自目标进度需求（BACKLOG 切片 19–22 引用的 `docs/spec-goal-progress.md`，当前工作树里没有这个文件）；迁移里的垃圾桶语义来自 `docs/adr/0003-delete-and-status.md`；DESIGN.md 的徽章里有子任务进度，但 sources 没列 `spec-subtasks.md`（EXPERIENCE.md、DESIGN.md · frontmatter `sources`）。*Fix:* 补齐 sources，并确认目标进度规格文件所在位置。
- **medium** 术语漂移没有对照：spec 用“快速添加 Quick Add”“FAB”“今天（智能清单）”，代码用 `QuickAdd`、`TaskCenterView`、`UndoToast`；规范改叫“底部输入条”“任务中心”“撤销 Toast”，没有给出映射。收集箱的定义也从 spec 术语表的“没指定清单的任务”变成了“没有截止日期的任务”，没有声明取代旧定义。DESIGN 正文的“任务卡 / 概览卡 / 底部输入条”和 frontmatter 的 `task-card` / `hero-card` / `composer-bar` 对应关系也是隐含的（EXPERIENCE.md · Information Architecture；DESIGN.md · Components）。*Fix:* 在 EXPERIENCE.md.Foundation 加一张小术语表：新名称、旧名称 / 代码类型、frontmatter 键；注明收集箱定义变更。

## 8. Shape fit — adequate

检查内容：DESIGN.md 章节顺序（Brand & Style → Colors → Typography → Layout & Spacing → Elevation & Depth → Shapes → Components → Do's and Don'ts）正确；EXPERIENCE.md 必备章节齐全；条件章节与自创章节。

### Findings

- **low** 缺少 Inspiration & Anti-patterns。memlog 里有明确的取舍（方案 A 的半屏 sheet、方案 B 的原地展开和彩色分组、方案 C 的标题下拉被放弃），spec.md 也提到滴答清单作为参照。Interaction Primitives 的“不再使用”只列了结果，没写原因（EXPERIENCE.md；.memlog.md 第 9、12 行）。*Fix:* 补一个短章节，说明从 B、C 各拿了什么，放弃了什么、为什么。
- **low** 自创的 Open Questions 只收了 2 项，而正文里有 6 处 [ASSUMPTION]（全部完成文案、收集箱空状态、任务中心不提供排序、收集箱选日期提示、垃圾桶清单迁移、人物），状态没有集中跟踪（EXPERIENCE.md · Open Questions）。*Fix:* 把所有 [ASSUMPTION] 汇总进 Open Questions，或注明哪些已可直接实现。

## Mechanical notes

- frontmatter：两份文件都有 `name`、`status: draft`、`updated`、`sources`，4 个 source 路径都存在。DESIGN.md 有 `description`，EXPERIENCE.md 没有（非必需）。
- 无效引用：`{priority tint}`、`{priority color}`（DESIGN.md · frontmatter `components`）。
- 单位：token 用 `px`，正文用 `pt`。iOS 下建议统一写 pt，或注明 1px = 1pt。
- 名称不一致：“日期 chip / 优先级 chip”（EXPERIENCE）对应 DESIGN 的单一 `chip`；“撤销 Toast”对应代码 `UndoToast`；“底部输入条”对应 `composer-bar` 和 spec 的 Quick Add。
- 日期错误：“11月15日 · 周六”，2026-11-15 实为周日（EXPERIENCE.md · Voice and Tone；mockups/task-page.html）。
- 对比度估算与实算不符（见第 2 节）。
- “本文件与原型冲突时以本文件为准”在两份文件各出现一次，表述一致。
- 无 Mermaid 图。`.working/` 下两个探索稿未被引用，符合预期。
