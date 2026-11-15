import QingCore
import SwiftData
import SwiftUI

/// Slide-in navigation: task center, Inbox, won't do, trash and settings.
struct Drawer: View {
    let isOpen: Bool
    let inbox: TaskList?
    let selectedID: UUID?
    let now: Date
    let todayCount: Int
    /// Current selection, used to highlight smart and system rows.
    let selection: TasksSelection?
    let onSelectSmart: (TasksSelection) -> Void
    let onSelect: (TaskList) -> Void
    let onClose: () -> Void

    @State private var isSettingsPresented = false
    @State private var dragOffset: CGFloat = 0

    var body: some View {
        // Scrim and panel exist only while open, so a closed drawer never covers
        // the list for hit testing or accessibility. Sheets stay on the container.
        GeometryReader { proxy in
            let width = min(proxy.size.width * 0.82, 320)
            ZStack(alignment: .leading) {
                if isOpen {
                    Color.black.opacity(0.75)
                        .ignoresSafeArea()
                        .onTapGesture(perform: onClose)
                        .accessibilityLabel("关闭清单导航")
                        .accessibilityAddTraits(.isButton)
                        .transition(.opacity)

                    panel
                        .frame(width: width)
                        .background(Color(.systemBackground).ignoresSafeArea())
                        .offset(x: min(dragOffset, 0))
                        .gesture(closeDrag(width: width))
                        .transition(.move(edge: .leading))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
        .allowsHitTesting(isOpen)
        .sheet(isPresented: $isSettingsPresented) {
            SettingsView()
        }
    }

    private var panel: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    Text("轻待办")
                        .font(.title2.bold())
                        .padding(.horizontal, 16)
                        .padding(.vertical, 20)

                    todayRow
                    if let inbox {
                        row(for: inbox, fallbackIcon: "tray")
                    }

                    Divider().padding(.vertical, 8)
                    systemRow(.wontDo, title: "已放弃", icon: "xmark.circle")
                    systemRow(.trash, title: "垃圾桶", icon: "trash")
                }
                .padding(.horizontal, 8)
            }

            Divider()
            Button { isSettingsPresented = true } label: {
                Label("设置", systemImage: "gearshape")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .accessibilityIdentifier("openSettings")
        }
    }

    private func row(for list: TaskList, fallbackIcon: String) -> some View {
        navRow(
            title: list.name,
            count: TaskQueries.openCount(list.tasks ?? []),
            isSelected: list.id == selectedID,
            action: { onSelect(list) }
        ) {
            if let icon = list.icon {
                Text(icon)
            } else {
                Image(systemName: fallbackIcon)
            }
        }
    }

    /// The task center row; its icon shows the current day of month.
    private var todayRow: some View {
        navRow(title: "任务中心", count: todayCount, isSelected: selection == .today, action: { onSelectSmart(.today) }) {
            Image(systemName: "\(Calendar.current.component(.day, from: now)).square")
        }
    }

    /// Fixed entries for status-based views; they show no count.
    private func systemRow(_ target: TasksSelection, title: String, icon: String) -> some View {
        navRow(title: title, count: 0, isSelected: selection == target, action: { onSelectSmart(target) }) {
            Image(systemName: icon)
        }
    }

    private func navRow<Icon: View>(
        title: String,
        count: Int,
        isSelected: Bool,
        action: @escaping () -> Void,
        @ViewBuilder icon: () -> Icon
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                icon().frame(width: 24)
                Text(title).lineLimit(1)
                Spacer()
                if count > 0 {
                    Text("\(count)")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(Color.textSecondary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(isSelected ? Color.brandTint : .clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(count > 0 ? "\(title)，\(count) 个未完成" : title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("drawer.\(title)")
    }

    private func closeDrag(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 10)
            .onChanged { dragOffset = $0.translation.width }
            .onEnded { value in
                if value.translation.width < -width / 3 { onClose() }
                withAnimation(.easeOut(duration: 0.25)) { dragOffset = 0 }
            }
    }
}
