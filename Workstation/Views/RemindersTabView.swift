import SwiftUI
import SwiftData

struct RemindersTabView: View {
    @EnvironmentObject private var store: WorkstationStore
    @Environment(\.modelContext) private var modelContext
    @ObservedObject private var notifManager = NotificationManager.shared
    @ObservedObject private var syncService = WorkstationSyncService.shared

    let palette: WSPalette
    let projects: [WSProject]
    let tasks: [WSTask]

    @State private var quickTitle: String = ""
    @State private var quickDueDate: Date = Date().addingTimeInterval(3600)
    @State private var quickOffset: ReminderOffsetOption = .fifteenMin
    @State private var selectedProjectID: UUID? = nil

    private var activeReminders: [WSTask] {
        tasks
            .filter { $0.hasReminder && !$0.isCompleted && $0.status != .cancelled }
            .sorted { $0.dueDate < $1.dueDate }
    }

    private var completedReminders: [WSTask] {
        tasks
            .filter { $0.hasReminder && $0.isCompleted }
            .sorted { ($0.completedAt ?? $0.dueDate) > ($1.completedAt ?? $1.dueDate) }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                notificationStatusCard
                quickAddReminderCard
                activeRemindersCard
                if !completedReminders.isEmpty {
                    completedRemindersCard
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 84)
        }
        .onAppear {
            notifManager.refreshAuthorizationStatus()
            notifManager.updatePendingList()
        }
    }

    // MARK: - Notification Status Bar
    private var notificationStatusCard: some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(notifManager.isAuthorized ? palette.successSoft : palette.warningSoft)
                .frame(width: 36, height: 36)
                .overlay(
                    Image(systemName: notifManager.isAuthorized ? "bell.badge.fill" : "bell.slash.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(notifManager.isAuthorized ? palette.success : palette.warning)
                )

            VStack(alignment: .leading, spacing: 2) {
                Text(notifManager.authorizationStatusText)
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
                Text("Hàng đợi: \(notifManager.scheduledCount)/\(NotificationManager.maxPendingNotifications) thông báo • \(notifManager.currentPlatformLabel)")
                    .font(.system(size: 11.5))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            if !notifManager.isAuthorized {
                Button("Bật") {
                    notifManager.requestAuthorization { granted in
                        store.showToast(granted ? "Đã bật thông báo" : "Vui lòng bật trong Cài đặt")
                    }
                }
                .font(.system(size: 12, weight: .bold))
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7).fill(palette.primary))
                .buttonStyle(.plain)
            } else {
                Button("Thử (2s)") {
                    notifManager.sendTestNotification { ok in
                        store.showToast(ok ? "Thông báo thử sẽ hiện sau 2 giây" : "Không thể gửi thông báo")
                    }
                }
                .font(.system(size: 12, weight: .semibold))
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .foregroundStyle(palette.primary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7).fill(palette.primarySoft))
                .buttonStyle(.plain)
            }
        }
        .wsCard(palette: palette, cornerRadius: 14, padding: 12)
    }

    // MARK: - Quick Add Reminder (Clean multi-row layout so no text ever wraps vertically)
    private var quickAddReminderCard: some View {
        VStack(alignment: .leading, spacing: 11) {
            Text("Đặt nhắc hẹn nhanh")
                .font(.system(size: 14.5, weight: .bold))
                .foregroundStyle(palette.textPrimary)

            TextField("Nội dung cần nhắc hẹn...", text: $quickTitle)
                .font(.system(size: 14))
                .foregroundStyle(palette.textPrimary)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(palette.bgSubtle))
                .submitLabel(.done)
                .onSubmit { saveReminder() }

            HStack {
                Text("Thời gian")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                Spacer()
                DatePicker("", selection: $quickDueDate, displayedComponents: [.date, .hourAndMinute])
                    .labelsHidden()
                    .tint(palette.primary)
            }

            HStack(spacing: 8) {
                Menu {
                    ForEach(ReminderOffsetOption.allCases.filter { $0 != .none }) { opt in
                        Button(opt.label) { quickOffset = opt }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "bell")
                            .font(.system(size: 11.5))
                        Text(quickOffset.label)
                            .font(.system(size: 12.5, weight: .medium))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9.5, weight: .semibold))
                    }
                    .foregroundStyle(palette.textPrimary)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(palette.bgSubtle))
                }

                if !projects.isEmpty {
                    Menu {
                        Button("Việc lẻ") { selectedProjectID = nil }
                        ForEach(projects) { p in
                            Button(p.name) { selectedProjectID = p.id }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(selectedProjectID == nil ? "Việc lẻ" : store.projectName(for: selectedProjectID, projects: projects))
                                .font(.system(size: 12.5, weight: .medium))
                                .lineLimit(1)
                            Image(systemName: "chevron.down")
                                .font(.system(size: 9.5, weight: .semibold))
                        }
                        .foregroundStyle(palette.textSecondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(palette.bgSubtle))
                    }
                }

                Spacer(minLength: 4)

                Button {
                    saveReminder()
                } label: {
                    Text("Lưu nhắc")
                        .font(.system(size: 13, weight: .bold))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(palette.primary))
                }
                .buttonStyle(.plain)
            }
        }
        .wsCard(palette: palette, cornerRadius: 14, padding: 14)
    }

    private func saveReminder() {
        let trimmed = quickTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let task = WSTask(
            title: trimmed,
            projectID: selectedProjectID,
            phaseName: selectedProjectID == nil ? "Nhắc hẹn" : "Lịch hẹn",
            assigneeName: "Minh Nguyễn",
            status: .todo,
            priority: .medium,
            startDate: Date(),
            dueDate: quickDueDate,
            progress: 0,
            hasReminder: true,
            reminderOffset: quickOffset.rawValue
        )
        modelContext.insert(task)
        store.logActivity(
            actor: "Minh Nguyễn",
            action: "đặt nhắc hẹn",
            target: task.title,
            message: "Hẹn lúc \(WSDateFmt.timeAndDate(task.dueDate)) (\(quickOffset.label))",
            taskID: task.id,
            context: modelContext
        )
        try? modelContext.save()
        NotificationManager.shared.refreshNotificationQueue(with: tasks + [task])
        quickTitle = ""
        store.showToast("Đã lưu nhắc hẹn mới")
    }

    // MARK: - Active Reminders List
    private var activeRemindersCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Circle().fill(palette.primary).frame(width: 8, height: 8)
                Text("Đang hẹn nhắc")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
                Text("\(activeReminders.count)")
                    .font(.system(size: 11.5, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(palette.primary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(palette.primarySoft))
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)

            Divider().overlay(palette.borderSubtle)

            if activeReminders.isEmpty {
                Text("Chưa có nhắc hẹn nào đang chờ.")
                    .font(.system(size: 13))
                    .foregroundStyle(palette.textMuted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 22)
            } else {
                ForEach(Array(activeReminders.enumerated()), id: \.element.id) { idx, item in
                    reminderRow(item)
                    if idx < activeReminders.count - 1 {
                        Divider().overlay(palette.borderSubtle)
                    }
                }
            }
        }
        .wsCard(palette: palette, cornerRadius: 14, padding: 0)
    }

    // MARK: - Completed Reminders List
    private var completedRemindersCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Circle().fill(palette.success).frame(width: 8, height: 8)
                Text("Đã hoàn tất")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
                Text("\(completedReminders.count)")
                    .font(.system(size: 11.5, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(palette.success)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(palette.successSoft))
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)

            Divider().overlay(palette.borderSubtle)

            ForEach(Array(completedReminders.enumerated()), id: \.element.id) { idx, item in
                reminderRow(item)
                if idx < completedReminders.count - 1 {
                    Divider().overlay(palette.borderSubtle)
                }
            }
        }
        .wsCard(palette: palette, cornerRadius: 14, padding: 0)
    }

    private func reminderRow(_ task: WSTask) -> some View {
        SwipeToDeleteRow(palette: palette) {
            store.deleteTask(task, context: modelContext, allTasks: tasks)
        } content: {
            HStack(alignment: .top, spacing: 11) {
                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        store.toggleComplete(task, context: modelContext, allTasks: tasks)
                    }
                } label: {
                    Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 21))
                        .foregroundStyle(task.isCompleted ? palette.success : palette.borderStrong)
                }
                .buttonStyle(.plain)
                .padding(.top, 1)

                Button {
                    store.selectedTaskForDetail = task
                } label: {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(task.title)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(task.isCompleted ? palette.textMuted : palette.textPrimary)
                            .strikethrough(task.isCompleted)
                            .multilineTextAlignment(.leading)

                        HStack(spacing: 6) {
                            HStack(spacing: 4) {
                                Image(systemName: "clock")
                                    .font(.system(size: 10.5))
                                Text(WSDateFmt.timeAndDate(task.dueDate))
                                    .font(.system(size: 11, weight: .semibold))
                                    .monospacedDigit()
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                            }
                            .foregroundStyle(task.isOverdue ? palette.danger : palette.primary)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(RoundedRectangle(cornerRadius: 5).fill(task.isOverdue ? palette.dangerSoft : palette.primarySoft))

                            Text(ReminderOffsetOption.label(for: task.reminderOffset))
                                .font(.system(size: 11, weight: .medium))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                                .foregroundStyle(palette.textSecondary)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(RoundedRectangle(cornerRadius: 5).fill(palette.bgSubtle))
                        }

                        if task.tag == "iOS-Cert" && !task.isCompleted {
                            Button {
                                Task {
                                    await syncService.triggerRemoteIOSRenewal(task: task, context: modelContext, store: store)
                                }
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: syncService.isRenewingIOS ? "arrow.triangle.2.circlepath" : "bolt.shield.fill")
                                        .font(.system(size: 11, weight: .bold))
                                    Text(syncService.isRenewingIOS ? "Local Agent đang ký lại chứng chỉ..." : "Cho Local Agent gia hạn ngay (+7 ngày)")
                                        .font(.system(size: 11.5, weight: .bold))
                                        .lineLimit(1)
                                }
                                .foregroundStyle(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(RoundedRectangle(cornerRadius: 7).fill(palette.primary))
                            }
                            .buttonStyle(.plain)
                            .disabled(syncService.isRenewingIOS)
                            .padding(.top, 3)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
        }
    }
}
