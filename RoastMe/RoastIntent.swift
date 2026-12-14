import AppIntents

/// Triggered by a Shortcuts automation: "When <app> is opened → Roast Me".
/// Stays silent during an unlock window or when roast mode is off; otherwise takes over the screen.
struct RoastIntent: AppIntent {
    static let title: LocalizedStringResource = "Roast Me"
    static let description = IntentDescription("Roasts you for opening a time-wasting app.")
    static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]

    @Parameter(title: "App name", default: "Instagram")
    var appName: String

    static var parameterSummary: some ParameterSummary {
        Summary("Roast me for opening \(\.$appName)")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        let app = TargetApp(appName)
        let session = RoastSession.shared
        guard session.shouldRoast(app) else { return .result() }
        session.trigger(app)
        try await continueInForeground(alwaysConfirm: false)
        return .result()
    }
}

struct RoastShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: RoastIntent(),
            phrases: ["Roast me with \(.applicationName)"],
            shortTitle: "Roast Me",
            systemImageName: "flame.fill"
        )
    }
}
