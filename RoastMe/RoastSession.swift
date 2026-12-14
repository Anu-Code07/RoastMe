import Foundation
import Observation
import UIKit

struct ActiveRoast: Identifiable, Equatable {
    let id = UUID()
    /// Roast id, used to find its pre-rendered voice.
    let roastID: UUID?
    let app: String
    /// Raw text; may include vocal tags. Use `display` on screen.
    let text: String
    var display: String { Roast.stripTags(text) }
    let tier: Tier
    let count: Int
    /// "Hold to roast" demo: no stats, no history.
    let isTest: Bool
}

@MainActor @Observable
final class RoastSession {
    static let shared = RoastSession()
    var active: ActiveRoast?

    /// Called by the Shortcuts automation. Returns false when we should stay silent.
    func shouldRoast(_ app: TargetApp) -> Bool {
        // ponytail: Shortcuts sometimes fires twice per open; one roast per app per 8 s.
        if let last = lastTrigger[app.key], Date().timeIntervalSince(last) < 8 { return false }
        return Store.shared.roastModeOn && !UnlockStore.isUnlocked(app)
    }
    private var lastTrigger: [String: Date] = [:]

    func trigger(_ app: TargetApp) {
        lastTrigger[app.key] = Date()
        let (roast, tier, count) = Store.shared.registerOpen(app: app)
        active = ActiveRoast(
            roastID: roast?.id, app: app.name,
            text: roast?.text ?? "I'm out of roasts. That's how bad this is.",
            tier: tier, count: count, isTest: false
        )
        Refiller.refillQuietly()
    }

    func test() {
        let store = Store.shared
        let tier = store.tier
        let roast = store.randomRoast(for: tier)
        active = ActiveRoast(
            roastID: roast?.id, app: "Test", text: roast?.text ?? "I'm out of roasts. That's how bad this is.",
            tier: tier, count: store.stats.openCount, isTest: true
        )
    }

    func leave() {
        guard let roast = finish() else { return }
        if !roast.isTest { Store.shared.record(.left, app: roast.app, text: roast.display, tier: roast.tier) }
        if !roast.isTest { goHome() }
    }

    func letMeIn() {
        guard let roast = finish() else { return }
        guard !roast.isTest else { return }
        let app = TargetApp(roast.app)
        Store.shared.record(.wentIn, app: roast.app, text: roast.display, tier: roast.tier)
        UnlockStore.unlock(app)
        if let url = app.openURL {
            UIApplication.shared.open(url)
        } else {
            goHome()
        }
    }

    private func finish() -> ActiveRoast? {
        Speaker.shared.stop()
        defer { active = nil }
        return active
    }

    private func goHome() {
        // ponytail: undocumented selector to background the app. Fine for a personal sideloaded build, not App Store safe.
        UIControl().sendAction(#selector(URLSessionTask.suspend), to: UIApplication.shared, for: nil)
    }
}

/// "Let me in anyway" grants a 15-minute pass per app.
enum UnlockStore {
    static let window: TimeInterval = 15 * 60
    private static func key(_ app: TargetApp) -> String { "unlockedUntil.\(app.key)" }

    static func unlock(_ app: TargetApp) {
        UserDefaults.standard.set(Date().addingTimeInterval(window), forKey: key(app))
    }

    static func clearAll() {
        for key in UserDefaults.standard.dictionaryRepresentation().keys where key.hasPrefix("unlockedUntil.") {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }

    static func isUnlocked(_ app: TargetApp) -> Bool {
        (UserDefaults.standard.object(forKey: key(app)) as? Date).map { $0 > .now } ?? false
    }
}
