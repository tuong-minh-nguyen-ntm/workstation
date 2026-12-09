import Foundation
import UserNotifications
#if canImport(UIKit)
import UIKit
#endif

struct PendingNotificationItem: Identifiable, Equatable {
    let id: String
    let title: String
    let body: String
    let triggerDate: Date?
}

final class NotificationManager: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationManager()
    static let maxPendingNotifications = 64

    static let categoryIdentifier = "WORKSTATION_TASK_REMINDER"
    static let actionCompleteID = "COMPLETE_TASK"
    static let actionSnooze15ID = "SNOOZE_15M"

    @Published private(set) var isAuthorized: Bool = false
    @Published private(set) var authorizationStatusText: String = "Đang kiểm tra..."
    @Published private(set) var scheduledCount: Int = 0
    @Published private(set) var pendingItems: [PendingNotificationItem] = []

    @Published var timeSensitiveEnabled: Bool {
        didSet {
            UserDefaults.standard.set(timeSensitiveEnabled, forKey: "ws_notif_time_sensitive")
        }
    }

    /// Callback invoked when user taps "Hoàn thành" directly on a notification banner
    var onCompleteTaskFromNotification: ((UUID) -> Void)?

    var currentPlatformLabel: String {
        #if targetEnvironment(macCatalyst)
        return "macOS (Mac Catalyst)"
        #elseif os(macOS)
        return "macOS"
        #elseif canImport(UIKit)
        switch UIDevice.current.userInterfaceIdiom {
        case .pad: return "iPadOS"
        case .phone: return "iOS (iPhone)"
        default: return "Apple Device"
        }
        #else
        return "Apple Device"
        #endif
    }

    private override init() {
        let saved = UserDefaults.standard.object(forKey: "ws_notif_time_sensitive") as? Bool
        self.timeSensitiveEnabled = saved ?? true
        super.init()
        UNUserNotificationCenter.current().delegate = self
        registerNotificationCategories()
        refreshAuthorizationStatus()
        updatePendingList()
    }

    private func registerNotificationCategories() {
        let completeAction = UNNotificationAction(
            identifier: Self.actionCompleteID,
            title: "Đánh dấu hoàn thành",
            options: []
        )
        let snoozeAction = UNNotificationAction(
            identifier: Self.actionSnooze15ID,
            title: "Nhắc lại sau 15 phút",
            options: []
        )
        let category = UNNotificationCategory(
            identifier: Self.categoryIdentifier,
            actions: [completeAction, snoozeAction],
            intentIdentifiers: [],
            options: [.customDismissAction]
        )
        UNUserNotificationCenter.current().setNotificationCategories([category])
    }

    func requestAuthorization(completion: ((Bool) -> Void)? = nil) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { [weak self] granted, _ in
            DispatchQueue.main.async {
                self?.refreshAuthorizationStatus()
                completion?(granted)
            }
        }
    }

    func refreshAuthorizationStatus() {
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            DispatchQueue.main.async {
                guard let self else { return }
                switch settings.authorizationStatus {
                case .authorized:
                    self.isAuthorized = true
                    self.authorizationStatusText = "Đã bật thông báo"
                case .provisional:
                    self.isAuthorized = true
                    self.authorizationStatusText = "Thông báo yên lặng"
                case .denied:
                    self.isAuthorized = false
                    self.authorizationStatusText = "Đã tắt trong Cài đặt"
                case .notDetermined:
                    self.isAuthorized = false
                    self.authorizationStatusText = "Chưa cấp quyền"
                default:
                    self.isAuthorized = false
                    self.authorizationStatusText = "Không xác định"
                }
            }
        }
    }

    func sendTestNotification(completion: ((Bool) -> Void)? = nil) {
        let content = UNMutableNotificationContent()
        content.title = "Workstation • Thông báo thử"
        content.body = "Thông báo hoạt động tốt trên \(currentPlatformLabel) — hỗ trợ banner, âm thanh & nhắc lại."
        content.sound = .default
        content.categoryIdentifier = Self.categoryIdentifier
        if timeSensitiveEnabled {
            content.interruptionLevel = .timeSensitive
        }

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 2, repeats: false)
        let request = UNNotificationRequest(
            identifier: "ws-test-\(UUID().uuidString)",
            content: content,
            trigger: trigger
        )
        UNUserNotificationCenter.current().add(request) { [weak self] error in
            DispatchQueue.main.async {
                self?.updatePendingList()
                completion?(error == nil)
            }
        }
    }

    func cancelNotification(for taskID: UUID) {
        cancelNotification(identifier: taskID.uuidString)
    }

    func cancelNotification(identifier: String) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier])
        updatePendingList()
    }

    func refreshNotificationQueue(with tasks: [WSTask]) {
        let now = Date()
        let upcoming = tasks
            .filter { !$0.isCompleted && $0.status != .cancelled && $0.hasReminder && $0.reminderOffset <= 0 && $0.triggerDate > now }
            .sorted { $0.triggerDate < $1.triggerDate }
            .prefix(Self.maxPendingNotifications)

        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()

        var calendar = Calendar.current
        calendar.timeZone = TimeZone.current

        for task in upcoming {
            let content = UNMutableNotificationContent()
            content.title = task.title
            content.subtitle = task.phaseName
            content.body = "Hạn: \(WSDateFmt.timeAndDate(task.dueDate)) • \(ReminderOffsetOption.label(for: task.reminderOffset))"
            content.sound = .default
            content.categoryIdentifier = Self.categoryIdentifier
            content.userInfo = ["taskID": task.id.uuidString]
            if timeSensitiveEnabled {
                content.interruptionLevel = .timeSensitive
            }

            let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: task.triggerDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let request = UNNotificationRequest(identifier: task.id.uuidString, content: content, trigger: trigger)
            center.add(request, withCompletionHandler: nil)
        }

        updatePendingList()
    }

    func updatePendingList() {
        UNUserNotificationCenter.current().getPendingNotificationRequests { [weak self] reqs in
            let items: [PendingNotificationItem] = reqs.map { req in
                let nextDate: Date?
                if let calTrigger = req.trigger as? UNCalendarNotificationTrigger {
                    nextDate = calTrigger.nextTriggerDate()
                } else if let intervalTrigger = req.trigger as? UNTimeIntervalNotificationTrigger {
                    nextDate = intervalTrigger.nextTriggerDate()
                } else {
                    nextDate = nil
                }
                return PendingNotificationItem(
                    id: req.identifier,
                    title: req.content.title,
                    body: req.content.body,
                    triggerDate: nextDate
                )
            }
            .sorted { ($0.triggerDate ?? .distantFuture) < ($1.triggerDate ?? .distantFuture) }

            DispatchQueue.main.async {
                self?.scheduledCount = items.count
                self?.pendingItems = items
            }
        }
    }

    // MARK: - Foreground Banner & Interactive Actions (iPhone, iPad, macOS)
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound, .badge])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        if response.actionIdentifier == Self.actionSnooze15ID {
            let content = response.notification.request.content.mutableCopy() as? UNMutableNotificationContent ?? UNMutableNotificationContent()
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 15 * 60, repeats: false)
            let req = UNNotificationRequest(identifier: "\(response.notification.request.identifier)-snooze", content: content, trigger: trigger)
            center.add(req, withCompletionHandler: nil)
            updatePendingList()
        } else if response.actionIdentifier == Self.actionCompleteID,
                  let idStr = userInfo["taskID"] as? String,
                  let uuid = UUID(uuidString: idStr) {
            DispatchQueue.main.async { [weak self] in
                self?.onCompleteTaskFromNotification?(uuid)
            }
        }
        completionHandler()
    }
}
