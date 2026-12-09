import SwiftUI
import SwiftData

struct CreateTaskSheet: View {
    @EnvironmentObject private var store: WorkstationStore
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    let palette: WSPalette
    let projects: [WSProject]
    let allTasks: [WSTask]
    let defaultStatus: WSTaskStatus
    let defaultProjectID: UUID?

    @State private var title: String = ""
    @State private var notes: String = ""
    @State private var selectedProjectID: UUID? = nil
    @State private var phaseName: String = "Phát triển"
    @State private var assigneeName: String = "Minh Nguyễn"
    @State private var status: WSTaskStatus = .todo
    @State private var priority: WSTaskPriority = .medium
    @State private var startDate: Date = Date()
    @State private var dueDate: Date = Date().addingTimeInterval(86400 * 2)
    @State private var reminderOption: ReminderOffsetOption = .fifteenMin

    var body: some View {
        NavigationStack {
            Form {
                Section("Thông tin công việc") {
                    TextField("Tên công việc...", text: $title)
                    TextField("Ghi chú chi tiết (tuỳ chọn)", text: $notes, axis: .vertical)
                        .lineLimit(2...4)
                }

                Section("Dự án & Phân công") {
                    Picker("Dự án", selection: $selectedProjectID) {
                        Text("Việc lẻ").tag(UUID?.none)
                        ForEach(projects) { p in
                            Text(p.name).tag(Optional(p.id))
                        }
                    }

                    TextField("Giai đoạn", text: $phaseName)
                    TextField("Người phụ trách", text: $assigneeName)
                }

                Section("Trạng thái & Ưu tiên") {
                    Picker("Trạng thái", selection: $status) {
                        ForEach(WSTaskStatus.kanbanColumns) { st in
                            Text(st.rawValue).tag(st)
                        }
                    }
                    Picker("Ưu tiên", selection: $priority) {
                        ForEach(WSTaskPriority.allCases) { pr in
                            Text(pr.rawValue).tag(pr)
                        }
                    }
                }

                Section("Lịch trình & Nhắc việc") {
                    DatePicker("Bắt đầu", selection: $startDate, displayedComponents: [.date])
                    DatePicker("Hạn hoàn thành", selection: $dueDate, displayedComponents: [.date, .hourAndMinute])
                    Picker("Nhắc trước", selection: $reminderOption) {
                        ForEach(ReminderOffsetOption.allCases) { opt in
                            Text(opt.label).tag(opt)
                        }
                    }
                }
            }
            .navigationTitle("Tạo công việc mới")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Huỷ") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Tạo việc") { saveTask() }
                        .fontWeight(.bold)
                        .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                status = defaultStatus
                selectedProjectID = defaultProjectID
            }
        }
    }

    private func saveTask() {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let task = WSTask(
            title: trimmed,
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
            projectID: selectedProjectID,
            phaseName: selectedProjectID == nil ? "Việc lẻ" : phaseName,
            assigneeName: assigneeName.isEmpty ? "Minh Nguyễn" : assigneeName,
            status: status,
            priority: priority,
            startDate: startDate,
            dueDate: max(dueDate, startDate),
            progress: status == .done ? 100 : 0,
            hasReminder: reminderOption != .none,
            reminderOffset: reminderOption.rawValue
        )
        modelContext.insert(task)
        store.logActivity(
            actor: "Minh Nguyễn",
            action: "tạo mới công việc",
            target: task.title,
            message: "Hạn: \(WSDateFmt.shortDate(task.dueDate))",
            taskID: task.id,
            context: modelContext
        )
        try? modelContext.save()
        NotificationManager.shared.refreshNotificationQueue(with: allTasks + [task])
        store.showToast("Đã tạo công việc mới")
        dismiss()
    }
}

struct CreateProjectSheet: View {
    @EnvironmentObject private var store: WorkstationStore
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    let palette: WSPalette

    @State private var name: String = ""
    @State private var managerName: String = "Minh Nguyễn"
    @State private var department: String = "Kỹ thuật"
    @State private var dueDate: Date = Calendar.current.date(byAdding: .day, value: 30, to: Date()) ?? Date()
    @State private var colorHex: String = "2563EB"

    private let colorChoices = ["2563EB", "7C3AED", "16A34A", "D97706", "DC2626"]

    var body: some View {
        NavigationStack {
            Form {
                Section("Thông tin dự án") {
                    TextField("Tên dự án...", text: $name)
                    TextField("Quản lý dự án (PM)", text: $managerName)
                    TextField("Phòng ban", text: $department)
                    DatePicker("Hạn dự kiến", selection: $dueDate, displayedComponents: [.date])
                }

                Section("Màu nhận diện") {
                    HStack(spacing: 14) {
                        ForEach(colorChoices, id: \.self) { hex in
                            Circle()
                                .fill(Color(hex: hex))
                                .frame(width: 28, height: 28)
                                .overlay(
                                    Circle()
                                        .stroke(Color.primary, lineWidth: colorHex == hex ? 2.5 : 0)
                                        .padding(-3)
                                )
                                .onTapGesture { colorHex = hex }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("Tạo dự án mới")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Huỷ") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Lưu") {
                        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        let proj = WSProject(
                            name: trimmed,
                            managerName: managerName,
                            department: department,
                            dueDate: dueDate,
                            colorHex: colorHex
                        )
                        modelContext.insert(proj)
                        try? modelContext.save()
                        store.showToast("Đã tạo dự án mới")
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
