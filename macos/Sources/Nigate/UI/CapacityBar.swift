import SwiftUI

/// 不用系统 ProgressView。切换 NSApp.appearance 会清掉它的 tint，而且不会再设回来。
struct CapacityBar: View {
    let capacity: Capacity
    var height: CGFloat = 4
    var activity: DiskActivityKind = .idle

    var body: some View {
        let fraction = min(1, max(0, Double(capacity.used) / Double(max(capacity.total, 1))))
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.12))
                Capsule()
                    .fill(fill)
                    .frame(width: geo.size.width * fraction)
            }
        }
        .frame(height: height)
        .accessibilityElement()
        .accessibilityValue(Text(capacity.usedPercentLabel))
    }

    private var fill: Color {
        if activity == .deleting { return Palette.error }
        switch capacity.fillLevel {
        case .normal: return Palette.accent
        case .warning: return Palette.warning
        case .critical: return Palette.error
        }
    }
}
