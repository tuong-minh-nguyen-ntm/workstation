import SwiftUI
import SwiftData

struct ProjectsView: View {
    @EnvironmentObject private var store: WorkstationStore

    let palette: WSPalette
    let projects: [WSProject]
    let tasks: [WSTask]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(projects.count) dự án trong không gian")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                    }
                    Spacer()
                    Button {
                        store.isShowingNewProjectSheet = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "plus")
                                .font(.system(size: 12, weight: .bold))
                            Text("Dự án mới")
                                .font(.system(size: 12.5, weight: .semibold))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(palette.primary))
                    }
                    .buttonStyle(.plain)
                }

                ForEach(projects) { project in
                    let pTasks = tasks.filter { $0.projectID == project.id }
                    let doneCount = pTasks.filter { $0.status == .done }.count
                    let openCount = pTasks.filter { !$0.isCompleted && $0.status != .cancelled }.count
                    let overdueCount = pTasks.filter(\.isOverdue).count
                    let prog = store.projectProgress(project, tasks: tasks)

                    Button {
                        store.selectedProjectFilter = project.id
                        store.selectedTab = .myTasks
                    } label: {
                        VStack(alignment: .leading, spacing: 11) {
                            HStack(spacing: 10) {
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(Color(hex: project.colorHex).opacity(0.15))
                                    .frame(width: 36, height: 36)
                                    .overlay(
                                        Image(systemName: "folder.fill")
                                            .font(.system(size: 15, weight: .semibold))
                                            .foregroundStyle(Color(hex: project.colorHex))
                                    )

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(project.name)
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundStyle(palette.textPrimary)
                                    Text("PM: \(project.managerName) · \(project.department)")
                                        .font(.system(size: 12))
                                        .foregroundStyle(palette.textSecondary)
                                }
                                Spacer()
                                Text("\(prog)%")
                                    .font(.system(size: 16, weight: .bold))
                                    .monospacedDigit()
                                    .foregroundStyle(Color(hex: project.colorHex))
                            }

                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(palette.bgSubtle)
                                    Capsule()
                                        .fill(Color(hex: project.colorHex))
                                        .frame(width: max(8, geo.size.width * CGFloat(prog) / 100))
                                }
                            }
                            .frame(height: 7)

                            HStack(spacing: 12) {
                                statLabel("Tổng: \(pTasks.count)", color: palette.textSecondary)
                                statLabel("Xong: \(doneCount)", color: palette.success)
                                statLabel("Mở: \(openCount)", color: palette.primary)
                                if overdueCount > 0 {
                                    statLabel("Trễ: \(overdueCount)", color: palette.danger)
                                }
                                Spacer()
                                Text("Hạn \(WSDateFmt.shortDate(project.dueDate))")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(palette.textMuted)
                            }
                        }
                        .wsCard(palette: palette, cornerRadius: 14, padding: 15)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 84)
        }
    }

    private func statLabel(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundStyle(color)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
    }
}
