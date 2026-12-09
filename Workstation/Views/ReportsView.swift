import SwiftUI

struct ReportsView: View {
    @EnvironmentObject private var store: WorkstationStore

    let palette: WSPalette
    let projects: [WSProject]
    let tasks: [WSTask]

    private var doneCount: Int {
        tasks.filter { $0.status == .done }.count
    }

    private var overdueCount: Int {
        tasks.filter(\.isOverdue).count
    }

    private var onTimeRate: Int {
        store.onTimeRate(tasks: tasks)
    }

    private var csvExportString: String {
        store.generateCSV(tasks: tasks, projects: projects)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                headerRow
                kpiRow
                onTimeDonutCard
                attentionCard
                byProjectTableCard
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 84)
        }
    }

    private var headerRow: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Tổng hợp tiến độ tự động")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
            }
            Spacer()
            ShareLink(item: csvExportString, subject: Text("Báo cáo Workstation")) {
                HStack(spacing: 5) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 12, weight: .semibold))
                    Text("Xuất CSV")
                        .font(.system(size: 12.5, weight: .semibold))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
                .foregroundStyle(palette.textPrimary)
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(palette.bgSurface)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(palette.borderStrong, lineWidth: 1)
                        )
                )
            }
        }
    }

    // MARK: - 4 KPI Cards (matching frame_02)
    private var kpiRow: some View {
        let cols = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
        return LazyVGrid(columns: cols, spacing: 10) {
            reportKpi(icon: "plus.circle.fill", tint: palette.primary, value: "\(tasks.count)", label: "Việc tạo mới")
            reportKpi(icon: "checkmark.circle.fill", tint: palette.success, value: "\(doneCount)", label: "Việc hoàn thành")
            reportKpi(icon: "clock.badge.checkmark.fill", tint: palette.success, value: "\(onTimeRate)%", label: "Hoàn thành đúng hạn")
            reportKpi(icon: "exclamationmark.triangle.fill", tint: palette.danger, value: "\(overdueCount)", label: "Đang quá hạn")
        }
    }

    private func reportKpi(icon: String, tint: Color, value: String, label: String) -> some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(tint.opacity(0.14))
                .frame(width: 34, height: 34)
                .overlay(
                    Image(systemName: icon)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(tint)
                )
            VStack(alignment: .leading, spacing: 2) {
                Text(value)
                    .font(.system(size: 19, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(palette.textPrimary)
                Text(label)
                    .font(.system(size: 11.5))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .wsCard(palette: palette, cornerRadius: 13, padding: 12)
    }

    // MARK: - On-time Donut Chart (matching frame_02)
    private var onTimeDonutCard: some View {
        let lateCount = max(0, doneCount - Int(round(Double(doneCount) * Double(onTimeRate) / 100.0)))
        let onTimeCount = max(0, doneCount - lateCount)
        let segments = [
            DonutSegment(label: "Đúng hạn", value: max(onTimeCount, doneCount == 0 ? 1 : 0), color: palette.primary),
            DonutSegment(label: "Hoàn thành trễ", value: lateCount, color: palette.danger)
        ]

        return VStack(alignment: .leading, spacing: 12) {
            Text("Tỷ lệ hoàn thành đúng hạn")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(palette.textPrimary)

            HStack(spacing: 20) {
                DonutChartView(
                    segments: segments,
                    centerTitle: "\(onTimeRate)%",
                    centerSubtitle: "Đúng hạn",
                    palette: palette,
                    lineWidth: 13
                )
                .frame(width: 96, height: 96)

                VStack(spacing: 10) {
                    HStack {
                        Circle().fill(palette.primary).frame(width: 8, height: 8)
                        Text("Đúng hạn").font(.system(size: 13)).foregroundStyle(palette.textPrimary)
                        Spacer()
                        Text("\(onTimeCount) (\(onTimeRate)%)")
                            .font(.system(size: 13, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(palette.textPrimary)
                    }
                    HStack {
                        Circle().fill(palette.danger).frame(width: 8, height: 8)
                        Text("Hoàn thành trễ").font(.system(size: 13)).foregroundStyle(palette.textPrimary)
                        Spacer()
                        Text("\(lateCount) (\(100 - onTimeRate)%)")
                            .font(.system(size: 13, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(palette.textSecondary)
                    }
                }
            }
        }
        .wsCard(palette: palette, cornerRadius: 14, padding: 15)
    }

    // MARK: - Điểm cần chú ý
    private var attentionCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Điểm cần chú ý")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(palette.textPrimary)

            VStack(alignment: .leading, spacing: 3) {
                Text("\(overdueCount) công việc đang quá hạn")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundStyle(overdueCount > 0 ? palette.danger : palette.success)
                Text(overdueCount > 0 ? "Rà soát thời hạn và người phụ trách ngay." : "Mọi công việc đều đang đúng tiến độ.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(palette.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(11)
            .background(RoundedRectangle(cornerRadius: 10).fill(palette.bgSubtle))

            VStack(alignment: .leading, spacing: 3) {
                Text("\(tasks.count) công việc trong kỳ")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
                Text("\(doneCount) công việc đã hoàn thành · \(tasks.count - doneCount) việc đang mở.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(palette.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(11)
            .background(RoundedRectangle(cornerRadius: 10).fill(palette.bgSubtle))
        }
        .wsCard(palette: palette, cornerRadius: 14, padding: 15)
    }

    // MARK: - Theo dự án Table (matching frame_02)
    private var byProjectTableCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Theo dự án")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(palette.textPrimary)

            ForEach(Array(projects.enumerated()), id: \.element.id) { idx, proj in
                let pTasks = tasks.filter { $0.projectID == proj.id }
                let done = pTasks.filter { $0.status == .done }.count
                let open = pTasks.filter { !$0.isCompleted && $0.status != .cancelled }.count
                let late = pTasks.filter(\.isOverdue).count
                let prog = store.projectProgress(proj, tasks: tasks)

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(proj.name)
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(palette.textPrimary)
                            .lineLimit(1)
                        Spacer()
                        Text("\(prog)%")
                            .font(.system(size: 12.5, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(palette.primary)
                    }

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(palette.bgSubtle)
                            Capsule()
                                .fill(Color(hex: proj.colorHex))
                                .frame(width: max(6, geo.size.width * CGFloat(prog) / 100))
                        }
                    }
                    .frame(height: 6)

                    HStack(spacing: 12) {
                        Text("Tổng: \(pTasks.count)").font(.system(size: 11.5)).foregroundStyle(palette.textSecondary)
                        Text("Xong: \(done)").font(.system(size: 11.5, weight: .semibold)).foregroundStyle(palette.success)
                        Text("Mở: \(open)").font(.system(size: 11.5)).foregroundStyle(palette.primary)
                        Spacer()
                        if late > 0 {
                            Text("Quá hạn: \(late)").font(.system(size: 11.5, weight: .bold)).foregroundStyle(palette.danger)
                        }
                    }
                }
                .padding(.vertical, 4)

                if idx < projects.count - 1 {
                    Divider().overlay(palette.borderSubtle)
                }
            }
        }
        .wsCard(palette: palette, cornerRadius: 14, padding: 15)
    }
}
