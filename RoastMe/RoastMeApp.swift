import SwiftUI

@main
struct RoastMeApp: App {
    init() {
        #if DEBUG
        SelfCheck.run()
        #endif
        Refiller.registerBackgroundTask()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(.dark)
        }
    }
}

struct RootView: View {
    @State private var session = RoastSession.shared
    @State private var store = Store.shared
    @Environment(\.scenePhase) private var phase

    var body: some View {
        ZStack {
            if store.onboarded {
                HomeView()
            } else {
                OnboardingView()
                    .transition(.opacity)
            }
            if let roast = session.active {
                RoastView(roast: roast)
                    .id(roast.id)
                    .transition(.asymmetric(insertion: .scale(scale: 1.15).combined(with: .opacity), removal: .opacity))
                    .zIndex(1)
            }
        }
        .animation(Theme.spring, value: session.active?.id)
        .animation(Theme.spring, value: store.onboarded)
        .task { Refiller.refillQuietly() }
        .onChange(of: phase) { _, phase in
            switch phase {
            case .active: store.rolloverIfNeeded()
            case .background:
                Speaker.shared.stop()
                session.active = nil
                Refiller.scheduleBackgroundTask()
            default: break
            }
        }
    }
}
