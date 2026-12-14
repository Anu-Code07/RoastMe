import CryptoKit
import Foundation

/// Pre-renders roasts with Groq's Orpheus TTS so playback is instant and human-sounding.
/// Free tier is ~100 speech requests/day, so we only keep a few voiced roasts ready per tier.
@MainActor
enum VoiceBank {
    static let voice = "hannah" // Orpheus voices: troy, austin, daniel, autumn, diana, hannah
    static let model = "canopylabs/orpheus-v1-english"

    private static let dir = URL.applicationSupportDirectory.appending(path: "voice", directoryHint: .isDirectory)
    private static var running = false
    private static var pausedUntil = Date.distantPast

    static func url(for id: UUID) -> URL { dir.appending(path: "\(id.uuidString).wav") }
    static func has(_ id: UUID) -> Bool { FileManager.default.fileExists(atPath: url(for: id).path) }

    /// Bundled audio file name for a roast's text (same hash the render script uses).
    static func bundledName(_ text: String) -> String {
        SHA256.hash(data: Data(text.utf8)).prefix(8).map { String(format: "%02x", $0) }.joined()
    }

    /// Copies pre-rendered offline voices from the app bundle into the cache for unused roasts.
    static func installBundled(_ roasts: [Roast]) {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for roast in roasts where !roast.used && !has(roast.id) {
            guard let src = Bundle.main.url(forResource: bundledName(roast.text), withExtension: "wav") else { continue }
            try? FileManager.default.copyItem(at: src, to: url(for: roast.id))
        }
    }

    /// Renders missing voices one at a time, current tier first. Safe to call often.
    static func fill() {
        guard !running, Config.groqKey != nil, Date.now > pausedUntil else { return }
        running = true
        Task {
            defer { running = false }
            cleanup()
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            while let roast = nextToRender(), !Task.isCancelled {
                do {
                    let audio = try await GroqClient().speech(roast.text, voice: voice, model: model)
                    try WAV.repair(audio).write(to: url(for: roast.id), options: .atomic)
                    try await Task.sleep(for: .seconds(4)) // ponytail: fixed pacing for the 1200 tokens/min cap
                } catch GroqError.rateLimited(let retryAfter) {
                    pausedUntil = .now.addingTimeInterval(retryAfter)
                    return
                } catch {
                    print("Voice render failed: \(error)")
                    return
                }
            }
        }
    }

    /// Current tier first: 3 voiced per featured app + 2 generic; then 1 of each for the other tiers.
    // ponytail: ~27 renders on a fresh install, sized for the ~100/day free TTS quota.
    private static func nextToRender() -> Roast? {
        let store = Store.shared
        let apps: [String?] = Config.featuredApps + [nil]
        let current = apps.map { (store.tier, $0, $0 == nil ? 2 : 3) }
        let others = Tier.allCases.filter { $0 != store.tier }.flatMap { tier in apps.map { (tier, $0, 1) } }
        for (tier, app, target) in current + others {
            let unused = store.roasts.filter { $0.tier == tier && $0.app == app && !$0.used }
            guard unused.filter({ has($0.id) }).count < target else { continue }
            if let next = unused.last(where: { !has($0.id) }) { return next } // newest = sassiest Groq batch
        }
        return nil
    }

    /// Deletes audio for roasts that have been used or no longer exist (never the one on screen).
    private static func cleanup() {
        var keepIDs = Set(Store.shared.roasts.filter { !$0.used }.map(\.id))
        if let playing = RoastSession.shared.active?.roastID { keepIDs.insert(playing) }
        let keep = Set(keepIDs.map { "\($0.uuidString).wav" })
        let files = (try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []
        for file in files where !keep.contains(file) {
            try? FileManager.default.removeItem(at: dir.appending(path: file))
        }
    }
}

/// Groq streams WAVs with 0xFFFFFFFF placeholder sizes, which AVAudioPlayer refuses. Fill in the real sizes.
enum WAV {
    static func repair(_ input: Data) -> Data {
        var data = Data(input) // re-base indices at 0
        guard data.count > 44, data.prefix(4) == Data("RIFF".utf8) else { return data }
        func put(_ value: Int, at offset: Int) {
            withUnsafeBytes(of: UInt32(clamping: value).littleEndian) { data.replaceSubrange(offset..<offset + 4, with: $0) }
        }
        put(data.count - 8, at: 4)
        var offset = 12
        while offset + 8 <= data.count {
            let id = String(decoding: data[offset..<offset + 4], as: UTF8.self)
            let size = Int(data[offset + 4..<offset + 8].withUnsafeBytes { $0.loadUnaligned(as: UInt32.self).littleEndian })
            if id == "data" {
                put(data.count - offset - 8, at: offset + 4)
                break
            }
            offset += 8 + size + (size & 1)
        }
        return data
    }
}
