import AVFoundation
import Observation

/// Plays a roast: the pre-rendered Orpheus voice if we have it, else the best on-device voice.
/// Publishes `progress` (0…1) so the UI can type words in sync. Uses .playback so the silent switch doesn't mute it.
@MainActor @Observable
final class Speaker: NSObject, AVSpeechSynthesizerDelegate, AVAudioPlayerDelegate {
    static let shared = Speaker()

    private(set) var isSpeaking = false
    private(set) var progress: Double = 0

    @ObservationIgnored private let synth = AVSpeechSynthesizer()
    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var ticker: Task<Void, Never>?
    @ObservationIgnored private var spokenLength = 1
    @ObservationIgnored private lazy var voice: AVSpeechSynthesisVoice? = {
        let english = AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix("en") }
        return english.max {
            ($0.quality.rawValue, $0.language == "en-US" ? 1 : 0) < ($1.quality.rawValue, $1.language == "en-US" ? 1 : 0)
        } ?? AVSpeechSynthesisVoice(language: "en-US")
    }()

    override private init() {
        super.init()
        synth.delegate = self
    }

    func speak(_ text: String, tier: Tier, voiceID: UUID? = nil) {
        stop()
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? session.setActive(true)
        progress = 0
        isSpeaking = true

        if let voiceID, VoiceBank.has(voiceID),
           let raw = try? Data(contentsOf: VoiceBank.url(for: voiceID)),
           let player = try? AVAudioPlayer(data: WAV.repair(raw), fileTypeHint: AVFileType.wav.rawValue),
           player.play() {
            self.player = player
            player.delegate = self
            ticker = Task { [weak self] in
                while !Task.isCancelled, let self, let p = self.player, p.isPlaying {
                    self.progress = p.duration > 0 ? p.currentTime / p.duration : 0
                    try? await Task.sleep(for: .milliseconds(33))
                }
            }
            return
        }

        let clean = Roast.stripTags(text)
        spokenLength = max(clean.utf16.count, 1)
        let utterance = AVSpeechUtterance(string: clean)
        utterance.voice = voice
        utterance.rate = tier.voiceRate
        utterance.pitchMultiplier = tier.voicePitch
        utterance.preUtteranceDelay = 0.15
        synth.speak(utterance)
    }

    func stop() {
        ticker?.cancel()
        player?.stop()
        player = nil
        synth.stopSpeaking(at: .immediate)
        finish()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func finish() {
        isSpeaking = false
        progress = 1
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, willSpeakRangeOfSpeechString characterRange: NSRange, utterance: AVSpeechUtterance) {
        let upTo = characterRange.location + characterRange.length
        Task { @MainActor in self.progress = max(self.progress, Double(upTo) / Double(self.spokenLength)) }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.finish() }
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in self.finish() }
    }
}
