import SwiftUI

struct SplashView: View {
    @Environment(Router.self) private var router
    @State private var busX: CGFloat = -400
    @State private var logoScale: CGFloat = 0.6
    @State private var logoOpacity: Double = 0

    var body: some View {
        ZStack {
            SkyBackground()
            VStack(spacing: 30) {
                LogoView()
                    .scaleEffect(logoScale)
                    .opacity(logoOpacity)
                BusImage(color: 3, length: 3, capacity: 6, width: 170)
                    .offset(x: busX)
            }
        }
        .task {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.6)) {
                logoScale = 1
                logoOpacity = 1
            }
            withAnimation(.easeOut(duration: 0.9)) { busX = 0 }
            try? await Task.sleep(for: .seconds(1.6))
            withAnimation(.easeIn(duration: 0.4)) { busX = 600 }
            try? await Task.sleep(for: .seconds(0.35))
            router.go(.menu)
        }
    }
}

struct MainMenuView: View {
    @Environment(Router.self) private var router
    @Environment(ProgressStore.self) private var store
    @State private var bob = false

    var body: some View {
        let p = store.progress
        ZStack {
            SkyBackground()
            VStack(spacing: 0) {
                HStack {
                    CoinPill(coins: p.coins)
                    Spacer()
                    HStack(spacing: 4) {
                        Image(systemName: "star.fill").foregroundStyle(Brand.gold)
                        Text("\(p.totalStars)").font(.system(size: 17, weight: .heavy, design: .rounded)).foregroundStyle(Brand.ink)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 7)
                    .background(Capsule().fill(.white.opacity(0.92)))
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(p.totalStars) stars")
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)

                Spacer(minLength: 10)
                LogoView()
                HStack(spacing: -18) {
                    BusImage(color: 0, length: 2, capacity: 4, theme: p.theme, width: 92).rotationEffect(.degrees(-8))
                    BusImage(color: 1, length: 3, capacity: 8, theme: p.theme, width: 132).offset(y: bob ? -4 : 4)
                    BusImage(color: 2, length: 2, capacity: 4, theme: p.theme, width: 92).rotationEffect(.degrees(8))
                }
                .padding(.top, 22)
                .onAppear { withAnimation(.easeInOut(duration: 1.2).repeatForever()) { bob.toggle() } }
                Spacer(minLength: 10)

                VStack(spacing: 14) {
                    Button {
                        router.go(.game(min(p.nextLevel, 99_999)))
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "play.fill")
                            Text(p.nextLevel > LevelCatalog.campaignCount ? "Endless \(p.nextLevel)" : "Play  Level \(p.nextLevel)")
                        }
                    }
                    .buttonStyle(ChunkyButtonStyle(color: Brand.mint, height: 68))
                    .accessibilityIdentifier("playButton")

                    Button { router.go(.levels) } label: {
                        Label("Levels", systemImage: "square.grid.3x3.fill")
                    }
                    .buttonStyle(ChunkyButtonStyle(color: Color(red: 0.27, green: 0.5, blue: 0.98)))
                    .accessibilityIdentifier("levelsButton")

                    HStack(spacing: 12) {
                        Button { router.go(.rewards) } label: {
                            Label("Rewards", systemImage: "gift.fill")
                        }
                        .buttonStyle(ChunkyButtonStyle(color: Color(red: 1, green: 0.62, blue: 0.2)))
                        .overlay(alignment: .topTrailing) {
                            if p.canClaimDaily(on: Date()) || p.claimableAchievements > 0 {
                                Circle().fill(Brand.coral).frame(width: 18, height: 18)
                                    .overlay(Circle().stroke(.white, lineWidth: 2.5))
                                    .offset(x: 4, y: -6)
                                    .accessibilityLabel("Reward ready")
                            }
                        }
                        .accessibilityIdentifier("rewardsButton")
                        Button { router.go(.stats) } label: {
                            Label("Stats", systemImage: "chart.bar.fill")
                        }
                        .buttonStyle(ChunkyButtonStyle(color: Color(red: 0.6, green: 0.4, blue: 0.95)))
                        .accessibilityIdentifier("statsButton")
                    }
                }
                .frame(maxWidth: 440)
                .padding(.horizontal, 28)

                HStack(spacing: 16) {
                    RoundIconButton(symbol: p.settings.soundOn ? "speaker.wave.2.fill" : "speaker.slash.fill",
                                    label: p.settings.soundOn ? "Sound on" : "Sound off") {
                        store.progress.settings.soundOn.toggle()
                        AudioManager.shared.apply(store.settings)
                        AudioManager.shared.play(.tap)
                    }
                    .accessibilityIdentifier("soundToggle")
                    RoundIconButton(symbol: p.settings.musicOn ? "music.note" : "music.note.list",
                                    tint: p.settings.musicOn ? Brand.ink : .gray,
                                    label: p.settings.musicOn ? "Music on" : "Music off") {
                        store.progress.settings.musicOn.toggle()
                        AudioManager.shared.apply(store.settings)
                    }
                    .overlay {
                        if !p.settings.musicOn {
                            Rectangle().fill(.gray).frame(width: 30, height: 3).rotationEffect(.degrees(-45)).allowsHitTesting(false)
                        }
                    }
                    .accessibilityIdentifier("musicToggle")
                    RoundIconButton(symbol: "questionmark", label: "How to play") { router.go(.howTo) }
                        .accessibilityIdentifier("howToButton")
                    RoundIconButton(symbol: "gearshape.fill", label: "Settings") { router.go(.settings) }
                        .accessibilityIdentifier("settingsButton")
                    RoundIconButton(symbol: "info", label: "About") { router.go(.about) }
                        .accessibilityIdentifier("aboutButton")
                }
                .padding(.top, 22)
                .padding(.bottom, 20)
            }
        }
        .onAppear {
            if !store.progress.hasSeenTutorial {
                store.progress.hasSeenTutorial = true
            }
        }
    }
}

struct LevelSelectView: View {
    @Environment(Router.self) private var router
    @Environment(ProgressStore.self) private var store

    private let columns = [GridItem(.adaptive(minimum: 64, maximum: 84), spacing: 12)]

    var body: some View {
        let p = store.progress
        ZStack {
            SkyBackground()
            VStack(spacing: 8) {
                ScreenHeader(title: "Levels", onBack: { router.go(.menu) }, trailing: AnyView(CoinPill(coins: p.coins).hidden()))
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 18, pinnedViews: [.sectionHeaders]) {
                            ForEach(Tier.allCases, id: \.self) { tier in
                                Section {
                                    LazyVGrid(columns: columns, spacing: 12) {
                                        ForEach(Array(tier.range), id: \.self) { n in
                                            LevelCell(number: n, stars: p.starsFor(n), unlocked: p.isUnlocked(n), current: n == p.nextLevel) {
                                                router.go(.game(n))
                                            }
                                            .id(n)
                                        }
                                    }
                                    .padding(.horizontal, 16)
                                } header: {
                                    TierHeader(tier: tier, done: tier.range.filter { p.stars[$0] != nil }.count)
                                }
                            }
                            if p.highestUnlocked > LevelCatalog.campaignCount {
                                Button { router.go(.game(p.highestUnlocked)) } label: {
                                    Label("Endless Mode: Level \(p.highestUnlocked)", systemImage: "infinity")
                                }
                                .buttonStyle(ChunkyButtonStyle(color: Brand.coral))
                                .padding(16)
                            }
                        }
                        .padding(.bottom, 30)
                    }
                    .onAppear { proxy.scrollTo(min(p.nextLevel, LevelCatalog.campaignCount), anchor: .center) }
                }
            }
        }
    }
}

private struct TierHeader: View {
    let tier: Tier
    let done: Int

    var body: some View {
        HStack {
            Text(tier.title)
                .font(.system(size: 20, weight: .black, design: .rounded))
            Text("Levels \(tier.range.lowerBound)–\(tier.range.upperBound)")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .opacity(0.7)
            Spacer()
            Text("\(done)/\(tier.range.count)")
                .font(.system(size: 14, weight: .heavy, design: .rounded))
        }
        .foregroundStyle(Brand.ink)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 14).fill(.white.opacity(0.95)))
        .padding(.horizontal, 12)
    }
}

private struct LevelCell: View {
    let number: Int
    let stars: Int
    let unlocked: Bool
    let current: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 3) {
                if unlocked {
                    Text("\(number)")
                        .font(.system(size: 20, weight: .black, design: .rounded))
                        .foregroundStyle(current ? .white : Brand.ink)
                        .minimumScaleFactor(0.6)
                    StarRow(stars: stars, size: 10)
                } else {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.white.opacity(0.85))
                    Text("\(number)").font(.system(size: 11, weight: .bold, design: .rounded)).foregroundStyle(.white.opacity(0.8))
                }
            }
            .frame(maxWidth: .infinity, minHeight: 68)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(unlocked ? (current ? AnyShapeStyle(Brand.coral) : AnyShapeStyle(Color.white)) : AnyShapeStyle(Color.black.opacity(0.22)))
                    .shadow(color: .black.opacity(unlocked ? 0.18 : 0), radius: 0, x: 0, y: 3)
            )
        }
        .buttonStyle(.plain)
        .disabled(!unlocked)
        .accessibilityLabel(unlocked ? "Level \(number), \(stars) stars" : "Level \(number), locked")
    }
}
