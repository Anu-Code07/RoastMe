import SwiftUI

/// Any app can be roasted: the Shortcuts automation passes its name as text.
struct TargetApp: Codable, Hashable, Sendable {
    let name: String

    init(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.name = trimmed.isEmpty ? "this app" : trimmed
    }

    var key: String { name.lowercased() }

    /// URL scheme for "Let me in anyway". Unknown apps return nil: we go home and the user taps the app again
    /// (the 15-min unlock is already set, so the automation stays quiet).
    var openURL: URL? {
        Self.schemes[key].flatMap { URL(string: "\($0)://") }
    }

    // ponytail: hand-picked schemes for popular apps; add a line to support another app's bounce-back.
    /// Brand-ish colours for the "it dropped on top of your app" backdrop.
    var colors: [Color] {
        switch key {
        case "instagram": [Color(hex: 0xFEDA75), Color(hex: 0xFA7E1E), Color(hex: 0xD62976), Color(hex: 0x962FBF), Color(hex: 0x4F5BD5)]
        case "youtube": [Color(hex: 0xFF0000), Color(hex: 0x8B0000), Color(hex: 0xFF4D4D)]
        case "x", "twitter": [Color(hex: 0x1D9BF0), Color(hex: 0x14171A), Color(hex: 0x657786)]
        case "reddit": [Color(hex: 0xFF4500), Color(hex: 0xFF8B60), Color(hex: 0xC6390A)]
        case "snapchat": [Color(hex: 0xFFFC00), Color(hex: 0xFFE600), Color(hex: 0xFFA500)]
        case "tiktok": [Color(hex: 0x25F4EE), Color(hex: 0xFE2C55), Color(hex: 0x111111)]
        case "linkedin": [Color(hex: 0x0A66C2), Color(hex: 0x004182), Color(hex: 0x70B5F9)]
        case "swiggy": [Color(hex: 0xFC8019), Color(hex: 0xE23744), Color(hex: 0xFFC043)]
        case "zomato": [Color(hex: 0xE23744), Color(hex: 0xCB202D), Color(hex: 0xFF7E8B)]
        case "blinkit": [Color(hex: 0xF8CB46), Color(hex: 0x0C831F), Color(hex: 0xFFE27A)]
        case "scapia": [Color(hex: 0x6C4CF1), Color(hex: 0x2B1A7A), Color(hex: 0xFF9F6E)]
        case "facebook", "threads": [Color(hex: 0x1877F2), Color(hex: 0x0A4DB3), Color(hex: 0x42A5F5)]
        case "netflix": [Color(hex: 0xE50914), Color(hex: 0x831010), Color(hex: 0x221F1F)]
        default: [Theme.red, Theme.purple, Theme.orange]
        }
    }

    var emoji: String {
        switch key {
        case "instagram": "📸"
        case "youtube": "▶️"
        case "x", "twitter": "🐦"
        case "reddit": "👽"
        case "snapchat": "👻"
        case "tiktok": "🎵"
        case "netflix": "🍿"
        case "linkedin": "💼"
        case "swiggy", "zomato": "🍔"
        case "blinkit": "🛒"
        case "scapia": "✈️"
        case "whatsapp", "telegram", "discord": "💬"
        default: "📱"
        }
    }

    private static let schemes: [String: String] = [
        "instagram": "instagram", "youtube": "youtube", "x": "twitter", "twitter": "twitter",
        "reddit": "reddit", "snapchat": "snapchat", "tiktok": "snssdk1233", "facebook": "fb",
        "threads": "barcelona", "whatsapp": "whatsapp", "netflix": "nflx", "linkedin": "linkedin",
        "pinterest": "pinterest", "discord": "discord", "telegram": "tg", "twitch": "twitch",
    ]
}
