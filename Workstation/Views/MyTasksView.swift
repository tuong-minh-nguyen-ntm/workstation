import SwiftUI
import SwiftData

struct MyTasksView: View {
    @EnvironmentObject private var store: WorkstationStore
    @Environment(\.modelContext) private var modelContext

    let palette: WSPalette
    let projects: [WSProject]
    let tasks: [WSTask]

    @State private var quickTitle: String = ""

    private var baseTasks: [WSTask] {
        guard let pid = store.selectedProjectFilter else { return tasks }
        return tasks.filter { $0.projectID == pid }
    }

    private var overdueTasks: [WSTask] {
        baseTasks.filter(\.isOverdue).sorted { $0.dueDate < $1.dueDate }
    }

    private var todayTasks: [WSTask] {
        baseTasks.filter { $0.isDueToday && $0.status != .cancelled }
            .sorted { !$0.isCompleted && $1.isCompleted }
    }

    private var upcomingTasks: [WSTask] {
        let cal = Calendar.current
        let tomorrow = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: Date())) ?? Date()
        return baseTasks.filter { !$0.isCompleted && $0.status != .cancelled && $0.dueDate >= tomorrow }
            .sorted { $0.dueDate < $1.dueDate }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                if let pid = store.selectedProjectFilter {
                    HStack {
                        Text("Dự án: \(store.projectName(for: pid, projects: projects))")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(palette.primary)
                        Spacer()
                        Button("Bỏ lọc") {
                            store.selectedProjectFilter = nil
                        }
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(palette.primary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(RoundedRectangle(cornerRadius: 10).fill(palette.primarySoft))
                }

                quickAddBox

                if !overdueTasks.isEmpty {
                    sectionCard(title: "Việc quá hạn", count: overdueTasks.count, accent: palette.danger, list: overdueTasks, showReschedule: true)
                }

                sectionCard(title: "Cần làm hôm nay", count: todayTasks.filter { !$0.isCompleted }.count, accent: palette.primary, list: todayTasks, showReschedule: false)

                sectionCard(title: "Sắp đến hạn", count: upcomingTasks.count, accent: palette.purple, list: upcomingTasks, showReschedule: false)
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 84)
        }
    }

    private var quickAddBox: some View {
        HStack(spacing: 8) {
            Image(systemName: "plus.circle.fill")
                .font(.system(size: 18))
                .foregroundStyle(palette.primary)

            TextField("Thêm nhanh việc cần làm hôm nay...", text: $quickTitle)
                .font(.system(size: 14))
                .foregroundStyle(palette.textPrimary)
                .submitLabel(.done)
                .onSubmit { addQuick() }

            Button {
                addQuick()
            } label: {
                Text("Thêm")
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(palette.primary))
            }
            .buttonStyle(.plain)
        }
        .wsCard(palette: palette, cornerRadius: 12, padding: 10)
    }

    private func addQuick() {
        let trimmed = quickTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let due = Calendar.current.date(bySettingHour: 17, minute: 0, second: 0, of: Date()) ?? Date()
        let task = WSTask(
            title: trimmed,
            phaseName: "Việc lẻ",
            assigneeName: "Minh Nguyễn",
            status: .todo,
            priority: .medium,
            startDate: Date(),
            dueDate: due,
            progress: 0
        )
        modelContext.insert(task)
        try? modelContext.save()
        NotificationManager.shared.refreshNotificationQueue(with: tasks + [task])
        quickTitle = ""
        store.showToast("Đã thêm việc hôm nay")
    }

    private func sectionCard(title: String, count: Int, accent: Color, list: [WSTask], showReschedule: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Circle().fill(accent).frame(width: 8, height: 8)
                Text(title)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
                Text("\(count)")
                    .font(.system(size: 11.5, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(accent)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(accent.opacity(0.12)))
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)

            Divider().overlay(palette.borderSubtle)

            if list.isEmpty {
                Text("Không có công việc trong mục này.")
                    .font(.system(size: 13))
                    .foregroundStyle(palette.textMuted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
            } else {
                ForEach(Array(list.enumerated()), id: \.element.id) { idx, task in
                    WSTaskRowItem(
                        palette: palette,
                        task: task,
                        projects: projects,
                        allTasks: tasks,
                        showReschedule: showReschedule
                    )
                    if idx < list.count - 1 {
                        Divider().overlay(palette.borderSubtle)
                    }
                }
            }
        }
        .wsCard(palette: palette, cornerRadius: 14, padding: 0)
    }
}

// MARK: - Reusable Task Row (with Swipe-Left-To-Delete, Progress Bar, Subtask Count, Status Pill)
struct WSTaskRowItem: View {
    @EnvironmentObject private var store: WorkstationStore
    @Environment(\.modelContext) private var modelContext

    let palette: WSPalette
    let task: WSTask
    let projects: [WSProject]
    let allTasks: [WSTask]
    var showReschedule: Bool = false

    var body: some View {
        SwipeToDeleteRow(palette: palette) {
            store.deleteTask(task, context: modelContext, allTasks: allTasks)
        } content: {
            HStack(alignment: .top, spacing: 11) {
                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        store.toggleComplete(task, context: modelContext, allTasks: allTasks)
                    }
                } label: {
                    Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 21, weight: .regular))
                        .foregroundStyle(task.isCompleted ? palette.success : palette.borderStrong)
                }
                .buttonStyle(.plain)
                .padding(.top, 1)

                Button {
                    store.selectedTaskForDetail = task
                } label: {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(task.title)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(task.isCompleted ? palette.textMuted : palette.textPrimary)
                                .strikethrough(task.isCompleted)
                                .multilineTextAlignment(.leading)

                            if !task.subtasks.isEmpty {
                                let done = task.subtasks.filter(\.isCompleted).count
                                Text("\(done)/\(task.subtasks.count)")
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(palette.textMuted)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1.5)
                                    .background(RoundedRectangle(cornerRadius: 4).fill(palette.bgSubtle))
                            }
                        }

                        Text(store.breadcrumb(for: task, projects: projects))
                            .font(.system(size: 11.5))
                            .foregroundStyle(palette.textMuted)
                            .lineLimit(1)

                        HStack(spacing: 6) {
                            StatusPillView(palette: palette, status: task.status)

                            HStack(spacing: 3) {
                                Circle()
                                    .fill(palette.priorityColor(task.priority))
                                    .frame(width: 6, height: 6)
                                Text(task.priority.rawValue)
                                    .font(.system(size: 11, weight: .medium))
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                                    .foregroundStyle(palette.textSecondary)
                            }

                            Spacer(minLength: 4)

                            Text(WSDateFmt.dueBadgeText(for: task))
                                .font(.system(size: 11, weight: .semibold))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                                .foregroundStyle(task.isOverdue ? palette.danger : (task.isDueToday ? palette.warning : palette.textMuted))
                        }

                        // Compact Progress Bar
                        HStack(spacing: 8) {
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(palette.bgSubtle)
                                    Capsule()
                                        .fill(task.isCompleted ? palette.success : palette.primary)
                                        .frame(width: max(4, geo.size.width * CGFloat(task.progress) / 100))
                                }
                            }
                            .frame(height: 5)

                            Text("\(task.progress)%")
                                .font(.system(size: 10.5, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(palette.textMuted)
                                .frame(width: 30, alignment: .trailing)
                        }
                    }
                }
                .buttonStyle(.plain)

                if showReschedule && task.isOverdue {
                    Button("Hôm nay") {
                        store.rescheduleToToday(task, context: modelContext, allTasks: allTasks)
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .foregroundStyle(palette.primary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 6).fill(palette.primarySoft))
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
        }
    }
}
