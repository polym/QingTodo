# 轻待办 · QingTodo

轻待办是一款原生 iPhone 待办应用。把眼前的事放进任务中心，把长期想做的事拆成可积累的目标，随手记下还没想清楚的闪念。做完的事可以在日历里回看。

## 产品截图

截图来自 iPhone 16 Pro 模拟器，使用示例数据。

| 任务中心 | 日历 | 目标进度 | 闪念 |
| :---: | :---: | :---: | :---: |
| <img src="docs/screenshots/tasks.png" width="210" alt="任务中心，显示今天和明天的待办、优先级和子任务进度"> | <img src="docs/screenshots/calendar.png" width="210" alt="展开的月历，橙色深浅显示每日完成量，下方是选中日期的记录"> | <img src="docs/screenshots/goals.png" width="210" alt="目标进度页，显示阅读、骑行、徒步准备和专注目标"> | <img src="docs/screenshots/ideas.png" width="210" alt="闪念页，示例想法以便签排列"> |

## 主要功能

- **任务中心与收集箱** · 快速添加任务，设置截止日期和优先级，拆分子任务。暂时没有日期的任务先放进收集箱。
- **日历回顾** · 按周或月浏览，用热度格回看完成记录，也能打开未来已安排的任务并修改日期。
- **目标进度** · 支持计数、清单和专注时长目标。手动打卡可以补录到过去日期，修改后也能撤销。
- **闪念** · 随手记录，在整理时选择保留或转成收集箱里的任务。
- **专注** · 从任务或目标开启番茄钟。iOS 18 及以上支持锁屏实时活动，以及闪念的锁屏和控制中心入口。

## 本地运行

应用使用 SwiftUI 和 SwiftData，数据保存在本机。`QingCore` 是独立的 Swift Package，包含任务、日历和目标等业务规则。

需要 macOS、带 iOS 26.1 或更新 SDK 的 Xcode、iOS 模拟器运行时，以及 [XcodeGen](https://github.com/yonaskolb/XcodeGen)。App 的最低系统版本为 iOS 17。

在仓库根目录生成 Xcode 工程并打开：

```bash
xcodegen generate
open QingTodo.xcodeproj
```

在 Xcode 里选择 `QingTodo` scheme 和 iPhone 模拟器，按 `⌘R` 运行。使用自己的开发团队签名时，在 Xcode 的 **Signing & Capabilities** 中为 App 和扩展选择对应团队，再连接设备运行。

在仓库根目录运行测试：

```bash
./scripts/test.sh
```

该脚本运行 QingCore 单元测试和默认模拟器上的 App 测试。`./scripts/test-matrix.sh` 在 iPhone 14 和 iPhone 16 Pro 模拟器上依次运行 App 测试。
