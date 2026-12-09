import SwiftUI
import SwiftData

struct TaskDetailSheet: View {
    @EnvironmentObject private var store: WorkstationStore
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    let palette: WSPalette
    @Bindable var task: WSTask
    let projects: [WSProject]
    let allTasks: [WSTask]
    let activities: [WSActivity]

    @State private var newSubtaskTitle: String = ""
    @State private var newCommentText: String = ""
    @State private var progressDraft: Double = 0

    private var taskActivities: [WSActivity] {
        activities.filter { $0.taskID == task.id || $0.targetTitle == task.title }
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    // Breadcrumb + Title
                    VStack(alignment: .leading, spacing: 4) {
                        Text(store.breadcrumb(for: task, projects: projects))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(palette.textMuted)

                        TextField("Tên công việc", text: $task.title)
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(palette.textPrimary)
                    }

                    // Quick Status Action Bar (matching frame_06)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            quickStatusButton(title: "Về \"Mới\"", status: .todo, fill: palette.bgSubtle, fg: palette.textPrimary)
                            quickStatusButton(title: "Đang làm", status: .inProgress, fill: palette.primarySoft, fg: palette.primary)
                            quickStatusButton(title: "Chờ duyệt", status: .review, fill: palette.purpleSoft, fg: palette.purple)
                            quickStatusButton(title: "Hoàn thành", status: .done, fill: palette.success, fg: .white)
                            quickStatusButton(title: "Tạm dừng", status: .paused, fill: palette.warningSoft, fg: palette.warning)
                            quickStatusButton(title: "Huỷ việc", status: .cancelled, fill: palette.dangerSoft, fg: palette.danger)
                        }
                    }

                    // Metadata Card (matching frame_06 properties table)
                    VStack(spacing: 12) {
                        metaRow(label: "Trạng thái") {
                            StatusPillView(palette: palette, status: task.status)
                        }

                        metaRow(label: "Ưu tiên") {
                            Menu {
                                ForEach(WSTaskPriority.allCases) { pr in
                                    Button(pr.rawValue) {
                                        task.priority = pr
                                        try? modelContext.save()
                                    }
                                }
                            } label: {
                                HStack(spacing: 5) {
                                    Circle().fill(palette.priorityColor(task.priority)).frame(width: 7, height: 7)
                                    Text(task.priority.rawValue)
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(palette.textPrimary)
                                }
                            }
                        }

                        metaRow(label: "Người thực hiện") {
                            TextField("Tên", text: $task.assigneeName)
                                .font(.system(size: 13.5, weight: .medium))
                                .multilineTextAlignment(.trailing)
                                .foregroundStyle(palette.textPrimary)
                        }

                        metaRow(label: "Thời hạn") {
                            DatePicker("", selection: $task.dueDate, displayedComponents: [.date, .hourAndMinute])
                                .labelsHidden()
                                .tint(palette.primary)
                                .onChange(of: task.dueDate) { _, _ in
                                    try? modelContext.save()
                                    NotificationManager.shared.refreshNotificationQueue(with: allTasks)
                                }
                        }

                        metaRow(label: "Nhắc việc iOS") {
                            Menu {
                                ForEach(ReminderOffsetOption.allCases) { opt in
                                    Button(opt.label) {
                                        task.hasReminder = (opt != .none)
                                        task.reminderOffset = opt.rawValue
                                        try? modelContext.save()
                                        NotificationManager.shared.refreshNotificationQueue(with: allTasks)
                                    }
                                }
                            } label: {
                                Text(task.hasReminder ? ReminderOffsetOption.label(for: task.reminderOffset) : "Không nhắc")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(palette.primary)
                            }
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("Tiến độ")
                                    .font(.system(size: 13))
                                    .foregroundStyle(palette.textSecondary)
                                Spacer()
                                Text("\(Int(progressDraft))%")
                                    .font(.system(size: 13, weight: .bold))
                                    .monospacedDigit()
                                    .foregroundStyle(palette.primary)
                            }
                            Slider(value: $progressDraft, in: 0...100, step: 5) { editing in
                                if !editing {
                                    task.progress = Int(progressDraft)
                                    if task.progress == 100 { task.status = .done }
                                    try? modelContext.save()
                                }
                            }
                            .tint(palette.primary)
                        }

                        metaRow(label: "Giờ làm") {
                            Text("\(task.loggedHours) / \(task.estimatedHours) giờ")
                                .font(.system(size: 13, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(palette.textPrimary)
                        }
                    }
                    .wsCard(palette: palette, cornerRadius: 14, padding: 14)

                    // Notes Box
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Ghi chú")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundStyle(palette.textPrimary)
                        TextField("Thêm mô tả hoặc ghi chú công việc...", text: $task.notes, axis: .vertical)
                            .font(.system(size: 13.5))
                            .foregroundStyle(palette.textPrimary)
                            .lineLimit(2...5)
                    }
                    .wsCard(palette: palette, cornerRadius: 14, padding: 14)

                    // Subtasks Checklist (matching frame_06 "Việc con")
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Việc con")
                                .font(.system(size: 14.5, weight: .bold))
                                .foregroundStyle(palette.textPrimary)
                            if !task.subtasks.isEmpty {
                                let done = task.subtasks.filter(\.isCompleted).count
                                Text("\(done)/\(task.subtasks.count)")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(palette.primary)
                            }
                            Spacer()
                        }

                        ForEach(task.subtasks) { sub in
                            Button {
                                store.toggleSubtask(sub.id, on: task, context: modelContext)
                                progressDraft = Double(task.progress)
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: sub.isCompleted ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 18))
                                        .foregroundStyle(sub.isCompleted ? palette.success : palette.borderStrong)
                                    Text(sub.title)
                                        .font(.system(size: 13.5, weight: .medium))
                                        .strikethrough(sub.isCompleted)
                                        .foregroundStyle(sub.isCompleted ? palette.textMuted : palette.textPrimary)
                                    Spacer()
                                }
                                .padding(.vertical, 3)
                            }
                            .buttonStyle(.plain)
                        }

                        HStack(spacing: 8) {
                            TextField("Thêm việc con...", text: $newSubtaskTitle)
                                .font(.system(size: 13.5))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .background(RoundedRectangle(cornerRadius: 8).fill(palette.bgSubtle))
                                .submitLabel(.done)
                                .onSubmit { addSubtask() }

                            Button("Thêm") {
                                addSubtask()
                            }
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(RoundedRectangle(cornerRadius: 8).fill(palette.primary))
                            .buttonStyle(.plain)
                        }
                    }
                    .wsCard(palette: palette, cornerRadius: 14, padding: 14)

                    // Activity & Discussion
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Thảo luận & Cập nhật tiến độ")
                            .font(.system(size: 14.5, weight: .bold))
                            .foregroundStyle(palette.textPrimary)

                        HStack(spacing: 8) {
                            TextField("Viết cập nhật tiến độ...", text: $newCommentText)
                                .font(.system(size: 13.5))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .background(RoundedRectangle(cornerRadius: 8).fill(palette.bgSubtle))
                            Button("Gửi") {
                                store.addComment(message: newCommentText, on: task, context: modelContext)
                                newCommentText = ""
                            }
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(RoundedRectangle(cornerRadius: 8).fill(palette.primary))
                            .buttonStyle(.plain)
                        }

                        ForEach(taskActivities.prefix(4)) { act in
                            VStack(alignment: .leading, spacing: 2) {
                                HStack {
                                    Text(act.actorName)
                                        .font(.system(size: 12.5, weight: .bold))
                                        .foregroundStyle(palette.textPrimary)
                                    Spacer()
                                    Text(WSDateFmt.timeAndDate(act.timestamp))
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(palette.textMuted)
                                }
                                Text(act.message)
                                    .font(.system(size: 12.5))
                                    .foregroundStyle(palette.textSecondary)
                            }
                            .padding(9)
                            .background(RoundedRectangle(cornerRadius: 8).fill(palette.bgSubtle))
                        }
                    }
                    .wsCard(palette: palette, cornerRadius: 14, padding: 14)

                    // Delete Task
                    Button(role: .destructive) {
                        store.deleteTask(task, context: modelContext, allTasks: allTasks)
                        dismiss()
                    } label: {
                        Text("Xoá công việc này")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(palette.danger)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(RoundedRectangle(cornerRadius: 10).fill(palette.dangerSoft))
                    }
                    .buttonStyle(.plain)
                }
                .padding(16)
            }
            .background(palette.bgCanvas.ignoresSafeArea())
            .navigationTitle("Chi tiết công việc")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Xong") {
                        try? modelContext.save()
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
            .onAppear {
                progressDraft = Double(task.progress)
            }
        }
    }

    private func addSubtask() {
        store.addSubtask(title: newSubtaskTitle, to: task, context: modelContext)
        progressDraft = Double(task.progress)
        newSubtaskTitle = ""
    }

    private func quickStatusButton(title: String, status: WSTaskStatus, fill: Color, fg: Color) -> some View {
        Button {
            store.updateStatus(task, to: status, context: modelContext, allTasks: allTasks)
            progressDraft = Double(task.progress)
        } label: {
            Text(title)
                .font(.system(size: 12.5, weight: .semibold))
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .foregroundStyle(fg)
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(fill))
        }
        .buttonStyle(.plain)
    }

    private func metaRow<V: View>(label: String, @ViewBuilder value: () -> V) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 13))
                .foregroundStyle(palette.textSecondary)
            Spacer()
            value()
        }
    }
}
