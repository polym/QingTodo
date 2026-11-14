# Backlog

需求：[docs/spec.md](docs/spec.md)、[docs/spec-modules.md](docs/spec-modules.md)、[docs/spec-goal-progress.md](docs/spec-goal-progress.md)。决策：[docs/adr/](docs/adr/)。

## 工作约定（loop 每轮遵守）

1. 取下面第一个未勾选的切片，在 `feat/<切片编号>-<短名>` 分支上实现。
2. 先写失败的测试，再写实现。领域逻辑进 `QingCore` 并用 `swift test` 验证；UI 只在验收标准要求时加 UI 测试。
3. `scripts/test.sh`（iPhone 16）全部通过后提交（commit message 英文），把切片勾选为完成。合并回 main 前再跑 `scripts/test-matrix.sh`，iPhone 14 到 16 全部 13 个机型都要通过。运行时由 `scripts/devices.sh` 自动选择（需支持全部 13 个机型，目前是 iOS 27.0）；不要用 iPhone Duo 或只支持新机型的 iOS 27.1。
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
- [ ] 22 目标详情菜单与删除：「···」菜单（改名、改总数、完成/恢复、删除）；删除目标时保留已生成任务并清空关联；生成任务只读，点击跳转目标详情

## 暂不做

重复任务、自然语言识别日期、拖到其他清单、清单文件夹 UI、iCloud 同步、会员与付费、协作共享。
