import SwiftUI

@main
struct BusRushApp: App {
    @State private var router = Router()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(router)
                .environment(ProgressStore.shared)
                .preferredColorScheme(.light)
                .onAppear {
                    AudioManager.shared.apply(ProgressStore.shared.settings)
                    Haptics.enabled = ProgressStore.shared.settings.hapticsOn
                }
                .onChange(of: scenePhase) { _, phase in
                    switch phase {
                    case .active:
                        AudioManager.shared.resumeMusic()
                    case .background, .inactive:
                        AudioManager.shared.pauseMusic()
                        router.activeGame?.pause()
                        ProgressStore.shared.save()
                    @unknown default:
                        break
                    }
                }
        }
    }
}

enum Route: Equatable {
    case splash
    case menu
    case levels
    case game(Int)
    case settings
    case howTo
    case stats
    case rewards
    case about
}

@MainActor
@Observable
final class Router {
    var route: Route = .splash
    /// The level being played, so the app can pause it when it goes to the background.
    var activeGame: GameViewModel?

    init() {
        #if DEBUG
        // Screenshot / UI-test hooks: -BRScreen menu|levels|game|rewards|stats|settings|howto|about  -BRLevel N
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-BRScreen"), i + 1 < args.count {
            var level = 1
            if let j = args.firstIndex(of: "-BRLevel"), j + 1 < args.count { level = Int(args[j + 1]) ?? 1 }
            switch args[i + 1] {
            case "menu": route = .menu
            case "levels": route = .levels
            case "game": route = .game(level)
            case "rewards": route = .rewards
            case "stats": route = .stats
            case "settings": route = .settings
            case "howto": route = .howTo
            case "about": route = .about
            default: break
            }
        }
        if args.contains("-BRResetProgress") { ProgressStore.shared.resetAll() }
        if args.contains("-BRScreenshot") {
            ProgressStore.shared.progress.settings.soundOn = true
            ProgressStore.shared.progress.settings.musicOn = true
            ProgressStore.shared.progress.settings.musicVolume = 0
        }
        if let j = args.firstIndex(of: "-BRUnlock"), j + 1 < args.count, let n = Int(args[j + 1]) {
            var p = ProgressStore.shared.progress
            p.highestUnlocked = max(p.highestUnlocked, n)
            for l in 1..<n where p.stars[l] == nil { p.stars[l] = 1 + (l * 7 % 3) }
            ProgressStore.shared.progress = p
        }
        #endif
    }

    func go(_ r: Route) {
        AudioManager.shared.play(.tap)
        withAnimation(.easeInOut(duration: 0.28)) { route = r }
    }
}

struct RootView: View {
    @Environment(Router.self) private var router

    var body: some View {
        ZStack {
            switch router.route {
            case .splash: SplashView().transition(.opacity)
            case .menu: MainMenuView().transition(.opacity)
            case .levels: LevelSelectView().transition(.move(edge: .trailing))
            case .game(let n): GameView(level: n).id(n).transition(.opacity)
            case .settings: SettingsView(onClose: { router.go(.menu) }).transition(.move(edge: .bottom))
            case .howTo: HowToPlayView(onClose: { router.go(.menu) }).transition(.move(edge: .bottom))
            case .stats: StatsView().transition(.move(edge: .trailing))
            case .rewards: RewardsView().transition(.move(edge: .trailing))
            case .about: AboutView().transition(.move(edge: .bottom))
            }
        }
        .statusBarHidden(false)
    }
}
