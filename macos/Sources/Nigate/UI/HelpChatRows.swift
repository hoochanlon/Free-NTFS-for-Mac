import SwiftUI

/// 只在换句、悬停和暂停状态变化时计时，不需要逐帧刷新。
struct HelpGlitchPlayback {
    static let interval: Duration = .milliseconds(1800)
    static let hoverLimit: Duration = .milliseconds(600)
    private(set) var beat = 0
    private var remaining = interval
    private var hoverBudget = hoverLimit
    private var hovering = false
    private var startedAt: ContinuousClock.Instant?

    var holding: Bool { hovering && hoverBudget > .zero }
    var deadline: ContinuousClock.Instant? {
        startedAt.map { $0 + (holding ? hoverBudget : remaining) }
    }

    mutating func setSuspended(_ suspended: Bool, at now: ContinuousClock.Instant = .now) {
        update(at: now)
        startedAt = suspended ? nil : now
    }

    mutating func setHovering(_ inside: Bool, at now: ContinuousClock.Instant = .now) {
        update(at: now)
        hovering = inside
    }

    mutating func update(at now: ContinuousClock.Instant = .now) {
        guard let start = startedAt else { return }
        var elapsed = start.duration(to: now)
        startedAt = now
        if holding {
            let held = min(elapsed, hoverBudget)
            hoverBudget -= held
            elapsed -= held
        }
        remaining -= elapsed
        if remaining <= .zero { advance() }
    }

    mutating func advance() {
        beat += 1
        remaining = Self.interval
        // 鼠标一直停在气泡上时，下一句不再自动暂停。
        hoverBudget = hovering ? .zero : Self.hoverLimit
    }
}

/// 两个气泡共用节拍，悬停只短暂留句，搜索时仍固定在命中行。
struct HelpChatRows<Row: View>: View {
    let messages: [HelpChatMessage]
    let blockID: Int
    let searching: Bool
    @ViewBuilder let row: (HelpChatMessage, Int, Bool) -> Row

    @Environment(\.controlActiveState) private var activeState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var playback = HelpGlitchPlayback()

    var body: some View {
        let cycles = messages.contains { $0.isGlitchBubble && $0.text.contains("\n") }
        let suspended = searching || activeState == .inactive || reduceMotion
        let paused = (cycles && suspended) || playback.holding
        let rows = VStack(spacing: 8) {
            ForEach(messages) { message in
                let content = row(message, playback.beat, paused)
                Group {
                    if message.isGlitchBubble {
                        let isRight = message.role == .glitchRight
                        // 先限定悬停区域，再撑满行宽，避免留白也让两边停顿。
                        content
                            .onHover { playback.setHovering($0) }
                            .padding(isRight ? .leading : .trailing, 40)
                            .frame(maxWidth: .infinity, alignment: isRight ? .trailing : .leading)
                    } else {
                        content
                    }
                }
                .id(HelpScrollTarget.fragment(blockID, .item(message.id)))
            }
        }
        if !cycles {
            rows
        } else if reduceMotion {
            // 关闭动效时可手动切句，避免一直停在开场乱码。
            rows.onTapGesture { if !searching { playback.advance() } }
        } else {
            let deadline = playback.deadline
            rows
                .onChange(of: suspended, initial: true) { _, value in
                    playback.setSuspended(value)
                }
                .onDisappear {
                    playback.setSuspended(true)
                    playback.setHovering(false)
                }
                .task(id: deadline) {
                    guard let deadline else { return }
                    do {
                        try await ContinuousClock().sleep(until: deadline)
                        try Task.checkCancellation()
                        playback.update()
                    } catch { return }
                }
        }
    }
}
