# Roast Me 🔥🎤

<p align="center"><a href="docs/demo.mp4"><img src="docs/demo.gif" width="300" alt="Roast Me demo: the app roasting Instagram, YouTube and LinkedIn opens"></a><br><sub>Tap for the full demo with sound</sub></p>

Open Instagram (or any time-wasting app) and your phone roasts you, out loud, in a sassy human voice. Roasts escalate through five tiers as your daily opens climb, switch to night roasts after 11pm, and LinkedIn, Instagram, YouTube, Swiggy, Zomato and Blinkit get their own app-specific burns.

Built in SwiftUI with no dependencies. It works on a **free Apple ID**: no paid developer account needed.

<p align="center">
  <img src="docs/shots/0.jpg" width="160" alt="Home screen with today's damage counter">
  <img src="docs/shots/1.jpg" width="160" alt="Instagram roast card">
  <img src="docs/shots/2.jpg" width="160" alt="YouTube roast card">
  <img src="docs/shots/3.jpg" width="160" alt="LinkedIn roast card">
  <img src="docs/shots/4.jpg" width="160" alt="Scoreboard with most-wanted apps">
</p>

## How it works

Apple's Screen Time shield APIs (Family Controls) require a paid developer account, so Roast Me uses **Shortcuts automations** instead:

```
You open Instagram
  → Shortcuts automation "When Instagram is opened" runs the Roast Me action
    → Roast Me takes over the screen, speaks the roast, counts the open
      → "Fine. I'll leave 😤"  → back to the home screen
      → "Let me in anyway"   → opens the app, silent for 15 minutes
```

| Opens today | Tier |
|---|---|
| 1–5 | 1 · LIGHT |
| 6–15 | 2 · SARCASTIC |
| 16–30 | 3 · BRUTAL |
| 31+ | 4 · UNHINGED |
| 23:00–05:59 | 5 · NIGHT |

## Setup

Requirements: Xcode 26+, an iPhone on iOS 26+, [xcodegen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

1. **Signing**: create `Signing.xcconfig` in the project root (gitignored):
   ```
   DEVELOPMENT_TEAM = YOUR_TEAM_ID
   ```
   A free personal team works. Find its ID in Xcode → Settings → Accounts.
2. **Groq key**: `cp Secrets.example.xcconfig Secrets.xcconfig` and paste your key from [console.groq.com](https://console.groq.com/keys). Without a key, the app runs on its built-in roast bank.
3. **Generate and open**:
   ```
   xcodegen generate
   open RoastMe.xcodeproj
   ```
4. Plug in your iPhone, select it, and press Run. On first install, trust the developer in Settings → General → VPN & Device Management, and enable Developer Mode if asked.

> Free-team builds expire after 7 days. Run again to reinstall.

## Connect your apps

For each app you want roasted:

1. **Shortcuts** → **Automation** → **New Automation** → **App**
2. Pick the app, tick **Is Opened**, choose **Run Immediately**, turn off **Notify When Run**
3. Add the **Roast Me** action and type the app's name (e.g. `Instagram`). Don't add a Speak Text action, the app speaks itself.

Any app works. For popular apps, "Let me in anyway" jumps straight back into the app. To add another app's URL scheme, edit `TargetApp.swift`.

## Code tour

| File | What |
|---|---|
| `RoastIntent.swift` | The App Intent that Shortcuts runs; opens the app only when a roast is due |
| `RoastSession.swift` | Takeover state, leave / let-me-in, 15-min unlocks |
| `Store.swift` | Roasts, history and daily stats, persisted as JSON |
| `Groq.swift` | Groq client (JSON mode, 429 retry, defensive parsing) and the refill logic, including BGAppRefreshTask |
| `AppRoasts.swift` | Hand-written app-specific roasts (bundled, work offline) |
| `VoiceBank.swift` | Groq Orpheus TTS: pre-renders voices, bundled offline voices, WAV header repair |
| `Speaker.swift` | Plays the Orpheus voice (falls back to the on-device voice) with progress for the type-along effect |
| `Theme.swift` | Neon glow, film grain, breathing spotlight, stars, glitch, shake |
| `tools/make_icon.swift` | Renders the app icon PNG |
| `tools/render_voices.mjs` | Pre-renders offline voices for `AppRoasts.swift` into `RoastMe/Voices` |

To swap the model, change `Config.groqModel` in `Groq.swift`.
