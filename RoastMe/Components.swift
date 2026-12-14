import SwiftUI

/// Giant flickering neon number. Shakes constantly when unhinged.
struct NeonCount: View {
    var value: Int
    var tier: Tier
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let f = Int(t * 30)
            let shaking = tier == .unhinged && !reduceMotion
            Text("\(value)")
                .font(Theme.display(value >= 100 ? 120 : 150))
                .tracking(-1)
                .monospacedDigit()
                .foregroundStyle(Theme.red)
                .neon(Theme.red)
                .offset(x: shaking ? (noise(f) - 0.5) * 5 : 0, y: shaking ? (noise(f &+ 99) - 0.5) * 5 : 0)
                .glitch(tier == .unhinged)
                .contentTransition(.numericText(value: Double(value)))
                .animation(Theme.spring, value: value)
        }
        .accessibilityLabel("\(value) opens today")
    }
}

/// LEFT vs WENT IN fight card.
struct FightCard: View {
    var left: Int
    var wentIn: Int
    var unhinged: Bool

    var body: some View {
        HStack(spacing: 0) {
            corner(title: "LEFT", value: left, color: Theme.green, seed: 1)
            Text("VS")
                .font(Theme.display(22))
                .foregroundStyle(Theme.acid)
                .neon(Theme.acid, intensity: 0.6)
                .frame(width: 56)
                .glitch(unhinged)
            corner(title: "WENT IN", value: wentIn, color: Theme.red, seed: 2)
        }
    }

    private func corner(title: String, value: Int, color: Color, seed: Int) -> some View {
        VStack(spacing: 4) {
            Text("\(value)")
                .font(Theme.display(44))
                .foregroundStyle(color)
                .neon(color, intensity: 0.5)
                .contentTransition(.numericText(value: Double(value)))
            Text(title)
                .font(.caption.weight(.heavy))
                .tracking(2)
                .foregroundStyle(.white.opacity(0.7))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .background(Color.white.opacity(0.05), in: .rect(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(color.opacity(0.5), lineWidth: 1))
        .tilt(unhinged, seed: seed)
    }
}

/// Hold to roast: fills with fire, haptics ramp up, releases with a heavy thump.
struct HoldToRoastButton: View {
    var action: () -> Void
    private let duration = 1.1
    @State private var progress: CGFloat = 0
    @State private var ramp: Task<Void, Never>?
    @State private var fired = 0

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.06))
                Capsule()
                    .fill(LinearGradient(colors: [Theme.acid, Theme.orange, Theme.red], startPoint: .leading, endPoint: .trailing))
                    .frame(width: geo.size.width * progress)
                    .neon(Theme.orange, intensity: progress)
                HStack(spacing: 10) {
                    Image(systemName: "flame.fill")
                    Text(progress > 0 ? "KEEP HOLDING…" : "HOLD TO ROAST")
                }
                .font(Theme.display(17))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
            }
            .overlay(Capsule().stroke(Theme.red.opacity(0.7), lineWidth: 1.5))
        }
        .frame(height: 64)
        .contentShape(Capsule())
        .onLongPressGesture(minimumDuration: duration, maximumDistance: 60) {
            ramp?.cancel()
            fired += 1
            withAnimation(Theme.spring) { progress = 0 }
            action()
        } onPressingChanged: { pressing in
            if pressing {
                withAnimation(.easeIn(duration: duration)) { progress = 1 }
                ramp = Task { await rampHaptics() }
            } else {
                ramp?.cancel()
                withAnimation(Theme.spring) { progress = 0 }
            }
        }
        .sensoryFeedback(.impact(weight: .heavy, intensity: 1), trigger: fired)
        .accessibilityLabel("Hold to play a test roast")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { action() }
    }

    private func rampHaptics() async {
        let generator = UIImpactFeedbackGenerator(style: .rigid)
        generator.prepare()
        var interval = 0.16
        var intensity: CGFloat = 0.3
        while !Task.isCancelled {
            generator.impactOccurred(intensity: intensity)
            try? await Task.sleep(for: .seconds(interval))
            interval = max(0.04, interval * 0.8)
            intensity = min(1, intensity + 0.1)
        }
    }
}

/// Animated bars that pulse while the voice plays.
struct SoundWave: View {
    var active: Bool
    var color: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !active || reduceMotion)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            HStack(alignment: .center, spacing: 5) {
                ForEach(0..<15, id: \.self) { i in
                    Capsule()
                        .fill(color)
                        .frame(width: 5, height: barHeight(i, t))
                }
            }
            .frame(height: 56)
            .neon(color, intensity: active ? 0.7 : 0.2)
            .animation(.spring(response: 0.15, dampingFraction: 0.6), value: active)
        }
        .accessibilityHidden(true)
    }

    private func barHeight(_ i: Int, _ t: TimeInterval) -> CGFloat {
        guard active else { return 6 }
        let speed: Double = 7 + Double(i % 5) * 1.7
        let wobble: Double = 0.5 + 0.5 * sin(t * speed + Double(i) * 0.9)
        let jitter: Double = noise(Int(t * 12) &* 31 &+ i)
        return CGFloat(8 + 46 * (0.6 * wobble + 0.4 * jitter))
    }
}

/// Pulsing glowing primary button.
struct GlowButton: View {
    var title: String
    var color: Color = Theme.red
    var action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Text(title)
                .font(Theme.display(18))
                .foregroundStyle(color == Theme.acid ? .black : .white)
                .frame(maxWidth: .infinity, minHeight: 60)
                .background(color, in: .capsule)
                .neon(color, intensity: pulse ? 1 : 0.45)
                .scaleEffect(pulse ? 1.02 : 1)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.impact(weight: .medium), trigger: taps)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { pulse = true }
        }
    }
}
