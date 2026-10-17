# 0001 技术栈

状态：已采纳

## 决策

- 最低 iOS 17，SwiftUI + `@Observable`，持久化用 SwiftData。
- 工程由 XcodeGen 从 `project.yml` 生成，`.xcodeproj` 不进版本库，保证命令行可完整构建。
- 领域逻辑（派生规则、状态流转、连续天数、计时计算）放在独立的 Swift Package `QingCore`，不依赖 SwiftUI 和 SwiftData，用 Swift Testing 测试，可以 `swift test` 直接跑。
- App 层只做持久化映射和 UI，UI 测试只覆盖少数关键流程。
- 字符串走 String Catalog，第一版只有中文。

## 原因

TDD 循环需要秒级反馈，领域层脱离模拟器测试是前提。XcodeGen 让工程配置可审阅、可由 agent 修改。
