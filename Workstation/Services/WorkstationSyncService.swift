import Foundation
import SwiftData
import SwiftUI

struct WSSyncSubtaskDTO: Codable {
    let id: String
    let title: String
    let assignee: String
    let isCompleted: Bool
}

struct WSSyncProjectDTO: Codable {
    let id: String
    let name: String
    let managerName: String
    let department: String
    let dueDate: String
    let colorHex: String
    let isActive: Bool
}

struct WSSyncTaskDTO: Codable {
    let id: String
    let projectID: String
    let title: String
    let notes: String
    let phaseName: String
    let tag: String
    let assigneeName: String
    let status: String
    let priority: String
    let startDate: String
    let dueDate: String
    let progress: Int
    let loggedHours: Int
    let estimatedHours: Int
    let hasReminder: Bool?
    let reminderOffset: Double?
    let subtasks: [WSSyncSubtaskDTO]
}

struct WSSyncResponseDTO: Codable {
    let connected: Bool
    let server_name: String
    let synced_at: String
    let avg_progress: Int
    let projects: [WSSyncProjectDTO]
    let tasks: [WSSyncTaskDTO]
}

@MainActor
final class WorkstationSyncService: ObservableObject {
    static let shared = WorkstationSyncService()

    @Published var isConnected: Bool = false
    @Published var isSyncing: Bool = false
    @Published var isRenewingIOS: Bool = false
    @Published var serverURL: String = {
        let saved = UserDefaults.standard.string(forKey: "ws.workroomServerURL") ?? "http://100.123.205.41:4173"
        if saved == "http://100.85.233.91:4173" {
            return "http://100.123.205.41:4173"
        }
        return saved
    }()
    @Published var serverName: String = "AI Workroom"
    @Published var lastSyncedAt: Date? = nil
    @Published var lastError: String? = nil

    private let callerDeviceId = "n2dVtrEv6s11CNTRL"
    private var timerTask: Task<Void, Never>?
    private let isoFmt: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    private let isoBasic = ISO8601DateFormatter()

    private func parseDate(_ str: String, fallback: Date = Date()) -> Date {
        isoFmt.date(from: str) ?? isoBasic.date(from: str) ?? fallback
    }

    func startAutoSync(context: ModelContext, store: WorkstationStore) {
        ensureLocalLicenseReminder(context: context)
        ensureLocalSwiftStudentChallengeReminders(context: context)
        timerTask?.cancel()
        timerTask = Task { [weak self] in
            guard let self else { return }
            await self.syncNow(context: context, store: store, silent: true)
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 15_000_000_000)
                if Task.isCancelled { break }
                await self.syncNow(context: context, store: store, silent: true)
            }
        }
    }

    /// Ensures the Day-6 iOS 7-Day License Renewal Reminder always exists in Nhắc hẹn & iOS Notification Center even offline.
    func ensureLocalLicenseReminder(context: ModelContext) {
        let reminderID = UUID(uuidString: "9702d209-609e-538f-9287-1e8df91c7d8c") ?? UUID()
        let projectID = UUID(uuidString: "5212ef15-1695-5a3a-96d0-8bd78bc29569") ?? UUID()
        let allTasks = (try? context.fetch(FetchDescriptor<WSTask>())) ?? []
        if allTasks.contains(where: { $0.tag == "iOS-Cert" || $0.id == reminderID }) {
            NotificationManager.shared.refreshNotificationQueue(with: allTasks)
            return
        }
        var cal = Calendar.current
        cal.timeZone = TimeZone.current
        let rawTarget = Date().addingTimeInterval(6 * 86400)
        let due = cal.date(bySettingHour: 9, minute: 0, second: 0, of: rawTarget) ?? rawTarget

        let reminderTask = WSTask(
            id: reminderID,
            title: "🔑 Gia hạn giấy phép iOS 7 ngày (AI Workroom & Workstation)",
            notes: "Mở MacBook + mở khoá iPhone cùng mạng Wi-Fi (hoặc cắm cáp) để Local Agent tự động ký lại hạn 7 ngày mới.",
            projectID: projectID,
            phaseName: "Nhắc hẹn tự động · Ngày thứ 6",
            tag: "iOS-Cert",
            assigneeName: "Minh Nguyễn",
            assignerName: "Local Agent",
            status: .inProgress,
            priority: .urgent,
            startDate: Date(),
            dueDate: due,
            progress: 100,
            loggedHours: 1,
            estimatedHours: 1,
            hasReminder: true,
            reminderOffset: -900
        )
        context.insert(reminderTask)
        try? context.save()
        NotificationManager.shared.refreshNotificationQueue(with: allTasks + [reminderTask])
    }

    /// Ensures the 5 official Apple Swift Student Challenge 2027 milestones always exist in Nhắc hẹn even offline.
    func ensureLocalSwiftStudentChallengeReminders(context: ModelContext) {
        let pid = UUID(uuidString: "2d14bc29-e7d1-500a-94da-33f29db5c048") ?? UUID()
        let existingProjects = (try? context.fetch(FetchDescriptor<WSProject>())) ?? []
        if !existingProjects.contains(where: { $0.id == pid }) {
            let sscProject = WSProject(
                id: pid,
                name: "Swift Student Challenge 2027",
                managerName: "Minh Nguyễn",
                department: "Apple Developer · WWDC27",
                dueDate: parseDate("2027-03-01T14:59:00+07:00"),
                colorHex: "F97316",
                isActive: true
            )
            context.insert(sscProject)
        }

        let allTasks = (try? context.fetch(FetchDescriptor<WSTask>())) ?? []
        let existingIDs = Set(allTasks.map(\.id))

        let specs: [(String, String, String, String, String, String, WSTaskPriority, Double)] = [
            (
                "139516c1-5da0-50aa-9898-ecf1fc62385b",
                "🍎 SSC 2027 · Mở cổng nộp bài chính thức (Apple Developer)",
                "Cổng nộp bài Apple Swift Student Challenge 2027 chính thức mở (08/02/2027). Cá nhân, nộp Xcode app hoặc Swift Playground app (.zip <= 500 MB), trải nghiệm 3 phút trên mọi nền tảng Apple. Link: https://developer.apple.com/swift-student-challenge/apply",
                "Giai đoạn 1 · Mở cổng",
                "2027-02-01T09:00:00+07:00",
                "2027-02-08T09:00:00+07:00",
                .high,
                -3600
            ),
            (
                "d6954607-52f2-50a7-8ffe-103fd2822d6e",
                "🛡️ SSC 2027 · Hoàn thành toàn bộ dự án & Antigravity kiểm định lần cuối",
                "Mốc Code Freeze (trước hạn chót 10 ngày): Hoàn tất 100% tính năng & bài viết để Antigravity kiểm định lần cuối (build sạch, chạy offline 100%, trải nghiệm 3 phút mượt mà, .zip <= 500 MB).",
                "Giai đoạn 2 · Kiểm định Antigravity",
                "2027-02-08T09:00:00+07:00",
                "2027-02-18T09:00:00+07:00",
                .urgent,
                -3600
            ),
            (
                "7b9bff28-cdca-560b-9e4f-eb8c1678029a",
                "🚀 SSC 2027 · Ngày nộp bài sớm an toàn (đệm 3 ngày)",
                "Nộp gói .zip và bài viết lên Apple Portal trước hạn chót 3 ngày để tránh nghẽn mạng giờ chót và kịp bổ sung giấy tờ xác minh nếu cần.",
                "Giai đoạn 3 · Nộp bài an toàn",
                "2027-02-18T09:00:00+07:00",
                "2027-02-25T20:00:00+07:00",
                .urgent,
                -3600
            ),
            (
                "c81d9558-bebf-56ae-b9f7-05d78c04dcac",
                "⏰ SSC 2027 · Hạn chót nộp bài chính thức (14:59 GMT+7 · 28/02 23:59 PST)",
                "HẠN CHÓT CỨNG CỦA APPLE: February 28, 2027 at 11:59 p.m. PST = 14:59 ngày 01/03/2027 (Giờ Việt Nam). Xác nhận trạng thái Submitted trên Apple Portal.",
                "Giai đoạn 3 · Hạn chót cứng",
                "2027-02-25T20:00:00+07:00",
                "2027-03-01T14:59:00+07:00",
                .urgent,
                -7200
            ),
            (
                "60b68b6e-04dd-5cfd-82e8-6f232ba8df29",
                "🏆 SSC 2027 · Xem kết quả chính thức trên Apple Portal",
                "Ngày Apple công bố kết quả Swift Student Challenge 2027 (31/03/2027). Đăng nhập https://developer.apple.com/swift-student-challenge/apply để xem kết quả.",
                "Giai đoạn 4 · Công bố kết quả",
                "2027-03-01T15:00:00+07:00",
                "2027-03-31T09:00:00+07:00",
                .high,
                -1800
            )
        ]

        var inserted: [WSTask] = []
        for s in specs {
            guard let tid = UUID(uuidString: s.0), !existingIDs.contains(tid) else { continue }
            let task = WSTask(
                id: tid,
                title: s.1,
                notes: s.2,
                projectID: pid,
                phaseName: s.3,
                tag: "SSC-2027",
                assigneeName: "Minh Nguyễn",
                assignerName: "Apple Developer",
                status: .todo,
                priority: s.6,
                startDate: parseDate(s.4),
                dueDate: parseDate(s.5),
                progress: 0,
                loggedHours: 0,
                estimatedHours: 2,
                hasReminder: true,
                reminderOffset: s.7
            )
            context.insert(task)
            inserted.append(task)
        }
        if !inserted.isEmpty {
            try? context.save()
        }
        NotificationManager.shared.refreshNotificationQueue(with: allTasks + inserted)
    }

    func stopAutoSync() {
        timerTask?.cancel()
        timerTask = nil
    }

    private func candidateURLs() -> [String] {
        var list = [
            serverURL,
            "http://100.123.205.41:4173",
            "http://macbook-pro-ca-admin.tail4aedf0.ts.net:4173",
            "http://[fd7a:115c:a1e0::c330:cd2a]:4173",
            "http://MacBook-Pro-cua-admin.local:4173",
            "http://192.168.1.4:4173",
            "http://192.168.2.28:4173",
            "http://172.20.10.2:4173",
            "http://100.85.233.91:4173",
            "http://127.0.0.1:4173"
        ]
        var seen = Set<String>()
        list = list.filter { !$0.isEmpty && seen.insert($0).inserted }
        return list
    }

    private func fetchPayload() async -> (String, WSSyncResponseDTO)? {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 4.5
        let session = URLSession(configuration: cfg)

        let candidates = candidateURLs()
        return await withTaskGroup(of: (Int, String, WSSyncResponseDTO)?.self) { group in
            for (idx, base) in candidates.enumerated() {
                group.addTask { [callerDeviceId] in
                    guard var comps = URLComponents(string: "\(base)/api/v1/workstation/sync") else { return nil }
                    comps.queryItems = [URLQueryItem(name: "caller_device_id", value: callerDeviceId)]
                    guard let url = comps.url else { return nil }
                    guard let (data, resp) = try? await session.data(from: url),
                          let http = resp as? HTTPURLResponse, http.statusCode == 200,
                          let decoded = try? JSONDecoder().decode(WSSyncResponseDTO.self, from: data) else {
                        return nil
                    }
                    return (idx, base, decoded)
                }
            }
            for await result in group {
                if let (_, base, decoded) = result {
                    group.cancelAll()
                    return (base, decoded)
                }
            }
            return nil
        }
    }

    func syncNow(context: ModelContext, store: WorkstationStore, silent: Bool = false) async {
        guard !isSyncing else { return }
        isSyncing = true
        defer { isSyncing = false }

        guard let (workingBase, payload) = await fetchPayload() else {
            isConnected = false
            lastError = "Chưa kết nối được AI Workroom (:4173)"
            if !silent {
                store.showToast("Chưa kết nối được MacBook AI Workroom")
            }
            return
        }

        if serverURL != workingBase {
            serverURL = workingBase
            UserDefaults.standard.set(workingBase, forKey: "ws.workroomServerURL")
        }
        isConnected = true
        serverName = payload.server_name
        lastError = nil

        let existingProjects = (try? context.fetch(FetchDescriptor<WSProject>())) ?? []
        let existingTasks = (try? context.fetch(FetchDescriptor<WSTask>())) ?? []
        var projectMap = Dictionary(uniqueKeysWithValues: existingProjects.map { ($0.id, $0) })
        var taskMap = Dictionary(uniqueKeysWithValues: existingTasks.map { ($0.id, $0) })

        var changedCount = 0

        // 1. Upsert Projects cleanly by deterministic UUID
        for pDTO in payload.projects {
            guard let pid = UUID(uuidString: pDTO.id) else { continue }
            let due = parseDate(pDTO.dueDate, fallback: Date().addingTimeInterval(14 * 86400))
            if let existing = projectMap[pid] {
                if existing.name != pDTO.name { existing.name = pDTO.name; changedCount += 1 }
                if existing.department != pDTO.department { existing.department = pDTO.department; changedCount += 1 }
                if existing.colorHex != pDTO.colorHex { existing.colorHex = pDTO.colorHex; changedCount += 1 }
                existing.isActive = pDTO.isActive
            } else {
                let newP = WSProject(
                    id: pid,
                    name: pDTO.name,
                    managerName: pDTO.managerName,
                    department: pDTO.department,
                    dueDate: due,
                    colorHex: pDTO.colorHex,
                    isActive: pDTO.isActive
                )
                context.insert(newP)
                projectMap[pid] = newP
                changedCount += 1
            }
        }

        // 2. Upsert Tasks & live progress cleanly by deterministic UUID
        for tDTO in payload.tasks {
            guard let tid = UUID(uuidString: tDTO.id),
                  let pid = UUID(uuidString: tDTO.projectID) else { continue }
            let statusEnum = WSTaskStatus(rawValue: tDTO.status) ?? .inProgress
            let prioEnum = WSTaskPriority(rawValue: tDTO.priority) ?? .medium
            let subs = tDTO.subtasks.map {
                WSSubtask(id: UUID(uuidString: $0.id) ?? UUID(), title: $0.title, assignee: $0.assignee, isCompleted: $0.isCompleted)
            }
            let start = parseDate(tDTO.startDate, fallback: Date())
            let due = parseDate(tDTO.dueDate, fallback: Date().addingTimeInterval(86400))
            let wantReminder = tDTO.hasReminder ?? false
            let wantOffset = tDTO.reminderOffset ?? -900

            if let existing = taskMap[tid] {
                let prevProgress = existing.progress
                let prevStatus = existing.statusRaw
                let reminderChanged = wantReminder && (!existing.hasReminder || abs(existing.dueDate.timeIntervalSince(due)) > 120)
                let changed = (prevProgress != tDTO.progress) || (prevStatus != statusEnum.rawValue) || (existing.notes != tDTO.notes) || (existing.subtasks != subs) || reminderChanged
                if changed {
                    existing.title = tDTO.title
                    existing.notes = tDTO.notes
                    existing.phaseName = tDTO.phaseName
                    existing.tag = tDTO.tag
                    existing.status = statusEnum
                    existing.priority = prioEnum
                    existing.progress = tDTO.progress
                    existing.loggedHours = tDTO.loggedHours
                    existing.estimatedHours = tDTO.estimatedHours
                    existing.subtasks = subs
                    if wantReminder {
                        existing.hasReminder = true
                        existing.reminderOffset = wantOffset
                        existing.dueDate = due
                    }
                    changedCount += 1
                    if prevProgress != tDTO.progress || prevStatus != statusEnum.rawValue {
                        store.logActivity(
                            actor: "AI Workroom",
                            action: "tự động cập nhật tiến độ \(tDTO.progress)% (\(statusEnum.rawValue)) ở",
                            target: tDTO.title,
                            message: tDTO.notes,
                            taskID: tid,
                            context: context
                        )
                    }
                }
            } else {
                // Remove any temporary duplicate iOS-Cert task if deterministic server UUID arrived
                if tDTO.tag == "iOS-Cert" {
                    for oldCert in existingTasks where oldCert.tag == "iOS-Cert" && oldCert.id != tid {
                        context.delete(oldCert)
                    }
                }
                let newT = WSTask(
                    id: tid,
                    title: tDTO.title,
                    notes: tDTO.notes,
                    projectID: pid,
                    phaseName: tDTO.phaseName,
                    tag: tDTO.tag,
                    assigneeName: tDTO.assigneeName,
                    assignerName: "AI Workroom",
                    status: statusEnum,
                    priority: prioEnum,
                    startDate: start,
                    dueDate: due,
                    progress: tDTO.progress,
                    loggedHours: tDTO.loggedHours,
                    estimatedHours: tDTO.estimatedHours,
                    hasReminder: wantReminder,
                    reminderOffset: wantOffset,
                    subtasks: subs
                )
                context.insert(newT)
                taskMap[tid] = newT
                changedCount += 1
            }
        }

        if changedCount > 0 {
            try? context.save()
            let updatedTasks = (try? context.fetch(FetchDescriptor<WSTask>())) ?? []
            NotificationManager.shared.refreshNotificationQueue(with: updatedTasks)
        }
        lastSyncedAt = Date()
        if !silent {
            store.showToast("Đã đồng bộ \(payload.projects.count) dự án · Tiến độ TB \(payload.avg_progress)%")
        }
    }

    func pushTaskUpdate(task: WSTask) {
        let base = serverURL
        guard let url = URL(string: "\(base)/api/v1/workstation/task-update") else { return }
        let body: [String: Any] = [
            "task_id": task.id.uuidString.lowercased(),
            "status": task.status.rawValue,
            "progress": task.progress,
            "notes": task.notes,
            "caller_device_id": callerDeviceId
        ]
        Task {
            var req = URLRequest(url: url)
            req.httpMethod = "POST"
            req.timeoutInterval = 4.0
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try? JSONSerialization.data(withJSONObject: body)
            _ = try? await URLSession.shared.data(for: req)
        }
    }

    func triggerRemoteIOSRenewal(task: WSTask, context: ModelContext, store: WorkstationStore) async {
        guard !isRenewingIOS else { return }
        isRenewingIOS = true
        defer { isRenewingIOS = false }

        store.showToast("Đang gửi lệnh gia hạn sang MacBook Local Agent...")
        for base in candidateURLs() {
            guard let url = URL(string: "\(base)/api/v1/missions/ios_cert_renew/run") else { continue }
            var req = URLRequest(url: url)
            req.httpMethod = "POST"
            req.timeoutInterval = 240
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try? JSONSerialization.data(withJSONObject: ["caller_device_id": callerDeviceId])

            do {
                let (data, resp) = try await URLSession.shared.data(for: req)
                if let http = resp as? HTTPURLResponse, http.statusCode == 200,
                   let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    let st = (json["status"] as? String) ?? ""
                    if st == "completed" {
                        var cal = Calendar.current
                        cal.timeZone = TimeZone.current
                        let nextRaw = Date().addingTimeInterval(6 * 86400)
                        task.dueDate = cal.date(bySettingHour: 9, minute: 0, second: 0, of: nextRaw) ?? nextRaw
                        task.progress = 100
                        try? context.save()
                        let allTasks = (try? context.fetch(FetchDescriptor<WSTask>())) ?? []
                        NotificationManager.shared.refreshNotificationQueue(with: allTasks)
                        store.showToast("✔ Đã gia hạn 7 ngày mới! Đã dời lịch nhắc sang 6 ngày tới.")
                    } else {
                        store.showToast("⚠ Cần kết nối iPhone cùng Wi-Fi với MacBook để cài đặt.")
                    }
                    return
                }
            } catch {
                continue
            }
        }
        store.showToast("⚠ Chưa kết nối được MacBook AI Workroom (:4173)")
    }
}
