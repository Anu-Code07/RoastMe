import SwiftUI

enum Theme {
    static let red = Color(hex: 0xFF2D55)
    static let acid = Color(hex: 0xE8FF00)
    static let orange = Color(hex: 0xFF8A00)
    static let purple = Color(hex: 0xB026FF)
    static let nightBlue = Color(hex: 0x3D6BFF)
    static let cyan = Color(hex: 0x00F0FF)
    static let green = Color(hex: 0x2BFF88)
    static let spring = Animation.spring(response: 0.4, dampingFraction: 0.7)

    static func display(_ size: CGFloat) -> Font {
        .system(size: size, weight: .black).width(.expanded)
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

/// Cheap deterministic noise for flicker/jitter, so motion doesn't depend on @State churn.
func noise(_ n: Int) -> Double {
    var x = UInt64(bitPattern: Int64(n)) &* 0x9E3779B97F4A7C15
    x ^= x >> 31
    x = x &* 0xBF58476D1CE4E5B9
    x ^= x >> 29
    return Double(x % 10_000) / 10_000
}

// MARK: - Neon glow

extension View {
    /// Layered red-style glow: radius 8 / 16 / 32.
    func neon(_ color: Color, intensity: Double = 1) -> some View {
        shadow(color: color.opacity(0.9 * intensity), radius: 8)
            .shadow(color: color.opacity(0.6 * intensity), radius: 16)
            .shadow(color: color.opacity(0.4 * intensity), radius: 32)
    }
}

// MARK: - Stage background: black, breathing spotlight, film grain, stars at night

struct Stage: View {
    var tier: Tier
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var breathe = false

    var body: some View {
        ZStack {
            Color.black
            if tier == .night {
                LinearGradient(colors: [Color(hex: 0x050B2E), .black], startPoint: .top, endPoint: .bottom)
                Starfield()
            }
            RadialGradient(
                colors: [tier.color.opacity(0.28), Color.white.opacity(0.04), .clear],
                center: .top, startRadius: 0, endRadius: 520
            )
            .scaleEffect(breathe ? 1.08 : 1, anchor: .top)
            .animation(reduceMotion ? nil : .easeInOut(duration: 4).repeatForever(autoreverses: true), value: breathe)
            Grain()
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .onAppear { breathe = true }
        .animation(Theme.spring, value: tier)
    }
}

struct Grain: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 24, paused: reduceMotion)) { context in
            Canvas { ctx, size in
                let frame = Int(context.date.timeIntervalSinceReferenceDate * 24)
                for i in 0..<2200 {
                    let x = noise(frame &* 7919 &+ i) * size.width
                    let y = noise(frame &* 104_729 &+ i &* 31) * size.height
                    ctx.fill(Path(CGRect(x: x, y: y, width: 1.5, height: 1.5)), with: .color(.white))
                }
            }
        }
        .opacity(0.04)
    }
}

struct Starfield: View {
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 15)) { context in
            Canvas { ctx, size in
                let t = context.date.timeIntervalSinceReferenceDate
                for i in 0..<90 {
                    let x = noise(i &* 13) * size.width
                    let y = noise(i &* 29 &+ 7) * size.height * 0.75
                    let r = 0.6 + noise(i &* 3) * 1.6
                    let twinkle = 0.35 + 0.65 * (0.5 + 0.5 * sin(t * (0.8 + noise(i) * 2) + Double(i)))
                    ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r * 2, height: r * 2)), with: .color(.white.opacity(twinkle)))
                }
            }
        }
    }
}

// MARK: - Effects

/// Horizontal screen shake. Animate `shakes` from n to n+1.
struct ShakeEffect: GeometryEffect {
    var shakes: CGFloat
    var amplitude: CGFloat = 14
    var animatableData: CGFloat {
        get { shakes }
        set { shakes = newValue }
    }
    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: amplitude * sin(shakes * .pi * 8), y: 0))
    }
}

/// RGB-split glitch: red/cyan copies jittering behind the white original.
struct Glitch: ViewModifier {
    var active: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if active && !reduceMotion {
            TimelineView(.animation(minimumInterval: 1 / 15)) { context in
                let f = Int(context.date.timeIntervalSinceReferenceDate * 15)
                let burst = noise(f / 4) > 0.7 ? 3.0 : 1.0
                ZStack {
                    content.colorMultiply(Theme.red).offset(x: (noise(f) - 0.5) * 8 * burst, y: (noise(f &+ 1) - 0.5) * 3)
                        .blendMode(.screen)
                    content.colorMultiply(Theme.cyan).offset(x: (noise(f &+ 2) - 0.5) * 8 * burst, y: (noise(f &+ 3) - 0.5) * 3)
                        .blendMode(.screen)
                    content.offset(x: noise(f &+ 4) > 0.92 ? 4 : 0)
                }
            }
        } else {
            content
        }
    }
}

/// Random ±2° tilt that hops every ~1.5s (unhinged cards).
struct Tilt: ViewModifier {
    var active: Bool
    var seed: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if active && !reduceMotion {
            TimelineView(.periodic(from: .now, by: 1.5)) { context in
                let step = Int(context.date.timeIntervalSinceReferenceDate / 1.5)
                content
                    .rotationEffect(.degrees((noise(step &* 17 &+ seed) - 0.5) * 4))
                    .animation(Theme.spring, value: step)
            }
        } else {
            content
        }
    }
}

extension View {
    func glitch(_ active: Bool) -> some View { modifier(Glitch(active: active)) }
    func tilt(_ active: Bool, seed: Int = 0) -> some View { modifier(Tilt(active: active, seed: seed)) }
}

// MARK: - Flow layout for word-by-word text

struct FlowLayout: Layout {
    var spacing: CGFloat = 10
    var lineSpacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(width: proposal.width ?? .infinity, subviews: subviews)
        let height = rows.map(\.height).reduce(0, +) + lineSpacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: proposal.width ?? rows.map(\.width).max() ?? 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(width: bounds.width, subviews: subviews) {
            var x = bounds.midX - row.width / 2
            for index in row.indices {
                let proposal = ProposedViewSize(width: bounds.width, height: nil)
                let size = subviews[index].sizeThatFits(proposal)
                subviews[index].place(at: CGPoint(x: x, y: y + (row.height - size.height) / 2), proposal: proposal)
                x += size.width + spacing
            }
            y += row.height + lineSpacing
        }
    }

    private struct Row { var indices: [Int] = []; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func rows(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows = [Row()]
        for (index, subview) in subviews.enumerated() {
            let size = subview.sizeThatFits(ProposedViewSize(width: width, height: nil))
            let extra = rows[rows.count - 1].indices.isEmpty ? size.width : size.width + spacing
            if rows[rows.count - 1].width + extra > width, !rows[rows.count - 1].indices.isEmpty {
                rows.append(Row())
            }
            let isFirst = rows[rows.count - 1].indices.isEmpty
            rows[rows.count - 1].indices.append(index)
            rows[rows.count - 1].width += isFirst ? size.width : size.width + spacing
            rows[rows.count - 1].height = max(rows[rows.count - 1].height, size.height)
        }
        return rows
    }
}
