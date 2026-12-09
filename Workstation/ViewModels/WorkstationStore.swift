import Foundation
import SwiftUI
import SwiftData

@MainActor
final class WorkstationStore: ObservableObject {
    @Published var selectedTab: WorkstationTab = .overview
    @Published var taskViewMode: TaskViewMode = .list
    @Published var searchText: String = ""
    @Published var isSearchActive: Bool = false

    @Published var selectedProjectFilter: UUID? = nil
    @Published var selectedStatusFilter: WSTaskStatus? = nil
    @Published var selectedPriorityFilter: WSTaskPriority? = nil

    @Published var selectedTaskForDetail: WSTask? = nil
    @Published var isShowingNewTaskSheet: Bool = false
    @Published var isShowingNewProjectSheet: Bool = false
    @Published var defaultNewTaskStatus: WSTaskStatus = .todo
    @Published var defaultNewTaskProjectID: UUID? = nil

    @Published var toastMessage: String? = nil

    private let cleanResetKey = "ws_clean_reset_v1"

    func seedIfNeeded(context: ModelContext, projects: [WSProject], tasks: [WSTask]) {
        // One-time wipe of all previous sample/old records so the user starts with a clean workspace
        if !UserDefaults.standard.bool(forKey: cleanResetKey) {
            do {
                try context.delete(model: WSTask.self)
                try context.delete(model: WSProject.self)
                try context.delete(model: WSActivity.self)
                try context.save()
            } catch {
                for t in tasks { context.delete(t) }
                for p in projects { context.delete(p) }
                try? context.save()
            }
            NotificationManager.shared.refreshNotificationQueue(with: [])
            UserDefaults.standard.set(true, forKey: cleanResetKey)
            return
        }

        NotificationManager.shared.refreshNotificationQueue(with: tasks)
    }

    // MARK: - Helpers
    func projectName(for projectID: UUID?, projects: [WSProject]) -> String {
        guard let pid = projectID, let p = projects.first(where: { $0.id == pid }) else {
            return "Việc lẻ"
        }
        return p.name
    }

    func breadcrumb(for task: WSTask, projects: [WSProject]) -> String {
        guard let pid = task.projectID, let p = projects.first(where: { $0.id == pid }) else {
            return task.phaseName.isEmpty ? "Việc lẻ" : task.phaseName
        }
        return task.phaseName.isEmpty ? p.name : "\(p.name) › \(task.phaseName)"
    }

    func projectProgress(_ project: WSProject, tasks: [WSTask]) -> Int {
        let pTasks = tasks.filter { $0.projectID == project.id && $0.status != .cancelled }
        guard !pTasks.isEmpty else { return 0 }
        let sum = pTasks.reduce(0) { $0 + $1.progress }
        return Int(round(Double(sum) / Double(pTasks.count)))
    }

    func onTimeRate(tasks: [WSTask]) -> Int {
        let completed = tasks.filter { $0.status == .done }
        guard !completed.isEmpty else { return 100 }
        let onTime = completed.filter { task in
            guard let comp = task.completedAt else { return true }
            return comp <= Calendar.current.date(bySettingHour: 23, minute: 59, second: 59, of: task.dueDate) ?? task.dueDate
        }.count
        return Int(round(Double(onTime) / Double(completed.count) * 100))
    }

    // MARK: - Mutations
    func updateStatus(_ task: WSTask, to newStatus: WSTaskStatus, context: ModelContext, allTasks: [WSTask]) {
        task.status = newStatus
        if newStatus == .done {
            task.progress = 100
        } else if newStatus == .todo && task.progress == 100 {
            task.progress = 0
        }
        logActivity(
            actor: "Minh Nguyễn",
            action: "chuyển trạng thái sang \(newStatus.rawValue) ở",
            target: task.title,
            message: "Tiến độ hiện tại: \(task.progress)%",
            taskID: task.id,
            context: context
        )
        try? context.save()
        WorkstationSyncService.shared.pushTaskUpdate(task: task)
        NotificationManager.shared.refreshNotificationQueue(with: allTasks)
        showToast("Đã chuyển sang \"\(newStatus.rawValue)\"")
    }

    func toggleComplete(_ task: WSTask, context: ModelContext, allTasks: [WSTask]) {
        let next: WSTaskStatus = task.isCompleted ? .inProgress : .done
        updateStatus(task, to: next, context: context, allTasks: allTasks)
    }

    func toggleSubtask(_ subtaskID: UUID, on task: WSTask, context: ModelContext) {
        var subs = task.subtasks
        guard let idx = subs.firstIndex(where: { $0.id == subtaskID }) else { return }
        subs[idx].isCompleted.toggle()
        task.subtasks = subs
        if !subs.isEmpty {
            let doneCount = subs.filter(\.isCompleted).count
            task.progress = Int(round(Double(doneCount) / Double(subs.count) * 100))
            if doneCount == subs.count {
                task.status = .done
            } else if task.status == .done {
                task.status = .inProgress
            }
        }
        try? context.save()
        WorkstationSyncService.shared.pushTaskUpdate(task: task)
    }

    func addSubtask(title: String, to task: WSTask, context: ModelContext) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var subs = task.subtasks
        subs.append(WSSubtask(title: trimmed, assignee: task.assigneeName, isCompleted: false))
        task.subtasks = subs
        let doneCount = subs.filter(\.isCompleted).count
        task.progress = Int(round(Double(doneCount) / Double(subs.count) * 100))
        try? context.save()
    }

    func addComment(message: String, on task: WSTask, context: ModelContext) {
        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        logActivity(
            actor: "Minh Nguyễn",
            action: "bình luận ở",
            target: task.title,
            message: trimmed,
            taskID: task.id,
            context: context
        )
        try? context.save()
        showToast("Đã thêm ghi chú tiến độ")
    }

    func rescheduleToToday(_ task: WSTask, context: ModelContext, allTasks: [WSTask]) {
        let cal = Calendar.current
        let todayEnd = cal.date(bySettingHour: 17, minute: 0, second: 0, of: Date()) ?? Date()
        task.dueDate = todayEnd
        try? context.save()
        NotificationManager.shared.refreshNotificationQueue(with: allTasks)
        showToast("Đã dời hạn sang hôm nay")
    }

    func deleteTask(_ task: WSTask, context: ModelContext, allTasks: [WSTask]) {
        let deletedID = task.id
        NotificationManager.shared.cancelNotification(for: deletedID)
        context.delete(task)
        try? context.save()
        let remaining = allTasks.filter { $0.id != deletedID }
        NotificationManager.shared.refreshNotificationQueue(with: remaining)
        showToast("Đã xoá công việc")
    }

    func logActivity(actor: String, action: String, target: String, message: String, taskID: UUID?, context: ModelContext) {
        let act = WSActivity(
            actorName: actor,
            actionText: action,
            targetTitle: target,
            message: message,
            taskID: taskID
        )
        context.insert(act)
    }

    func generateCSV(tasks: [WSTask], projects: [WSProject]) -> String {
        var rows = ["Công việc,Dự án,Giai đoạn,Người thực hiện,Ưu tiên,Trạng thái,Hạn,Tiến độ (%)"]
        for t in tasks {
            let pName = projectName(for: t.projectID, projects: projects)
            let cols = [
                t.title, pName, t.phaseName, t.assigneeName,
                t.priority.rawValue, t.status.rawValue,
                WSDateFmt.shortDate(t.dueDate), "\(t.progress)"
            ].map { "\"\($0.replacingOccurrences(of: "\"", with: "\"\""))\"" }
            rows.append(cols.joined(separator: ","))
        }
        return rows.joined(separator: "\n")
    }

    func showToast(_ message: String) {
        withAnimation(.easeOut(duration: 0.2)) {
            toastMessage = message
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.3) { [weak self] in
            withAnimation(.easeOut(duration: 0.2)) {
                if self?.toastMessage == message {
                    self?.toastMessage = nil
                }
            }
        }
    }
}
