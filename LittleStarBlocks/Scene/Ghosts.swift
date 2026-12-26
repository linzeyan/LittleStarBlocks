import SceneKit
import UIKit

@MainActor
final class Ghosts {
    let root = SCNNode()
    private let faint = SCNNode()
    private let open = SCNNode()
    private let landing = SCNNode()
    private let stars = SCNNode()
    private var made: [Int: (isOpen: Bool, nodes: [SCNNode])] = [:]
    private static var materials: [String: SCNMaterial] = [:]
    private static var geometries: [String: SCNGeometry] = [:]

    init() {
        for node in [faint, open, landing, stars] { root.addChildNode(node) }
    }

    func show(faint later: [Brick], open now: [Brick]) {
        let wanted = now.map { ($0, true) } + later.map { ($0, false) }
        let places = Dictionary(uniqueKeysWithValues: wanted.map { ($0.0.id, $0.1) })
        for (id, ghost) in made where places[id] != ghost.isOpen {
            for node in ghost.nodes { node.removeFromParentNode() }
            made[id] = nil
        }
        for (brick, isOpen) in wanted where made[brick.id] == nil {
            let nodes =
                isOpen ? add(brick, to: open, alpha: 0.66, order: 10) : add(brick, to: faint, alpha: 0.32, order: 20)
            made[brick.id] = (isOpen, nodes)
        }
    }

    func mark(_ slots: [Brick]) {
        for node in stars.childNodes { node.removeFromParentNode() }
        for slot in slots {
            let star = SCNNode(geometry: Self.star)
            star.castsShadow = false
            star.renderingOrder = 40
            star.constraints = [SCNBillboardConstraint()]
            star.simdPosition = slot.center + SIMD3(0, Brick.height + 0.95, 0)
            stars.addChildNode(star)
        }
    }

    func wave(forever: Bool = false) {
        stars.removeAllActions()
        stars.simdPosition = .zero
        open.removeAllActions()
        open.opacity = 1
        guard !stars.childNodes.isEmpty, !UIAccessibility.isReduceMotionEnabled else { return }
        func beat(_ out: SCNAction, _ back: SCNAction) -> SCNAction {
            out.timingMode = .easeInEaseOut
            back.timingMode = .easeInEaseOut
            let once = SCNAction.sequence([out, back])
            return forever ? .repeatForever(once) : .repeat(once, count: 2)
        }
        stars.runAction(
            beat(.moveBy(x: 0, y: 0.28, z: 0, duration: 0.55), .moveBy(x: 0, y: -0.28, z: 0, duration: 0.55)))
        open.runAction(beat(.fadeOpacity(to: 0.45, duration: 0.55), .fadeOpacity(to: 1, duration: 0.55)))
    }

    private static let star: SCNGeometry = {
        var mesh = Mesh()
        mesh.transform = Mesh.turn(.pi / 2, SIMD3(1, 0, 0))
        mesh.peg(Mesh.star(0.5), height: 0.16, bevel: 0.07)
        let geometry = mesh.geometry()
        let material = BrickNodes.plastic(Palette.star).copy() as! SCNMaterial
        material.emission.contents = UIColor(hex: 0x6B4E00)
        material.readsFromDepthBuffer = false
        geometry.materials = [material]
        return geometry
    }()

    func showLanding(_ brick: Brick?) {
        for node in landing.childNodes { node.removeFromParentNode() }
        if let brick { add(brick, to: landing, alpha: 0.78, order: 30) }
    }

    @discardableResult
    private func add(_ brick: Brick, to parent: SCNNode, alpha: CGFloat, order: Int) -> [SCNNode] {
        [true, false].map { isMask in
            let node = BrickNodes.node(brick)
            node.enumerateHierarchy { child, _ in
                guard let geometry = child.geometry else { return }
                child.geometry = Self.geometry(geometry, alpha: alpha, isMask: isMask)
                child.castsShadow = false
                child.renderingOrder = order + (isMask ? 0 : 1)
            }
            parent.addChildNode(node)
            return node
        }
    }

    private static func geometry(_ solid: SCNGeometry, alpha: CGFloat, isMask: Bool) -> SCNGeometry {
        let key = "\(ObjectIdentifier(solid)) \(isMask ? 0 : alpha)"
        if let geometry = geometries[key] { return geometry }
        let geometry = solid.copy() as! SCNGeometry
        geometry.materials = solid.materials.map { material($0, alpha: alpha, isMask: isMask) }
        geometries[key] = geometry
        return geometry
    }

    private static func material(_ solid: SCNMaterial, alpha: CGFloat, isMask: Bool) -> SCNMaterial {
        let key = "\(ObjectIdentifier(solid)) \(isMask ? 0 : alpha)"
        if let material = materials[key] { return material }
        let material = solid.copy() as! SCNMaterial
        material.transparency = isMask ? 0.001 : alpha
        material.blendMode = .alpha
        if alpha < 0.5, let color = solid.diffuse.contents as? UIColor {
            material.diffuse.contents = Palette.ghost(color)
            material.emission.contents = UIColor(white: 0.16, alpha: 1)
        }
        material.writesToDepthBuffer = isMask
        if isMask { material.colorBufferWriteMask = [] }
        materials[key] = material
        return material
    }
}
