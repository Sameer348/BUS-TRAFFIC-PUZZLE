import SpriteKit
import UIKit

/// Draws every game sprite in code (original artwork, no image files) and caches the textures.
@MainActor
final class TextureFactory {
    static let shared = TextureFactory()

    /// Bus textures are drawn at this many points per lot cell and scaled by SpriteKit.
    static let unit: CGFloat = 64

    private var cache: [String: SKTexture] = [:]

    private func cached(_ key: String, size: CGSize, draw: (CGContext, CGSize) -> Void) -> SKTexture {
        if let t = cache[key] { return t }
        let image = TextureFactory.image(size: size, draw: draw)
        let tex = SKTexture(image: image)
        tex.filteringMode = .linear
        cache[key] = tex
        return tex
    }

    static func image(size: CGSize, draw: (CGContext, CGSize) -> Void) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        format.opaque = false
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in draw(ctx.cgContext, size) }
    }

    // MARK: Bus

    /// Size of a bus sprite (facing right) in texture points.
    static func busSize(length: Int) -> CGSize {
        CGSize(width: CGFloat(length) * unit - 8, height: unit - 10)
    }

    /// Window centres (in a right-facing bus of `size`, origin at the centre, y up), seat order.
    static func windowCenters(length: Int, capacity: Int) -> [CGPoint] {
        let s = busSize(length: length)
        let perSide = capacity / 2
        let front = s.width / 2 - 26
        let rear = -s.width / 2 + 12
        let step = (front - rear) / CGFloat(perSide)
        var pts: [CGPoint] = []
        for i in 0..<perSide {
            let x = front - step * (CGFloat(i) + 0.5)
            pts.append(CGPoint(x: x, y: s.height / 2 - 7))
            pts.append(CGPoint(x: x, y: -s.height / 2 + 7))
        }
        return pts
    }

    func bus(color: Int, length: Int, capacity: Int, theme: BusTheme) -> SKTexture {
        let size = TextureFactory.busSize(length: length)
        return cached("bus-\(color)-\(length)-\(capacity)-\(theme.rawValue)", size: size) { ctx, size in
            let base = GameColor.base(color, theme: theme)
            let rect = CGRect(origin: .zero, size: size)
            let body = UIBezierPath(roundedRect: rect.insetBy(dx: 1, dy: 1), cornerRadius: 13)

            // Body gradient (lit from the top-left).
            ctx.saveGState()
            body.addClip()
            let colors = [base.adjusted(brightness: 1.18, saturation: 0.9).cgColor, base.cgColor,
                          base.adjusted(brightness: 0.72).cgColor] as CFArray
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.5, 1]) {
                ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: size.height), options: [])
            }
            ctx.restoreGState()

            // Outline.
            ctx.setStrokeColor(base.adjusted(brightness: 0.55).cgColor)
            ctx.setLineWidth(2)
            ctx.addPath(body.cgPath)
            ctx.strokePath()

            // Roof panel.
            let roof = CGRect(x: 10, y: 12, width: size.width - 40, height: size.height - 24)
            let roofPath = UIBezierPath(roundedRect: roof, cornerRadius: 8)
            ctx.setFillColor(base.adjusted(brightness: theme == .neon ? 0.6 : 1.12, saturation: 0.75).cgColor)
            ctx.addPath(roofPath.cgPath)
            ctx.fillPath()
            if capacity >= 8 {
                // Double-decker: a white upper-deck band.
                ctx.setFillColor(UIColor.white.withAlphaComponent(0.85).cgColor)
                ctx.fill(CGRect(x: roof.minX + 4, y: roof.midY - 3, width: roof.width - 8, height: 6))
            }
            // Roof shine.
            ctx.setFillColor(UIColor.white.withAlphaComponent(0.28).cgColor)
            ctx.addPath(UIBezierPath(roundedRect: CGRect(x: roof.minX + 4, y: roof.minY + 3, width: roof.width - 8, height: 5), cornerRadius: 2.5).cgPath)
            ctx.fillPath()

            // Windscreen at the front (right).
            let glass = UIBezierPath(roundedRect: CGRect(x: size.width - 26, y: 7, width: 17, height: size.height - 14), cornerRadius: 6)
            ctx.setFillColor(UIColor(hex: 0x23_2F_4A).cgColor)
            ctx.addPath(glass.cgPath)
            ctx.fillPath()
            ctx.setFillColor(UIColor(hex: 0x8F_D3_FF).withAlphaComponent(0.55).cgColor)
            ctx.fill(CGRect(x: size.width - 22, y: 10, width: 4, height: size.height - 20))
            // Rear window.
            ctx.setFillColor(UIColor(hex: 0x23_2F_4A).withAlphaComponent(0.85).cgColor)
            ctx.addPath(UIBezierPath(roundedRect: CGRect(x: 4, y: 12, width: 5, height: size.height - 24), cornerRadius: 2).cgPath)
            ctx.fillPath()

            // Headlights.
            ctx.setFillColor(UIColor(hex: 0xFF_F3_B0).cgColor)
            ctx.fillEllipse(in: CGRect(x: size.width - 8, y: 4, width: 6, height: 8))
            ctx.fillEllipse(in: CGRect(x: size.width - 8, y: size.height - 12, width: 6, height: 8))
            // Tail lights.
            ctx.setFillColor(UIColor(hex: 0xFF_4D_4D).cgColor)
            ctx.fill(CGRect(x: 2, y: 4, width: 3, height: 7))
            ctx.fill(CGRect(x: 2, y: size.height - 11, width: 3, height: 7))

            // Empty window sockets (riders appear in them as they board).
            ctx.setFillColor(UIColor(hex: 0x1C_25_3D).withAlphaComponent(0.8).cgColor)
            for c in TextureFactory.windowCenters(length: length, capacity: capacity) {
                let p = CGPoint(x: c.x + size.width / 2, y: size.height / 2 - c.y)
                ctx.addPath(UIBezierPath(roundedRect: CGRect(x: p.x - 5.5, y: p.y - 4, width: 11, height: 8), cornerRadius: 3).cgPath)
                ctx.fillPath()
            }

            // Direction arrow on the roof, towards the front.
            let ax = roof.maxX - 18, ay = size.height / 2
            let arrow = UIBezierPath()
            arrow.move(to: CGPoint(x: ax - 9, y: ay - 9))
            arrow.addLine(to: CGPoint(x: ax + 6, y: ay))
            arrow.addLine(to: CGPoint(x: ax - 9, y: ay + 9))
            arrow.lineWidth = 5
            arrow.lineCapStyle = .round
            arrow.lineJoinStyle = .round
            ctx.setStrokeColor(UIColor.black.withAlphaComponent(0.18).cgColor)
            ctx.setLineWidth(8)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)
            ctx.addPath(arrow.cgPath)
            ctx.strokePath()
            ctx.setStrokeColor(UIColor.white.cgColor)
            ctx.setLineWidth(5)
            ctx.addPath(arrow.cgPath)
            ctx.strokePath()
        }
    }

    func busShadow(length: Int) -> SKTexture {
        let s = TextureFactory.busSize(length: length)
        let size = CGSize(width: s.width + 16, height: s.height + 16)
        return cached("shadow-\(length)", size: size) { ctx, size in
            ctx.setShadow(offset: .zero, blur: 6, color: UIColor.black.withAlphaComponent(0.55).cgColor)
            ctx.setFillColor(UIColor.black.withAlphaComponent(0.45).cgColor)
            ctx.addPath(UIBezierPath(roundedRect: CGRect(x: 8, y: 8, width: s.width, height: s.height), cornerRadius: 13).cgPath)
            ctx.fillPath()
        }
    }

    // MARK: Marks (colour-blind shapes)

    func mark(_ c: Int) -> SKTexture {
        cached("mark-\(c)", size: CGSize(width: 32, height: 32)) { ctx, size in
            ctx.setShadow(offset: CGSize(width: 0, height: 1), blur: 1.5, color: UIColor.black.withAlphaComponent(0.35).cgColor)
            TextureFactory.drawMark(GameColor.mark(c), in: CGRect(origin: .zero, size: size).insetBy(dx: 5, dy: 5), ctx: ctx, color: .white)
        }
    }

    static func markPath(_ mark: GameColor.Mark, in r: CGRect) -> UIBezierPath {
        let c = CGPoint(x: r.midX, y: r.midY)
        let rad = min(r.width, r.height) / 2
        func polygon(_ n: Int, _ rot: CGFloat, _ radius: CGFloat) -> UIBezierPath {
            let p = UIBezierPath()
            for i in 0..<n {
                let a = rot + CGFloat(i) * 2 * .pi / CGFloat(n)
                let pt = CGPoint(x: c.x + cos(a) * radius, y: c.y + sin(a) * radius)
                i == 0 ? p.move(to: pt) : p.addLine(to: pt)
            }
            p.close()
            return p
        }
        switch mark {
        case .circle: return UIBezierPath(ovalIn: r.insetBy(dx: rad * 0.1, dy: rad * 0.1))
        case .square: return UIBezierPath(roundedRect: r.insetBy(dx: rad * 0.15, dy: rad * 0.15), cornerRadius: rad * 0.2)
        case .triangle: return polygon(3, -.pi / 2, rad * 1.05)
        case .diamond: return polygon(4, -.pi / 2, rad)
        case .hexagon: return polygon(6, 0, rad)
        case .star:
            let p = UIBezierPath()
            for i in 0..<10 {
                let a = -CGFloat.pi / 2 + CGFloat(i) * .pi / 5
                let rr = i % 2 == 0 ? rad : rad * 0.45
                let pt = CGPoint(x: c.x + cos(a) * rr, y: c.y + sin(a) * rr)
                i == 0 ? p.move(to: pt) : p.addLine(to: pt)
            }
            p.close()
            return p
        case .heart:
            let p = UIBezierPath()
            let w = rad * 2, h = rad * 2
            let x0 = c.x - rad, y0 = c.y - rad
            p.move(to: CGPoint(x: c.x, y: y0 + h * 0.92))
            p.addCurve(to: CGPoint(x: x0, y: y0 + h * 0.35), controlPoint1: CGPoint(x: x0 + w * 0.2, y: y0 + h * 0.75), controlPoint2: CGPoint(x: x0, y: y0 + h * 0.55))
            p.addArc(withCenter: CGPoint(x: x0 + w * 0.26, y: y0 + h * 0.3), radius: w * 0.26, startAngle: .pi, endAngle: 0, clockwise: true)
            p.addArc(withCenter: CGPoint(x: x0 + w * 0.74, y: y0 + h * 0.3), radius: w * 0.26, startAngle: .pi, endAngle: 0, clockwise: true)
            p.addCurve(to: CGPoint(x: c.x, y: y0 + h * 0.92), controlPoint1: CGPoint(x: x0 + w, y: y0 + h * 0.55), controlPoint2: CGPoint(x: x0 + w * 0.8, y: y0 + h * 0.75))
            p.close()
            return p
        case .cross:
            let t = rad * 0.38
            let p = UIBezierPath()
            p.append(UIBezierPath(roundedRect: CGRect(x: c.x - t, y: c.y - rad, width: 2 * t, height: 2 * rad), cornerRadius: t * 0.4))
            p.append(UIBezierPath(roundedRect: CGRect(x: c.x - rad, y: c.y - t, width: 2 * rad, height: 2 * t), cornerRadius: t * 0.4))
            p.usesEvenOddFillRule = false
            return p
        }
    }

    static func drawMark(_ mark: GameColor.Mark, in r: CGRect, ctx: CGContext, color: UIColor) {
        ctx.setFillColor(color.cgColor)
        ctx.addPath(markPath(mark, in: r).cgPath)
        ctx.fillPath()
    }

    // MARK: Riders

    static let skinTones: [UIColor] = [0xF6_D2_B5, 0xE8_B4_8E, 0xC6_8B_5E, 0x9A_63_3E, 0x6B_42_2A].map(UIColor.init(hex:))
    static let hairColors: [UIColor] = [0x2B_1E_16, 0x5A_3A_22, 0xC9_8A_3D, 0x1B_1B_1F, 0x8C_4A_2F].map(UIColor.init(hex:))

    static let riderSize = CGSize(width: 44, height: 62)

    func rider(color: Int, variant: Int, hat: RiderHat, theme: BusTheme, showMark: Bool) -> SKTexture {
        let key = "rider-\(color)-\(variant)-\(hat.rawValue)-\(theme.rawValue)-\(showMark)"
        return cached(key, size: TextureFactory.riderSize) { ctx, size in
            let base = GameColor.base(color, theme: theme)
            let skin = TextureFactory.skinTones[variant % TextureFactory.skinTones.count]
            let hair = TextureFactory.hairColors[(variant / 2) % TextureFactory.hairColors.count]
            // Shadow
            ctx.setFillColor(UIColor.black.withAlphaComponent(0.18).cgColor)
            ctx.fillEllipse(in: CGRect(x: 8, y: size.height - 7, width: size.width - 16, height: 6))
            // Body
            let bodyRect = CGRect(x: 7, y: 30, width: size.width - 14, height: 28)
            let body = UIBezierPath(roundedRect: bodyRect, byRoundingCorners: [.topLeft, .topRight, .bottomLeft, .bottomRight],
                                    cornerRadii: CGSize(width: 14, height: 12))
            ctx.saveGState()
            body.addClip()
            let colors = [base.adjusted(brightness: 1.15).cgColor, base.adjusted(brightness: 0.8).cgColor] as CFArray
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: bodyRect.minY), end: CGPoint(x: 0, y: bodyRect.maxY), options: [])
            }
            ctx.restoreGState()
            ctx.setStrokeColor(base.adjusted(brightness: 0.55).cgColor)
            ctx.setLineWidth(1.5)
            ctx.addPath(body.cgPath)
            ctx.strokePath()
            if showMark {
                TextureFactory.drawMark(GameColor.mark(color), in: CGRect(x: size.width / 2 - 7, y: 37, width: 14, height: 14), ctx: ctx, color: .white)
            }
            // Head
            let head = CGRect(x: size.width / 2 - 12, y: 8, width: 24, height: 24)
            ctx.setFillColor(skin.cgColor)
            ctx.fillEllipse(in: head)
            ctx.setStrokeColor(skin.adjusted(brightness: 0.75).cgColor)
            ctx.setLineWidth(1)
            ctx.strokeEllipse(in: head)
            // Hair
            if hat == .none || hat == .party || hat == .crown {
                ctx.setFillColor(hair.cgColor)
                let hairPath = UIBezierPath(arcCenter: CGPoint(x: head.midX, y: head.midY), radius: 12.5, startAngle: .pi * 1.05, endAngle: .pi * 1.95, clockwise: true)
                hairPath.addLine(to: CGPoint(x: head.midX, y: head.minY + 6))
                hairPath.close()
                ctx.addPath(hairPath.cgPath)
                ctx.fillPath()
            }
            // Face
            ctx.setFillColor(UIColor(hex: 0x2A_22_33).cgColor)
            ctx.fillEllipse(in: CGRect(x: head.midX - 6, y: head.midY - 1, width: 3.5, height: 4.5))
            ctx.fillEllipse(in: CGRect(x: head.midX + 2.5, y: head.midY - 1, width: 3.5, height: 4.5))
            ctx.setStrokeColor(UIColor(hex: 0x2A_22_33).cgColor)
            ctx.setLineWidth(1.4)
            ctx.setLineCap(.round)
            ctx.addArc(center: CGPoint(x: head.midX, y: head.midY + 4), radius: 3.5, startAngle: 0.25 * .pi, endAngle: 0.75 * .pi, clockwise: false)
            ctx.strokePath()
            ctx.setFillColor(UIColor(hex: 0xFF_8A_8A).withAlphaComponent(0.45).cgColor)
            ctx.fillEllipse(in: CGRect(x: head.minX + 2.5, y: head.midY + 2, width: 5, height: 3.5))
            ctx.fillEllipse(in: CGRect(x: head.maxX - 7.5, y: head.midY + 2, width: 5, height: 3.5))
            TextureFactory.drawHat(hat, head: head, ctx: ctx, accent: base)
        }
    }

    static func drawHat(_ hat: RiderHat, head: CGRect, ctx: CGContext, accent: UIColor) {
        switch hat {
        case .none:
            break
        case .cap:
            ctx.setFillColor(UIColor(hex: 0x33_55_CC).cgColor)
            ctx.addPath(UIBezierPath(arcCenter: CGPoint(x: head.midX, y: head.minY + 9), radius: 12, startAngle: .pi, endAngle: 0, clockwise: true).cgPath)
            ctx.fillPath()
            ctx.fill(CGRect(x: head.midX - 2, y: head.minY + 7, width: 18, height: 4))
        case .beanie:
            ctx.setFillColor(UIColor(hex: 0xE0_4F_5F).cgColor)
            ctx.addPath(UIBezierPath(arcCenter: CGPoint(x: head.midX, y: head.minY + 10), radius: 12.5, startAngle: .pi, endAngle: 0, clockwise: true).cgPath)
            ctx.fillPath()
            ctx.setFillColor(UIColor.white.cgColor)
            ctx.fill(CGRect(x: head.minX - 0.5, y: head.minY + 8, width: head.width + 1, height: 4))
            ctx.fillEllipse(in: CGRect(x: head.midX - 3.5, y: head.minY - 6, width: 7, height: 7))
        case .party:
            let p = UIBezierPath()
            p.move(to: CGPoint(x: head.midX - 8, y: head.minY + 4))
            p.addLine(to: CGPoint(x: head.midX + 1, y: head.minY - 8))
            p.addLine(to: CGPoint(x: head.midX + 9, y: head.minY + 4))
            p.close()
            ctx.setFillColor(UIColor(hex: 0xFF_C8_2E).cgColor)
            ctx.addPath(p.cgPath)
            ctx.fillPath()
            ctx.setFillColor(UIColor(hex: 0xFF_5C_A8).cgColor)
            ctx.fillEllipse(in: CGRect(x: head.midX - 2, y: head.minY - 11, width: 6, height: 6))
        case .crown:
            let p = UIBezierPath()
            let y = head.minY + 3
            p.move(to: CGPoint(x: head.midX - 10, y: y))
            p.addLine(to: CGPoint(x: head.midX - 10, y: y - 9))
            p.addLine(to: CGPoint(x: head.midX - 5, y: y - 4))
            p.addLine(to: CGPoint(x: head.midX, y: y - 11))
            p.addLine(to: CGPoint(x: head.midX + 5, y: y - 4))
            p.addLine(to: CGPoint(x: head.midX + 10, y: y - 9))
            p.addLine(to: CGPoint(x: head.midX + 10, y: y))
            p.close()
            ctx.setFillColor(UIColor(hex: 0xFF_CC_33).cgColor)
            ctx.addPath(p.cgPath)
            ctx.fillPath()
            ctx.setStrokeColor(UIColor(hex: 0xC8_8A_00).cgColor)
            ctx.setLineWidth(1)
            ctx.addPath(p.cgPath)
            ctx.strokePath()
        case .topHat:
            ctx.setFillColor(UIColor(hex: 0x22_22_2E).cgColor)
            ctx.fill(CGRect(x: head.midX - 13, y: head.minY + 3, width: 26, height: 4))
            ctx.fill(CGRect(x: head.midX - 8, y: head.minY - 10, width: 16, height: 14))
            ctx.setFillColor(accent.cgColor)
            ctx.fill(CGRect(x: head.midX - 8, y: head.minY, width: 16, height: 3))
        }
    }

    /// A rider's head as seen through a bus window.
    func seatHead(variant: Int) -> SKTexture {
        cached("head-\(variant % 10)", size: CGSize(width: 14, height: 12)) { ctx, size in
            let skin = TextureFactory.skinTones[variant % TextureFactory.skinTones.count]
            let hair = TextureFactory.hairColors[(variant / 2) % TextureFactory.hairColors.count]
            ctx.setFillColor(UIColor(hex: 0xBF_E6_FF).cgColor)
            ctx.addPath(UIBezierPath(roundedRect: CGRect(origin: .zero, size: size).insetBy(dx: 1, dy: 1), cornerRadius: 3).cgPath)
            ctx.fillPath()
            ctx.setFillColor(skin.cgColor)
            ctx.fillEllipse(in: CGRect(x: 3.5, y: 2.5, width: 7, height: 7))
            ctx.setFillColor(hair.cgColor)
            ctx.addPath(UIBezierPath(arcCenter: CGPoint(x: 7, y: 6), radius: 3.6, startAngle: .pi, endAngle: 0, clockwise: true).cgPath)
            ctx.fillPath()
        }
    }

    // MARK: Obstacles

    func cone() -> SKTexture {
        cached("cone", size: CGSize(width: 64, height: 64)) { ctx, size in
            ctx.setFillColor(UIColor.black.withAlphaComponent(0.2).cgColor)
            ctx.fillEllipse(in: CGRect(x: 10, y: 44, width: 44, height: 14))
            // Base plate
            ctx.setFillColor(UIColor(hex: 0x3A_3F_4F).cgColor)
            ctx.addPath(UIBezierPath(roundedRect: CGRect(x: 10, y: 44, width: 44, height: 10), cornerRadius: 4).cgPath)
            ctx.fillPath()
            // Cone body
            let p = UIBezierPath()
            p.move(to: CGPoint(x: 16, y: 46))
            p.addLine(to: CGPoint(x: 28, y: 8))
            p.addQuadCurve(to: CGPoint(x: 36, y: 8), controlPoint: CGPoint(x: 32, y: 5))
            p.addLine(to: CGPoint(x: 48, y: 46))
            p.close()
            ctx.saveGState()
            ctx.addPath(p.cgPath)
            ctx.clip()
            let colors = [UIColor(hex: 0xFF_A2_3A).cgColor, UIColor(hex: 0xF0_6A_12).cgColor] as CFArray
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                ctx.drawLinearGradient(g, start: CGPoint(x: 16, y: 0), end: CGPoint(x: 48, y: 0), options: [])
            }
            ctx.setFillColor(UIColor.white.cgColor)
            ctx.fill(CGRect(x: 0, y: 18, width: 64, height: 6))
            ctx.fill(CGRect(x: 0, y: 32, width: 64, height: 6))
            ctx.restoreGState()
            _ = size
        }
    }

    // MARK: Decorations

    func tree(_ variant: Int) -> SKTexture {
        cached("tree-\(variant % 3)", size: CGSize(width: 60, height: 60)) { ctx, size in
            let greens: [Int] = [0x3F_B9_5A, 0x2E_A3_6B, 0x6C_C2_45]
            let g = UIColor(hex: greens[variant % 3])
            ctx.setFillColor(UIColor.black.withAlphaComponent(0.16).cgColor)
            ctx.fillEllipse(in: CGRect(x: 10, y: 14, width: 46, height: 44))
            ctx.setFillColor(g.adjusted(brightness: 0.8).cgColor)
            ctx.fillEllipse(in: CGRect(x: 4, y: 6, width: 48, height: 46))
            ctx.setFillColor(g.cgColor)
            ctx.fillEllipse(in: CGRect(x: 8, y: 6, width: 38, height: 36))
            ctx.setFillColor(g.adjusted(brightness: 1.25).cgColor)
            ctx.fillEllipse(in: CGRect(x: 14, y: 10, width: 16, height: 13))
            _ = size
        }
    }

    func sparkle() -> SKTexture {
        cached("sparkle", size: CGSize(width: 24, height: 24)) { ctx, size in
            TextureFactory.drawMark(.star, in: CGRect(origin: .zero, size: size).insetBy(dx: 2, dy: 2), ctx: ctx, color: UIColor(hex: 0xFF_E0_66))
        }
    }

    func puff() -> SKTexture {
        cached("puff", size: CGSize(width: 24, height: 24)) { ctx, size in
            ctx.setFillColor(UIColor.white.withAlphaComponent(0.9).cgColor)
            ctx.fillEllipse(in: CGRect(origin: .zero, size: size).insetBy(dx: 2, dy: 2))
        }
    }

    func emptyCache() { cache.removeAll() }
}
