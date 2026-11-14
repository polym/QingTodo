import QingCore
import SwiftUI

/// Settings, opened as a sheet from the bottom of the Tasks drawer: appearance, week start, pomodoro durations, notifications, about.
/// Values are shared through `@AppStorage` keys read by the other tabs.
struct SettingsView: View {
    @AppStorage("appearance") private var appearance = AppearanceMode.system.rawValue
    @AppStorage("firstWeekday") private var firstWeekday = WeekStart.monday.rawValue
    @AppStorage("focusMinutes") private var focusMinutes = 25
    @AppStorage("shortBreakMinutes") private var shortBreakMinutes = 5
    @AppStorage("longBreakMinutes") private var longBreakMinutes = 15
    @AppStorage("remindersEnabled") private var remindersEnabled = true
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("通用") {
                    Picker("外观", selection: $appearance) {
                        ForEach(AppearanceMode.allCases, id: \.self) { Text($0.title).tag($0.rawValue) }
                    }
                    .accessibilityIdentifier("appearancePicker")
                    Picker("一周起始日", selection: $firstWeekday) {
                        ForEach(WeekStart.allCases, id: \.self) { Text($0.title).tag($0.rawValue) }
                    }
                    .accessibilityIdentifier("weekStartPicker")
                }

                Section("番茄钟") {
                    minutesStepper("专注", value: $focusMinutes, phase: .focus)
                    minutesStepper("短休息", value: $shortBreakMinutes, phase: .shortBreak)
                    minutesStepper("长休息", value: $longBreakMinutes, phase: .longBreak)
                }

                Section {
                    Toggle("截止日期提醒", isOn: $remindersEnabled)
                        .accessibilityIdentifier("remindersToggle")
                } header: {
                    Text("通知")
                } footer: {
                    Text("开启后，有截止日期的任务会在当天 \(ReminderPlan.reminderHour):00 提醒。")
                }

                Section("关于") {
                    LabeledContent("版本", value: Self.version)
                }
            }
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                        .accessibilityIdentifier("closeSettings")
                }
            }
        }
    }

    private func minutesStepper(_ title: String, value: Binding<Int>, phase: FocusPhase) -> some View {
        Stepper(value: value, in: FocusLimits.range(for: phase)) {
            LabeledContent(title, value: "\(value.wrappedValue) 分钟")
        }
    }

    static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "-"
        let build = info?["CFBundleVersion"] as? String ?? "-"
        return "\(short) (\(build))"
    }
}

extension AppearanceMode {
    var title: String {
        switch self {
        case .system: "跟随系统"
        case .light: "浅色"
        case .dark: "深色"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

extension WeekStart {
    var title: String {
        switch self {
        case .monday: "周一"
        case .sunday: "周日"
        }
    }
}
