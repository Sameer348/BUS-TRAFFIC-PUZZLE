import SpriteKit
import UIKit

/// Renders a `GameState` and animates the outcome of each move. All rules live in `GameState`;
/// the scene only draws and reports taps to its model.
@MainActor
final class GameScene: SKScene {
    weak var model: GameViewModel?

    /// Space covered by the SwiftUI HUD at the top and the booster bar at the bottom.
    var topInset: CGFloat = 110
    var bottomInset: CGFloat = 110
    var theme: BusTheme = .classic
    var hat: RiderHat = .none
    var showMarks = true

    private struct Layout {
        var cell: CGFloat
        var bayCell: CGFloat
        var contentLeft: CGFloat
        var contentWidth: CGFloat
        var lotRect: CGRect
        var queueY: CGFloat
        var bayTop: CGFloat
        var bayHeight: CGFloat
        var slotX: [CGFloat]
        var topRoadY: CGFloat
        var bottomRoadY: CGFloat
        var leftRoadX: CGFloat
        var rightRoadX: CGFloat
        var road: CGFloat
        var riderHeight: CGFloat
        var riderSpacing: CGFloat
        var queueStartX: CGFloat
        var visibleRiders: Int
    }

    private var layout: Layout?
    private let background = SKSpriteNode()
    private let lotLayer = SKNode()
    private let bayLayer = SKNode()
    private let queueLayer = SKNode()
    private let fxLayer = SKNode()
    private let hintLayer = SKNode()
    private var busNodes: [Int: BusNode] = [:]
    private var bayNodes: [Int: BusNode] = [:]
    private var obstacleNodes: [GridPoint: SKSpriteNode] = [:]
    private var queueNodes: [SKSpriteNode] = []
    private let moreLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private var builtSize: CGSize = .zero
    private var builtBayCount = 0

    override init(size: CGSize) {
        super.init(size: size)
        scaleMode = .resizeFill
        anchorPoint = .zero
        backgroundColor = UIColor(hex: 0x6F_C9_7A)
        background.anchorPoint = .zero
        background.zPosition = -10
        addChild(background)
        lotLayer.zPosition = 10
        bayLayer.zPosition = 20
        queueLayer.zPosition = 30
        fxLayer.zPosition = 50
        hintLayer.zPosition = 60
        [lotLayer, bayLayer, queueLayer, fxLayer, hintLayer].forEach(addChild)
        moreLabel.fontSize = 15
        moreLabel.fontColor = UIColor(hex: 0x2B_2F_4A)
        moreLabel.horizontalAlignmentMode = .center
        moreLabel.verticalAlignmentMode = .center
        moreLabel.zPosition = 31
        addChild(moreLabel)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) { fatalError() }

    override func didMove(to view: SKView) {
        view.ignoresSiblingOrder = true
        rebuild()
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        guard size.width > 10, size.height > 10, size != builtSize, model != nil else { return }
        rebuild()
    }

    // MARK: Layout

    private func computeLayout(_ st: GameState) -> Layout {
        let W = size.width, H = size.height
        let contentW = min(W - 20, 620)
        let left = (W - contentW) / 2
        let top = H - topInset - 4
        let bottom = bottomInset + 4
        let usableH = max(200, top - bottom)
        let slots = st.bays.count
        let riderH = min(58, max(36, usableH * 0.075))
        let qH = riderH + 8
        let cols = CGFloat(st.level.cols), rows = CGFloat(st.level.rows)
        let gap: CGFloat = 6
        let bayFactor: CGFloat = 3.3
        var cell = contentW / (cols + 1.3)
        var bayCell = min(contentW / (CGFloat(max(slots, 5)) * 1.2), cell * 0.95)
        func needed() -> CGFloat { qH + bayCell * bayFactor + gap + (rows + 1.3) * cell }
        if needed() > usableH {
            cell = (usableH - qH - bayCell * bayFactor - gap) / (rows + 1.3)
            bayCell = min(bayCell, cell * 0.95)
            cell = (usableH - qH - bayCell * bayFactor - gap) / (rows + 1.3)
        }
        cell = floor(max(18, cell))
        let road = cell * 0.65
        let lotW = cols * cell, lotH = rows * cell
        let blockH = qH + bayCell * bayFactor + gap + road * 2 + lotH
        let extra = max(0, usableH - blockH)
        let blockTop = top - extra * 0.4
        let queueY = blockTop - qH / 2
        let bayTop = blockTop - qH
        let bayH = bayCell * bayFactor
        let lotTop = bayTop - bayH - gap - road
        let lotRect = CGRect(x: W / 2 - lotW / 2, y: lotTop - lotH, width: lotW, height: lotH)
        let spacing = bayCell * 1.2
        let slotX = (0..<slots).map { W / 2 + (CGFloat($0) - CGFloat(slots - 1) / 2) * spacing }
        let riderSpacing = riderH * 0.6
        let startX = left + riderH * 0.9
        let visible = max(4, Int((contentW - riderH * 1.6) / riderSpacing))
        return Layout(cell: cell, bayCell: bayCell, contentLeft: left, contentWidth: contentW, lotRect: lotRect,
                      queueY: queueY, bayTop: bayTop, bayHeight: bayH, slotX: slotX,
                      topRoadY: lotRect.maxY + road / 2, bottomRoadY: lotRect.minY - road / 2,
                      leftRoadX: lotRect.minX - road / 2, rightRoadX: lotRect.maxX + road / 2, road: road,
                      riderHeight: riderH, riderSpacing: riderSpacing, queueStartX: startX, visibleRiders: visible)
    }

    private func cellCenter(_ p: GridPoint, _ L: Layout) -> CGPoint {
        CGPoint(x: L.lotRect.minX + (CGFloat(p.x) + 0.5) * L.cell, y: L.lotRect.maxY - (CGFloat(p.y) + 0.5) * L.cell)
    }

    private func busCenter(_ b: BusSpec, _ L: Layout) -> CGPoint {
        let cells = b.cells
        let a = cellCenter(cells[0], L), z = cellCenter(cells[cells.count - 1], L)
        return CGPoint(x: (a.x + z.x) / 2, y: (a.y + z.y) / 2)
    }

    private func bayPosition(slot: Int, length: Int, _ L: Layout) -> CGPoint {
        let x = slot < L.slotX.count ? L.slotX[slot] : L.slotX.last ?? size.width / 2
        let busLen = CGFloat(length) * L.bayCell
        return CGPoint(x: x, y: L.bayTop - L.bayCell * 0.18 - busLen / 2)
    }

    private func riderPosition(_ i: Int, _ L: Layout) -> CGPoint {
        CGPoint(x: L.queueStartX + CGFloat(i) * L.riderSpacing, y: L.queueY - 2)
    }

    private func gridPoint(at p: CGPoint, _ L: Layout) -> GridPoint? {
        guard L.lotRect.contains(p) else { return nil }
        return GridPoint(Int((p.x - L.lotRect.minX) / L.cell), Int((L.lotRect.maxY - p.y) / L.cell))
    }

    // MARK: Building

    /// Redraws everything from the model's current state (no animation).
    func rebuild(sparkle: Bool = false) {
        guard let model, size.width > 10 else { return }
        removeAction(forKey: "timeline")
        let st = model.state
        let L = computeLayout(st)
        layout = L
        if builtSize != size || builtBayCount != st.bays.count || background.texture == nil {
            drawBackground(L, st)
            builtSize = size
            builtBayCount = st.bays.count
        }
        [lotLayer, bayLayer, queueLayer, fxLayer, hintLayer].forEach { $0.removeAllChildren() }
        busNodes.removeAll()
        bayNodes.removeAll()
        obstacleNodes.removeAll()
        queueNodes.removeAll()

        let coneTex = TextureFactory.shared.cone()
        for o in st.obstacles {
            let n = SKSpriteNode(texture: coneTex)
            n.size = CGSize(width: L.cell * 0.92, height: L.cell * 0.92)
            n.position = cellCenter(o, L)
            n.zPosition = 1
            lotLayer.addChild(n)
            obstacleNodes[o] = n
        }
        for b in st.lot {
            let n = BusNode(spec: b, theme: theme, showMark: showMarks)
            n.setScale(L.cell / TextureFactory.unit)
            n.position = busCenter(b, L)
            n.zPosition = 2 + CGFloat(b.id) * 0.01
            lotLayer.addChild(n)
            busNodes[b.id] = n
        }
        for (slot, bay) in st.bays.enumerated() {
            guard let bay else { continue }
            let spec = BusSpec(id: bay.busID, color: bay.color, x: 0, y: 0, length: bay.length, capacity: bay.capacity, direction: .up)
            let n = BusNode(spec: spec, theme: theme, showMark: showMarks)
            n.setScale(L.bayCell / TextureFactory.unit)
            n.position = bayPosition(slot: slot, length: bay.length, L)
            n.setFilled(bay.filled)
            bayLayer.addChild(n)
            bayNodes[slot] = n
        }
        layoutQueue(L, st, animatedFrom: nil)
        if sparkle { sparkleBurst(at: CGPoint(x: size.width / 2, y: L.lotRect.midY), count: 26, spread: L.lotRect.width / 2) }
    }

    private func makeRider(index: Int, color: Int, _ L: Layout) -> SKSpriteNode {
        let variant = (index * 7 + (model?.state.level.number ?? 0) * 3) % 10
        let tex = TextureFactory.shared.rider(color: color, variant: variant, hat: hat, theme: theme, showMark: showMarks)
        let n = SKSpriteNode(texture: tex)
        n.size = CGSize(width: L.riderHeight * 0.71, height: L.riderHeight)
        n.zPosition = CGFloat(1000 - index % 1000) * 0.001
        return n
    }

    private func layoutQueue(_ L: Layout, _ st: GameState, animatedFrom: Int?) {
        let visible = Array(st.upcomingQueue.prefix(L.visibleRiders))
        for (i, c) in visible.enumerated() {
            let n = makeRider(index: st.queueIndex + i, color: c, L)
            n.position = riderPosition(i, L)
            queueLayer.addChild(n)
            queueNodes.append(n)
        }
        updateMoreLabel(L, st)
    }

    private func updateMoreLabel(_ L: Layout, _ st: GameState) {
        let hidden = st.remainingPassengers - min(st.remainingPassengers, L.visibleRiders)
        moreLabel.text = hidden > 0 ? "+\(hidden)" : ""
        moreLabel.fontSize = max(12, L.riderHeight * 0.3)
        moreLabel.position = CGPoint(x: riderPosition(L.visibleRiders, L).x - L.riderSpacing * 0.1, y: L.queueY + L.riderHeight * 0.1)
    }

    // MARK: Background art

    private func drawBackground(_ L: Layout, _ st: GameState) {
        let W = size.width, H = size.height
        let night = theme == .neon
        let seedBase = UInt64(st.level.number)
        let image = TextureFactory.image(size: size) { ctx, size in
            func r(_ rect: CGRect) -> CGRect { CGRect(x: rect.minX, y: H - rect.maxY, width: rect.width, height: rect.height) }

            // Grass
            let grass = (night ? [UIColor(hex: 0x1D_24_4A), UIColor(hex: 0x12_16_33)] : [UIColor(hex: 0x86_D9_7C), UIColor(hex: 0x4F_B8_6C)]).map(\.cgColor) as CFArray
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: grass, locations: [0, 1]) {
                ctx.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: H), options: [])
            }
            // Grass texture dots
            var rng = SeededRandom(seed: seedBase &+ 99)
            ctx.setFillColor(UIColor.white.withAlphaComponent(night ? 0.04 : 0.12).cgColor)
            for _ in 0..<Int(W * H / 900) {
                let x = CGFloat(rng.unit()) * W, y = CGFloat(rng.unit()) * H
                ctx.fillEllipse(in: CGRect(x: x, y: y, width: 3, height: 2))
            }

            let asphalt = night ? UIColor(hex: 0x2A_2E_45) : UIColor(hex: 0x55_5B_6E)
            let asphaltLight = night ? UIColor(hex: 0x34_39_55) : UIColor(hex: 0x63_6A_7E)

            // Ring road around the lot
            let ring = L.lotRect.insetBy(dx: -L.road, dy: -L.road)
            ctx.setFillColor(UIColor.black.withAlphaComponent(0.15).cgColor)
            ctx.addPath(UIBezierPath(roundedRect: r(ring).offsetBy(dx: 0, dy: 4), cornerRadius: L.road * 1.2).cgPath)
            ctx.fillPath()
            ctx.setFillColor(asphalt.cgColor)
            ctx.addPath(UIBezierPath(roundedRect: r(ring), cornerRadius: L.road * 1.2).cgPath)
            ctx.fillPath()
            // Dashed centre line of the ring
            ctx.setStrokeColor(UIColor(hex: 0xFF_E0_7A).withAlphaComponent(0.8).cgColor)
            ctx.setLineWidth(max(1.5, L.road * 0.08))
            ctx.setLineDash(phase: 0, lengths: [L.cell * 0.3, L.cell * 0.25])
            ctx.addPath(UIBezierPath(roundedRect: r(L.lotRect.insetBy(dx: -L.road / 2, dy: -L.road / 2)), cornerRadius: L.road * 0.7).cgPath)
            ctx.strokePath()
            ctx.setLineDash(phase: 0, lengths: [])

            // Connector from ring road to the station
            let bayRect = CGRect(x: (L.slotX.first ?? W / 2) - L.bayCell * 0.65, y: L.bayTop - L.bayHeight,
                                 width: (L.slotX.last ?? W / 2) - (L.slotX.first ?? W / 2) + L.bayCell * 1.3, height: L.bayHeight)
            let connector = CGRect(x: min(bayRect.minX, ring.minX), y: ring.maxY - L.road, width: max(bayRect.maxX, ring.maxX) - min(bayRect.minX, ring.minX), height: bayRect.minY - ring.maxY + L.road + 2)
            ctx.setFillColor(asphalt.cgColor)
            ctx.addPath(UIBezierPath(roundedRect: r(connector), cornerRadius: L.road * 0.5).cgPath)
            ctx.fillPath()

            // Lot surface + parking grid
            ctx.setFillColor(asphaltLight.cgColor)
            ctx.addPath(UIBezierPath(roundedRect: r(L.lotRect), cornerRadius: L.cell * 0.18).cgPath)
            ctx.fillPath()
            ctx.setStrokeColor(UIColor.white.withAlphaComponent(0.16).cgColor)
            ctx.setLineWidth(1)
            for c in 1..<st.level.cols {
                let x = L.lotRect.minX + CGFloat(c) * L.cell
                ctx.move(to: CGPoint(x: x, y: H - L.lotRect.maxY + 4))
                ctx.addLine(to: CGPoint(x: x, y: H - L.lotRect.minY - 4))
            }
            for rr in 1..<st.level.rows {
                let y = H - (L.lotRect.maxY - CGFloat(rr) * L.cell)
                ctx.move(to: CGPoint(x: L.lotRect.minX + 4, y: y))
                ctx.addLine(to: CGPoint(x: L.lotRect.maxX - 4, y: y))
            }
            ctx.strokePath()
            // Curb
            ctx.setStrokeColor(UIColor.white.withAlphaComponent(0.55).cgColor)
            ctx.setLineWidth(2)
            ctx.addPath(UIBezierPath(roundedRect: r(L.lotRect), cornerRadius: L.cell * 0.18).cgPath)
            ctx.strokePath()

            // Station: bays
            ctx.setFillColor(asphalt.cgColor)
            ctx.addPath(UIBezierPath(roundedRect: r(bayRect), cornerRadius: 10).cgPath)
            ctx.fillPath()
            ctx.setStrokeColor(UIColor.white.withAlphaComponent(0.85).cgColor)
            ctx.setLineWidth(2)
            let spacing = L.bayCell * 1.2
            for (i, x) in L.slotX.enumerated() {
                let lx = x - spacing / 2
                if i > 0 {
                    ctx.move(to: CGPoint(x: lx, y: H - bayRect.maxY + 6))
                    ctx.addLine(to: CGPoint(x: lx, y: H - bayRect.minY - L.bayCell * 0.3))
                }
                // Painted bay number
                let label = "\(i + 1)" as NSString
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: L.bayCell * 0.32, weight: .heavy),
                    .foregroundColor: UIColor.white.withAlphaComponent(0.35),
                ]
                let ts = label.size(withAttributes: attrs)
                label.draw(at: CGPoint(x: x - ts.width / 2, y: H - bayRect.minY - ts.height - 4), withAttributes: attrs)
            }
            ctx.strokePath()

            // Sidewalk with the waiting line
            let walk = CGRect(x: L.contentLeft, y: L.queueY - L.riderHeight * 0.55, width: L.contentWidth, height: L.riderHeight * 1.0)
            ctx.setFillColor(UIColor.black.withAlphaComponent(0.12).cgColor)
            ctx.addPath(UIBezierPath(roundedRect: r(walk).offsetBy(dx: 0, dy: 3), cornerRadius: 12).cgPath)
            ctx.fillPath()
            ctx.setFillColor((night ? UIColor(hex: 0x4A_4F_75) : UIColor(hex: 0xF3_E6_C8)).cgColor)
            ctx.addPath(UIBezierPath(roundedRect: r(walk), cornerRadius: 12).cgPath)
            ctx.fillPath()
            ctx.setStrokeColor(UIColor.black.withAlphaComponent(0.07).cgColor)
            ctx.setLineWidth(1)
            var tx = walk.minX + 18
            while tx < walk.maxX {
                ctx.move(to: CGPoint(x: tx, y: H - walk.maxY + 2))
                ctx.addLine(to: CGPoint(x: tx, y: H - walk.minY - 2))
                tx += 18
            }
            ctx.strokePath()
            // Yellow curb between sidewalk and bays
            ctx.setFillColor(UIColor(hex: 0xFF_C9_3C).cgColor)
            ctx.fill(r(CGRect(x: bayRect.minX + 6, y: walk.minY - 3, width: bayRect.width - 12, height: 4)))

            // Bus-stop sign at the front of the line
            let signX = L.contentLeft + L.riderHeight * 0.32
            let signTop = L.queueY + L.riderHeight * 0.55
            ctx.setFillColor(UIColor(hex: 0x6B_72_88).cgColor)
            ctx.fill(r(CGRect(x: signX - 1.5, y: L.queueY - L.riderHeight * 0.45, width: 3, height: L.riderHeight * 0.9)))
            ctx.setFillColor(UIColor(hex: 0x2F_7B_F0).cgColor)
            let sign = CGRect(x: signX - L.riderHeight * 0.2, y: signTop - L.riderHeight * 0.4, width: L.riderHeight * 0.4, height: L.riderHeight * 0.4)
            ctx.addPath(UIBezierPath(roundedRect: r(sign), cornerRadius: 4).cgPath)
            ctx.fillPath()
            if let busGlyph = UIImage(systemName: "bus.fill")?.withTintColor(.white, renderingMode: .alwaysOriginal) {
                busGlyph.draw(in: r(sign).insetBy(dx: sign.width * 0.18, dy: sign.height * 0.18))
            }

            // Trees on the grass, away from roads and the station
            var trng = SeededRandom(seed: seedBase &+ 7)
            let blocked = [ring.insetBy(dx: -8, dy: -8), bayRect.insetBy(dx: -10, dy: -10), walk.insetBy(dx: -6, dy: -10), connector.insetBy(dx: -6, dy: -6)]
            var placed = 0
            for _ in 0..<160 where placed < 14 {
                let s = CGFloat(22 + trng.int(18))
                let x = CGFloat(trng.unit()) * (W - s), y = CGFloat(trng.unit()) * (H - s)
                let tr = CGRect(x: x, y: y, width: s, height: s)
                if blocked.contains(where: { $0.intersects(tr) }) { continue }
                let greens: [Int] = night ? [0x22_4A_55, 0x2B_3F_66, 0x1F_5A_4E] : [0x3F_B9_5A, 0x2E_A3_6B, 0x6C_C2_45]
                let g = UIColor(hex: greens[trng.int(3)])
                let rr = r(tr)
                ctx.setFillColor(UIColor.black.withAlphaComponent(0.16).cgColor)
                ctx.fillEllipse(in: rr.offsetBy(dx: 3, dy: 4))
                ctx.setFillColor(g.adjusted(brightness: 0.82).cgColor)
                ctx.fillEllipse(in: rr)
                ctx.setFillColor(g.cgColor)
                ctx.fillEllipse(in: rr.insetBy(dx: s * 0.1, dy: s * 0.1).offsetBy(dx: -s * 0.06, dy: -s * 0.06))
                ctx.setFillColor(g.adjusted(brightness: 1.25).cgColor)
                ctx.fillEllipse(in: CGRect(x: rr.minX + s * 0.25, y: rr.minY + s * 0.2, width: s * 0.28, height: s * 0.22))
                placed += 1
            }
            _ = size
        }
        background.texture = SKTexture(image: image)
        background.size = size
        background.position = .zero
    }

    // MARK: Touch

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first, let L = layout, let model else { return }
        let p = touch.location(in: self)
        if model.isRemovingObstacle {
            if let g = gridPoint(at: p, L), model.state.obstacles.contains(g) {
                model.removeObstacle(at: g)
            } else {
                model.cancelObstacleRemoval()
            }
            return
        }
        guard let g = gridPoint(at: p, L) ?? nearestCell(p, L), let id = model.state.busID(at: g) else { return }
        guard let outcome = model.tapBus(id) else { return }
        animate(outcome)
    }

    /// Lets slightly-off taps just outside the lot still hit the edge bus.
    private func nearestCell(_ p: CGPoint, _ L: Layout) -> GridPoint? {
        let expanded = L.lotRect.insetBy(dx: -L.cell * 0.3, dy: -L.cell * 0.3)
        guard expanded.contains(p) else { return nil }
        let x = min(max(0, Int((p.x - L.lotRect.minX) / L.cell)), (model?.state.level.cols ?? 1) - 1)
        let y = min(max(0, Int((L.lotRect.maxY - p.y) / L.cell)), (model?.state.level.rows ?? 1) - 1)
        return GridPoint(x, y)
    }

    // MARK: Move animation

    private func vector(_ d: Direction) -> CGVector { CGVector(dx: d.dx, dy: -d.dy) }

    func animate(_ outcome: MoveOutcome) {
        guard let L = layout, let model else { return }
        clearHint()
        switch outcome {
        case .ignored:
            model.animationsFinished()
        case let .blocked(id, freeCells, blocker):
            animateBump(id: id, freeCells: freeCells, blocker: blocker, L)
        case let .exited(id, slot, events):
            animateExit(id: id, slot: slot, events: events, L, model.state)
        }
    }

    private func animateBump(id: Int, freeCells: Int, blocker: Blocker, _ L: Layout) {
        guard let node = busNodes[id] else { model?.animationsFinished(); return }
        let v = vector(node.spec.direction)
        let dist = (CGFloat(freeCells) + (blocker == .noBaySpace ? 0.0 : 0.22)) * L.cell + (blocker == .noBaySpace ? L.cell * 0.2 : 0)
        let out = SKAction.moveBy(x: v.dx * dist, y: v.dy * dist, duration: 0.06 + 0.035 * Double(freeCells))
        out.timingMode = .easeIn
        let back = SKAction.moveBy(x: -v.dx * dist, y: -v.dy * dist, duration: 0.2)
        back.timingMode = .easeOut
        node.run(.sequence([out, .run { [weak self] in self?.impact(blocker) }, back]))
        node.flash(.red)
        run(.sequence([.wait(forDuration: 0.42), .run { [weak self] in self?.model?.animationsFinished() }]), withKey: "timeline")
    }

    private func impact(_ blocker: Blocker) {
        let shake = SKAction.sequence([.moveBy(x: 3, y: 0, duration: 0.03), .moveBy(x: -6, y: 0, duration: 0.05),
                                       .moveBy(x: 5, y: 0, duration: 0.04), .moveBy(x: -2, y: 0, duration: 0.03)])
        switch blocker {
        case .bus(let other):
            busNodes[other]?.run(shake)
            busNodes[other]?.flash(.white)
        case .obstacle(let p):
            obstacleNodes[p]?.run(.sequence([.rotate(byAngle: 0.25, duration: 0.05), .rotate(byAngle: -0.45, duration: 0.08), .rotate(byAngle: 0.2, duration: 0.06)]))
        case .noBaySpace:
            for n in bayNodes.values { n.run(shake) }
        }
    }

    /// Route a leaving bus takes: out of the lot, round the ring road, into its bay.
    private func route(for bus: BusSpec, from start: CGPoint, slot: Int, _ L: Layout) -> [CGPoint] {
        let bay = bayPosition(slot: slot, length: bus.length, L)
        let entry = CGPoint(x: bay.x, y: L.topRoadY)
        var pts: [CGPoint] = []
        switch bus.direction {
        case .up:
            pts = [CGPoint(x: start.x, y: L.topRoadY), entry]
        case .left:
            pts = [CGPoint(x: L.leftRoadX, y: start.y), CGPoint(x: L.leftRoadX, y: L.topRoadY), entry]
        case .right:
            pts = [CGPoint(x: L.rightRoadX, y: start.y), CGPoint(x: L.rightRoadX, y: L.topRoadY), entry]
        case .down:
            let sideX = start.x < L.lotRect.midX ? L.leftRoadX : L.rightRoadX
            pts = [CGPoint(x: start.x, y: L.bottomRoadY), CGPoint(x: sideX, y: L.bottomRoadY),
                   CGPoint(x: sideX, y: L.topRoadY), entry]
        }
        pts.append(bay)
        return pts
    }

    private func animateExit(id: Int, slot: Int, events: [SettleEvent], _ L: Layout, _ st: GameState) {
        guard let node = busNodes.removeValue(forKey: id) else { rebuild(); model?.animationsFinished(); return }
        AudioManager.shared.play(.move)
        node.removeFromParent()
        bayLayer.addChild(node)
        node.zPosition = 5

        // Drive the route.
        let speed = max(900, L.cell * 26)
        var actions: [SKAction] = []
        var pos = node.position
        var angle = node.zRotation
        var t: TimeInterval = 0
        let pts = route(for: node.spec, from: pos, slot: slot, L)
        for (i, p) in pts.enumerated() {
            let dx = p.x - pos.x, dy = p.y - pos.y
            let dist = hypot(dx, dy)
            guard dist > 0.5 else { continue }
            let heading = atan2(dy, dx)
            if abs(remainder(heading - angle, 2 * .pi)) > 0.01 {
                let turn = SKAction.rotate(toAngle: heading, duration: 0.07, shortestUnitArc: true)
                actions.append(turn)
                t += 0.07
                angle = heading
            }
            let d = TimeInterval(dist / speed) + (i == 0 ? 0.05 : 0)
            let move = SKAction.move(to: p, duration: d)
            move.timingMode = i == 0 ? .easeIn : (i == pts.count - 1 ? .easeOut : .linear)
            if i >= pts.count - 2 {
                actions.append(.group([move, .scale(to: L.bayCell / TextureFactory.unit, duration: d)]))
            } else {
                actions.append(move)
            }
            t += d
            pos = p
        }
        if abs(remainder(.pi / 2 - angle, 2 * .pi)) > 0.01 {
            actions.append(.rotate(toAngle: .pi / 2, duration: 0.06, shortestUnitArc: true))
            t += 0.06
        }
        actions.append(.run { [weak node] in node?.keepMarkUpright() })
        node.run(.sequence(actions))
        node.run(.repeat(.sequence([.wait(forDuration: 0.03), .run { [weak node] in node?.keepMarkUpright() }]), count: Int(t / 0.03) + 2))
        bayNodes[slot] = node

        // Riders board one after another; full buses depart.
        let arrive = t
        var time = arrive + 0.04
        let boards = events.filter { if case .board = $0 { return true } else { return false } }.count
        // Make sure there is a node for every rider that will board plus a full visible line afterwards.
        let needed = boards + L.visibleRiders
        let upcoming = Array(st.queue[(st.queueIndex - boards)...].prefix(needed))
        while queueNodes.count < upcoming.count {
            let i = queueNodes.count
            let n = makeRider(index: st.queueIndex - boards + i, color: upcoming[i], L)
            n.position = riderPosition(i, L)
            n.alpha = i < L.visibleRiders ? 1 : 0
            queueLayer.addChild(n)
            queueNodes.append(n)
        }

        for e in events {
            switch e {
            case let .board(slot, _, _, seat):
                guard !queueNodes.isEmpty, let target = bayNodes[slot] else { continue }
                let rider = queueNodes.removeFirst()
                let dest = bayPosition(slot: slot, length: target.spec.length, L)
                let hop = SKAction.group([.move(to: dest, duration: 0.2), .scale(to: 0.35, duration: 0.2),
                                          .sequence([.wait(forDuration: 0.12), .fadeOut(withDuration: 0.08)])])
                hop.timingMode = .easeIn
                rider.run(.sequence([.wait(forDuration: time), .fadeIn(withDuration: 0), .moveBy(x: 0, y: L.riderHeight * 0.15, duration: 0.05), hop, .removeFromParent()]))
                target.run(.sequence([.wait(forDuration: time + 0.24), .run { [weak target] in
                    target?.fillSeat(seat)
                    AudioManager.shared.play(.board, volume: 0.7)
                }]))
                time += 0.08
            case let .depart(slot, _):
                guard let n = bayNodes.removeValue(forKey: slot) else { continue }
                let leaveAt = time + 0.3
                let up = SKAction.moveBy(x: 0, y: size.height, duration: 0.6)
                up.timingMode = .easeIn
                n.run(.sequence([.wait(forDuration: leaveAt), .run { [weak self, weak n] in
                    AudioManager.shared.play(.depart, volume: 0.8)
                    Haptics.light()
                    if let n, let self { self.puffs(at: n.position, scale: L.bayCell) }
                }, .scale(by: 1.08, duration: 0.08), .group([up, .fadeOut(withDuration: 0.6)]), .removeFromParent()]))
                time += 0.15
            }
        }

        // Shuffle the line forward while riders board.
        let shiftDuration = max(0.18, time - arrive)
        for (i, n) in queueNodes.enumerated() {
            let p = riderPosition(i, L)
            let visible = i < L.visibleRiders
            n.run(.sequence([.wait(forDuration: arrive), .group([.move(to: p, duration: shiftDuration),
                                                                 .fadeAlpha(to: visible ? 1 : 0, duration: shiftDuration)])]))
        }
        // Drop nodes beyond the visible line once they have moved.
        let extra = queueNodes.count > L.visibleRiders ? Array(queueNodes[L.visibleRiders...]) : []
        queueNodes = Array(queueNodes.prefix(L.visibleRiders))
        for n in extra { n.run(.sequence([.wait(forDuration: arrive + shiftDuration), .removeFromParent()])) }

        let total = max(time, arrive + shiftDuration) + 0.1
        run(.sequence([.wait(forDuration: total), .run { [weak self] in
            guard let self, let L = self.layout, let st = self.model?.state else { return }
            self.updateMoreLabel(L, st)
            self.model?.animationsFinished()
        }]), withKey: "timeline")
    }

    // MARK: Effects

    private func puffs(at p: CGPoint, scale: CGFloat) {
        let tex = TextureFactory.shared.puff()
        for i in 0..<6 {
            let n = SKSpriteNode(texture: tex)
            n.size = CGSize(width: scale * 0.4, height: scale * 0.4)
            n.position = CGPoint(x: p.x + CGFloat(i - 3) * scale * 0.12, y: p.y - scale)
            n.alpha = 0.8
            fxLayer.addChild(n)
            let a = SKAction.group([.moveBy(x: CGFloat(i - 3) * 6, y: -scale * 0.5, duration: 0.5), .scale(to: 1.8, duration: 0.5), .fadeOut(withDuration: 0.5)])
            n.run(.sequence([a, .removeFromParent()]))
        }
    }

    func sparkleBurst(at p: CGPoint, count: Int, spread: CGFloat) {
        let tex = TextureFactory.shared.sparkle()
        var rng = SeededRandom(seed: UInt64(count) &+ UInt64(Int(p.x)))
        for _ in 0..<count {
            let n = SKSpriteNode(texture: tex)
            let s = CGFloat(10 + rng.int(14))
            n.size = CGSize(width: s, height: s)
            n.position = CGPoint(x: p.x + CGFloat(rng.unit() * 2 - 1) * spread, y: p.y + CGFloat(rng.unit() * 2 - 1) * spread * 0.6)
            n.setScale(0)
            fxLayer.addChild(n)
            n.run(.sequence([.wait(forDuration: rng.unit() * 0.25), .group([.scale(to: 1, duration: 0.18), .rotate(byAngle: 2, duration: 0.6)]),
                             .fadeOut(withDuration: 0.3), .removeFromParent()]))
        }
    }

    func celebrate() {
        let colors = (0..<8).map { GameColor.base($0, theme: theme) }
        var rng = SeededRandom(seed: 2024)
        for _ in 0..<90 {
            let n = SKSpriteNode(color: colors[rng.int(colors.count)], size: CGSize(width: 7 + rng.int(6), height: 10 + rng.int(8)))
            n.position = CGPoint(x: CGFloat(rng.unit()) * size.width, y: size.height + 20)
            n.zRotation = CGFloat(rng.unit()) * .pi
            fxLayer.addChild(n)
            let fall = SKAction.moveBy(x: CGFloat(rng.unit() * 2 - 1) * 80, y: -size.height - 60, duration: 1.6 + rng.unit() * 1.4)
            fall.timingMode = .easeIn
            n.run(.sequence([.wait(forDuration: rng.unit() * 0.6), .group([fall, .rotate(byAngle: CGFloat(rng.unit() * 10), duration: 2.5)]), .removeFromParent()]))
        }
    }

    // MARK: Hints & obstacle picking

    func showHint(busID: Int) {
        clearHint()
        guard let node = busNodes[busID], let L = layout else { return }
        let ring = SKShapeNode(circleOfRadius: L.cell * 0.75)
        ring.strokeColor = .white
        ring.lineWidth = 4
        ring.glowWidth = 3
        ring.fillColor = UIColor.white.withAlphaComponent(0.12)
        ring.position = node.position
        hintLayer.addChild(ring)
        ring.run(.repeatForever(.sequence([.scale(to: 1.15, duration: 0.45), .scale(to: 0.9, duration: 0.45)])))
        if let img = UIImage(systemName: "hand.point.up.left.fill")?.withTintColor(.white, renderingMode: .alwaysOriginal) {
            let hand = SKSpriteNode(texture: SKTexture(image: img))
            hand.size = CGSize(width: L.cell * 0.8, height: L.cell * 0.8)
            hand.position = CGPoint(x: node.position.x + L.cell * 0.35, y: node.position.y - L.cell * 0.55)
            hintLayer.addChild(hand)
            hand.run(.repeatForever(.sequence([.moveBy(x: -6, y: 8, duration: 0.45), .moveBy(x: 6, y: -8, duration: 0.45)])))
        }
    }

    func clearHint() { hintLayer.removeAllChildren() }

    func highlightObstacles(_ on: Bool) {
        for n in obstacleNodes.values {
            n.removeAction(forKey: "pick")
            n.setScale(1)
            if on {
                n.run(.repeatForever(.sequence([.scale(to: 1.15, duration: 0.3), .scale(to: 0.95, duration: 0.3)])), withKey: "pick")
            }
        }
    }

    func blastObstacle(_ p: GridPoint) {
        guard let n = obstacleNodes.removeValue(forKey: p) else { return }
        sparkleBurst(at: n.position, count: 10, spread: n.size.width * 0.6)
        n.run(.sequence([.group([.scale(to: 0.1, duration: 0.25), .rotate(byAngle: 3, duration: 0.25), .fadeOut(withDuration: 0.25)]), .removeFromParent()]))
    }

    func repaintBuses() {
        guard let st = model?.state else { return }
        for b in st.lot {
            guard let n = busNodes[b.id], n.spec.color != b.color else { continue }
            n.run(.sequence([.scale(by: 0.85, duration: 0.1), .run { [weak n, theme] in n?.repaint(b.color, theme: theme) }, .scale(by: 1 / 0.85, duration: 0.12)]))
            sparkleBurst(at: n.position, count: 3, spread: 12)
        }
    }
}
