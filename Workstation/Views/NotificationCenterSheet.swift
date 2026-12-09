import SwiftUI

struct NotificationCenterSheet: View {
    @EnvironmentObject private var store: WorkstationStore
    @ObservedObject private var notifManager = NotificationManager.shared
    @Environment(\.dismiss) private var dismiss

    let palette: WSPalette
    let tasks: [WSTask]

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    // Device & Permission Status Card
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 10) {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(notifManager.isAuthorized ? palette.successSoft : palette.warningSoft)
                                .frame(width: 40, height: 40)
                                .overlay(
                                    Image(systemName: notifManager.isAuthorized ? "bell.badge.fill" : "bell.slash.fill")
                                        .font(.system(size: 17, weight: .semibold))
                                        .foregroundStyle(notifManager.isAuthorized ? palette.success : palette.warning)
                                )

                            VStack(alignment: .leading, spacing: 2) {
                                Text(notifManager.authorizationStatusText)
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(palette.textPrimary)
                                Text("Thiết bị: \(notifManager.currentPlatformLabel)")
                                    .font(.system(size: 12))
                                    .foregroundStyle(palette.textSecondary)
                            }
                            Spacer()
                        }

                        HStack(spacing: 8) {
                            if !notifManager.isAuthorized {
                                Button {
                                    notifManager.requestAuthorization { granted in
                                        store.showToast(granted ? "Đã bật thông báo" : "Vui lòng bật trong Cài đặt hệ thống")
                                    }
                                } label: {
                                    Text("Cấp quyền thông báo")
                                        .font(.system(size: 13, weight: .semibold))
                                        .lineLimit(1)
                                        .fixedSize(horizontal: true, vertical: false)
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(RoundedRectangle(cornerRadius: 8).fill(palette.primary))
                                }
                                .buttonStyle(.plain)
                            }

                            Button {
                                notifManager.requestAuthorization { _ in
                                    notifManager.sendTestNotification { ok in
                                        store.showToast(ok ? "Thông báo thử sẽ hiện sau 2 giây" : "Không gửi được thông báo thử")
                                    }
                                }
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: "paperplane.fill")
                                        .font(.system(size: 11.5))
                                    Text("Thử thông báo (2s)")
                                        .font(.system(size: 13, weight: .semibold))
                                        .lineLimit(1)
                                        .fixedSize(horizontal: true, vertical: false)
                                }
                                .foregroundStyle(palette.primary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(RoundedRectangle(cornerRadius: 8).fill(palette.primarySoft))
                            }
                            .buttonStyle(.plain)

                            Spacer()
                        }
                    }
                    .wsCard(palette: palette, cornerRadius: 14, padding: 14)

                    // Multi-platform Notification Settings
                    VStack(alignment: .leading, spacing: 10) {
                        Toggle(isOn: $notifManager.timeSensitiveEnabled) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Thông báo ưu tiên cao (Time Sensitive)")
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundStyle(palette.textPrimary)
                                Text("Hiển thị nổi bật ngay cả khi bật chế độ Tập trung (Focus) trên iPhone, iPad & macOS.")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(palette.textSecondary)
                            }
                        }
                        .tint(palette.primary)
                        .onChange(of: notifManager.timeSensitiveEnabled) { _, _ in
                            notifManager.refreshNotificationQueue(with: tasks)
                        }

                        Divider().overlay(palette.borderSubtle)

                        HStack {
                            Text("Hàng đợi hệ thống: \(notifManager.scheduledCount)/\(NotificationManager.maxPendingNotifications)")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(palette.textSecondary)
                            Spacer()
                            Button("Đồng bộ lại") {
                                notifManager.refreshNotificationQueue(with: tasks)
                                store.showToast("Đã đồng bộ hàng đợi thông báo")
                            }
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(palette.primary)
                        }
                    }
                    .wsCard(palette: palette, cornerRadius: 14, padding: 14)

                    // Pending Notifications Queue
                    VStack(alignment: .leading, spacing: 0) {
                        HStack {
                            Text("Lịch thông báo sắp tới")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(palette.textPrimary)
                            Spacer()
                            Text("\(notifManager.pendingItems.count) mục")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(palette.textMuted)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)

                        Divider().overlay(palette.borderSubtle)

                        if notifManager.pendingItems.isEmpty {
                            Text("Chưa có thông báo nào trong hàng đợi. Hãy bật nhắc việc trong chi tiết công việc.")
                                .font(.system(size: 13))
                                .foregroundStyle(palette.textMuted)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 24)
                                .padding(.horizontal, 14)
                        } else {
                            ForEach(Array(notifManager.pendingItems.enumerated()), id: \.element.id) { idx, item in
                                HStack(spacing: 10) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(item.title)
                                            .font(.system(size: 13.5, weight: .semibold))
                                            .foregroundStyle(palette.textPrimary)
                                            .lineLimit(1)
                                        Text(item.body)
                                            .font(.system(size: 11.5))
                                            .foregroundStyle(palette.textSecondary)
                                            .lineLimit(1)
                                        if let date = item.triggerDate {
                                            Text("Báo lúc: \(WSDateFmt.timeAndDate(date))")
                                                .font(.system(size: 11, weight: .semibold))
                                                .foregroundStyle(palette.primary)
                                        }
                                    }
                                    Spacer()
                                    Button {
                                        notifManager.cancelNotification(identifier: item.id)
                                    } label: {
                                        Image(systemName: "bell.slash")
                                            .font(.system(size: 13))
                                            .foregroundStyle(palette.textMuted)
                                            .frame(width: 28, height: 28)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)

                                if idx < notifManager.pendingItems.count - 1 {
                                    Divider().overlay(palette.borderSubtle)
                                }
                            }
                        }
                    }
                    .wsCard(palette: palette, cornerRadius: 14, padding: 0)
                }
                .padding(16)
            }
            .background(palette.bgCanvas.ignoresSafeArea())
            .navigationTitle("Trung tâm Thông báo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Xong") { dismiss() }
                        .fontWeight(.bold)
                }
            }
            .onAppear {
                notifManager.refreshAuthorizationStatus()
                notifManager.updatePendingList()
            }
        }
    }
}
