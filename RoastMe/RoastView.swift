import SwiftUI

/// Full-screen takeover when an automation fires (or a test roast).
/// Looks like a roast card that slammed down on top of the app you just opened.
struct RoastView: View {
    let roast: ActiveRoast
    @State private var speaker = Speaker.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var landed = false
    @State private var impact = 0
    @State private var shakes: CGFloat = 0
    @State private var micDrop = false
    @State private var started = false
    @Environment(\.scenePhase) private var phase

    private var app: TargetApp { TargetApp(roast.app) }

    private var words: [(word: String, start: Int)] {
        var result: [(String, Int)] = []
        var offset = 0
        for part in roast.display.split(separator: " ", omittingEmptySubsequences: false) {
            if !part.isEmpty { result.append((String(part), offset)) }
            offset += part.utf16.count + 1
        }
        return result
    }

    private var fontSize: CGFloat {
        switch words.count {
        case ...8: 38
        case ...13: 32
        default: 28
        }
    }

    var body: some View {
        ZStack {
            AppBackdrop(colors: roast.isTest ? [roast.tier.color, Theme.purple, Theme.red] : app.colors)
            EmojiRain(tier: roast.tier)
            VStack(spacing: 18) {
                caughtChip
                    .opacity(landed ? 1 : 0)
                    .offset(y: landed ? 0 : -30)
                Spacer(minLength: 0)
                card
                    .rotationEffect(.degrees(landed ? -2 : -14))
                    .offset(y: landed ? 0 : -900)
                    .modifier(ShakeEffect(shakes: shakes, amplitude: 10))
                Spacer(minLength: 0)
                buttons
                    .opacity(landed ? 1 : 0)
                    .offset(y: landed ? 0 : 60)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .onAppear(perform: entrance)
        .onChange(of: phase) { _, _ in startSpeech() }
        .onChange(of: speaker.isSpeaking) { was, now in
            guard was, !now, !reduceMotion else { return }
            withAnimation(.spring(response: 0.35, dampingFraction: 0.5)) { micDrop = true }
            impact += 1
        }
        .sensoryFeedback(.impact(weight: .heavy, intensity: 1), trigger: impact)
    }

    // MARK: Pieces

    private var caughtChip: some View {
        HStack(spacing: 8) {
            Text("🚨")
            Text(roast.isTest ? "TEST ROAST" : "CAUGHT OPENING")
                .font(.caption.weight(.black))
                .tracking(1.5)
            if !roast.isTest {
                Text("\(app.emoji) \(roast.app)")
                    .font(.subheadline.weight(.heavy))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(.white, in: .capsule)
                    .foregroundStyle(.black)
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.black.opacity(0.55), in: .capsule)
        .overlay(Capsule().stroke(.white.opacity(0.25), lineWidth: 1))
    }

    private var card: some View {
        VStack(spacing: 14) {
            FlowLayout(spacing: 8, lineSpacing: 6) {
                ForEach(Array(words.enumerated()), id: \.offset) { index, item in
                    let shown = reduceMotion || started && speaker.progress * Double(roast.display.utf16.count) > Double(item.start)
                    RoastWord(word: item.word, index: index, size: fontSize, tier: roast.tier, shown: shown)
                }
            }
            .glitch(roast.tier == .unhinged)
            .overlay {
                if !reduceMotion && !(started && speaker.progress > 0) {
                    RoastLoader(app: roast.app).transition(.scale.combined(with: .opacity))
                }
            }
            .animation(Theme.spring, value: started && speaker.progress > 0)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(roast.display)
            SoundWave(active: speaker.isSpeaking, color: roast.tier.color)
                .scaleEffect(0.7)
                .frame(height: 40)
        }
        .padding(.horizontal, 20)
        .padding(.top, 34)
        .padding(.bottom, 12)
        .background {
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .fill(Color(white: 0.06))
                .overlay(
                    RoundedRectangle(cornerRadius: 34, style: .continuous)
                        .stroke(LinearGradient(colors: [roast.tier.color, Theme.red, Theme.acid], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 3)
                )
                .neon(roast.tier.color, intensity: 0.55)
        }
        .overlay(alignment: .topTrailing) {
            if !roast.isTest {
                Sticker(text: "\(roast.count)×\nTODAY", fill: Theme.acid, ink: .black, angle: 12)
                    .offset(x: 14, y: -22)
            }
        }
        .overlay(alignment: .bottom) {
            if micDrop {
                Sticker(text: "MIC DROP 🎤", fill: Theme.red, ink: .white, angle: -8)
                    .offset(y: 26)
                    .transition(.scale(scale: 2.5).combined(with: .opacity))
            }
        }
    }

    @ViewBuilder private var buttons: some View {
        if roast.isTest {
            HStack(spacing: 12) {
                ChunkyButton(title: "Close", fill: Color(white: 0.2), ink: .white) { RoastSession.shared.leave() }
                ChunkyButton(title: "AGAIN 🔁", fill: Theme.acid, ink: .black) { RoastSession.shared.test() }
            }
        } else {
            VStack(spacing: 12) {
                ChunkyButton(title: "Fine. I'll leave 😤", fill: Theme.red, ink: .white) { RoastSession.shared.leave() }
                ChunkyButton(title: "Let me in anyway 💀", fill: Color(white: 0.16), ink: Color(white: 0.85), height: 52) {
                    RoastSession.shared.letMeIn()
                }
            }
        }
    }

    private func entrance() {
        if reduceMotion {
            landed = true
        } else {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.62)) { landed = true }
            Task {
                try? await Task.sleep(for: .milliseconds(380))
                impact += 1
                withAnimation(.linear(duration: 0.35)) { shakes += 1 } // ponytail: linear driver, the sine does the easing
            }
        }
        startSpeech()
    }

    /// The intent shows this view while the app is still coming to the foreground; audio only starts reliably once active.
    private func startSpeech() {
        guard !started, phase == .active else { return }
        started = true
        Speaker.shared.speak(roast.text, tier: roast.tier, voiceID: roast.roastID)
    }
}

// MARK: - Fun bits

/// Sassy filler while the roast warms up: cycling one-liners and bouncing dots.
private struct RoastLoader: View {
    let app: String
    private var lines: [String] {
        ["Oh look who's back 🙄", "Sharpening my tongue 🔪", "\(app)? Again? Hold on 💅", "Loading your emotional damage…", "Clearing my throat 🎤"]
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.35)) { context in
            let tick = Int(context.date.timeIntervalSinceReferenceDate / 0.35)
            VStack(spacing: 14) {
                Text(lines[(tick / 4) % lines.count])
                    .font(Theme.display(24))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white)
                    .contentTransition(.opacity)
                    .animation(Theme.spring, value: tick / 4)
                HStack(spacing: 10) {
                    ForEach(0..<3, id: \.self) { i in
                        Text("🔥")
                            .font(.title2)
                            .offset(y: tick % 3 == i ? -10 : 0)
                            .animation(.spring(response: 0.25, dampingFraction: 0.4), value: tick)
                    }
                }
            }
        }
    }
}

/// One word of the roast. Every few longer words get a sticker highlight.
private struct RoastWord: View {
    let word: String
    let index: Int
    let size: CGFloat
    let tier: Tier
    let shown: Bool

    private var highlighted: Bool {
        word.count > 5 && noise(index &* 7 &+ word.count) > 0.8
    }

    var body: some View {
        Text(word)
            .font(Theme.display(size))
            .tracking(-0.5)
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            .foregroundStyle(highlighted ? .black : .white)
            .padding(.horizontal, highlighted ? 8 : 0)
            .background {
                if highlighted {
                    RoundedRectangle(cornerRadius: 8).fill(tier.color)
                        .rotationEffect(.degrees((noise(index) - 0.5) * 8))
                }
            }
            .opacity(shown ? 1 : 0)
            .scaleEffect(shown ? 1 : 1.6)
            .rotationEffect(.degrees(shown ? 0 : (noise(index &+ 3) - 0.5) * 30))
            .animation(.spring(response: 0.28, dampingFraction: 0.45), value: shown)
    }
}

/// Rotated sticker label.
struct Sticker: View {
    let text: String
    let fill: Color
    let ink: Color
    let angle: Double

    var body: some View {
        Text(text)
            .font(Theme.display(15))
            .multilineTextAlignment(.center)
            .foregroundStyle(ink)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(fill, in: .rect(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(.black, lineWidth: 2.5))
            .shadow(color: .black.opacity(0.6), radius: 0, x: 3, y: 4)
            .rotationEffect(.degrees(angle))
    }
}

/// Chunky 3D button that physically presses down.
struct ChunkyButton: View {
    let title: String
    let fill: Color
    let ink: Color
    var height: CGFloat = 60
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Text(title)
                .font(Theme.display(17))
                .foregroundStyle(ink)
                .frame(maxWidth: .infinity, minHeight: height)
        }
        .buttonStyle(ChunkyStyle(fill: fill))
        .sensoryFeedback(.impact(weight: .medium), trigger: taps)
    }
}

private struct ChunkyStyle: ButtonStyle {
    let fill: Color

    func makeBody(configuration: Configuration) -> some View {
        let depth: CGFloat = configuration.isPressed ? 1 : 6
        configuration.label
            .background(fill, in: .rect(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(.black.opacity(0.35), lineWidth: 2))
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(.black.opacity(0.7))
                    .offset(y: depth)
            )
            .offset(y: configuration.isPressed ? 5 : 0)
            .animation(.spring(response: 0.2, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

/// The "I landed on top of your app" backdrop: the app's colours as slow blurred blobs, dimmed, with grain.
private struct AppBackdrop: View {
    let colors: [Color]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            GeometryReader { geo in
                ZStack {
                    Color.black
                    ForEach(Array(colors.enumerated()), id: \.offset) { i, color in
                        let phase = Double(i) * 1.7
                        Circle()
                            .fill(color)
                            .frame(width: geo.size.width * 0.9)
                            .position(
                                x: geo.size.width * (0.5 + 0.35 * sin(t * 0.35 + phase)),
                                y: geo.size.height * (0.5 + 0.35 * cos(t * 0.27 + phase * 1.3))
                            )
                    }
                }
                .blur(radius: 70)
            }
        }
        .overlay(Color.black.opacity(0.5))
        .overlay(Grain())
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

/// Emojis drifting up behind the card.
struct EmojiRain: View {
    let tier: Tier
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var pool: [String] {
        switch tier {
        case .light: ["😂", "👀", "🔥", "😏"]
        case .sarcastic: ["🙄", "💅", "😂", "🔥"]
        case .brutal: ["💀", "🔥", "☠️", "😈"]
        case .unhinged: ["🤪", "💀", "🌀", "🔥", "🫠"]
        case .night: ["😴", "🌙", "⭐️", "🦉"]
        }
    }

    var body: some View {
        if !reduceMotion {
            TimelineView(.animation(minimumInterval: 1 / 30)) { context in
                let t = context.date.timeIntervalSinceReferenceDate
                GeometryReader { geo in
                    ForEach(0..<14, id: \.self) { i in
                        let speed = 0.06 + noise(i &* 11) * 0.08
                        let p = (t * speed + noise(i)).truncatingRemainder(dividingBy: 1)
                        Text(pool[i % pool.count])
                            .font(.system(size: 22 + noise(i &* 5) * 22))
                            .position(
                                x: geo.size.width * noise(i &* 17) + 14 * sin(t + Double(i)),
                                y: geo.size.height * (1.1 - p * 1.2)
                            )
                            .opacity(0.55 * sin(p * .pi))
                    }
                }
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
        }
    }
}
