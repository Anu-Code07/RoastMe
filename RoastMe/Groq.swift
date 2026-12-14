import BackgroundTasks
import Foundation

enum Config {
    /// Swap the model here.
    static let groqModel = "openai/gpt-oss-120b" // llama-3.3-70b-versatile was retired on Groq
    static let groqURL = URL(string: "https://api.groq.com/openai/v1/chat/completions")!
    static let refreshTaskID = "com.anurag.roastme.refill"
    static let refillThreshold = 4

    /// Apps that get their own roast batches. Everything else uses the generic pool.
    static let featuredApps = ["instagram", "youtube", "linkedin"]

    static func appFocus(_ app: String) -> String {
        switch app {
        case "instagram": "They keep opening Instagram. Roast the Instagram habits: 3am reels, watching an ex's stories, double-tapping strangers' vacations, influencer envy, close friends stories nobody asked for, filters, posting for likes."
        case "youtube": "They keep opening YouTube. Roast the YouTube habits: one more video rabbit holes, Shorts at 2am, a Watch Later list of 400 unwatched tutorials, productivity videos instead of being productive, skipping ads like it's cardio, comment section debates."
        case "linkedin": "They keep opening LinkedIn. Roast the LinkedIn and job hunting habits: refreshing who viewed your profile, the Open to Work banner, applying to 200 jobs, recruiter ghosting, I'm thrilled to announce posts, thought leaders, humble brags, endorsements for skills they don't have, easy apply addiction."
        default: ""
        }
    }

    /// Injected from Secrets.xcconfig via Info.plist. Never hardcoded.
    static var groqKey: String? {
        let key = (Bundle.main.object(forInfoDictionaryKey: "GROQ_API_KEY") as? String)?
            .trimmingCharacters(in: .whitespaces) ?? ""
        return key.isEmpty || key.hasPrefix("your_") || key.hasPrefix("$(") ? nil : key
    }

    static let systemPrompt = """
    You are a sassy, devastating stand-up comedian with diva energy, roasting someone who can't stop opening social media apps.
    Your roasts are so true they make people laugh until they cry, then just cry.

    Comedy rules:
    - Sass: eye-roll energy, mock sympathy, fake-sweet setups that turn brutal
    - Vary your openers. Never start two roasts the same way. Avoid overusing sweetie or aww.
    - Gut-punch truths about the habit: wasted years, abandoned dreams, the person they swore they'd become, time they'll never get back
    - Specific, relatable details (3am scrolling, "just checking", reels at work, fake productivity)
    - Misdirection: start comforting or normal, end devastating
    - Exaggerate wildly but believably
    - Punch at the habit, NEVER at appearance, identity, health or family
    - One line, max 18 words, no emojis, no hashtags, no quotation marks
    - About half the roasts start with ONE vocal tag for the voice actor: [sigh], [laugh], [chuckle], [gasp] or [groan]

    Tone for this batch: {TIER_DESCRIPTION}

    Examples of the style:
    - "You opened Instagram so fast, your thumb has better reflexes than your career."
    - "Back again? Even the algorithm is starting to worry about you."
    - "You said 'just 5 minutes' in 2019."
    - "Your screen time report should come with a therapist."
    - "Your phone has seen you more than your parents have this year."
    - "[sigh] Each tap is a tiny tombstone for the dreams you promised yourself."

    Return ONLY JSON: {"roasts": [12 unique strings]}
    """
}

enum GroqError: LocalizedError {
    case missingKey, http(Int), rateLimited(TimeInterval)
    var errorDescription: String? {
        switch self {
        case .missingKey: "Add GROQ_API_KEY to Secrets.xcconfig"
        case .http(let code): "Groq returned HTTP \(code)"
        case .rateLimited: "Groq rate limit hit, try again later"
        }
    }
}

struct GroqClient {
    /// Orpheus TTS → WAV bytes.
    func speech(_ text: String, voice: String, model: String) async throws -> Data {
        guard let key = Config.groqKey else { throw GroqError.missingKey }
        var request = URLRequest(url: URL(string: "https://api.groq.com/openai/v1/audio/speech")!)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "model": model, "voice": voice, "input": text, "response_format": "wav",
        ])
        let (data, response) = try await URLSession.shared.data(for: request)
        let http = response as? HTTPURLResponse
        switch http?.statusCode ?? 0 {
        case 200..<300: return data
        case 429: throw GroqError.rateLimited(http?.value(forHTTPHeaderField: "retry-after").flatMap(Double.init) ?? 900)
        case let code: throw GroqError.http(code)
        }
    }

    func roasts(for tier: Tier, app: String? = nil, avoid: [String]) async throws -> [String] {
        guard let key = Config.groqKey else { throw GroqError.missingKey }
        var request = URLRequest(url: Config.groqURL)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        var user = "Write 12 new roasts."
        if let app { user += "\n" + Config.appFocus(app) + " Make every roast clearly about this app." }
        if !avoid.isEmpty {
            user += "\nDo not repeat these:\n" + avoid.map { "- \($0)" }.joined(separator: "\n")
        }
        let body: [String: Any] = [
            "model": Config.groqModel,
            "temperature": 1.1,
            "response_format": ["type": "json_object"],
            "messages": [
                ["role": "system", "content": Config.systemPrompt.replacingOccurrences(of: "{TIER_DESCRIPTION}", with: tier.promptDescription)],
                ["role": "user", "content": user],
            ],
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        for attempt in 0..<2 {
            let (data, response) = try await URLSession.shared.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            if status == 429, attempt == 0 {
                let wait = (response as? HTTPURLResponse)?.value(forHTTPHeaderField: "retry-after").flatMap(Double.init) ?? 2
                try await Task.sleep(for: .seconds(min(wait, 30)))
                continue
            }
            guard (200..<300).contains(status) else { throw GroqError.http(status) }
            return Self.parse(data)
        }
        throw GroqError.http(429)
    }

    /// Defensive parse: tolerates code fences, stray quotes, duplicates and long lines.
    static func parse(_ data: Data) -> [String] {
        guard
            let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let content = ((root["choices"] as? [[String: Any]])?.first?["message"] as? [String: Any])?["content"] as? String,
            let start = content.firstIndex(of: "{"), let end = content.lastIndex(of: "}"),
            let inner = try? JSONSerialization.jsonObject(with: Data(content[start...end].utf8)) as? [String: Any],
            let list = inner["roasts"] as? [Any]
        else { return [] }

        var seen = Set<String>()
        return list.compactMap { $0 as? String }
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "\"“”'"))) }
            .filter { !$0.isEmpty && $0.split(separator: " ").count <= 20 && seen.insert($0.lowercased()).inserted }
    }
}

/// Tops up tiers that are running low. Runs on launch, on "Refill roasts", after each roast and in BGAppRefreshTask.
@MainActor
enum Refiller {
    private struct Job: Hashable { let tier: Tier; let app: String? }
    private static var inFlight = Set<Job>()

    /// - Parameter force: refill the current tier for every app regardless of stock (the "Refill roasts" button).
    /// - Returns: number of roasts added.
    @discardableResult
    static func refill(force: Bool = false) async throws -> Int {
        let store = Store.shared
        let apps: [String?] = [nil] + Config.featuredApps
        let all = Tier.allCases.flatMap { tier in apps.map { Job(tier: tier, app: $0) } }
        let jobs = all.filter { job in
            guard !inFlight.contains(job) else { return false }
            return force ? job.tier == store.tier : store.unusedCount(job.tier, app: job.app) < Config.refillThreshold
        }
        inFlight.formUnion(jobs)
        defer { inFlight.subtract(jobs) }
        var added = 0
        // ponytail: sequential to stay under Groq free-tier rate limits; parallelise with a paid key.
        for job in jobs {
            let texts = try await GroqClient().roasts(for: job.tier, app: job.app, avoid: store.recentUsedTexts(app: job.app))
            added += store.add(texts, tier: job.tier, app: job.app)
            VoiceBank.fill()
        }
        return added
    }

    static func refillQuietly() {
        guard Config.groqKey != nil else { return }
        VoiceBank.fill()
        Task { try? await refill() }
    }

    static func registerBackgroundTask() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: Config.refreshTaskID, using: .main) { task in
            nonisolated(unsafe) let task = task
            MainActor.assumeIsolated {
                scheduleBackgroundTask()
                let work = Task {
                    let ok = (try? await refill()) != nil
                    task.setTaskCompleted(success: ok)
                }
                task.expirationHandler = { work.cancel() }
            }
        }
    }

    static func scheduleBackgroundTask() {
        let request = BGAppRefreshTaskRequest(identifier: Config.refreshTaskID)
        request.earliestBeginDate = .now.addingTimeInterval(4 * 3600)
        try? BGTaskScheduler.shared.submit(request)
    }
}
