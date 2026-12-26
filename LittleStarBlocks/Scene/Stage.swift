import SceneKit
import UIKit

@MainActor
final class Stage {
    let scene = SCNScene()
    let camera = SCNNode()
    let bricks = SCNNode()
    let ghosts = Ghosts()
    private let lights = SCNNode()
    private let moon = SCNNode()
    private let key = SCNLight()
    private let keyNode = SCNNode()
    private var glide: Glide?
    private(set) var nodes: [Int: SCNNode] = [:]
    var glideTime = 0.45

    var viewpoint = Viewpoint() { didSet { if viewpoint != oldValue { aimCamera() } } }

    var levels = 0 { didSet { if levels != oldValue { aimLight() } } }

    var castsShadows: Bool {
        get { key.castsShadow }
        set { key.castsShadow = newValue }
    }

    init(showsMoon: Bool = true, background: Any? = nil) {
        scene.background.contents = background
        camera.camera = SCNCamera()
        camera.camera?.zNear = 1
        camera.camera?.zFar = 2400
        for node in [camera, bricks, ghosts.root, lights] { scene.rootNode.addChildNode(node) }
        addLights()
        if showsMoon {
            moon.addChildNode(Self.moonNode())
            scene.rootNode.addChildNode(moon)
        }
        aimCamera()
    }

    private func addLights() {
        key.type = .directional
        key.intensity = 820
        key.color = UIColor(hex: 0xFFF6E8)
        key.castsShadow = true
        key.shadowMode = .forward
        key.shadowMapSize = CGSize(width: 1024, height: 1024)
        key.shadowSampleCount = 4
        key.shadowRadius = 2.5
        key.shadowColor = UIColor(hex: 0x141C4A).withAlphaComponent(0.42)
        key.shadowBias = 0.02
        key.zNear = 1
        key.automaticallyAdjustsShadowProjection = false
        keyNode.light = key
        lights.addChildNode(keyNode)
        aimLight()

        let fill = SCNLight()
        fill.type = .directional
        fill.intensity = 230
        fill.color = UIColor(hex: 0xBFD0FF)
        let fillNode = SCNNode()
        fillNode.light = fill
        fillNode.position = SCNVector3(18, 8, 14)
        fillNode.look(at: SCNVector3Zero)
        lights.addChildNode(fillNode)

        let ambient = SCNLight()
        ambient.type = .ambient
        ambient.intensity = 520
        ambient.color = UIColor(hex: 0xE4E6FF)
        let ambientNode = SCNNode()
        ambientNode.light = ambient
        lights.addChildNode(ambientNode)
    }

    private func aimLight() {
        let middle = Float(levels) * Brick.height / 2
        let toLight = simd_normalize(SIMD3<Float>(-16, 30, 14))
        let flat = (1 - toLight.y * toLight.y).squareRoot()
        let radius = Float(Board.radius) + 1
        let away = max(37, radius * flat + middle * toLight.y + 6)
        key.orthographicScale = Double(max(13, radius * toLight.y + middle * flat + 2))
        key.zFar = Double(max(80, away * 2))
        keyNode.simdPosition = SIMD3(0, middle, 0) + toLight * away
        keyNode.simdLook(at: SIMD3(0, middle, 0))
    }

    private static func moonNode() -> SCNNode {
        var mesh = Mesh()
        let radius = Float(Board.radius) + 0.45
        mesh.transform = Mesh.move(0, -0.9, 0)
        mesh.peg(Mesh.circle(radius, sides: 96), height: 0.9, bevel: 0.22)
        mesh.paint = .light
        for x in -Board.radius..<Board.radius {
            for z in -Board.radius..<Board.radius where Board.contains(Cell(x: x, z: z)) {
                mesh.transform = Mesh.move(Float(x) + 0.5, 0, Float(z) + 0.5)
                mesh.peg(BrickNodes.stud, height: 0.1, bevel: 0.04)
            }
        }
        let geometry = mesh.geometry()
        geometry.materials = [BrickNodes.plastic(Palette.moon), BrickNodes.plastic(Palette.moonStar)]
        return SCNNode(geometry: geometry)
    }

    private func aimCamera() {
        let view = viewpoint
        camera.simdTransform = simd_float4x4(
            SIMD4(view.right, 0), SIMD4(view.up, 0), SIMD4(view.back, 0), SIMD4(view.eye, 1))
        lights.simdEulerAngles.y = view.yaw
        guard let lens = camera.camera, view.size.width > 0, view.size.height > 0 else { return }
        lens.fieldOfView = CGFloat(Viewpoint.fieldOfView) * 180 / .pi
        var projection = lens.projectionTransform
        projection.m11 = 2 * view.focal / Float(view.size.width)
        projection.m22 = 2 * view.focal / Float(view.size.height)
        projection.m31 = 1 - 2 * Float(view.center.x / view.size.width)
        projection.m32 = 2 * Float(view.center.y / view.size.height) - 1
        lens.projectionTransform = projection
    }

    @discardableResult
    func add(_ brick: Brick) -> SCNNode {
        let node = BrickNodes.node(brick)
        nodes[brick.id] = node
        bricks.addChildNode(node)
        levels = max(levels, brick.level + 1)
        return node
    }

    func show(_ board: Board) {
        levels = board.levels
        let ids = Set(board.bricks.map(\.id))
        for id in nodes.keys where !ids.contains(id) { remove(id: id) }
        for brick in board.bricks {
            guard let node = nodes[brick.id] else {
                add(brick)
                continue
            }
            node.simdPosition = brick.center
            node.simdEulerAngles.y = Float(brick.turn) * .pi / 2
        }
    }

    func drop(_ brick: Brick) {
        let node = nodes[brick.id] ?? add(brick)
        node.removeAllActions()
        node.simdScale = SIMD3(1, 1, 1)
        node.simdPosition = brick.center
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        node.simdPosition.y += 0.9
        let fall = SCNAction.moveBy(x: 0, y: -0.9, z: 0, duration: 0.09)
        fall.timingMode = .easeIn
        let squash = SCNAction.customAction(duration: 0.22) { node, time in
            let progress = Float(time) / 0.22
            node.simdScale.y = 1 - 0.16 * sin(progress * .pi) * (1 - progress)
        }
        node.runAction(.sequence([fall, squash]))
    }

    func wobble(id: Int) {
        guard let node = nodes[id], !node.hasActions else { return }
        let angle = CGFloat(0.05)
        node.runAction(
            .sequence([
                .rotateBy(x: 0, y: angle, z: 0, duration: 0.05), .rotateBy(x: 0, y: -2 * angle, z: 0, duration: 0.09),
                .rotateBy(x: 0, y: angle, z: 0, duration: 0.05),
            ]))
    }

    func glide(to goal: Viewpoint) {
        glide?.stop()
        guard glideTime > 0, !UIAccessibility.isReduceMotionEnabled else {
            viewpoint = goal
            return
        }
        glide = Glide(from: viewpoint, to: goal, duration: glideTime) { [weak self] in self?.viewpoint = $0 }
    }

    func stopGliding() {
        glide?.stop()
        glide = nil
    }

    func remove(id: Int) {
        nodes[id]?.removeFromParentNode()
        nodes[id] = nil
    }

    static func ring(radius: Float, y: Float) -> [SIMD3<Float>] {
        (0..<24).map { index in
            let angle = Float(index) / 24 * 2 * .pi
            return SIMD3(cos(angle) * radius, y, sin(angle) * radius)
        }
    }
}

@MainActor
private final class Glide: NSObject {
    private let from: Viewpoint
    private let goal: Viewpoint
    private let duration: Double
    private let update: (Viewpoint) -> Void
    private let began = CACurrentMediaTime()
    private var link: CADisplayLink?

    init(from: Viewpoint, to goal: Viewpoint, duration: Double, update: @escaping (Viewpoint) -> Void) {
        self.from = from
        self.goal = goal
        self.duration = duration
        self.update = update
        super.init()
        link = CADisplayLink(target: self, selector: #selector(tick))
        link?.add(to: .main, forMode: .common)
    }

    func stop() { link?.invalidate() }

    @objc private func tick() {
        let time = min(1, (CACurrentMediaTime() - began) / duration)
        update(from.mixed(with: goal, Float(1 - pow(1 - time, 3))))
        if time >= 1 { stop() }
    }
}
