import SpriteKit

/// One bus on screen: body, soft shadow, colour-blind mark and the riders seen through its windows.
@MainActor
final class BusNode: SKNode {
    private(set) var spec: BusSpec
    private let shadow: SKSpriteNode
    private let body: SKSpriteNode
    private let markNode: SKSpriteNode
    private var heads: [SKSpriteNode] = []
    private let windowCenters: [CGPoint]
    private(set) var filled = 0

    init(spec: BusSpec, theme: BusTheme, showMark: Bool) {
        self.spec = spec
        let f = TextureFactory.shared
        shadow = SKSpriteNode(texture: f.busShadow(length: spec.length))
        shadow.alpha = 0.55
        shadow.position = CGPoint(x: 0, y: -3)
        body = SKSpriteNode(texture: f.bus(color: spec.color, length: spec.length, capacity: spec.capacity, theme: theme))
        markNode = SKSpriteNode(texture: f.mark(spec.color))
        markNode.size = CGSize(width: 24, height: 24)
        windowCenters = TextureFactory.windowCenters(length: spec.length, capacity: spec.capacity)
        super.init()
        addChild(shadow)
        addChild(body)
        // Mark sits in the rear half of the roof.
        let s = TextureFactory.busSize(length: spec.length)
        markNode.position = CGPoint(x: -s.width / 2 + (spec.length == 2 ? 30 : 38), y: 0)
        markNode.isHidden = !showMark
        markNode.zPosition = 2
        addChild(markNode)
        for (i, c) in windowCenters.enumerated() {
            let h = SKSpriteNode(texture: f.seatHead(variant: i * 3 + spec.id))
            h.size = CGSize(width: 11, height: 8)
            h.position = c
            h.zPosition = 1
            h.isHidden = true
            heads.append(h)
            addChild(h)
        }
        setDirection(spec.direction)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) { fatalError() }

    static func angle(_ d: Direction) -> CGFloat {
        switch d {
        case .right: return 0
        case .up: return .pi / 2
        case .left: return .pi
        case .down: return -.pi / 2
        }
    }

    func setDirection(_ d: Direction) {
        zRotation = BusNode.angle(d)
        keepMarkUpright()
    }

    func keepMarkUpright() {
        markNode.zRotation = -zRotation
    }

    func repaint(_ color: Int, theme: BusTheme) {
        spec.color = color
        body.texture = TextureFactory.shared.bus(color: color, length: spec.length, capacity: spec.capacity, theme: theme)
        markNode.texture = TextureFactory.shared.mark(color)
    }

    func setFilled(_ n: Int) {
        filled = n
        for (i, h) in heads.enumerated() { h.isHidden = i >= n }
    }

    func fillSeat(_ seat: Int) {
        guard seat < heads.count else { return }
        filled = max(filled, seat + 1)
        let h = heads[seat]
        h.isHidden = false
        h.setScale(0.2)
        h.run(.sequence([.scale(to: 1.3, duration: 0.08), .scale(to: 1, duration: 0.08)]))
    }

    func flash(_ color: UIColor) {
        body.run(.sequence([.colorize(with: color, colorBlendFactor: 0.55, duration: 0.07),
                            .wait(forDuration: 0.12),
                            .colorize(withColorBlendFactor: 0, duration: 0.15)]))
    }

    /// Unscaled size of the bus sprite, facing right.
    var baseSize: CGSize { TextureFactory.busSize(length: spec.length) }
}
