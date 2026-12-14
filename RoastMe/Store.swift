import Foundation
import Observation

/// Single source of truth, persisted as one JSON file in Application Support.
// ponytail: whole-file JSON rewrite on every change; fine for a few hundred roasts, move to SwiftData if it ever grows.
@MainActor @Observable
final class Store {
    static let shared = Store()

    private(set) var roasts: [Roast] = SeedRoasts.all
    private(set) var history: [HistoryEntry] = []
    private(set) var stats = DayStats(date: .now)
    var roastModeOn = true {
        didSet {
            if roastModeOn { UnlockStore.clearAll() } // flipping it back on cancels any 15-min passes
            save()
        }
    }
    var onboarded = false { didSet { save() } }

    private struct Snapshot: Codable {
        var roasts: [Roast]
        var history: [HistoryEntry]
        var stats: DayStats
        var roastModeOn: Bool
        var onboarded: Bool
    }

    private let url = URL.applicationSupportDirectory.appending(path: "roastme.json")

    private init() {
        if let data = try? Data(contentsOf: url), let s = try? JSONDecoder().decode(Snapshot.self, from: data) {
            roasts = s.roasts
            history = s.history
            stats = s.stats
            roastModeOn = s.roastModeOn
            onboarded = s.onboarded
        }
        // Seeds added in later versions (e.g. app-specific ones) reach existing installs too.
        let known = Set(roasts.map(\.text))
        roasts += SeedRoasts.all.filter { !known.contains($0.text) }
        VoiceBank.installBundled(roasts)
        rolloverIfNeeded()
    }

    var tier: Tier { Tier.current(openCount: max(stats.openCount, 1)) }

    func rolloverIfNeeded() {
        guard !Calendar.current.isDateInToday(stats.date) else { return }
        stats = DayStats(date: .now)
        save()
    }

        func unusedCount(_ tier: Tier, app: String?) -> Int {
        roasts.lazy.filter { $0.tier == tier && $0.app == app && !$0.used }.count
    }

    /// Counts the open, picks the next roast for the resulting tier and burns it.
    /// Preference: this app's voiced roast → this app's roast → generic voiced → generic → anything.
    func registerOpen(app: TargetApp) -> (roast: Roast?, tier: Tier, count: Int) {
        rolloverIfNeeded()
        stats.openCount += 1
        stats.perApp = stats.perApp ?? [:]
        stats.perApp![app.name, default: 0] += 1
        let tier = Tier.current(openCount: stats.openCount)
        let key: String? = roasts.contains { $0.app == app.key } ? app.key : nil
        let fresh = { (r: Roast) in r.tier == tier && !r.used }
        let index = roasts.lastIndex { fresh($0) && $0.app == key && VoiceBank.has($0.id) }
            ?? (key == nil ? nil : roasts.lastIndex { !$0.used && $0.app == key && VoiceBank.has($0.id) }) // hannah beats tier match
            ?? roasts.lastIndex { fresh($0) && $0.app == key }
            ?? (key == nil ? nil : roasts.lastIndex { !$0.used && $0.app == key }) // app roasts beat tier (e.g. night)
            ?? roasts.lastIndex { fresh($0) && $0.app == nil && VoiceBank.has($0.id) }
            ?? roasts.lastIndex { fresh($0) && $0.app == nil }
            ?? roasts.firstIndex { !$0.used }
        var roast: Roast?
        if let index {
            roasts[index].used = true
            roast = roasts[index]
        }
        save()
        return (roast, tier, stats.perApp![app.name]!)
    }

    func record(_ choice: Choice, app: String, text: String, tier: Tier) {
        rolloverIfNeeded()
        switch choice {
        case .left: stats.leftCount += 1
        case .wentIn: stats.wentInCount += 1
        }
        history.append(HistoryEntry(date: .now, appName: app, roastText: text, tier: tier, choice: choice))
        save()
    }

    func randomRoast(for tier: Tier) -> Roast? {
        roasts.filter { $0.tier == tier && !$0.used && VoiceBank.has($0.id) }.randomElement()
            ?? roasts.filter { $0.tier == tier }.randomElement() ?? roasts.randomElement()
    }

    func recentUsedTexts(app: String? = nil, _ limit: Int = 30) -> [String] {
        Array(roasts.filter { $0.used && $0.app == app }.suffix(limit).map(\.text))
    }

    /// Adds new roasts, skipping anything we already have. Returns how many were added.
    @discardableResult
    func add(_ texts: [String], tier: Tier, app: String? = nil) -> Int {
        var seen = Set(roasts.map { $0.text.lowercased() })
        let fresh = texts.filter { seen.insert($0.lowercased()).inserted }
        roasts += fresh.map { Roast(text: $0, tier: tier, app: app) }
        // Keep the file small: drop the oldest used roasts beyond 300.
        let used = roasts.filter(\.used)
        if used.count > 300 {
            let drop = Set(used.prefix(used.count - 300).map(\.id))
            roasts.removeAll { drop.contains($0.id) }
        }
        save()
        return fresh.count
    }

    private func save() {
        let snapshot = Snapshot(roasts: roasts, history: history, stats: stats, roastModeOn: roastModeOn, onboarded: onboarded)
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(snapshot).write(to: url, options: .atomic)
        } catch {
            print("Store save failed: \(error)")
        }
    }
}
