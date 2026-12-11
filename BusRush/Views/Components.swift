import SwiftUI

/// Chunky, tactile button used across the game.
struct ChunkyButtonStyle: ButtonStyle {
    var color: Color = Brand.mint
    var textColor: Color = .white
    var height: CGFloat = 58

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .font(.system(size: height * 0.36, weight: .heavy, design: .rounded))
            .foregroundStyle(textColor)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: height * 0.36, style: .continuous)
                        .fill(color.opacity(0.75))
                        .brightness(-0.25)
                        .offset(y: pressed ? 2 : 5)
                    RoundedRectangle(cornerRadius: height * 0.36, style: .continuous)
                        .fill(LinearGradient(colors: [color.opacity(0.85), color], startPoint: .top, endPoint: .bottom))
                        .overlay(
                            RoundedRectangle(cornerRadius: height * 0.36, style: .continuous)
                                .strokeBorder(.white.opacity(0.35), lineWidth: 1.5)
                        )
                        .overlay(alignment: .top) {
                            Capsule().fill(.white.opacity(0.28)).frame(height: height * 0.16).padding(.horizontal, 16).padding(.top, 5)
                        }
                        .offset(y: pressed ? 2 : 0)
                }
            )
            .offset(y: pressed ? 2 : 0)
            .scaleEffect(pressed ? 0.98 : 1)
            .animation(.spring(response: 0.18, dampingFraction: 0.6), value: pressed)
    }
}

/// Round icon button.
struct RoundIconButton: View {
    let symbol: String
    var color: Color = .white
    var tint: Color = Brand.ink
    var size: CGFloat = 46
    var label: String
    let action: () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: size * 0.42, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: size, height: size)
                .background(Circle().fill(color).shadow(color: .black.opacity(0.18), radius: 0, x: 0, y: 3))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

struct CoinPill: View {
    let coins: Int

    var body: some View {
        HStack(spacing: 6) {
            CoinIcon(size: 20)
            Text("\(coins)")
                .font(.system(size: 17, weight: .heavy, design: .rounded))
                .foregroundStyle(Brand.ink)
                .monospacedDigit()
                .contentTransition(.numericText())
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(Capsule().fill(.white.opacity(0.92)).shadow(color: .black.opacity(0.15), radius: 0, x: 0, y: 3))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(coins) coins")
    }
}

struct CoinIcon: View {
    var size: CGFloat

    var body: some View {
        ZStack {
            Circle().fill(LinearGradient(colors: [Color(red: 1, green: 0.86, blue: 0.3), Color(red: 0.95, green: 0.62, blue: 0.1)], startPoint: .top, endPoint: .bottom))
            Circle().strokeBorder(Color(red: 0.8, green: 0.5, blue: 0.05), lineWidth: size * 0.08)
            Image(systemName: "bus.fill").font(.system(size: size * 0.45, weight: .black)).foregroundStyle(.white.opacity(0.95))
        }
        .frame(width: size, height: size)
    }
}

struct StarRow: View {
    let stars: Int
    var size: CGFloat = 14

    var body: some View {
        HStack(spacing: 1) {
            ForEach(0..<3, id: \.self) { i in
                Image(systemName: "star.fill")
                    .font(.system(size: size, weight: .black))
                    .foregroundStyle(i < stars ? Brand.gold : Color.black.opacity(0.18))
            }
        }
        .accessibilityLabel("\(stars) of 3 stars")
    }
}

/// Top bar for secondary screens.
struct ScreenHeader: View {
    let title: String
    let onBack: () -> Void
    var trailing: AnyView? = nil

    var body: some View {
        HStack {
            RoundIconButton(symbol: "chevron.left", label: "Back", action: onBack)
            Spacer()
            Text(title)
                .font(.system(size: 26, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.25), radius: 0, x: 0, y: 2)
            Spacer()
            if let trailing { trailing } else { Color.clear.frame(width: 46, height: 46) }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }
}

/// Soft sky background with drifting clouds.
struct SkyBackground: View {
    var body: some View {
        ZStack {
            Brand.background
            GeometryReader { geo in
                TimelineView(.animation(minimumInterval: 1 / 20)) { tl in
                    let t = tl.date.timeIntervalSinceReferenceDate
                    Canvas { ctx, size in
                        for i in 0..<6 {
                            let speed = 8.0 + Double(i) * 3
                            let w = size.width + 240
                            let x = (Double(i) * 173 + t * speed).truncatingRemainder(dividingBy: w) - 120
                            let y = Double(i) * size.height / 6 + 40
                            let s = 0.6 + Double(i % 3) * 0.25
                            var cloud = Path()
                            cloud.addEllipse(in: CGRect(x: x, y: y, width: 90 * s, height: 34 * s))
                            cloud.addEllipse(in: CGRect(x: x + 22 * s, y: y - 18 * s, width: 52 * s, height: 44 * s))
                            cloud.addEllipse(in: CGRect(x: x + 50 * s, y: y - 8 * s, width: 50 * s, height: 36 * s))
                            ctx.fill(cloud, with: .color(.white.opacity(0.22)))
                        }
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                }
            }
        }
        .ignoresSafeArea()
    }
}

/// The game's logo, drawn with SwiftUI.
struct LogoView: View {
    var scale: CGFloat = 1

    var body: some View {
        VStack(spacing: -10 * scale) {
            Text("BUS RUSH")
                .font(.system(size: 54 * scale, weight: .black, design: .rounded))
                .foregroundStyle(LinearGradient(colors: [.white, Color(red: 1, green: 0.93, blue: 0.7)], startPoint: .top, endPoint: .bottom))
                .shadow(color: Color(red: 0.85, green: 0.3, blue: 0.2), radius: 0, x: 0, y: 4 * scale)
                .shadow(color: .black.opacity(0.25), radius: 0, x: 0, y: 7 * scale)
            Text("TRAFFIC PUZZLE")
                .font(.system(size: 18 * scale, weight: .heavy, design: .rounded))
                .tracking(4 * scale)
                .foregroundStyle(.white)
                .padding(.horizontal, 14 * scale)
                .padding(.vertical, 5 * scale)
                .background(Capsule().fill(Brand.coral).shadow(color: .black.opacity(0.2), radius: 0, x: 0, y: 3))
                .padding(.top, 16 * scale)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Bus Rush: Traffic Puzzle")
    }
}

/// A bus rendered by the game's own texture code, for use in SwiftUI screens.
struct BusImage: View {
    var color: Int
    var length: Int = 3
    var capacity: Int = 6
    var theme: BusTheme = .classic
    var width: CGFloat = 120

    var body: some View {
        let size = TextureFactory.busSize(length: length)
        Image(uiImage: BusArt.image(color: color, length: length, capacity: capacity, theme: theme))
            .resizable()
            .aspectRatio(size.width / size.height, contentMode: .fit)
            .frame(width: width)
            .shadow(color: .black.opacity(0.25), radius: 3, x: 0, y: 3)
            .accessibilityHidden(true)
    }
}

@MainActor
enum BusArt {
    private static var cache: [String: UIImage] = [:]

    static func image(color: Int, length: Int, capacity: Int, theme: BusTheme) -> UIImage {
        let key = "\(color)-\(length)-\(capacity)-\(theme.rawValue)"
        if let i = cache[key] { return i }
        let tex = TextureFactory.shared.bus(color: color, length: length, capacity: capacity, theme: theme)
        let img = UIImage(cgImage: tex.cgImage())
        cache[key] = img
        return img
    }

    static func rider(color: Int, variant: Int, hat: RiderHat, theme: BusTheme = .classic) -> UIImage {
        UIImage(cgImage: TextureFactory.shared.rider(color: color, variant: variant, hat: hat, theme: theme, showMark: true).cgImage())
    }
}

struct Card<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Brand.card)
                .shadow(color: .black.opacity(0.15), radius: 0, x: 0, y: 4))
    }
}
