import SwiftUI

/// "Pick apps": walks through the Shortcuts automation that triggers a roast. Works with any app.
struct SetupGuideView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    private let steps: [(String, String)] = [
        ("bolt.fill", "Open Shortcuts → Automation → New Automation"),
        ("app.fill", "Choose App, pick Instagram (or any app), tick Is Opened"),
        ("hare.fill", "Select Run Immediately, and turn off Notify When Run"),
        ("flame.fill", "Add the Roast Me action, type the app name"),
        ("repeat", "Repeat for every app you want roasted"),
    ]

    var body: some View {
        ZStack {
            Stage(tier: .brutal)
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    HStack {
                        Text("PICK YOUR\nPOISON")
                            .font(Theme.display(38))
                            .tracking(-1)
                            .foregroundStyle(.white)
                            .neon(Theme.red, intensity: 0.5)
                        Spacer()
                        Button { dismiss() } label: {
                            Image(systemName: "xmark")
                                .font(.headline.weight(.heavy))
                                .foregroundStyle(.white)
                                .frame(width: 40, height: 40)
                                .background(Color.white.opacity(0.1), in: .circle)
                        }
                        .accessibilityLabel("Close")
                    }
                    .padding(.top, 24)

                    Text("Every time you open a chosen app, Shortcuts hands it to Roast Me. Takes 30 seconds per app.")
                        .font(.body)
                        .foregroundStyle(.white.opacity(0.7))

                    ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                        HStack(alignment: .top, spacing: 16) {
                            Text("\(index + 1)")
                                .font(Theme.display(22))
                                .foregroundStyle(.black)
                                .frame(width: 44, height: 44)
                                .background(Theme.red, in: .circle)
                                .neon(Theme.red, intensity: 0.5)
                            VStack(alignment: .leading, spacing: 4) {
                                Image(systemName: step.0).foregroundStyle(Theme.acid)
                                Text(step.1)
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }

                    GlowButton(title: "Open Shortcuts") {
                        if let url = URL(string: "shortcuts://") { openURL(url) }
                    }
                    .padding(.top, 8)
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 40)
            }
        }
        .presentationBackground(.black)
    }
}
