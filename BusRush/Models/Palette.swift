import SwiftUI
import UIKit

/// The eight rider/bus colours. Each one also has a shape, so the game never depends on colour alone.
enum GameColor {
    static let names = ["Cherry", "Ocean", "Lime", "Sunny", "Grape", "Tangerine", "Bubblegum", "Lagoon"]

    /// Shape drawn on bus roofs and rider shirts (colour-blind friendly).
    enum Mark: Int, CaseIterable {
        case circle, square, triangle, star, diamond, heart, hexagon, cross
    }

    static func mark(_ c: Int) -> Mark { Mark(rawValue: c % 8) ?? .circle }

    /// Base colours per theme. Hues stay in the same family in every theme so marks and colours agree.
    static func base(_ c: Int, theme: BusTheme) -> UIColor {
        let i = ((c % 8) + 8) % 8
        switch theme {
        case .classic:
            return [0xE8_3B_4A, 0x2F_7B_F0, 0x45_C1_4E, 0xF6_C2_2B, 0x8E_52_E0, 0xF4_7F_1F, 0xF2_5C_B4, 0x1E_BF_B8].map(UIColor.init(hex:))[i]
        case .pastel:
            return [0xF2_7C_86, 0x74_A6_F5, 0x7F_D6_86, 0xF7_D7_6A, 0xB3_8D_F0, 0xF7_A8_6A, 0xF5_9A_D0, 0x67_D6_CF].map(UIColor.init(hex:))[i]
        case .neon:
            return [0xFF_2E_55, 0x2E_8C_FF, 0x3D_FF_6E, 0xFF_E5_2E, 0xB0_4C_FF, 0xFF_8A_1F, 0xFF_45_C7, 0x15_F0_E0].map(UIColor.init(hex:))[i]
        case .retro:
            return [0xC8_44_3E, 0x3A_6E_B0, 0x5E_9E_48, 0xE3_B2_3C, 0x7A_55_A6, 0xD9_7A_2B, 0xD0_6A_96, 0x3E_9C_96].map(UIColor.init(hex:))[i]
        }
    }

    static func swiftUI(_ c: Int, theme: BusTheme = .classic) -> Color { Color(uiColor: base(c, theme: theme)) }
}

/// Unlockable looks for the buses. Earned with stars, never bought with money.
enum BusTheme: String, Codable, CaseIterable, Identifiable, Sendable {
    case classic, pastel, retro, neon

    var id: String { rawValue }

    var title: String {
        switch self {
        case .classic: return "Classic"
        case .pastel: return "Candy"
        case .retro: return "Retro"
        case .neon: return "Neon Night"
        }
    }

    var starsNeeded: Int {
        switch self {
        case .classic: return 0
        case .pastel: return 30
        case .retro: return 120
        case .neon: return 300
        }
    }
}

/// Hats riders can wear. Bought with coins earned in play.
enum RiderHat: String, Codable, CaseIterable, Identifiable, Sendable {
    case none, cap, beanie, party, crown, topHat

    var id: String { rawValue }

    var title: String {
        switch self {
        case .none: return "No Hat"
        case .cap: return "Cap"
        case .beanie: return "Beanie"
        case .party: return "Party Hat"
        case .crown: return "Crown"
        case .topHat: return "Top Hat"
        }
    }

    var price: Int {
        switch self {
        case .none: return 0
        case .cap: return 200
        case .beanie: return 300
        case .party: return 450
        case .crown: return 900
        case .topHat: return 700
        }
    }
}

extension UIColor {
    convenience init(hex: Int) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }

    func adjusted(brightness factor: CGFloat, saturation sFactor: CGFloat = 1) -> UIColor {
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard getHue(&h, saturation: &s, brightness: &b, alpha: &a) else { return self }
        return UIColor(hue: h, saturation: min(1, s * sFactor), brightness: min(1, b * factor), alpha: a)
    }
}

/// App-wide colours for the interface.
enum Brand {
    static let skyTop = Color(red: 0.36, green: 0.72, blue: 1.0)
    static let skyBottom = Color(red: 0.55, green: 0.40, blue: 0.98)
    static let ink = Color(red: 0.12, green: 0.13, blue: 0.26)
    static let gold = Color(red: 1.0, green: 0.78, blue: 0.20)
    static let mint = Color(red: 0.22, green: 0.82, blue: 0.56)
    static let coral = Color(red: 1.0, green: 0.42, blue: 0.42)
    static let card = Color.white.opacity(0.94)

    static var background: LinearGradient {
        LinearGradient(colors: [skyTop, skyBottom], startPoint: .top, endPoint: .bottom)
    }
}
