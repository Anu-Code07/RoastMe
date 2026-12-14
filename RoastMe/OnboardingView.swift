import SwiftUI

struct OnboardingView: View {
    @State private var page = 0
    @State private var showSetup = false

    private let lines = [
        "Your phone knows what you did.",
        "Starting today, it's going to talk about it.",
        "Pick your poison.",
    ]

    var body: some View {
        ZStack {
            Stage(tier: page == 2 ? .brutal : .light)
            VStack(spacing: 30) {
                Spacer()
                ZoomLine(text: lines[page])
                    .id(page)
                    .transition(.asymmetric(insertion: .scale(scale: 1.4).combined(with: .opacity), removal: .opacity))
                Spacer()
                pageDots
                Group {
                    switch page {
                    case 0:
                        GlowButton(title: "Go on…") { next() }
                    case 1:
                        GlowButton(title: "Hear it", color: Theme.acid) {
                            Speaker.shared.speak("Starting today, I'm going to talk about it.", tier: .brutal)
                            Task {
                                try? await Task.sleep(for: .seconds(2.5))
                                next()
                            }
                        }
                    default:
                        VStack(spacing: 12) {
                            GlowButton(title: "Set up my apps") { showSetup = true }
                            Button("I'll do it later") { Store.shared.onboarded = true }
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.6))
                        }
                    }
                }
                .padding(.horizontal, 24)
            }
            .padding(.bottom, 30)
        }
        .animation(Theme.spring, value: page)
        .onChange(of: RoastSession.shared.active?.id) { _, id in
            if id != nil { showSetup = false }
        }
        .sheet(isPresented: $showSetup, onDismiss: { Store.shared.onboarded = true }) {
            SetupGuideView()
        }
    }

    private func next() { page = min(page + 1, lines.count - 1) }

    private var pageDots: some View {
        HStack(spacing: 8) {
            ForEach(0..<lines.count, id: \.self) { i in
                Capsule()
                    .fill(i == page ? Theme.red : Color.white.opacity(0.25))
                    .frame(width: i == page ? 26 : 8, height: 8)
            }
        }
    }
}

/// One big line with a slow cinematic zoom.
private struct ZoomLine: View {
    var text: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var zoom = false

    var body: some View {
        Text(text)
            .font(Theme.display(44))
            .tracking(-1)
            .multilineTextAlignment(.center)
            .foregroundStyle(.white)
            .neon(Theme.red, intensity: 0.5)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, 24)
            .scaleEffect(zoom ? 1.08 : 1)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeOut(duration: 8)) { zoom = true }
            }
    }
}
