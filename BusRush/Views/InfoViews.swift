import SwiftUI

struct SettingsView: View {
    @Environment(ProgressStore.self) private var store
    let onClose: () -> Void
    @State private var confirmReset = false

    var body: some View {
        @Bindable var store = store
        ZStack {
            SkyBackground()
            VStack(spacing: 8) {
                ScreenHeader(title: "Settings", onBack: onClose)
                ScrollView {
                    VStack(spacing: 14) {
                        Card {
                            VStack(alignment: .leading, spacing: 14) {
                                sectionTitle("Audio")
                                Toggle(isOn: $store.progress.settings.soundOn) { Label("Sound effects", systemImage: "speaker.wave.2.fill") }
                                    .accessibilityIdentifier("settingsSound")
                                HStack {
                                    Image(systemName: "speaker.fill").foregroundStyle(.secondary)
                                    Slider(value: $store.progress.settings.soundVolume, in: 0...1)
                                        .accessibilityLabel("Sound volume")
                                    Image(systemName: "speaker.wave.3.fill").foregroundStyle(.secondary)
                                }
                                .disabled(!store.progress.settings.soundOn)
                                Toggle(isOn: $store.progress.settings.musicOn) { Label("Music", systemImage: "music.note") }
                                    .accessibilityIdentifier("settingsMusic")
                                HStack {
                                    Image(systemName: "speaker.fill").foregroundStyle(.secondary)
                                    Slider(value: $store.progress.settings.musicVolume, in: 0...1)
                                        .accessibilityLabel("Music volume")
                                    Image(systemName: "speaker.wave.3.fill").foregroundStyle(.secondary)
                                }
                                .disabled(!store.progress.settings.musicOn)
                            }
                        }
                        Card {
                            VStack(alignment: .leading, spacing: 14) {
                                sectionTitle("Gameplay")
                                Toggle(isOn: $store.progress.settings.hapticsOn) { Label("Haptic feedback", systemImage: "iphone.radiowaves.left.and.right") }
                                Toggle(isOn: $store.progress.settings.showMarks) { Label("Colour-blind shapes", systemImage: "circle.square") }
                                Text("Shows a shape on every bus and rider, so matching never depends on colour alone.")
                                    .font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                        Card {
                            VStack(alignment: .leading, spacing: 10) {
                                sectionTitle("Privacy")
                                Label("Works fully offline", systemImage: "wifi.slash")
                                Label("No ads, no tracking, no accounts", systemImage: "hand.raised.fill")
                                Label("Progress stays on this device", systemImage: "iphone")
                            }
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                        }
                        Button(role: .destructive) { confirmReset = true } label: {
                            Label("Reset All Progress", systemImage: "trash")
                        }
                        .buttonStyle(ChunkyButtonStyle(color: Brand.coral, height: 50))
                        .padding(.top, 6)
                    }
                    .tint(Brand.mint)
                    .foregroundStyle(Brand.ink)
                    .padding(16)
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .onChange(of: store.progress.settings) { _, s in
            AudioManager.shared.apply(s)
            Haptics.enabled = s.hapticsOn
        }
        .alert("Reset all progress?", isPresented: $confirmReset) {
            Button("Reset", role: .destructive) { store.resetAll() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Levels, stars, coins, boosters and statistics will be erased from this device. This can't be undone.")
        }
    }

    private func sectionTitle(_ s: String) -> some View {
        Text(s.uppercased()).font(.system(size: 12, weight: .heavy, design: .rounded)).tracking(1.2).foregroundStyle(Brand.ink.opacity(0.55))
    }
}

struct HowToPlayView: View {
    let onClose: () -> Void
    @State private var page = 0

    private struct Page: Identifiable {
        let id: Int
        let title: String
        let text: String
        let art: AnyView
    }

    private var pages: [Page] {
        [
            Page(id: 0, title: "Tap a bus", text: "Every bus drives only the way its arrow points. Tap it, and if the road is clear it leaves the lot and parks at the station.",
                 art: AnyView(HStack(spacing: 18) { BusImage(color: 1, length: 3, width: 150); Image(systemName: "arrow.right").font(.largeTitle.bold()).foregroundStyle(.white) })),
            Page(id: 1, title: "Match the riders", text: "Riders board a waiting bus of their own colour and shape, front of the line first. A full bus departs and frees its bay.",
                 art: AnyView(HStack(spacing: -6) {
                     ForEach(0..<4, id: \.self) { i in Image(uiImage: BusArt.rider(color: 0, variant: i * 3, hat: .none)).resizable().frame(width: 40, height: 56) }
                     BusImage(color: 0, length: 2, capacity: 4, width: 100).padding(.leading, 18)
                 })),
            Page(id: 2, title: "Mind the bays", text: "The station has only a few bays. If every bay is full and nobody can board, the station jams and the level is lost.",
                 art: AnyView(HStack(spacing: 8) { ForEach([1, 3, 4, 6], id: \.self) { c in BusImage(color: c, length: 2, capacity: 4, width: 60).rotationEffect(.degrees(-90)).frame(width: 34, height: 64) } })),
            Page(id: 3, title: "Don't bump", text: "If something is in the way, the bus bumps and you lose a move. Cones never move. Plan ahead: read the line and free the right buses first.",
                 art: AnyView(Image(systemName: "car.side.rear.and.collision.and.car.side.front").font(.system(size: 64)).foregroundStyle(.white))),
            Page(id: 4, title: "Boosters", text: "Undo, Extra Bay, Call Riders, Repaint, Clear Cone and +5 Moves help when you're stuck. Earn them free: daily rewards, milestones and coins from levels.",
                 art: AnyView(HStack(spacing: 12) { ForEach(BoosterKind.allCases) { k in Image(systemName: k.symbol).font(.title2.bold()).foregroundStyle(.white) } })),
            Page(id: 5, title: "Stars", text: "Win with no bumps and no boosters for 3 stars. Stars unlock new bus themes.",
                 art: AnyView(StarRow(stars: 3, size: 46))),
        ]
    }

    var body: some View {
        ZStack {
            SkyBackground()
            VStack(spacing: 8) {
                ScreenHeader(title: "How to Play", onBack: onClose)
                TabView(selection: $page) {
                    ForEach(pages) { p in
                        VStack(spacing: 26) {
                            Spacer()
                            p.art.frame(height: 130)
                            Text(p.title).font(.system(size: 30, weight: .black, design: .rounded)).foregroundStyle(.white)
                            Text(p.text)
                                .font(.system(size: 18, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white.opacity(0.95))
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 30)
                                .frame(maxWidth: 520)
                            Spacer()
                        }
                        .tag(p.id)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .always))
                Button {
                    if page < pages.count - 1 { withAnimation { page += 1 } } else { onClose() }
                } label: { Text(page < pages.count - 1 ? "Next" : "Let's Go!") }
                    .buttonStyle(ChunkyButtonStyle(color: Brand.mint))
                    .frame(maxWidth: 420)
                    .padding(.horizontal, 28)
                    .padding(.bottom, 20)
            }
        }
    }
}

struct StatsView: View {
    @Environment(Router.self) private var router
    @Environment(ProgressStore.self) private var store

    var body: some View {
        let p = store.progress
        let s = p.stats
        ZStack {
            SkyBackground()
            VStack(spacing: 8) {
                ScreenHeader(title: "Statistics", onBack: { router.go(.menu) })
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
                        stat("flag.checkered", "Levels cleared", "\(p.completedCount)/\(LevelCatalog.campaignCount)")
                        stat("star.fill", "Stars", "\(p.totalStars)/\(LevelCatalog.campaignCount * 3)")
                        stat("trophy.fill", "Wins", "\(s.wins)")
                        stat("xmark.octagon.fill", "Losses", "\(s.losses)")
                        stat("percent", "Win rate", s.gamesPlayed == 0 ? "–" : "\(Int((Double(s.wins) / Double(s.gamesPlayed) * 100).rounded()))%")
                        stat("bus.fill", "Buses sent", "\(s.busesDispatched)")
                        stat("person.3.fill", "Riders carried", "\(s.ridersCarried)")
                        stat("car.side.rear.and.collision.and.car.side.front", "Bumps", "\(s.bumps)")
                        stat("sparkles", "Perfect wins", "\(s.perfectWins)")
                        stat("bolt.fill", "Best streak", "\(s.bestStreak)")
                        stat("wand.and.stars", "Boosters used", "\(s.boostersUsed)")
                        stat("clock.fill", "Time played", timeText(s.playSeconds))
                    }
                    .padding(16)
                    .frame(maxWidth: 640)
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private func stat(_ symbol: String, _ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: symbol).font(.system(size: 20, weight: .bold)).foregroundStyle(Brand.coral)
            Text(value).font(.system(size: 26, weight: .black, design: .rounded)).foregroundStyle(Brand.ink).minimumScaleFactor(0.6).lineLimit(1)
            Text(title).font(.system(size: 13, weight: .bold, design: .rounded)).foregroundStyle(Brand.ink.opacity(0.6))
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Brand.card).shadow(color: .black.opacity(0.15), radius: 0, x: 0, y: 4))
        .accessibilityElement(children: .combine)
    }

    private func timeText(_ s: Double) -> String {
        let m = Int(s) / 60
        return m >= 60 ? "\(m / 60)h \(m % 60)m" : "\(m)m"
    }
}

struct AboutView: View {
    @Environment(Router.self) private var router

    private var version: String {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let b = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "Version \(v) (\(b))"
    }

    var body: some View {
        ZStack {
            SkyBackground()
            VStack(spacing: 8) {
                ScreenHeader(title: "About", onBack: { router.go(.menu) })
                ScrollView {
                    VStack(spacing: 18) {
                        LogoView(scale: 0.8).padding(.top, 10)
                        Text(version).font(.system(size: 14, weight: .bold, design: .rounded)).foregroundStyle(.white.opacity(0.9))
                        Card {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("A calm, clever traffic puzzle. Read the line, free the right buses, and keep the station flowing across 500 levels and an endless mode.")
                                Text("All artwork is drawn in code and every sound and the music are synthesised for this game.")
                            }
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(Brand.ink)
                        }
                        Card {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Privacy").font(.system(size: 18, weight: .black, design: .rounded))
                                Text("Bus Rush collects no data at all. There are no ads, no analytics, no tracking, no accounts and no in-app purchases. The game never connects to the internet. Your progress is saved only on this device.")
                            }
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(Brand.ink)
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }
}
