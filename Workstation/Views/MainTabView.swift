import SwiftUI
import SwiftData

struct MainTabView: View {
    @EnvironmentObject private var store: WorkstationStore
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase

    @Query(sort: \WSProject.dueDate, order: .forward) private var projects: [WSProject]
    @Query(sort: \WSTask.dueDate, order: .forward) private var tasks: [WSTask]
    @Query(sort: \WSActivity.timestamp, order: .reverse) private var activities: [WSActivity]

    @AppStorage("ws_theme_mode") private var themeModeRaw: String = WSThemeMode.light.rawValue
    @ObservedObject private var notifManager = NotificationManager.shared
    @State private var isShowingNotificationsSheet: Bool = false
    @Namespace private var tabNamespace

    private var isDark: Bool {
        themeModeRaw == WSThemeMode.dark.rawValue
    }

    private var palette: WSPalette {
        WSPalette(isDark: isDark)
    }

    private var myOpenCount: Int {
        tasks.filter { !$0.isCompleted && $0.status != .cancelled && ($0.isOverdue || $0.isDueToday) }.count
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            palette.bgCanvas
                .ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                if store.isSearchActive {
                    searchBar
                }
                Divider().overlay(palette.borderSubtle)

                Group {
                    switch store.selectedTab {
                    case .overview:
                        OverviewView(palette: palette, projects: projects, tasks: tasks, activities: activities)
                    case .myTasks:
                        MyTasksView(palette: palette, projects: projects, tasks: tasks)
                    case .reminders:
                        RemindersTabView(palette: palette, projects: projects, tasks: tasks)
                    case .projects:
                        ProjectsView(palette: palette, projects: projects, tasks: tasks)
                    case .reports:
                        ReportsView(palette: palette, projects: projects, tasks: tasks)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            bottomTabBar

            if let toast = store.toastMessage {
                Text(toast)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.bgCanvas)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(
                        Capsule()
                            .fill(palette.textPrimary)
                            .shadow(color: .black.opacity(0.16), radius: 10, y: 4)
                    )
                    .padding(.bottom, 74)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .onAppear {
            store.seedIfNeeded(context: modelContext, projects: projects, tasks: tasks)
            WorkstationSyncService.shared.startAutoSync(context: modelContext, store: store)
            NotificationManager.shared.requestAuthorization()
            NotificationManager.shared.onCompleteTaskFromNotification = { taskID in
                if let match = tasks.first(where: { $0.id == taskID }) {
                    store.updateStatus(match, to: .done, context: modelContext, allTasks: tasks)
                }
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                NotificationManager.shared.refreshAuthorizationStatus()
                NotificationManager.shared.refreshNotificationQueue(with: tasks)
                Task {
                    await WorkstationSyncService.shared.syncNow(context: modelContext, store: store, silent: true)
                }
            }
        }
        .sheet(isPresented: $isShowingNotificationsSheet) {
            NotificationCenterSheet(palette: palette, tasks: tasks)
        }
        .sheet(item: $store.selectedTaskForDetail) { task in
            TaskDetailSheet(
                palette: palette,
                task: task,
                projects: projects,
                allTasks: tasks,
                activities: activities
            )
        }
        .sheet(isPresented: $store.isShowingNewTaskSheet) {
            CreateTaskSheet(
                palette: palette,
                projects: projects,
                allTasks: tasks,
                defaultStatus: store.defaultNewTaskStatus,
                defaultProjectID: store.defaultNewTaskProjectID
            )
        }
        .sheet(isPresented: $store.isShowingNewProjectSheet) {
            CreateProjectSheet(palette: palette)
        }
    }

    // MARK: - Top Bar (matching iPhone screen in reference video)
    private var topBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(palette.primary)
                    .frame(width: 28, height: 28)
                    .overlay(
                        Image(systemName: "square.stack.3d.up.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                    )

                Text(store.selectedTab.title)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
                    .lineLimit(1)
            }

            Spacer()

            HStack(spacing: 4) {
                Circle()
                    .fill(palette.success)
                    .frame(width: 7, height: 7)
                Text("Đã đồng bộ")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(palette.success)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(Capsule().fill(palette.successSoft))

            Button {
                isShowingNotificationsSheet = true
            } label: {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: notifManager.isAuthorized ? "bell.fill" : "bell")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(notifManager.isAuthorized ? palette.primary : palette.textSecondary)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(palette.bgSubtle))

                    if notifManager.scheduledCount > 0 {
                        Circle()
                            .fill(palette.danger)
                            .frame(width: 8, height: 8)
                            .offset(x: 1, y: 1)
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Trung tâm Thông báo")

            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    store.isSearchActive.toggle()
                    if !store.isSearchActive { store.searchText = "" }
                }
            } label: {
                Image(systemName: store.isSearchActive ? "xmark" : "magnifyingglass")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(palette.textSecondary)
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(palette.bgSubtle))
            }
            .buttonStyle(.plain)

            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    themeModeRaw = isDark ? WSThemeMode.light.rawValue : WSThemeMode.dark.rawValue
                }
            } label: {
                Image(systemName: isDark ? "sun.max.fill" : "moon.fill")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(palette.textSecondary)
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(palette.bgSubtle))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Đổi giao diện Sáng Tối")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(palette.bgSurface)
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13))
                .foregroundStyle(palette.textMuted)
            TextField("Tìm dự án, công việc, người làm...", text: $store.searchText)
                .font(.system(size: 14))
                .foregroundStyle(palette.textPrimary)
            if !store.searchText.isEmpty {
                Button {
                    store.searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(palette.textMuted)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(palette.bgSubtle)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .background(palette.bgSurface)
    }

    // MARK: - 5-Tab Bottom Bar (matching the iPhone UI in video frame_09)
    private var bottomTabBar: some View {
        HStack(spacing: 2) {
            ForEach(WorkstationTab.allCases) { tab in
                let active = store.selectedTab == tab
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                        store.selectedTab = tab
                    }
                } label: {
                    VStack(spacing: 3) {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: active ? tab.activeIcon : tab.icon)
                                .font(.system(size: 17, weight: .semibold))
                                .padding(.horizontal, 8)

                            if tab == .myTasks && myOpenCount > 0 {
                                Text("\(myOpenCount)")
                                    .font(.system(size: 9.5, weight: .bold))
                                    .monospacedDigit()
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 4.5)
                                    .padding(.vertical, 1)
                                    .background(Capsule().fill(palette.danger))
                                    .offset(x: 4, y: -5)
                            }
                        }

                        Text(tab.title)
                            .font(.system(size: 10.5, weight: active ? .bold : .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .foregroundStyle(active ? palette.primary : palette.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 4)
        .padding(.bottom, 4)
        .background(
            palette.bgSurface
                .overlay(alignment: .top) {
                    Divider().overlay(palette.borderSubtle)
                }
                .ignoresSafeArea(edges: .bottom)
        )
    }
}
