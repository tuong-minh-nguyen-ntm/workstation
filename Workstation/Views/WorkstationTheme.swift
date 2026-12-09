import SwiftUI

struct WSPalette {
    let isDark: Bool

    // Video-inspired Workstation palette: crisp sky-slate light mode + deep navy-slate dark mode
    var bgCanvas: Color {
        isDark ? Color(hex: "0B1120") : Color(hex: "F4F6FA")
    }

    var bgSurface: Color {
        isDark ? Color(hex: "141D2F") : Color.white
    }

    var bgSubtle: Color {
        isDark ? Color(hex: "1E293B") : Color(hex: "EEF2F7")
    }

    var textPrimary: Color {
        isDark ? Color(hex: "F8FAFC") : Color(hex: "0F172A")
    }

    var textSecondary: Color {
        isDark ? Color(hex: "94A3B8") : Color(hex: "475569")
    }

    var textMuted: Color {
        isDark ? Color(hex: "64748B") : Color(hex: "64748B")
    }

    var borderSubtle: Color {
        isDark ? Color.white.opacity(0.08) : Color(hex: "0F172A").opacity(0.07)
    }

    var borderStrong: Color {
        isDark ? Color.white.opacity(0.15) : Color(hex: "0F172A").opacity(0.13)
    }

    // Signature Royal Blue from the video
    var primary: Color {
        isDark ? Color(hex: "3B82F6") : Color(hex: "2563EB")
    }

    var primarySoft: Color {
        isDark ? Color(hex: "3B82F6").opacity(0.18) : Color(hex: "2563EB").opacity(0.10)
    }

    // Status & Semantic colors matching the video charts/pills
    var success: Color {
        isDark ? Color(hex: "34D399") : Color(hex: "16A34A")
    }

    var successSoft: Color {
        isDark ? Color(hex: "34D399").opacity(0.16) : Color(hex: "16A34A").opacity(0.11)
    }

    var danger: Color {
        isDark ? Color(hex: "F87171") : Color(hex: "DC2626")
    }

    var dangerSoft: Color {
        isDark ? Color(hex: "F87171").opacity(0.16) : Color(hex: "DC2626").opacity(0.10)
    }

    var warning: Color {
        isDark ? Color(hex: "FBBF24") : Color(hex: "D97706")
    }

    var warningSoft: Color {
        isDark ? Color(hex: "FBBF24").opacity(0.16) : Color(hex: "D97706").opacity(0.12)
    }

    var purple: Color {
        isDark ? Color(hex: "A78BFA") : Color(hex: "7C3AED")
    }

    var purpleSoft: Color {
        isDark ? Color(hex: "A78BFA").opacity(0.18) : Color(hex: "7C3AED").opacity(0.11)
    }

    func statusColor(_ status: WSTaskStatus) -> (bg: Color, fg: Color) {
        switch status {
        case .todo:
            return (bgSubtle, textSecondary)
        case .inProgress:
            return (primarySoft, primary)
        case .review:
            return (purpleSoft, purple)
        case .done:
            return (successSoft, success)
        case .paused:
            return (warningSoft, warning)
        case .cancelled:
            return (dangerSoft, danger)
        }
    }

    func priorityColor(_ priority: WSTaskPriority) -> Color {
        switch priority {
        case .urgent: return danger
        case .high: return warning
        case .medium: return primary
        case .low: return textMuted
        }
    }
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: UInt64
        switch cleaned.count {
        case 6:
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (37, 99, 235)
        }
        self.init(.sRGB, red: Double(r) / 255, green: Double(g) / 255, blue: Double(b) / 255, opacity: 1)
    }
}

struct WSCardModifier: ViewModifier {
    let palette: WSPalette
    var cornerRadius: CGFloat = 14
    var padding: CGFloat = 14

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(palette.bgSurface)
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(palette.borderSubtle, lineWidth: 1)
                    )
                    .shadow(color: Color.black.opacity(palette.isDark ? 0.22 : 0.03), radius: 8, y: 2)
            )
    }
}

extension View {
    func wsCard(palette: WSPalette, cornerRadius: CGFloat = 14, padding: CGFloat = 14) -> some View {
        modifier(WSCardModifier(palette: palette, cornerRadius: cornerRadius, padding: padding))
    }
}

// MARK: - Smooth Swipe-Left-To-Delete Wrapper
struct SwipeToDeleteRow<Content: View>: View {
    let palette: WSPalette
    let onDelete: () -> Void
    @ViewBuilder let content: () -> Content

    @State private var offsetX: CGFloat = 0
    @GestureState private var dragX: CGFloat = 0
    private let revealWidth: CGFloat = 78

    var body: some View {
        ZStack(alignment: .trailing) {
            if (offsetX + dragX) < -4 {
                HStack {
                    Spacer()
                    Button(role: .destructive) {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            offsetX = 0
                            onDelete()
                        }
                    } label: {
                        VStack(spacing: 3) {
                            Image(systemName: "trash.fill")
                                .font(.system(size: 13.5, weight: .semibold))
                            Text("Xoá")
                                .font(.system(size: 11.5, weight: .bold))
                                .lineLimit(1)
                        }
                        .foregroundStyle(.white)
                        .frame(width: revealWidth)
                        .frame(maxHeight: .infinity)
                        .background(palette.danger)
                    }
                    .buttonStyle(.plain)
                }
            }

            content()
                .background(palette.bgSurface)
                .offset(x: min(0, max(-revealWidth - 18, offsetX + dragX)))
                .simultaneousGesture(
                    DragGesture(minimumDistance: 20, coordinateSpace: .local)
                        .updating($dragX) { value, state, _ in
                            if abs(value.translation.width) > abs(value.translation.height) * 1.4 {
                                state = value.translation.width
                            }
                        }
                        .onEnded { value in
                            guard abs(value.translation.width) > abs(value.translation.height) * 1.4 else { return }
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                offsetX = (offsetX + value.translation.width) < -revealWidth * 0.55 ? -revealWidth : 0
                            }
                        }
                )
        }
        .clipped()
    }
}

// MARK: - Reusable Status Pill & Donut Chart
struct StatusPillView: View {
    let palette: WSPalette
    let status: WSTaskStatus

    var body: some View {
        let style = palette.statusColor(status)
        HStack(spacing: 4) {
            Circle()
                .fill(style.fg)
                .frame(width: 6, height: 6)
            Text(status.rawValue)
                .font(.system(size: 11, weight: .semibold))
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
        }
        .foregroundStyle(style.fg)
        .padding(.horizontal, 7)
        .padding(.vertical, 3.5)
        .background(Capsule().fill(style.bg))
    }
}

struct DonutSegment: Identifiable {
    let id = UUID()
    let label: String
    let value: Int
    let color: Color
}

struct DonutChartView: View {
    let segments: [DonutSegment]
    let centerTitle: String
    let centerSubtitle: String
    let palette: WSPalette
    var lineWidth: CGFloat = 14

    private var total: Double {
        max(1, Double(segments.reduce(0) { $0 + $1.value }))
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(palette.bgSubtle, lineWidth: lineWidth)

            ForEach(Array(slices().enumerated()), id: \.offset) { _, slice in
                Circle()
                    .trim(from: slice.start, to: slice.end)
                    .stroke(slice.color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))
                    .rotationEffect(.degrees(-90))
            }

            VStack(spacing: 1) {
                Text(centerTitle)
                    .font(.system(size: 19, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(palette.textPrimary)
                Text(centerSubtitle)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(palette.textMuted)
            }
        }
    }

    private func slices() -> [(start: CGFloat, end: CGFloat, color: Color)] {
        var result: [(CGFloat, CGFloat, Color)] = []
        var cursor: Double = 0
        for seg in segments where seg.value > 0 {
            let fraction = Double(seg.value) / total
            let start = CGFloat(cursor)
            let end = CGFloat(cursor + fraction)
            result.append((start, end, seg.color))
            cursor += fraction
        }
        return result
    }
}

// MARK: - Vietnamese Date Helpers
enum WSDateFmt {
    static func shortDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "dd/MM/yyyy"
        return f.string(from: date)
    }

    static func dayMonth(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "dd/MM"
        return f.string(from: date)
    }

    static func monthYearGroup(_ date: Date) -> String {
        let cal = Calendar.current
        let m = cal.component(.month, from: date)
        let y = cal.component(.year, from: date)
        return "Tháng \(String(format: "%02d", m))/\(y)"
    }

    static func dueBadgeText(for task: WSTask) -> String {
        if task.isOverdue {
            return "Quá hạn \(task.overdueDays) ngày"
        }
        if Calendar.current.isDateInToday(task.dueDate) {
            return "Hôm nay"
        }
        if Calendar.current.isDateInTomorrow(task.dueDate) {
            return "Ngày mai"
        }
        return shortDate(task.dueDate)
    }

    static func timeAndDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm dd/MM/yyyy"
        return f.string(from: date)
    }
}
