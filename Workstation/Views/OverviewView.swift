import SwiftUI
import SwiftData

struct OverviewView: View {
    @EnvironmentObject private var store: WorkstationStore
    @Environment(\.modelContext) private var modelContext
    @ObservedObject private var syncService = WorkstationSyncService.shared

    let palette: WSPalette
    let projects: [WSProject]
    let tasks: [WSTask]
    let activities: [WSActivity]

    private var activeProjects: [WSProject] {
        projects.filter(\.isActive)
    }

    private var overdueTasks: [WSTask] {
        tasks.filter(\.isOverdue)
    }

    private var doneLast7Days: Int {
        let sevenDaysAgo = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        return tasks.filter { $0.status == .done && ($0.completedAt ?? $0.dueDate) >= sevenDaysAgo }.count
    }

    private var openTasksCount: Int {
        tasks.filter { !$0.isCompleted && $0.status != .cancelled }.count
    }

    private var avgProgress: Int {
        guard !activeProjects.isEmpty else { return 0 }
        let total = activeProjects.reduce(0) { $0 + store.projectProgress($1, tasks: tasks) }
        return Int(round(Double(total) / Double(activeProjects.count)))
    }

    private var dueWithin7Days: Int {
        let cal = Calendar.current
        let start = cal.startOfDay(for: Date())
        let end = cal.date(byAdding: .day, value: 7, to: start) ?? start
        return tasks.filter { !$0.isCompleted && $0.status != .cancelled && $0.dueDate >= start && $0.dueDate <= end }.count
    }

    private var reviewCount: Int {
        tasks.filter { $0.status == .review }.count
    }

    private var urgentAndDueList: [WSTask] {
        tasks
            .filter { !$0.isCompleted && $0.status != .cancelled }
            .sorted { $0.dueDate < $1.dueDate }
            .prefix(5)
            .map { $0 }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                headerRow
                liveSyncStatusBanner
                kpiGrid
                statusDonutCard
                weeklyBarChartCard
                activeProjectsCard
                dueSoonTasksCard
                recentActivityCard
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 84)
        }
    }

    private var headerRow: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Xin chào Minh — hôm nay \(WSDateFmt.shortDate(Date()))")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
            }
            Spacer()
            Button {
                store.defaultNewTaskStatus = .todo
                store.defaultNewTaskProjectID = nil
                store.isShowingNewTaskSheet = true
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .bold))
                    Text("Việc mới")
                        .font(.system(size: 12.5, weight: .semibold))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(palette.primary))
            }
            .buttonStyle(.plain)
        }
    }

    private var liveSyncStatusBanner: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(syncService.isConnected ? Color.green : Color.orange)
                .frame(width: 8, height: 8)
            VStack(alignment: .leading, spacing: 2) {
                Text(syncService.isConnected ? "Đã kết nối \(syncService.serverName)" : "Đang chờ kết nối AI Workroom")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(palette.textPrimary)
                Text(syncService.isConnected
                     ? "Tự động cập nhật tiến độ dự án mỗi 15 giây"
                     : (syncService.lastError ?? "Kiểm tra Wi-Fi LAN hoặc Tailscale"))
                    .font(.system(size: 11))
                    .foregroundStyle(palette.textSecondary)
            }
            Spacer()
            Button {
                Task { await syncService.syncNow(context: modelContext, store: store, silent: false) }
            } label: {
                HStack(spacing: 4) {
                    if syncService.isSyncing {
                        ProgressView().scaleEffect(0.7)
                    } else {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 11, weight: .bold))
                    }
                    Text("Đồng bộ")
                        .font(.system(size: 11.5, weight: .semibold))
                }
                .foregroundStyle(palette.primary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(palette.primary.opacity(0.12)))
            }
            .buttonStyle(.plain)
            .disabled(syncService.isSyncing)
        }
        .wsCard(palette: palette, cornerRadius: 12, padding: 12)
    }

    // MARK: - 8 KPI Cards (matching video Overview screen)
    private var kpiGrid: some View {
        let cols = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
        return LazyVGrid(columns: cols, spacing: 10) {
            kpiCard(icon: "folder.fill", iconBg: palette.primarySoft, iconFg: palette.primary, value: "\(activeProjects.count)", label: "Dự án đang chạy") {
                store.selectedTab = .projects
            }
            kpiCard(icon: "exclamationmark.triangle.fill", iconBg: palette.dangerSoft, iconFg: palette.danger, value: "\(overdueTasks.count)", label: "Việc quá hạn") {
                store.selectedTab = .myTasks
            }
            kpiCard(icon: "checkmark.circle.fill", iconBg: palette.successSoft, iconFg: palette.success, value: "\(doneLast7Days)", label: "Hoàn thành 7 ngày") {
                store.selectedTab = .reports
            }
            kpiCard(icon: "list.bullet.clipboard.fill", iconBg: palette.purpleSoft, iconFg: palette.purple, value: "\(openTasksCount)", label: "Việc đang mở") {
                store.selectedTab = .myTasks
            }

            compactMetricCard(title: "TIẾN ĐỘ TRUNG BÌNH", value: "\(avgProgress)%", sub: "Các dự án đang chạy", accent: palette.primary)
            compactMetricCard(title: "ĐẾN HẠN 7 NGÀY", value: "\(dueWithin7Days)", sub: "Cần xong tuần này", accent: palette.warning)
            compactMetricCard(title: "CHỜ DUYỆT", value: "\(reviewCount)", sub: "Việc chờ phê duyệt", accent: palette.purple)
            compactMetricCard(title: "ĐÚNG HẠN", value: "\(store.onTimeRate(tasks: tasks))%", sub: "Tỷ lệ hoàn thành", accent: palette.success)
        }
    }

    private func kpiCard(icon: String, iconBg: Color, iconFg: Color, value: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 11) {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(iconBg)
                    .frame(width: 36, height: 36)
                    .overlay(
                        Image(systemName: icon)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(iconFg)
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(value)
                        .font(.system(size: 20, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(palette.textPrimary)
                    Text(label)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                }
                Spacer(minLength: 0)
            }
            .wsCard(palette: palette, cornerRadius: 13, padding: 12)
        }
        .buttonStyle(.plain)
    }

    private func compactMetricCard(title: String, value: String, sub: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(title)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(palette.textMuted)
                    .lineLimit(1)
                Spacer()
                Text(value)
                    .font(.system(size: 16, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(accent)
            }
            Text(sub)
                .font(.system(size: 11.5))
                .foregroundStyle(palette.textSecondary)
                .lineLimit(1)
        }
        .wsCard(palette: palette, cornerRadius: 12, padding: 11)
    }

    // MARK: - Donut Chart: Việc theo trạng thái (matching frame_03)
    private var statusDonutCard: some View {
        let statuses: [(WSTaskStatus, Color)] = [
            (.todo, palette.textMuted),
            (.inProgress, palette.primary),
            (.review, palette.purple),
            (.done, palette.success),
            (.paused, palette.warning),
            (.cancelled, palette.danger)
        ]

        let segments = statuses.map { st, col in
            DonutSegment(label: st.rawValue, value: tasks.filter { $0.status == st }.count, color: col)
        }
        let total = max(1, tasks.count)

        return VStack(alignment: .leading, spacing: 14) {
            Text("Việc theo trạng thái")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(palette.textPrimary)

            HStack(spacing: 18) {
                DonutChartView(
                    segments: segments,
                    centerTitle: "\(tasks.count)",
                    centerSubtitle: "việc",
                    palette: palette,
                    lineWidth: 14
                )
                .frame(width: 108, height: 108)

                VStack(spacing: 7) {
                    ForEach(segments) { seg in
                        let pct = Int(round(Double(seg.value) / Double(total) * 100))
                        HStack(spacing: 7) {
                            Circle()
                                .fill(seg.color)
                                .frame(width: 7, height: 7)
                            Text(seg.label)
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(palette.textPrimary)
                            Spacer()
                            Text("\(seg.value)")
                                .font(.system(size: 12.5, weight: .bold))
                                .monospacedDigit()
                                .foregroundStyle(palette.textPrimary)
                            Text("\(pct)%")
                                .font(.system(size: 11.5))
                                .monospacedDigit()
                                .foregroundStyle(palette.textMuted)
                                .frame(width: 34, alignment: .trailing)
                        }
                    }
                }
            }
        }
        .wsCard(palette: palette, cornerRadius: 14, padding: 15)
    }

    // MARK: - Weekly Bar Chart (6 weeks)
    private var weeklyBarChartCard: some View {
        let weeks = buildWeeklyBars()
        let maxVal = max(1, weeks.map { max($0.due, $0.done) }.max() ?? 1)

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Việc theo tuần (6 tuần gần nhất)")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
                Spacer()
            }

            HStack(alignment: .bottom, spacing: 10) {
                ForEach(weeks, id: \.label) { wk in
                    VStack(spacing: 6) {
                        HStack(alignment: .bottom, spacing: 3) {
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(palette.primary.opacity(0.45))
                                .frame(width: 12, height: max(6, CGFloat(wk.due) / CGFloat(maxVal) * 76))

                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(palette.primary)
                                .frame(width: 12, height: max(6, CGFloat(wk.done) / CGFloat(maxVal) * 76))
                        }
                        .frame(height: 80, alignment: .bottom)

                        Text(wk.label)
                            .font(.system(size: 10.5, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(palette.textMuted)
                    }
                    .frame(maxWidth: .infinity)
                }
            }

            HStack(spacing: 14) {
                HStack(spacing: 5) {
                    RoundedRectangle(cornerRadius: 2).fill(palette.primary.opacity(0.45)).frame(width: 10, height: 10)
                    Text("Đến hạn").font(.system(size: 11.5)).foregroundStyle(palette.textSecondary)
                }
                HStack(spacing: 5) {
                    RoundedRectangle(cornerRadius: 2).fill(palette.primary).frame(width: 10, height: 10)
                    Text("Hoàn thành").font(.system(size: 11.5)).foregroundStyle(palette.textSecondary)
                }
            }
        }
        .wsCard(palette: palette, cornerRadius: 14, padding: 15)
    }

    private func buildWeeklyBars() -> [(label: String, due: Int, done: Int)] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        return (-4...1).map { weekOffset in
            let wkStart = cal.date(byAdding: .day, value: weekOffset * 7, to: today) ?? today
            let wkEnd = cal.date(byAdding: .day, value: 7, to: wkStart) ?? wkStart
            let due = tasks.filter { $0.dueDate >= wkStart && $0.dueDate < wkEnd }.count
            let done = tasks.filter { $0.status == .done && ($0.completedAt ?? $0.dueDate) >= wkStart && ($0.completedAt ?? $0.dueDate) < wkEnd }.count
            return (WSDateFmt.dayMonth(wkStart), due, done)
        }
    }

    // MARK: - Dự án đang chạy
    private var activeProjectsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Dự án đang chạy")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
                Spacer()
                Button("Xem tất cả") {
                    store.selectedTab = .projects
                }
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(palette.primary)
            }

            ForEach(activeProjects) { project in
                let prog = store.projectProgress(project, tasks: tasks)
                Button {
                    store.selectedProjectFilter = project.id
                    store.selectedTab = .myTasks
                } label: {
                    VStack(alignment: .leading, spacing: 7) {
                        HStack {
                            Text(project.name)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(palette.textPrimary)
                                .lineLimit(1)
                            Spacer()
                            Text("\(prog)%")
                                .font(.system(size: 13, weight: .bold))
                                .monospacedDigit()
                                .foregroundStyle(palette.primary)
                        }
                        HStack {
                            Text("PM: \(project.managerName) · Hạn \(WSDateFmt.shortDate(project.dueDate))")
                                .font(.system(size: 11.5))
                                .foregroundStyle(palette.textMuted)
                            Spacer()
                        }
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(palette.bgSubtle)
                                Capsule()
                                    .fill(Color(hex: project.colorHex))
                                    .frame(width: max(8, geo.size.width * CGFloat(prog) / 100))
                            }
                        }
                        .frame(height: 6)
                    }
                    .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
            }
        }
        .wsCard(palette: palette, cornerRadius: 14, padding: 15)
    }

    // MARK: - Việc sắp đến hạn / quá hạn
    private var dueSoonTasksCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Việc sắp đến hạn / quá hạn")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
                Spacer()
                Button("Xem tất cả") {
                    store.selectedTab = .myTasks
                }
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(palette.primary)
            }

            ForEach(Array(urgentAndDueList.enumerated()), id: \.element.id) { idx, task in
                Button {
                    store.selectedTaskForDetail = task
                } label: {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(task.title)
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(palette.textPrimary)
                                .lineLimit(1)
                            Text(store.breadcrumb(for: task, projects: projects))
                                .font(.system(size: 11.5))
                                .foregroundStyle(palette.textMuted)
                                .lineLimit(1)
                        }
                        Spacer()
                        Text(WSDateFmt.dueBadgeText(for: task))
                            .font(.system(size: 11, weight: .semibold))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .foregroundStyle(task.isOverdue ? palette.danger : (task.isDueToday ? palette.warning : palette.textSecondary))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                Capsule().fill(task.isOverdue ? palette.dangerSoft : (task.isDueToday ? palette.warningSoft : palette.bgSubtle))
                            )
                    }
                    .padding(.vertical, 4)
                }
                .buttonStyle(.plain)

                if idx < urgentAndDueList.count - 1 {
                    Divider().overlay(palette.borderSubtle)
                }
            }
        }
        .wsCard(palette: palette, cornerRadius: 14, padding: 15)
    }

    // MARK: - Hoạt động gần đây
    private var recentActivityCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Hoạt động gần đây")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(palette.textPrimary)

            ForEach(activities.prefix(4)) { act in
                HStack(alignment: .top, spacing: 10) {
                    Circle()
                        .fill(palette.primarySoft)
                        .frame(width: 30, height: 30)
                        .overlay(
                            Text(String(act.actorName.prefix(1)))
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundStyle(palette.primary)
                        )

                    VStack(alignment: .leading, spacing: 3) {
                        (Text(act.actorName).fontWeight(.semibold) + Text(" \(act.actionText) ") + Text(act.targetTitle).foregroundColor(palette.primary).fontWeight(.semibold))
                            .font(.system(size: 12.5))
                            .foregroundStyle(palette.textPrimary)

                        Text(act.message)
                            .font(.system(size: 12))
                            .foregroundStyle(palette.textSecondary)
                            .lineLimit(2)

                        Text(WSDateFmt.timeAndDate(act.timestamp))
                            .font(.system(size: 10.5))
                            .foregroundStyle(palette.textMuted)
                    }
                }
            }
        }
        .wsCard(palette: palette, cornerRadius: 14, padding: 15)
    }
}
