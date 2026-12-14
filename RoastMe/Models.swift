import SwiftUI

enum Tier: String, Codable, CaseIterable, Sendable, Identifiable {
    case light, sarcastic, brutal, unhinged, night

    var id: String { rawValue }
    var number: Int { (Tier.allCases.firstIndex(of: self) ?? 0) + 1 }
    var title: String { rawValue.uppercased() }

    var color: Color {
        switch self {
        case .light: Theme.acid
        case .sarcastic: Theme.orange
        case .brutal: Theme.red
        case .unhinged: Theme.purple
        case .night: Theme.nightBlue
        }
    }

    /// Unhinged alternates purple/red; everything else is steady.
    func color(at time: TimeInterval) -> Color {
        self == .unhinged ? (Int(time * 5) % 2 == 0 ? Theme.purple : Theme.red) : color
    }

    var promptDescription: String {
        switch self {
        case .light: "Playful teasing, like a friend noticing your first few scrolls of the day."
        case .sarcastic: "Dry sarcasm. You're clearly doing this way too often and it's getting obvious."
        case .brutal: "Ruthless. They've opened apps 16-30 times today. No mercy."
        case .unhinged: "The roaster has completely lost it after 30+ opens. Dramatic, exhausted, giving up on them. Chaotic energy."
        case .night: "It's late at night. Roast them for scrolling when they should be sleeping."
        }
    }

    var voiceRate: Float { self == .unhinged ? 0.55 : 0.48 }
    var voicePitch: Float { self == .unhinged ? 1.1 : 0.9 }

    /// 23:00–05:59 → night. Otherwise by today's open count (including this open).
    static func current(openCount: Int, date: Date = .now, calendar: Calendar = .current) -> Tier {
        let hour = calendar.component(.hour, from: date)
        if hour >= 23 || hour < 6 { return .night }
        switch openCount {
        case ...5: return .light
        case 6...15: return .sarcastic
        case 16...30: return .brutal
        default: return .unhinged
        }
    }
}

struct Roast: Codable, Identifiable, Hashable, Sendable {
    var id = UUID()
    /// May contain Orpheus vocal tags like [sigh] for the voice.
    var text: String
    var tier: Tier
    var used = false
    /// App key (e.g. "linkedin") for app-specific roasts; nil = works for any app.
    var app: String? = nil

    var display: String { Roast.stripTags(text) }

    static func stripTags(_ text: String) -> String {
        text.replacing(/\[[^\]]*\]\s*/, with: "").trimmingCharacters(in: .whitespaces)
    }
}

enum Choice: String, Codable, Sendable {
    case left, wentIn
}

struct HistoryEntry: Codable, Identifiable, Sendable {
    var id = UUID()
    var date: Date
    var appName: String
    var roastText: String
    var tier: Tier
    var choice: Choice
}

struct DayStats: Codable, Sendable {
    var date: Date
    var openCount = 0
    var leftCount = 0
    var wentInCount = 0
    var perApp: [String: Int]? // display name → opens today

    /// Apps by opens today, most first.
    var apps: [(name: String, count: Int)] {
        (perApp ?? [:]).map { ($0.key, $0.value) }.sorted { $0.count > $1.count }
    }
}

#if DEBUG
enum SelfCheck {
    static func run() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        func at(_ h: Int) -> Date { cal.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: h))! }
        assert(Tier.current(openCount: 1, date: at(12), calendar: cal) == .light)
        assert(Tier.current(openCount: 5, date: at(12), calendar: cal) == .light)
        assert(Tier.current(openCount: 6, date: at(12), calendar: cal) == .sarcastic)
        assert(Tier.current(openCount: 16, date: at(12), calendar: cal) == .brutal)
        assert(Tier.current(openCount: 31, date: at(12), calendar: cal) == .unhinged)
        assert(Tier.current(openCount: 1, date: at(23), calendar: cal) == .night)
        assert(Tier.current(openCount: 50, date: at(5), calendar: cal) == .night)
        assert(Tier.current(openCount: 1, date: at(6), calendar: cal) == .light)
        let json = #"{"choices":[{"message":{"content":"```json\n{\"roasts\":[\"One\",\"one\",\"\\\"Two\\\"\",\"\#(String(repeating: "word ", count: 21))\"]}\n```"}}]}"#
        assert(GroqClient.parse(Data(json.utf8)) == ["One", "Two"])
        var wav = Data("RIFF".utf8) + Data([0xFF, 0xFF, 0xFF, 0xFF]) + Data("WAVEfmt ".utf8) + Data([16, 0, 0, 0]) + Data(count: 16)
        wav += Data("data".utf8) + Data([0xFF, 0xFF, 0xFF, 0xFF]) + Data(count: 10)
        let fixed = WAV.repair(wav)
        assert(fixed[4..<8] == Data([UInt8(fixed.count - 8), 0, 0, 0]) && fixed[40..<44] == Data([10, 0, 0, 0]))
        assert(Roast.stripTags("[sigh] Aww, sweetie. [laugh] No.") == "Aww, sweetie. No.")
    }
}
#endif
