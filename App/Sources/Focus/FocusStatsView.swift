import Charts
import QingCore
import SwiftData
import SwiftUI

/// Today's focus, the last 7 days as a bar chart, and totals per linked task.
struct FocusStatsView: View {
    @Query(sort: \FocusSession.endedAt, order: .reverse) private var sessions: [FocusSession]
    @Query private var tasks: [TaskItem]

    private var entries: [FocusEntry] {
        sessions.map { FocusEntry(taskId: $0.taskId, endedAt: $0.endedAt, durationSeconds: $0.durationSeconds) }
    }

    var body: some View {
        let entries = entries
        let today = FocusStats.today(entries, now: .now)
        let week = FocusStats.lastDays(7, entries, now: .now)
        let byTask = FocusStats.byTask(entries)
        let titles = Dictionary(tasks.map { ($0.id, $0.title) }, uniquingKeysWith: { first, _ in first })

        List {
            Section("今天") {
                HStack {
                    StatTile(title: "专注次数", value: "\(today.count)")
                        .accessibilityIdentifier("statsTodayCount")
                    Divider()
                    StatTile(title: "专注时长", value: FocusStats.format(seconds: today.totalSeconds))
                }
            }

            Section("最近 7 天") {
                Chart(week, id: \.day) { day in
                    BarMark(
                        x: .value("日期", day.day, unit: .day),
                        y: .value("分钟", day.totalSeconds / 60)
                    )
                    .foregroundStyle(Color.accentColor)
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day)) { _ in
                        AxisValueLabel(format: .dateTime.weekday(.narrow))
                    }
                }
                .frame(height: 180)
                .accessibilityLabel("最近 7 天专注时长")
                .accessibilityValue(week.map { "\($0.day.formatted(.dateTime.month().day())) \($0.totalSeconds / 60) 分钟" }.joined(separator: "，"))
            }

            Section("按任务") {
                if byTask.isEmpty {
                    Text("开始专注前选择关联任务，这里会按任务汇总时长")
                        .font(.footnote)
                        .foregroundStyle(Color.textSecondary)
                } else {
                    ForEach(byTask, id: \.taskId) { total in
                        HStack {
                            Text(titles[total.taskId] ?? "已删除的任务")
                                .foregroundStyle(titles[total.taskId] == nil ? .secondary : .primary)
                            Spacer()
                            Text("\(total.count) 次 · \(FocusStats.format(seconds: total.totalSeconds))")
                                .font(.subheadline)
                                .foregroundStyle(Color.textSecondary)
                        }
                    }
                }
            }
        }
        .navigationTitle("专注统计")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct StatTile: View {
    let title: String
    let value: String

    var body: some View {
        VStack(spacing: 4) {
            Text(value).font(.title2.weight(.semibold))
            Text(title).font(.caption).foregroundStyle(Color.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
