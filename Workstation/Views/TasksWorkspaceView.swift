import SwiftUI
import SwiftData

struct TasksWorkspaceView: View {
    @EnvironmentObject private var store: WorkstationStore
    @Environment(\.modelContext) private var modelContext

    let palette: WSPalette
    let projects: [WSProject]
    let tasks: [WSTask]

    @State private var selectedCalendarDate: Date = Date()
    @State private var ganttScale: GanttScale = .week
    @State private var ganttAnchorDate: Date = Calendar.current.date(byAdding: .day, value: -14, to: Date()) ?? Date()

    enum GanttScale: String, CaseIterable {
        case day = "Ngày"
        case week = "Tuần"
        var dayWidth: CGFloat { self == .day ? 36 : 16 }
    }

    private var filteredTasks: [WSTask] {
        tasks.filter { t in
            let matchProject = store.selectedProjectFilter == nil || t.projectID == store.selectedProjectFilter
            let matchStatus = store.selectedStatusFilter == nil || t.status == store.selectedStatusFilter
            let matchPriority = store.selectedPriorityFilter == nil || t.priority == store.selectedPriorityFilter
            let q = store.searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let matchSearch = q.isEmpty
                || t.title.localizedCaseInsensitiveContains(q)
                || t.assigneeName.localizedCaseInsensitiveContains(q)
                || store.projectName(for: t.projectID, projects: projects).localizedCaseInsensitiveContains(q)
            return matchProject && matchStatus && matchPriority && matchSearch
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            modeAndFilterHeader
            Divider().overlay(palette.borderSubtle)

            switch store.taskViewMode {
            case .list:
                listModeView
            case .kanban:
                kanbanModeView
            case .calendar:
                calendarModeView
            case .gantt:
                ganttModeView
            }
        }
    }

    // MARK: - Top View Mode Switcher (Danh sách | Kanban | Lịch | Gantt) + Filters
    private var modeAndFilterHeader: some View {
        VStack(spacing: 10) {
            HStack(spacing: 6) {
                HStack(spacing: 3) {
                    ForEach(TaskViewMode.allCases) { mode in
                        let active = store.taskViewMode == mode
                        Button {
                            withAnimation(.easeInOut(duration: 0.18)) {
                                store.taskViewMode = mode
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: mode.icon)
                                    .font(.system(size: 11, weight: .semibold))
                                Text(mode.rawValue)
                                    .font(.system(size: 12, weight: active ? .bold : .medium))
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                            }
                            .foregroundStyle(active ? .white : palette.textSecondary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 7)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(active ? palette.primary : .clear)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(3)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(palette.bgSubtle))

                Spacer(minLength: 4)

                Button {
                    store.defaultNewTaskStatus = .todo
                    store.defaultNewTaskProjectID = store.selectedProjectFilter
                    store.isShowingNewTaskSheet = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .background(RoundedRectangle(cornerRadius: 8).fill(palette.primary))
                }
                .buttonStyle(.plain)
            }

            // Horizontal Filter Chips
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    // Project Filter
                    Menu {
                        Button("Mọi dự án") { store.selectedProjectFilter = nil }
                        ForEach(projects) { proj in
                            Button(proj.name) { store.selectedProjectFilter = proj.id }
                        }
                    } label: {
                        filterChip(
                            title: store.selectedProjectFilter == nil
                                ? "Mọi dự án"
                                : store.projectName(for: store.selectedProjectFilter, projects: projects),
                            isActive: store.selectedProjectFilter != nil
                        )
                    }

                    // Status Filter
                    Menu {
                        Button("Mọi trạng thái") { store.selectedStatusFilter = nil }
                        ForEach(WSTaskStatus.allCases) { st in
                            Button(st.rawValue) { store.selectedStatusFilter = st }
                        }
                    } label: {
                        filterChip(
                            title: store.selectedStatusFilter?.rawValue ?? "Mọi trạng thái",
                            isActive: store.selectedStatusFilter != nil
                        )
                    }

                    // Priority Filter
                    Menu {
                        Button("Mọi ưu tiên") { store.selectedPriorityFilter = nil }
                        ForEach(WSTaskPriority.allCases) { pr in
                            Button(pr.rawValue) { store.selectedPriorityFilter = pr }
                        }
                    } label: {
                        filterChip(
                            title: store.selectedPriorityFilter?.rawValue ?? "Mọi ưu tiên",
                            isActive: store.selectedPriorityFilter != nil
                        )
                    }

                    if store.selectedProjectFilter != nil || store.selectedStatusFilter != nil || store.selectedPriorityFilter != nil {
                        Button("Xoá lọc") {
                            store.selectedProjectFilter = nil
                            store.selectedStatusFilter = nil
                            store.selectedPriorityFilter = nil
                        }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.danger)
                        .padding(.horizontal, 6)
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(palette.bgSurface)
    }

    private func filterChip(title: String, isActive: Bool) -> some View {
        HStack(spacing: 4) {
            Text(title)
                .font(.system(size: 12, weight: isActive ? .semibold : .medium))
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
            Image(systemName: "chevron.down")
                .font(.system(size: 9.5, weight: .semibold))
        }
        .foregroundStyle(isActive ? palette.primary : palette.textSecondary)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isActive ? palette.primarySoft : palette.bgSubtle)
        )
    }

    // MARK: - 1. DANH SÁCH (Grouped by Month — matching frame_04)
    private var listModeView: some View {
        let grouped = Dictionary(grouping: filteredTasks) { WSDateFmt.monthYearGroup($0.dueDate) }
        let sortedKeys = grouped.keys.sorted()

        return ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                if filteredTasks.isEmpty {
                    Text("Không có công việc nào khớp bộ lọc.")
                        .font(.system(size: 13.5))
                        .foregroundStyle(palette.textMuted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 36)
                        .wsCard(palette: palette)
                } else {
                    ForEach(sortedKeys, id: \.self) { monthKey in
                        let items = (grouped[monthKey] ?? []).sorted { $0.dueDate < $1.dueDate }
                        VStack(alignment: .leading, spacing: 0) {
                            HStack(spacing: 8) {
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(palette.textMuted)
                                Text(monthKey)
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(palette.textPrimary)
                                Text("\(items.count)")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(palette.textSecondary)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(palette.bgSubtle))
                                Spacer()
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)

                            Divider().overlay(palette.borderSubtle)

                            ForEach(Array(items.enumerated()), id: \.element.id) { idx, task in
                                WSTaskRowItem(palette: palette, task: task, projects: projects, allTasks: tasks)
                                if idx < items.count - 1 {
                                    Divider().overlay(palette.borderSubtle)
                                }
                            }
                        }
                        .wsCard(palette: palette, cornerRadius: 14, padding: 0)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 84)
        }
    }

    // MARK: - 2. KANBAN (Horizontal columns — matching frame_05)
    private var kanbanModeView: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 12) {
                ForEach(WSTaskStatus.kanbanColumns) { colStatus in
                    let colTasks = filteredTasks.filter { $0.status == colStatus }
                    let style = palette.statusColor(colStatus)

                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 7) {
                            Circle().fill(style.fg).frame(width: 8, height: 8)
                            Text(colStatus.rawValue)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(palette.textPrimary)
                            Text("\(colTasks.count)")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundStyle(palette.textSecondary)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(palette.bgSurface))
                            Spacer()
                            Button {
                                store.defaultNewTaskStatus = colStatus
                                store.defaultNewTaskProjectID = store.selectedProjectFilter
                                store.isShowingNewTaskSheet = true
                            } label: {
                                Image(systemName: "plus")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(palette.textSecondary)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 4)

                        ScrollView(showsIndicators: false) {
                            VStack(spacing: 10) {
                                ForEach(colTasks) { task in
                                    kanbanCard(task: task, accent: style.fg)
                                }
                            }
                            .padding(.bottom, 80)
                        }
                    }
                    .padding(10)
                    .frame(width: 274)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(palette.bgSubtle.opacity(0.85))
                    )
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
        }
    }

    private func kanbanCard(task: WSTask, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                Text(task.title)
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 4)
                Menu {
                    ForEach(WSTaskStatus.kanbanColumns) { st in
                        Button {
                            withAnimation {
                                store.updateStatus(task, to: st, context: modelContext, allTasks: tasks)
                            }
                        } label: {
                            Label("Chuyển sang \(st.rawValue)", systemImage: st == task.status ? "checkmark" : "arrow.right")
                        }
                    }
                    Divider()
                    Button(role: .destructive) {
                        store.deleteTask(task, context: modelContext, allTasks: tasks)
                    } label: {
                        Label("Xoá công việc", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(palette.textMuted)
                        .frame(width: 24, height: 24)
                }
            }

            Text(store.breadcrumb(for: task, projects: projects))
                .font(.system(size: 11.5))
                .foregroundStyle(palette.textMuted)
                .lineLimit(1)

            HStack {
                HStack(spacing: 4) {
                    Image(systemName: "clock")
                        .font(.system(size: 10.5))
                    Text(WSDateFmt.dueBadgeText(for: task))
                        .font(.system(size: 11, weight: .semibold))
                }
                .foregroundStyle(task.isOverdue ? palette.danger : (task.isDueToday ? palette.warning : palette.textSecondary))

                Spacer()

                if !task.subtasks.isEmpty {
                    let done = task.subtasks.filter(\.isCompleted).count
                    Text("\(done)/\(task.subtasks.count)")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(palette.textMuted)
                }

                Circle()
                    .fill(palette.primarySoft)
                    .frame(width: 22, height: 22)
                    .overlay(
                        Text(String(task.assigneeName.prefix(1)))
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(palette.primary)
                    )
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(palette.bgSubtle)
                    Capsule()
                        .fill(accent)
                        .frame(width: max(6, geo.size.width * CGFloat(task.progress) / 100))
                }
            }
            .frame(height: 5)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(palette.bgSurface)
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(palette.borderSubtle, lineWidth: 1)
                )
        )
        .onTapGesture {
            store.selectedTaskForDetail = task
        }
    }

    // MARK: - 3. LỊCH (Graphical Calendar + Day Agenda)
    private var calendarModeView: some View {
        let dayTasks = filteredTasks.filter { Calendar.current.isDate($0.dueDate, inSameDayAs: selectedCalendarDate) }

        return ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                DatePicker("Chọn ngày", selection: $selectedCalendarDate, displayedComponents: [.date])
                    .datePickerStyle(.graphical)
                    .tint(palette.primary)
                    .wsCard(palette: palette, cornerRadius: 14, padding: 10)

                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text("Lịch ngày \(WSDateFmt.shortDate(selectedCalendarDate))")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(palette.textPrimary)
                        Spacer()
                        Text("\(dayTasks.count) việc")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(palette.textMuted)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)

                    Divider().overlay(palette.borderSubtle)

                    if dayTasks.isEmpty {
                        Text("Không có công việc nào đến hạn trong ngày này.")
                            .font(.system(size: 13))
                            .foregroundStyle(palette.textMuted)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 22)
                    } else {
                        ForEach(Array(dayTasks.enumerated()), id: \.element.id) { idx, task in
                            WSTaskRowItem(palette: palette, task: task, projects: projects, allTasks: tasks)
                            if idx < dayTasks.count - 1 {
                                Divider().overlay(palette.borderSubtle)
                            }
                        }
                    }
                }
                .wsCard(palette: palette, cornerRadius: 14, padding: 0)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 84)
        }
    }

    // MARK: - 4. GANTT (Timeline — matching frame_07)
    private var ganttModeView: some View {
        let totalDays = 42
        let cal = Calendar.current
        let anchor = cal.startOfDay(for: ganttAnchorDate)
        let todayOffset = cal.dateComponents([.day], from: anchor, to: cal.startOfDay(for: Date())).day ?? 14
        let dayW = ganttScale.dayWidth

        return VStack(spacing: 0) {
            HStack(spacing: 8) {
                ForEach(GanttScale.allCases, id: \.self) { sc in
                    Button(sc.rawValue) {
                        ganttScale = sc
                    }
                    .font(.system(size: 12, weight: ganttScale == sc ? .bold : .medium))
                    .foregroundStyle(ganttScale == sc ? .white : palette.textSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(ganttScale == sc ? palette.primary : palette.bgSubtle))
                    .buttonStyle(.plain)
                }

                Button("Về hôm nay") {
                    ganttAnchorDate = cal.date(byAdding: .day, value: -10, to: Date()) ?? Date()
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(palette.primary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 7).fill(palette.primarySoft))
                .buttonStyle(.plain)

                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)

            ScrollView([.horizontal, .vertical], showsIndicators: true) {
                VStack(alignment: .leading, spacing: 0) {
                    // Date Header Row
                    HStack(spacing: 0) {
                        Text("Công việc")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(palette.textSecondary)
                            .frame(width: 146, alignment: .leading)
                            .padding(.leading, 12)

                        ZStack(alignment: .leading) {
                            HStack(spacing: 0) {
                                ForEach(0..<totalDays, id: \.self) { offset in
                                    let d = cal.date(byAdding: .day, value: offset, to: anchor) ?? anchor
                                    let isToday = cal.isDateInToday(d)
                                    Text(offset % (ganttScale == .day ? 1 : 3) == 0 ? "\(cal.component(.day, from: d))" : "")
                                        .font(.system(size: 10.5, weight: isToday ? .bold : .medium))
                                        .foregroundStyle(isToday ? palette.primary : palette.textMuted)
                                        .frame(width: dayW, height: 28)
                                }
                            }
                        }
                    }
                    .background(palette.bgSubtle)

                    Divider().overlay(palette.borderSubtle)

                    // Task Gantt Bars
                    ForEach(filteredTasks) { task in
                        let startDiff = max(0, cal.dateComponents([.day], from: anchor, to: cal.startOfDay(for: task.startDate)).day ?? 0)
                        let endDiff = max(startDiff + 1, cal.dateComponents([.day], from: anchor, to: cal.startOfDay(for: task.dueDate)).day ?? (startDiff + 3))
                        let barX = CGFloat(startDiff) * dayW
                        let barW = max(dayW * 2.2, CGFloat(min(totalDays, endDiff) - startDiff) * dayW)
                        let barColor = ganttBarColor(for: task)

                        HStack(spacing: 0) {
                            Button {
                                store.selectedTaskForDetail = task
                            } label: {
                                Text(task.title)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(palette.textPrimary)
                                    .lineLimit(1)
                                    .frame(width: 146, alignment: .leading)
                                    .padding(.leading, 12)
                            }
                            .buttonStyle(.plain)

                            ZStack(alignment: .leading) {
                                // Today vertical marker
                                if todayOffset >= 0 && todayOffset < totalDays {
                                    Rectangle()
                                        .fill(palette.primary.opacity(0.45))
                                        .frame(width: 1.5, height: 38)
                                        .offset(x: CGFloat(todayOffset) * dayW + dayW / 2)
                                }

                                // Gantt Bar
                                Button {
                                    store.selectedTaskForDetail = task
                                } label: {
                                    ZStack(alignment: .leading) {
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .fill(barColor.opacity(0.24))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                                    .strokeBorder(barColor.opacity(0.75), lineWidth: 1)
                                            )

                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .fill(barColor)
                                            .frame(width: barW * CGFloat(task.progress) / 100)

                                        Text(task.title)
                                            .font(.system(size: 10.5, weight: .semibold))
                                            .foregroundStyle(task.progress > 45 ? .white : palette.textPrimary)
                                            .lineLimit(1)
                                            .padding(.horizontal, 6)
                                    }
                                    .frame(width: barW, height: 24)
                                    .offset(x: barX)
                                }
                                .buttonStyle(.plain)
                            }
                            .frame(width: CGFloat(totalDays) * dayW, height: 38, alignment: .leading)
                        }
                        .background(palette.bgSurface)

                        Divider().overlay(palette.borderSubtle)
                    }
                }
                .padding(.bottom, 84)
            }
        }
    }

    private func ganttBarColor(for task: WSTask) -> Color {
        if task.isCompleted { return palette.success }
        if task.isOverdue { return palette.danger }
        if task.status == .review { return palette.purple }
        return palette.primary
    }
}
