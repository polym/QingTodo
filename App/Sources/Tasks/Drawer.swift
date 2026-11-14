import QingCore
import SwiftData
import SwiftUI

/// Slide-in list navigation: task center, Inbox, user lists, then add/manage actions.
struct Drawer: View {
    @Environment(\.modelContext) private var context

    let isOpen: Bool
    let inbox: TaskList?
    let userLists: [TaskList]
    let selectedID: UUID?
    let now: Date
    let todayCount: Int
    /// Current selection, used to highlight smart and system rows.
    let selection: TasksSelection?
    let onSelectSmart: (TasksSelection) -> Void
    let onSelect: (TaskList) -> Void
    let onClose: () -> Void

    @State private var editing: ListEditorTarget?
    @State private var pendingDelete: TaskList?
    @State private var isManaging = false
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
        .sheet(item: $editing) { target in
            ListEditorSheet(target: target) { name, icon in
                save(target, name: name, icon: icon)
            }
        }
        .sheet(isPresented: $isManaging) {
            ManageListsSheet(lists: userLists)
        }
        .sheet(isPresented: $isSettingsPresented) {
            SettingsView()
        }
        .confirmationDialog(
            "删除清单“\(pendingDelete?.name ?? "")”？",
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button("删除", role: .destructive) {
                if let list = pendingDelete { TaskStore.deleteList(list) }
                pendingDelete = nil
            }
        } message: {
            Text("清单和其中的任务会移到垃圾桶，30 天内可以恢复。")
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

                    if !userLists.isEmpty {
                        Divider().padding(.vertical, 8)
                        ForEach(userLists) { list in
                            row(for: list, fallbackIcon: "list.bullet")
                                .contextMenu {
                                    Button("编辑", systemImage: "pencil") { editing = .edit(list) }
                                    Button("删除", systemImage: "trash", role: .destructive) { pendingDelete = list }
                                }
                        }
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
            Divider()
            HStack {
                Button("添加清单", systemImage: "plus") { editing = .new }
                    .accessibilityIdentifier("addList")
                Spacer()
                Button("管理清单", systemImage: "slider.horizontal.3") { isManaging = true }
                    .disabled(userLists.isEmpty)
            }
            .padding(16)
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

    private func save(_ target: ListEditorTarget, name: String, icon: String?) {
        switch target {
        case .new:
            if let list = try? TaskStore.addList(named: name, icon: icon, in: context) {
                onSelect(list)
            }
        case .edit(let list):
            TaskStore.updateList(list, name: name, icon: icon)
        }
    }
}

enum ListEditorTarget: Identifiable {
    case new
    case edit(TaskList)

    var id: String {
        switch self {
        case .new: "new"
        case .edit(let list): list.id.uuidString
        }
    }
}

/// Name and emoji editor used for both creating and editing a list.
struct ListEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    let target: ListEditorTarget
    let onSave: (String, String?) -> Void

    @State private var name: String
    @State private var icon: String?
    @FocusState private var nameFocused: Bool

    init(target: ListEditorTarget, onSave: @escaping (String, String?) -> Void) {
        self.target = target
        self.onSave = onSave
        switch target {
        case .new:
            _name = State(initialValue: "")
            _icon = State(initialValue: nil)
        case .edit(let list):
            _name = State(initialValue: list.name)
            _icon = State(initialValue: list.icon)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("清单名称", text: $name)
                    .focused($nameFocused)
                    .accessibilityIdentifier("listNameField")
                Section("图标") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 12) {
                        iconButton(nil)
                        ForEach(ListRules.iconChoices, id: \.self) { iconButton($0) }
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle(isNew ? "添加清单" : "编辑清单")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        onSave(name, icon)
                        dismiss()
                    }
                    .disabled(ListRules.name(from: name) == nil)
                    .accessibilityIdentifier("saveList")
                }
            }
            .onAppear { nameFocused = isNew }
        }
        .presentationDetents([.medium])
    }

    private var isNew: Bool {
        if case .new = target { true } else { false }
    }

    private func iconButton(_ choice: String?) -> some View {
        let isSelected = icon == choice
        return Button { icon = choice } label: {
            Group {
                if let choice {
                    Text(choice).font(.title2)
                } else {
                    Image(systemName: "list.bullet").font(.title3)
                }
            }
            .frame(width: 44, height: 44)
            .background(
                Circle().fill(isSelected ? Color.accentColor.opacity(0.2) : Color(.secondarySystemBackground))
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(choice ?? "默认图标")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Reorder and delete user lists.
struct ManageListsSheet: View {
    @Environment(\.dismiss) private var dismiss
    let lists: [TaskList]

    var body: some View {
        NavigationStack {
            List {
                ForEach(lists) { list in
                    Label {
                        Text(list.name)
                    } icon: {
                        if let icon = list.icon { Text(icon) } else { Image(systemName: "list.bullet") }
                    }
                }
                .onMove { TaskStore.moveUserLists(lists, from: $0, to: $1) }
                .onDelete { offsets in
                    for index in offsets { TaskStore.deleteList(lists[index]) }
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("管理清单")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}
