import SpriteKit
import UIKit

/// Stick juggling: drag the stick with a finger, keep the ball in the air. All graphics are drawn in code.
final class JuggleScene: SKScene {
    private enum Category {
        static let ball: UInt32 = 1 << 0
        static let blade: UInt32 = 1 << 1
        static let wall: UInt32 = 1 << 2
    }

    weak var game: JuggleGame?

    private let ballRadius: CGFloat = 14
    private let ball = SKNode()
    private let stick = SKNode()
    private var blade = SKShapeNode()
    private var targetPosition: CGPoint?
    private var stickVelocityX: CGFloat = 0
    private var lastStickX: CGFloat = 0
    private var lastUpdate: TimeInterval = 0
    private var lastHit: TimeInterval = 0
    private var currentTime: TimeInterval = 0
    private let haptics = UIImpactFeedbackGenerator(style: .light)

    // MARK: Setup

    override func didMove(to view: SKView) {
        backgroundColor = UIColor(red: 0.11, green: 0.33, blue: 0.62, alpha: 1)
        physicsWorld.contactDelegate = self
        removeAllChildren()
        drawCourt()
        buildWalls()
        buildBall()
        buildStick()
        reset()
    }

    override func didChangeSize(_ oldSize: CGSize) {
        guard view != nil, size.width > 0 else { return }
        removeAllChildren()
        drawCourt()
        buildWalls()
        addChild(ball)
        addChild(stick)
        clampStick()
    }

    private func drawCourt() {
        let lines = SKShapeNode()
        let path = CGMutablePath()
        // Centre line, centre circle and a goal crease at the bottom.
        path.move(to: CGPoint(x: 0, y: size.height * 0.62))
        path.addLine(to: CGPoint(x: size.width, y: size.height * 0.62))
        path.addEllipse(in: CGRect(x: size.width / 2 - 50, y: size.height * 0.62 - 50, width: 100, height: 100))
        path.addRect(CGRect(x: size.width / 2 - 70, y: -10, width: 140, height: 60))
        lines.path = path
        lines.strokeColor = UIColor.white.withAlphaComponent(0.35)
        lines.lineWidth = 3
        lines.zPosition = -1
        addChild(lines)
    }

    /// Left, top and right walls; the bottom is open so the ball can fall out.
    private func buildWalls() {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: -200))
        path.addLine(to: CGPoint(x: 0, y: size.height))
        path.addLine(to: CGPoint(x: size.width, y: size.height))
        path.addLine(to: CGPoint(x: size.width, y: -200))
        let walls = SKNode()
        walls.physicsBody = SKPhysicsBody(edgeChainFrom: path)
        walls.physicsBody?.categoryBitMask = Category.wall
        walls.physicsBody?.restitution = 0.8
        walls.physicsBody?.friction = 0
        addChild(walls)
    }

    private func buildBall() {
        ball.removeAllChildren()
        let body = SKShapeNode(circleOfRadius: ballRadius)
        body.fillColor = .white
        body.strokeColor = UIColor(white: 0.75, alpha: 1)
        body.lineWidth = 1.5
        ball.addChild(body)
        // Floorball holes.
        for index in 0..<6 {
            let angle = CGFloat(index) / 6 * .pi * 2
            let hole = SKShapeNode(circleOfRadius: 2.6)
            hole.fillColor = UIColor(white: 0.7, alpha: 1)
            hole.strokeColor = .clear
            hole.position = CGPoint(x: cos(angle) * 8, y: sin(angle) * 8)
            ball.addChild(hole)
        }
        let center = SKShapeNode(circleOfRadius: 2.6)
        center.fillColor = UIColor(white: 0.7, alpha: 1)
        center.strokeColor = .clear
        ball.addChild(center)

        let physics = SKPhysicsBody(circleOfRadius: ballRadius)
        physics.categoryBitMask = Category.ball
        physics.collisionBitMask = Category.wall
        physics.contactTestBitMask = Category.blade
        physics.restitution = 0.8
        physics.friction = 0
        physics.linearDamping = 0.05
        physics.usesPreciseCollisionDetection = true
        ball.physicsBody = physics
        ball.zPosition = 2
        addChild(ball)
    }

    private func buildStick() {
        stick.removeAllChildren()
        stick.zPosition = 1
        addChild(stick)
        rebuildBlade(width: JuggleRules.bladeWidth(forTouches: 0))
    }

    /// Blade (hitting surface) plus a shaft going up to the right, drawn as shapes.
    private func rebuildBlade(width: Double) {
        stick.removeAllChildren()
        let width = CGFloat(width)

        let shaft = SKShapeNode()
        let shaftPath = CGMutablePath()
        shaftPath.move(to: CGPoint(x: width / 2 - 6, y: 2))
        shaftPath.addLine(to: CGPoint(x: width / 2 + 70, y: 150))
        shaft.path = shaftPath
        shaft.strokeColor = UIColor(white: 0.15, alpha: 1)
        shaft.lineWidth = 7
        shaft.lineCap = .round
        stick.addChild(shaft)

        let grip = SKShapeNode()
        let gripPath = CGMutablePath()
        gripPath.move(to: CGPoint(x: width / 2 + 52, y: 115))
        gripPath.addLine(to: CGPoint(x: width / 2 + 70, y: 150))
        grip.path = gripPath
        grip.strokeColor = UIColor(red: 0.96, green: 0.77, blue: 0.09, alpha: 1)
        grip.lineWidth = 8
        grip.lineCap = .round
        stick.addChild(grip)

        blade = SKShapeNode(rectOf: CGSize(width: width, height: 12), cornerRadius: 6)
        blade.fillColor = UIColor(red: 0.95, green: 0.35, blue: 0.2, alpha: 1)
        blade.strokeColor = .white
        blade.lineWidth = 1.5
        stick.addChild(blade)

        let physics = SKPhysicsBody(rectangleOf: CGSize(width: width, height: 14))
        physics.isDynamic = false
        physics.categoryBitMask = Category.blade
        physics.collisionBitMask = 0
        physics.contactTestBitMask = Category.ball
        stick.physicsBody = physics
    }

    // MARK: Game flow

    /// Ball rests above the stick until the first tap.
    func reset() {
        game?.reset()
        physicsWorld.gravity = CGVector(dx: 0, dy: JuggleRules.gravity(forTouches: 0))
        rebuildBlade(width: JuggleRules.bladeWidth(forTouches: 0))
        stick.position = CGPoint(x: size.width / 2, y: size.height * 0.18)
        targetPosition = stick.position
        lastStickX = stick.position.x
        ball.position = CGPoint(x: size.width / 2, y: size.height * 0.45)
        ball.physicsBody?.isDynamic = false
        ball.physicsBody?.velocity = .zero
        ball.zRotation = 0
    }

    private func start() {
        game?.start()
        ball.physicsBody?.isDynamic = true
        ball.physicsBody?.velocity = CGVector(dx: 0, dy: 80)
        haptics.prepare()
    }

    override func update(_ currentTime: TimeInterval) {
        let delta = lastUpdate == 0 ? 0 : currentTime - lastUpdate
        lastUpdate = currentTime
        self.currentTime = currentTime

        if let target = targetPosition {
            // Follow the finger closely but smoothly.
            let factor: CGFloat = 0.6
            stick.position = CGPoint(
                x: stick.position.x + (target.x - stick.position.x) * factor,
                y: stick.position.y + (target.y - stick.position.y) * factor
            )
        }
        if delta > 0 {
            stickVelocityX = (stick.position.x - lastStickX) / CGFloat(delta)
        }
        lastStickX = stick.position.x

        if game?.phase == .playing, ball.position.y < -ballRadius * 2 {
            ball.physicsBody?.isDynamic = false
            game?.end()
        }
    }

    private func hit(at point: CGPoint) {
        guard game?.phase == .playing, let body = ball.physicsBody else { return }
        guard currentTime - lastHit > JuggleRules.hitCooldown, body.velocity.dy <= 40 else { return }
        lastHit = currentTime

        game?.registerTouch()
        let touches = game?.score ?? 0
        let gravity = JuggleRules.gravity(forTouches: touches)
        physicsWorld.gravity = CGVector(dx: 0, dy: gravity)
        let width = JuggleRules.bladeWidth(forTouches: touches)
        if abs(CGFloat(width) - blade.frame.width) > 1 {
            rebuildBlade(width: width)
        }

        let offset = Double((ball.position.x - stick.position.x) / (CGFloat(width) / 2))
        let height = Double(size.height) * Double.random(in: 0.45...0.6)
        // A little randomness so a motionless stick cannot juggle forever.
        let jitter = Double.random(in: -60...60)
        body.velocity = CGVector(
            dx: JuggleRules.horizontalSpeed(offset: offset, stickVelocityX: Double(stickVelocityX)) + jitter,
            dy: JuggleRules.launchSpeed(toHeight: height, gravity: gravity)
        )
        body.angularVelocity = CGFloat(-offset * 6)
        haptics.impactOccurred()
    }

    // MARK: Touches

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        moveStick(to: touch.location(in: self))
        if game?.phase == .ready {
            start()
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        moveStick(to: touch.location(in: self))
    }

    /// The blade sits a bit above the finger so the finger does not hide it.
    private func moveStick(to location: CGPoint) {
        targetPosition = CGPoint(x: location.x, y: location.y + 40)
        clampStick()
    }

    private func clampStick() {
        guard var target = targetPosition else { return }
        let half = blade.frame.width / 2
        target.x = min(max(target.x, half), max(half, size.width - half))
        target.y = min(max(target.y, 50), size.height * 0.4)
        targetPosition = target
    }
}

extension JuggleScene: @preconcurrency SKPhysicsContactDelegate {
    func didBegin(_ contact: SKPhysicsContact) {
        hit(at: contact.contactPoint)
    }
}
