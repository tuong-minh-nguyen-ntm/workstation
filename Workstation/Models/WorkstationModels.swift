import Foundation
import SwiftData

// MARK: - Enums
enum WSThemeMode: String, CaseIterable, Identifiable {
    case light = "light"
    case dark = "dark"
    var id: String { rawValue }
    var label: String { self == .light ? "Sáng" : "Tối" }
    var icon: String { self == .light ? "sun.max.fill" : "moon.fill" }
}

enum WorkstationTab: Int, CaseIterable, Identifiable {
    case overview = 0
    case myTasks = 1
    case reminders = 2
    case projects = 3
    case reports = 4

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .overview: return "Tổng quan"
        case .myTasks: return "Việc của tôi"
        case .reminders: return "Nhắc hẹn"
        case .projects: return "Dự án"
        case .reports: return "Báo cáo"
        }
    }

    var icon: String {
        switch self {
        case .overview: return "square.grid.2x2"
        case .myTasks: return "checkmark.circle"
        case .reminders: return "bell"
        case .projects: return "folder"
        case .reports: return "chart.bar"
        }
    }

    var activeIcon: String {
        switch self {
        case .overview: return "square.grid.2x2.fill"
        case .myTasks: return "checkmark.circle.fill"
        case .reminders: return "bell.fill"
        case .projects: return "folder.fill"
        case .reports: return "chart.bar.fill"
        }
    }
}

enum TaskViewMode: String, CaseIterable, Identifiable {
    case list = "Danh sách"
    case kanban = "Kanban"
    case calendar = "Lịch"
    case gantt = "Gantt"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .list: return "list.bullet"
        case .kanban: return "rectangle.split.3x1"
        case .calendar: return "calendar"
        case .gantt: return "chart.bar.xaxis"
        }
    }
}

enum WSTaskStatus: String, CaseIterable, Identifiable, Codable {
    case todo = "Mới"
    case inProgress = "Đang làm"
    case review = "Chờ duyệt"
    case done = "Hoàn thành"
    case paused = "Tạm dừng"
    case cancelled = "Huỷ"

    var id: String { rawValue }

    static var kanbanColumns: [WSTaskStatus] {
        [.todo, .inProgress, .review, .done]
    }
}

enum WSTaskPriority: String, CaseIterable, Identifiable, Codable {
    case urgent = "Khẩn"
    case high = "Cao"
    case medium = "Trung bình"
    case low = "Thấp"

    var id: String { rawValue }

    var sortOrder: Int {
        switch self {
        case .urgent: return 0
        case .high: return 1
        case .medium: return 2
        case .low: return 3
        }
    }
}

enum ReminderOffsetOption: TimeInterval, CaseIterable, Identifiable {
    case none = 1
    case onTime = 0
    case fiveMin = -300
    case fifteenMin = -900
    case thirtyMin = -1800
    case oneHour = -3600

    var id: TimeInterval { rawValue }

    var label: String {
        switch self {
        case .none: return "Không nhắc"
        case .onTime: return "Đúng giờ"
        case .fiveMin: return "Trước 5 phút"
        case .fifteenMin: return "Trước 15 phút"
        case .thirtyMin: return "Trước 30 phút"
        case .oneHour: return "Trước 1 giờ"
        }
    }

    static func label(for offset: TimeInterval) -> String {
        ReminderOffsetOption(rawValue: offset)?.label ?? "Trước \(Int(abs(offset) / 60)) phút"
    }
}

struct WSSubtask: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var assignee: String
    var isCompleted: Bool
}

// MARK: - SwiftData Models
@Model
final class WSProject {
    @Attribute(.unique) var id: UUID
    var name: String
    var managerName: String
    var department: String
    var dueDate: Date
    var colorHex: String
    var isActive: Bool

    init(
        id: UUID = UUID(),
        name: String,
        managerName: String = "Minh Nguyễn",
        department: String = "Sản phẩm",
        dueDate: Date,
        colorHex: String = "2563EB",
        isActive: Bool = true
    ) {
        self.id = id
        self.name = name
        self.managerName = managerName
        self.department = department
        self.dueDate = dueDate
        self.colorHex = colorHex
        self.isActive = isActive
    }
}

@Model
final class WSTask {
    @Attribute(.unique) var id: UUID
    var title: String
    var notes: String
    var projectID: UUID?
    var phaseName: String
    var tag: String
    var assigneeName: String
    var assignerName: String
    var statusRaw: String
    var priorityRaw: String
    var startDate: Date
    var dueDate: Date
    var progress: Int
    var loggedHours: Int
    var estimatedHours: Int
    var hasReminder: Bool
    var reminderOffset: TimeInterval
    var subtasksData: Data
    var createdAt: Date
    var completedAt: Date?

    init(
        id: UUID = UUID(),
        title: String,
        notes: String = "",
        projectID: UUID? = nil,
        phaseName: String = "Việc lẻ",
        tag: String = "",
        assigneeName: String = "Minh Nguyễn",
        assignerName: String = "Quản trị viên",
        status: WSTaskStatus = .todo,
        priority: WSTaskPriority = .medium,
        startDate: Date = Date(),
        dueDate: Date = Date().addingTimeInterval(86400),
        progress: Int = 0,
        loggedHours: Int = 0,
        estimatedHours: Int = 8,
        hasReminder: Bool = true,
        reminderOffset: TimeInterval = -900,
        subtasks: [WSSubtask] = [],
        createdAt: Date = Date(),
        completedAt: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.projectID = projectID
        self.phaseName = phaseName
        self.tag = tag
        self.assigneeName = assigneeName
        self.assignerName = assignerName
        self.statusRaw = status.rawValue
        self.priorityRaw = priority.rawValue
        self.startDate = startDate
        self.dueDate = dueDate
        self.progress = status == .done ? 100 : progress
        self.loggedHours = loggedHours
        self.estimatedHours = estimatedHours
        self.hasReminder = hasReminder
        self.reminderOffset = reminderOffset
        self.subtasksData = (try? JSONEncoder().encode(subtasks)) ?? Data()
        self.createdAt = createdAt
        self.completedAt = status == .done ? (completedAt ?? Date()) : completedAt
    }

    var status: WSTaskStatus {
        get { WSTaskStatus(rawValue: statusRaw) ?? .todo }
        set {
            statusRaw = newValue.rawValue
            if newValue == .done {
                progress = 100
                completedAt = Date()
            } else if newValue == .todo {
                completedAt = nil
            }
        }
    }

    var priority: WSTaskPriority {
        get { WSTaskPriority(rawValue: priorityRaw) ?? .medium }
        set { priorityRaw = newValue.rawValue }
    }

    var subtasks: [WSSubtask] {
        get {
            (try? JSONDecoder().decode([WSSubtask].self, from: subtasksData)) ?? []
        }
        set {
            subtasksData = (try? JSONEncoder().encode(newValue)) ?? Data()
        }
    }

    var isCompleted: Bool {
        status == .done
    }

    var isOverdue: Bool {
        guard status != .done, status != .cancelled else { return false }
        let startOfToday = Calendar.current.startOfDay(for: Date())
        return dueDate < startOfToday
    }

    var overdueDays: Int {
        guard isOverdue else { return 0 }
        let cal = Calendar.current
        let d1 = cal.startOfDay(for: dueDate)
        let d2 = cal.startOfDay(for: Date())
        return max(1, cal.dateComponents([.day], from: d1, to: d2).day ?? 1)
    }

    var isDueToday: Bool {
        Calendar.current.isDateInToday(dueDate)
    }

    var triggerDate: Date {
        dueDate.addingTimeInterval(reminderOffset)
    }
}

@Model
final class WSActivity {
    @Attribute(.unique) var id: UUID
    var actorName: String
    var actionText: String
    var targetTitle: String
    var message: String
    var taskID: UUID?
    var timestamp: Date

    init(
        id: UUID = UUID(),
        actorName: String,
        actionText: String,
        targetTitle: String,
        message: String,
        taskID: UUID? = nil,
        timestamp: Date = Date()
    ) {
        self.id = id
        self.actorName = actorName
        self.actionText = actionText
        self.targetTitle = targetTitle
        self.message = message
        self.taskID = taskID
        self.timestamp = timestamp
    }
}
