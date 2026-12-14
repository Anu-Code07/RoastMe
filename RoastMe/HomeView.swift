import SwiftUI

struct HomeView: View {
    @State private var store = Store.shared

    @State private var showHistory = false
    @State private var showSetup = false
    @State private var refillStatus: String?
    @State private var refilling = false

    private var tier: Tier { store.tier }

    var body: some View {
        ZStack {
            Stage(tier: tier)
            EmojiRain(tier: tier).opacity(0.6)
            ScrollView {
                VStack(spacing: 26) {
                    header
                    hero
                    FightCard(left: store.stats.leftCount, wentIn: store.stats.wentInCount, unhinged: tier == .unhinged)
                    HoldToRoastButton { RoastSession.shared.test() }
                    perApp
                    actions
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
        }
        .sheet(isPresented: $showHistory) { HistoryView() }
        .sheet(isPresented: $showSetup) { SetupGuideView() }
        .onChange(of: RoastSession.shared.active?.id) { _, id in
            // A roast must never hide behind a sheet.
            if id != nil { showHistory = false; showSetup = false }
        }
    }

    // MARK: Sections

    private var header: some View {
        HStack {
            Text("ROAST ME")
                .font(Theme.display(20))
                .foregroundStyle(Theme.red)
                .neon(Theme.red, intensity: 0.5)
            Spacer()
            Button { showHistory = true } label: {
                Image(systemName: "doc.text.magnifyingglass")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Color.white.opacity(0.08), in: .circle)
            }
            .accessibilityLabel("Rap sheet history")
            Toggle("Roast mode", isOn: $store.roastModeOn)
                .labelsHidden()
                .tint(Theme.red)
                .accessibilityLabel("Roast mode")
        }
        .padding(.top, 8)
    }

    private var hero: some View {
        VStack(spacing: 10) {
            Sticker(text: store.roastModeOn ? "TODAY'S DAMAGE" : "ROAST MODE OFF 😇", fill: Theme.acid, ink: .black, angle: -4)
                .zIndex(1)
            NeonCount(value: store.stats.openCount, tier: tier)
                .frame(height: 150)
            Text(verdict)
                .font(Theme.display(17))
                .multilineTextAlignment(.center)
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Theme.red.opacity(0.18), in: .capsule)
                .overlay(Capsule().stroke(Theme.red.opacity(0.6), lineWidth: 1.5))
                .rotationEffect(.degrees(1.5))
                .contentTransition(.opacity)
                .animation(Theme.spring, value: verdict)
        }
        .padding(.top, 6)
    }

    /// One-liner judging today's total.
    private var verdict: String {
        switch store.stats.openCount {
        case 0: "Clean so far. Suspicious. 🤨"
        case 1...3: "Warming up. I see you. 👀"
        case 4...8: "Your thumb is on a mission. 🫠"
        case 9...15: "Your thumb needs a lawyer. ⚖️"
        case 16...30: "Touch grass. Immediately. 🌱"
        default: "Phone, put the human down. 💀"
        }
    }

    /// Opens today per app, as a tilted "most wanted" board.
    private var perApp: some View {
        let apps = store.stats.apps
        let top = apps.first?.count ?? 1
        return VStack(alignment: .leading, spacing: 14) {
            Sticker(text: "🚨 MOST WANTED", fill: Theme.red, ink: .white, angle: -2)
            if apps.isEmpty {
                Text("No apps caught yet today.\nGo on. Open Instagram. I dare you. 😈")
                    .font(.subheadline.weight(.bold))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(0.8))
                    .frame(maxWidth: .infinity, minHeight: 80)
                    .background(Color.white.opacity(0.05), in: .rect(cornerRadius: 18))
                    .overlay(RoundedRectangle(cornerRadius: 18).stroke(.white.opacity(0.15), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5])))
            }
            ForEach(Array(apps.enumerated()), id: \.element.name) { rank, item in
                WantedRow(app: TargetApp(item.name), count: item.count, rank: rank, share: Double(item.count) / Double(top))
            }
        }
    }

    private var actions: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                pill(icon: "app.badge.checkmark", title: "Pick apps") { showSetup = true }
                pill(icon: refilling ? "hourglass" : "arrow.clockwise", title: refilling ? "Cooking…" : "Refill roasts") {
                    Task { await refill() }
                }
                .disabled(refilling)
            }
            if let refillStatus {
                Text(refillStatus)
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.6))
                    .transition(.opacity)
            }
        }
    }

    private func pill(icon: String, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.heavy))
                .frame(maxWidth: .infinity, minHeight: 52)
                .foregroundStyle(.white)
                .background(Color.white.opacity(0.07), in: .capsule)
                .overlay(Capsule().stroke(Color.white.opacity(0.15), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.impact(weight: .light), trigger: refilling)
    }

    // MARK: Behaviour

    private func refill() async {
        refilling = true
        defer { refilling = false }
        do {
            let added = try await Refiller.refill(force: true)
            withAnimation(Theme.spring) { refillStatus = "Fresh batch: \(added) new roasts loaded." }
        } catch {
            withAnimation(Theme.spring) { refillStatus = error.localizedDescription }
        }
    }

}

/// One app on the board: brand-gradient card, tilted, rank sticker, chunky count.
private struct WantedRow: View {
    let app: TargetApp
    let count: Int
    let rank: Int
    let share: Double
    @State private var landed = false

    var body: some View {
        HStack(spacing: 14) {
            Text(app.emoji)
                .font(.system(size: 30))
                .frame(width: 52, height: 52)
                .background(LinearGradient(colors: app.colors, startPoint: .topLeading, endPoint: .bottomTrailing), in: .rect(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(.black, lineWidth: 2.5))
            VStack(alignment: .leading, spacing: 7) {
                Text(app.name.uppercased())
                    .font(Theme.display(17))
                    .foregroundStyle(.white)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.1))
                        Capsule()
                            .fill(LinearGradient(colors: app.colors, startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(14, geo.size.width * (landed ? share : 0)))
                    }
                }
                .frame(height: 8)
            }
            Text("\(count)×")
                .font(Theme.display(30))
                .foregroundStyle(app.colors.first ?? Theme.red)
                .contentTransition(.numericText(value: Double(count)))
        }
        .padding(14)
        .background(Color.black.opacity(0.55), in: .rect(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(LinearGradient(colors: app.colors, startPoint: .leading, endPoint: .trailing), lineWidth: 2.5))
        .shadow(color: (app.colors.first ?? Theme.red).opacity(0.35), radius: 14)
        .overlay(alignment: .topTrailing) {
            if rank == 0 { Sticker(text: "👑 WORST", fill: Theme.acid, ink: .black, angle: 10).offset(x: 8, y: -16) }
        }
        .rotationEffect(.degrees(rank.isMultiple(of: 2) ? -1.2 : 1.2))
        .scaleEffect(landed ? 1 : 0.85)
        .opacity(landed ? 1 : 0)
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.6).delay(Double(rank) * 0.08)) { landed = true }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(app.name), \(count) opens today")
    }
}
