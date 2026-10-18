# Backlog

需求：[docs/spec.md](docs/spec.md)、[docs/spec-modules.md](docs/spec-modules.md)。决策：[docs/adr/](docs/adr/)。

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

## 暂不做

重复任务、自然语言识别日期、拖到其他清单、清单文件夹 UI、iCloud 同步、会员与付费、协作共享。
