import SpriteKit
import SwiftUI

struct GameView: View {
    @Environment(Router.self) private var router
    @Environment(ProgressStore.self) private var store
    @State private var model: GameViewModel
    @State private var showSettings = false

    init(level: Int) {
        _model = State(initialValue: GameViewModel(level: level, store: ProgressStore.shared))
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                SpriteView(scene: model.scene, preferredFramesPerSecond: 60, options: [.ignoresSiblingOrder])
                    .ignoresSafeArea()
                    .accessibilityElement()
                    .accessibilityLabel("Parking lot. Tap a bus to drive it forward.")
                    .accessibilityIdentifier("gameBoard")

                VStack(spacing: 0) {
                    topBar
                    Spacer()
                    if let toast = model.toast {
                        Text(toast)
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16).padding(.vertical, 10)
                            .background(Capsule().fill(Brand.ink.opacity(0.88)))
                            .padding(.bottom, 8)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                    boosterBar
                }
                .animation(.spring(response: 0.3), value: model.toast)

                overlay
            }
            .onAppear {
                model.scene.topInset = geo.safeAreaInsets.top + 92
                model.scene.bottomInset = geo.safeAreaInsets.bottom + 96
                router.activeGame = model
                model.scene.rebuild()
                model.sceneDidAppear()
            }
            .onChange(of: geo.size) { _, _ in
                model.scene.topInset = geo.safeAreaInsets.top + 92
                model.scene.bottomInset = geo.safeAreaInsets.bottom + 96
                model.scene.rebuild()
            }
            .onDisappear {
                if router.activeGame === model { router.activeGame = nil }
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(onClose: { showSettings = false })
                .onDisappear {
                    model.applyLooks()
                    model.scene.rebuild()
                }
        }
    }

    // MARK: HUD

    private var topBar: some View {
        let st = model.state
        return VStack(spacing: 8) {
            HStack(spacing: 10) {
                RoundIconButton(symbol: "pause.fill", label: "Pause") {
                    AudioManager.shared.play(.tap)
                    model.pause()
                }
                .accessibilityIdentifier("pauseButton")

                VStack(alignment: .leading, spacing: 0) {
                    Text(model.levelNumber > LevelCatalog.campaignCount ? "Endless \(model.levelNumber)" : "Level \(model.levelNumber)")
                        .font(.system(size: 20, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                    Text(model.tier.title.uppercased())
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                        .tracking(1.5)
                        .foregroundStyle(.white.opacity(0.85))
                }
                .shadow(color: .black.opacity(0.3), radius: 0, x: 0, y: 2)

                Spacer()

                VStack(spacing: 0) {
                    Text("\(st.movesLeft)")
                        .font(.system(size: 22, weight: .black, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(st.movesLeft <= 3 ? Brand.coral : Brand.ink)
                        .contentTransition(.numericText())
                    Text("MOVES").font(.system(size: 9, weight: .heavy, design: .rounded)).foregroundStyle(Brand.ink.opacity(0.6))
                }
                .frame(width: 62, height: 48)
                .background(RoundedRectangle(cornerRadius: 14).fill(.white).shadow(color: .black.opacity(0.18), radius: 0, x: 0, y: 3))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(st.movesLeft) moves left")
                .accessibilityIdentifier("movesLeft")

                if model.isTutorial {
                    RoundIconButton(symbol: "lightbulb.fill", color: Brand.gold, tint: .white, label: "Hint") {
                        model.showHint()
                    }
                }
            }
            // Riders progress
            HStack(spacing: 8) {
                Image(systemName: "person.2.fill").font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.black.opacity(0.22))
                        Capsule().fill(LinearGradient(colors: [Brand.gold, Brand.mint], startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(8, g.size.width * CGFloat(st.boardedPassengers) / CGFloat(max(1, st.totalPassengers))))
                            .animation(.easeOut(duration: 0.3), value: st.boardedPassengers)
                    }
                }
                .frame(height: 10)
                Text("\(st.boardedPassengers)/\(st.totalPassengers)")
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(st.boardedPassengers) of \(st.totalPassengers) riders carried")
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 8)
        .background(
            LinearGradient(colors: [Brand.ink.opacity(0.55), Brand.ink.opacity(0)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .top)
        )
    }

    private var boosterBar: some View {
        HStack(spacing: 6) {
            ForEach(BoosterKind.allCases) { k in
                BoosterButton(kind: k, count: store.progress.boosterCount(k),
                              enabled: model.phase == .playing && model.isAvailable(k),
                              active: k == .removeObstacle && model.isRemovingObstacle) {
                    if k == .removeObstacle && model.isRemovingObstacle {
                        model.cancelObstacleRemoval()
                    } else {
                        model.use(k)
                    }
                }
            }
        }
        .frame(maxWidth: 560)
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(.white.opacity(0.92))
                .shadow(color: .black.opacity(0.2), radius: 0, x: 0, y: 4)
        )
        .padding(.horizontal, 10)
        .padding(.bottom, 6)
    }

    // MARK: Overlays

    @ViewBuilder private var overlay: some View {
        switch model.phase {
        case .playing:
            EmptyView()
        case .paused:
            PauseOverlay(model: model, showSettings: $showSettings)
        case .won(let result):
            LevelCompleteOverlay(model: model, result: result)
        case .lost(let reason):
            LevelFailedOverlay(model: model, reason: reason)
        }
    }
}

private struct BoosterButton: View {
    let kind: BoosterKind
    let count: Int
    let enabled: Bool
    let active: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 3) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: kind.symbol)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 46, height: 46)
                        .background(Circle().fill(active ? Brand.coral : color))
                    Text("\(count)")
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .frame(minWidth: 20, minHeight: 20)
                        .background(Circle().fill(count > 0 ? Brand.ink : .gray))
                        .offset(x: 6, y: -4)
                }
                Text(kind.title)
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .foregroundStyle(Brand.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
            .opacity(enabled && count > 0 ? 1 : 0.45)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(kind.title), \(count) left")
        .accessibilityHint(kind.detail)
        .accessibilityIdentifier("booster_\(kind.rawValue)")
    }

    private var color: Color {
        switch kind {
        case .undo: return Color(red: 0.3, green: 0.55, blue: 0.98)
        case .extraSlot: return Brand.mint
        case .passengerShuffle: return Color(red: 0.6, green: 0.4, blue: 0.95)
        case .busShuffle: return Color(red: 0.95, green: 0.45, blue: 0.7)
        case .removeObstacle: return Color(red: 1, green: 0.55, blue: 0.15)
        case .extraMoves: return Color(red: 0.15, green: 0.72, blue: 0.75)
        }
    }
}

private struct OverlayCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()
            VStack(spacing: 16) { content }
                .padding(24)
                .frame(maxWidth: 380)
                .background(RoundedRectangle(cornerRadius: 30, style: .continuous).fill(.white)
                    .shadow(color: .black.opacity(0.25), radius: 0, x: 0, y: 6))
                .padding(24)
        }
        .transition(.opacity.combined(with: .scale(scale: 0.9)))
    }
}

private struct PauseOverlay: View {
    @Environment(Router.self) private var router
    @Environment(ProgressStore.self) private var store
    let model: GameViewModel
    @Binding var showSettings: Bool

    var body: some View {
        OverlayCard {
            Text("Paused").font(.system(size: 32, weight: .black, design: .rounded)).foregroundStyle(Brand.ink)
            Button { AudioManager.shared.play(.tap); model.resume() } label: { Label("Resume", systemImage: "play.fill") }
                .buttonStyle(ChunkyButtonStyle(color: Brand.mint))
                .accessibilityIdentifier("resumeButton")
            Button { AudioManager.shared.play(.tap); model.restart() } label: { Label("Restart", systemImage: "arrow.counterclockwise") }
                .buttonStyle(ChunkyButtonStyle(color: Color(red: 0.27, green: 0.5, blue: 0.98)))
            HStack(spacing: 12) {
                Button { router.go(.levels) } label: { Image(systemName: "square.grid.3x3.fill") }
                    .buttonStyle(ChunkyButtonStyle(color: Color(red: 0.6, green: 0.4, blue: 0.95)))
                    .accessibilityLabel("Level select")
                Button { router.go(.menu) } label: { Image(systemName: "house.fill") }
                    .buttonStyle(ChunkyButtonStyle(color: Brand.coral))
                    .accessibilityLabel("Main menu")
                    .accessibilityIdentifier("homeButton")
                Button { showSettings = true } label: { Image(systemName: "gearshape.fill") }
                    .buttonStyle(ChunkyButtonStyle(color: .gray))
                    .accessibilityLabel("Settings")
            }
            HStack(spacing: 24) {
                Toggle(isOn: Binding(get: { store.progress.settings.soundOn }, set: {
                    store.progress.settings.soundOn = $0
                    AudioManager.shared.apply(store.settings)
                })) { Label("Sound", systemImage: "speaker.wave.2.fill") }
                Toggle(isOn: Binding(get: { store.progress.settings.musicOn }, set: {
                    store.progress.settings.musicOn = $0
                    AudioManager.shared.apply(store.settings)
                })) { Label("Music", systemImage: "music.note") }
            }
            .font(.system(size: 15, weight: .bold, design: .rounded))
            .foregroundStyle(Brand.ink)
            .tint(Brand.mint)
        }
    }
}

private struct LevelCompleteOverlay: View {
    @Environment(Router.self) private var router
    let model: GameViewModel
    let result: LevelResult
    @State private var shownStars = 0

    var body: some View {
        OverlayCard {
            Text("Level Complete!")
                .font(.system(size: 30, weight: .black, design: .rounded))
                .foregroundStyle(Brand.ink)
            HStack(spacing: 10) {
                ForEach(0..<3, id: \.self) { i in
                    Image(systemName: "star.fill")
                        .font(.system(size: i == 1 ? 58 : 46, weight: .black))
                        .foregroundStyle(i < shownStars ? Brand.gold : Color.black.opacity(0.12))
                        .scaleEffect(i < shownStars ? 1 : 0.7)
                        .offset(y: i == 1 ? -8 : 0)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(result.stars) of 3 stars")
            Text(starText)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(Brand.ink.opacity(0.7))
                .multilineTextAlignment(.center)
            HStack(spacing: 8) {
                CoinIcon(size: 26)
                Text("+\(result.coins)").font(.system(size: 24, weight: .black, design: .rounded)).foregroundStyle(Brand.ink)
                if result.firstClear {
                    Text("FIRST CLEAR ×2").font(.system(size: 11, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                        .padding(.horizontal, 8).padding(.vertical, 4).background(Capsule().fill(Brand.coral))
                }
            }
            if result.milestoneBonus {
                Label("Milestone bonus: +100 coins and 1 of every booster!", systemImage: "gift.fill")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(Brand.mint)
                    .multilineTextAlignment(.center)
            }
            Button {
                router.go(.game(model.levelNumber + 1))
            } label: { Label("Next Level", systemImage: "arrow.right") }
                .buttonStyle(ChunkyButtonStyle(color: Brand.mint))
                .accessibilityIdentifier("nextLevelButton")
            HStack(spacing: 12) {
                Button { model.restart() } label: { Image(systemName: "arrow.counterclockwise") }
                    .buttonStyle(ChunkyButtonStyle(color: Color(red: 0.27, green: 0.5, blue: 0.98)))
                    .accessibilityLabel("Replay")
                Button { router.go(.menu) } label: { Image(systemName: "house.fill") }
                    .buttonStyle(ChunkyButtonStyle(color: Brand.coral))
                    .accessibilityLabel("Main menu")
            }
        }
        .task {
            for i in 1...max(1, result.stars) {
                try? await Task.sleep(for: .milliseconds(280))
                withAnimation(.spring(response: 0.35, dampingFraction: 0.5)) { shownStars = i }
                AudioManager.shared.play(.coin)
            }
        }
    }

    private var starText: String {
        switch result.stars {
        case 3: return "Perfect run: no bumps, no boosters!"
        case 2: return "Great! Avoid bumps and boosters for 3 stars."
        default: return "Done! Fewer bumps earn more stars."
        }
    }
}

private struct LevelFailedOverlay: View {
    @Environment(Router.self) private var router
    @Environment(ProgressStore.self) private var store
    let model: GameViewModel
    let reason: LossReason

    var body: some View {
        OverlayCard {
            Image(systemName: reason == .baysFull ? "exclamationmark.triangle.fill" : "hourglass.bottomhalf.filled")
                .font(.system(size: 50, weight: .bold))
                .foregroundStyle(Brand.coral)
            Text(reason == .baysFull ? "Station Jammed!" : "Out of Moves!")
                .font(.system(size: 30, weight: .black, design: .rounded))
                .foregroundStyle(Brand.ink)
            Text(reason == .baysFull
                 ? "Every bay is full and nobody in line can board. Plan which buses to call before the bays fill up."
                 : "Each bump into a bus or cone costs a move. Watch the arrows!")
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundStyle(Brand.ink.opacity(0.7))
                .multilineTextAlignment(.center)

            let rescue: BoosterKind = reason == .baysFull ? .extraSlot : .extraMoves
            if store.progress.boosterCount(rescue) > 0 && model.isAvailable(rescue) {
                Button { model.use(rescue) } label: {
                    Label("Use \(rescue.title) (\(store.progress.boosterCount(rescue)))", systemImage: rescue.symbol)
                }
                .buttonStyle(ChunkyButtonStyle(color: Brand.mint))
            }
            if store.progress.boosterCount(.undo) > 0 && model.canUndo {
                Button { model.use(.undo) } label: {
                    Label("Undo Last Move (\(store.progress.boosterCount(.undo)))", systemImage: "arrow.uturn.backward")
                }
                .buttonStyle(ChunkyButtonStyle(color: Color(red: 0.3, green: 0.55, blue: 0.98)))
            }
            Button { model.restart() } label: { Label("Try Again", systemImage: "arrow.counterclockwise") }
                .buttonStyle(ChunkyButtonStyle(color: Brand.coral))
                .accessibilityIdentifier("retryButton")
            Button {
                model.recordLossIfNeeded()
                router.go(.menu)
            } label: { Text("Main Menu") }
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundStyle(Brand.ink.opacity(0.6))
        }
    }
}
