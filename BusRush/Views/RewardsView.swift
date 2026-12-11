import SwiftUI

struct RewardsView: View {
    @Environment(Router.self) private var router
    @Environment(ProgressStore.self) private var store
    @State private var tab = 0
    @State private var message: String?

    var body: some View {
        let p = store.progress
        ZStack {
            SkyBackground()
            VStack(spacing: 10) {
                ScreenHeader(title: "Rewards", onBack: { router.go(.menu) }, trailing: AnyView(CoinPill(coins: p.coins)))
                Picker("Section", selection: $tab) {
                    Text("Daily").tag(0)
                    Text("Trophies").tag(1)
                    Text("Shop").tag(2)
                    Text("Style").tag(3)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .frame(maxWidth: 560)

                ScrollView {
                    VStack(spacing: 14) {
                        switch tab {
                        case 0: daily(p)
                        case 1: achievements(p)
                        case 2: shop(p)
                        default: style(p)
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
                }
            }
            if let message {
                VStack {
                    Spacer()
                    Text(message)
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16).padding(.vertical, 10)
                        .background(Capsule().fill(Brand.ink.opacity(0.9)))
                        .padding(.bottom, 30)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.3), value: message)
    }

    private func flash(_ text: String) {
        message = text
        Task {
            try? await Task.sleep(for: .seconds(2))
            if message == text { message = nil }
        }
    }

    // MARK: Daily

    @ViewBuilder private func daily(_ p: PlayerProgress) -> some View {
        let now = Date()
        let slot = p.dailySlot(on: now)
        let canClaim = p.canClaimDaily(on: now)
        Card {
            VStack(spacing: 14) {
                Text("Daily Reward").font(.system(size: 22, weight: .black, design: .rounded)).foregroundStyle(Brand.ink)
                Text("Come back each day. The streak resets if you miss a day. It's all free, and nothing is ever sold.")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(Brand.ink.opacity(0.65))
                    .multilineTextAlignment(.center)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 70), spacing: 8)], spacing: 8) {
                    ForEach(0..<7, id: \.self) { i in
                        let done = canClaim ? i < slot : i <= slot
                        let today = canClaim && i == slot
                        VStack(spacing: 4) {
                            Text("Day \(i + 1)").font(.system(size: 11, weight: .heavy, design: .rounded))
                            Image(systemName: icon(DailyReward.cycle[i]))
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(done ? .white : Brand.coral)
                            Text(short(DailyReward.cycle[i])).font(.system(size: 10, weight: .bold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.6)
                        }
                        .foregroundStyle(done ? .white : Brand.ink)
                        .frame(maxWidth: .infinity, minHeight: 80)
                        .background(RoundedRectangle(cornerRadius: 14).fill(done ? Brand.mint : (today ? Brand.gold.opacity(0.35) : Color.black.opacity(0.06))))
                        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(today ? Brand.coral : .clear, lineWidth: 2.5))
                    }
                }
                Button {
                    var copy = store.progress
                    if let reward = copy.claimDaily(on: Date()) {
                        store.progress = copy
                        AudioManager.shared.play(.coin)
                        Haptics.success()
                        flash("Claimed \(reward.title)!")
                    }
                } label: {
                    Text(canClaim ? "Claim \(DailyReward.cycle[slot].title)" : "Come back tomorrow")
                }
                .buttonStyle(ChunkyButtonStyle(color: canClaim ? Brand.mint : .gray))
                .disabled(!canClaim)
                .accessibilityIdentifier("claimDaily")
            }
        }
        Card {
            HStack(spacing: 12) {
                Image(systemName: "flag.2.crossed.fill").font(.title).foregroundStyle(Brand.coral)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Milestones").font(.system(size: 17, weight: .black, design: .rounded))
                    Text("Every 25th level you clear gives 100 coins and one of every booster.")
                        .font(.system(size: 13, weight: .semibold, design: .rounded)).foregroundStyle(Brand.ink.opacity(0.65))
                    Text("Next: level \(((p.highestUnlocked - 1) / 25 + 1) * 25)").font(.system(size: 13, weight: .heavy, design: .rounded))
                }
            }
            .foregroundStyle(Brand.ink)
        }
    }

    private func icon(_ r: DailyReward) -> String {
        switch r {
        case .coins: return "circle.circle.fill"
        case .booster(let k, _): return k.symbol
        case .bundle: return "gift.fill"
        }
    }

    private func short(_ r: DailyReward) -> String {
        switch r {
        case .coins(let n): return "\(n)"
        case .booster(_, let n): return "×\(n)"
        case .bundle: return "Bundle"
        }
    }

    // MARK: Achievements

    @ViewBuilder private func achievements(_ p: PlayerProgress) -> some View {
        ForEach(Achievement.all) { a in
            let value = min(a.progress(p), a.target)
            let done = p.isAchieved(a)
            let claimed = p.isClaimed(a)
            Card {
                HStack(spacing: 12) {
                    Image(systemName: a.symbol)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 48, height: 48)
                        .background(Circle().fill(done ? Brand.gold : Color.gray.opacity(0.5)))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(a.title).font(.system(size: 16, weight: .black, design: .rounded))
                        Text(a.detail).font(.system(size: 13, weight: .semibold, design: .rounded)).foregroundStyle(Brand.ink.opacity(0.65))
                        ProgressView(value: Double(value), total: Double(a.target)).tint(Brand.mint)
                        Text("\(value)/\(a.target)").font(.system(size: 11, weight: .bold, design: .rounded)).foregroundStyle(Brand.ink.opacity(0.5))
                    }
                    Spacer(minLength: 4)
                    if claimed {
                        Image(systemName: "checkmark.seal.fill").font(.title2).foregroundStyle(Brand.mint)
                            .accessibilityLabel("Claimed")
                    } else {
                        Button {
                            var copy = store.progress
                            if copy.claim(a) {
                                store.progress = copy
                                AudioManager.shared.play(.coin)
                                flash("+\(a.reward) coins")
                            }
                        } label: {
                            HStack(spacing: 4) { CoinIcon(size: 16); Text("\(a.reward)") }
                                .font(.system(size: 14, weight: .heavy, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 10).padding(.vertical, 8)
                                .background(Capsule().fill(done ? Brand.mint : .gray.opacity(0.5)))
                        }
                        .buttonStyle(.plain)
                        .disabled(!done)
                        .accessibilityLabel(done ? "Claim \(a.reward) coins" : "Locked, reward \(a.reward) coins")
                    }
                }
                .foregroundStyle(Brand.ink)
            }
        }
    }

    // MARK: Shop (game coins only)

    @ViewBuilder private func shop(_ p: PlayerProgress) -> some View {
        Card {
            Label("Spend the coins you earn by playing. There is no real-money shop.", systemImage: "info.circle.fill")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(Brand.ink.opacity(0.75))
        }
        ForEach(BoosterKind.allCases) { k in
            Card {
                HStack(spacing: 12) {
                    Image(systemName: k.symbol)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 48, height: 48)
                        .background(Circle().fill(Brand.coral))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(k.title).font(.system(size: 16, weight: .black, design: .rounded))
                        Text(k.detail).font(.system(size: 13, weight: .semibold, design: .rounded)).foregroundStyle(Brand.ink.opacity(0.65))
                        Text("You have \(p.boosterCount(k))").font(.system(size: 12, weight: .heavy, design: .rounded)).foregroundStyle(Brand.mint)
                    }
                    Spacer(minLength: 4)
                    Button {
                        var copy = store.progress
                        if copy.buyBooster(k) {
                            store.progress = copy
                            AudioManager.shared.play(.coin)
                            flash("+1 \(k.title)")
                        } else {
                            flash("Not enough coins yet. Keep playing!")
                        }
                    } label: {
                        HStack(spacing: 4) { CoinIcon(size: 16); Text("\(k.shopPrice)") }
                            .font(.system(size: 14, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10).padding(.vertical, 8)
                            .background(Capsule().fill(p.coins >= k.shopPrice ? Brand.mint : .gray.opacity(0.5)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Get \(k.title) for \(k.shopPrice) coins")
                }
                .foregroundStyle(Brand.ink)
            }
        }
    }

    // MARK: Style (themes and hats)

    @ViewBuilder private func style(_ p: PlayerProgress) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("Bus Themes").font(.system(size: 18, weight: .black, design: .rounded))
                Text("Unlocked with stars.").font(.system(size: 13, weight: .semibold, design: .rounded)).foregroundStyle(Brand.ink.opacity(0.6))
                ForEach(BusTheme.allCases) { t in
                    let unlocked = p.isThemeUnlocked(t)
                    Button {
                        guard unlocked else { flash("Earn \(t.starsNeeded) stars to unlock \(t.title).") ; return }
                        store.progress.theme = t
                        AudioManager.shared.play(.tap)
                    } label: {
                        HStack(spacing: 10) {
                            HStack(spacing: -10) {
                                ForEach([0, 1, 3], id: \.self) { c in BusImage(color: c, length: 2, capacity: 4, theme: t, width: 58) }
                            }
                            .saturation(unlocked ? 1 : 0)
                            Text(t.title).font(.system(size: 16, weight: .heavy, design: .rounded))
                            Spacer()
                            if p.theme == t {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(Brand.mint).font(.title2)
                            } else if !unlocked {
                                Label("\(t.starsNeeded)", systemImage: "star.fill").font(.system(size: 13, weight: .heavy, design: .rounded)).foregroundStyle(Brand.gold)
                            }
                        }
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 14).fill(p.theme == t ? Brand.mint.opacity(0.15) : Color.black.opacity(0.04)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(unlocked ? "\(t.title) theme" : "\(t.title) theme, needs \(t.starsNeeded) stars")
                }
            }
            .foregroundStyle(Brand.ink)
        }
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("Rider Hats").font(.system(size: 18, weight: .black, design: .rounded))
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 10)], spacing: 10) {
                    ForEach(RiderHat.allCases) { h in
                        let owned = p.ownedHats.contains(h)
                        Button {
                            var copy = store.progress
                            if copy.buyHat(h) {
                                store.progress = copy
                                AudioManager.shared.play(owned ? .tap : .coin)
                            } else {
                                flash("Not enough coins yet.")
                            }
                        } label: {
                            VStack(spacing: 4) {
                                Image(uiImage: BusArt.rider(color: 4, variant: 2, hat: h, theme: p.theme))
                                    .resizable().frame(width: 40, height: 56)
                                Text(h.title).font(.system(size: 12, weight: .heavy, design: .rounded))
                                if owned {
                                    Text(p.hat == h ? "Wearing" : "Owned").font(.system(size: 11, weight: .bold, design: .rounded)).foregroundStyle(Brand.mint)
                                } else {
                                    HStack(spacing: 3) { CoinIcon(size: 13); Text("\(h.price)") }.font(.system(size: 11, weight: .heavy, design: .rounded))
                                }
                            }
                            .frame(maxWidth: .infinity, minHeight: 110)
                            .background(RoundedRectangle(cornerRadius: 14).fill(p.hat == h ? Brand.mint.opacity(0.18) : Color.black.opacity(0.04)))
                            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(p.hat == h ? Brand.mint : .clear, lineWidth: 2))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(owned ? "\(h.title)" : "\(h.title), \(h.price) coins")
                    }
                }
            }
            .foregroundStyle(Brand.ink)
        }
    }
}
