import SceneKit
import UIKit

@MainActor
final class Alive {
    private let figure: Figure
    private let root = SCNNode()
    private var parts: [String: SCNNode] = [:]
    private var wheels: [SCNNode] = []

    init(_ figure: Figure, on stage: Stage) {
        self.figure = figure
        for piece in figure.pieces {
            let part =
                parts[piece.part]
                ?? {
                    let node = SCNNode()
                    node.simdPosition = figure.pivots[piece.part] ?? .zero
                    root.addChildNode(node)
                    parts[piece.part] = node
                    return node
                }()
            let node = BrickNodes.node(piece.brick)
            node.simdPosition -= part.simdPosition
            part.addChildNode(node)
            wheels += node.childNodes.filter { $0.name == "wheel" }
        }
        stage.bricks.addChildNode(root)
        stage.levels = figure.levels + 1
    }

    func remove() { root.removeFromParentNode() }

    func perform() {
        let nodes = [root] + Array(parts.values) + wheels
        for node in nodes { node.removeAllActions() }
        root.simdPosition = .zero
        root.simdEulerAngles = .zero
        for part in parts.values { part.simdEulerAngles = .zero }
        guard !UIAccessibility.isReduceMotionEnabled else {
            (parts["tail"] ?? root).runAction(sway(x: 0, y: 0.12, z: 0, period: 1.2, count: 3))
            return
        }
        switch figure.show {
        case .bark:
            parts["tail"]?.runAction(sway(x: 0, y: 0, z: 0.42, period: 0.26, count: 10))
            parts["head"]?.runAction(
                .sequence([
                    sway(x: -0.16, y: 0, z: 0, period: 0.34, count: 2),
                    sway(x: 0, y: 0, z: 0.14, period: 0.9, count: 2),
                ]))
            root.runAction(.sequence([hop(0.9), hop(0.6)]))
        case .roar:
            parts["head"]?.runAction(.sequence([tilt(-0.3, 0.3), .wait(duration: 1.0), tilt(0.3, 0.5)]))
            parts["tail"]?.runAction(sway(x: 0, y: 0.24, z: 0, period: 0.8, count: 3))
            root.runAction(.sequence([.wait(duration: 1.6), hop(0.5), hop(0.5)]))
        case .dance:
            let turn = SCNAction.group([hop(1.1), spin(0.34)])
            root.runAction(.sequence([hop(0.6), hop(0.6), hop(0.6), hop(0.6), turn, turn, hop(0.8)]))
        case .drive:
            let ahead = SCNAction.moveBy(x: 0, y: 0, z: 24, duration: 0.95)
            ahead.timingMode = .easeIn
            let home = SCNAction.moveBy(x: 0, y: 0, z: 30, duration: 1.5)
            home.timingMode = .easeOut
            root.runAction(
                .sequence([.wait(duration: 0.4), ahead, .moveBy(x: 0, y: 0, z: -54, duration: 0), home]))
            for wheel in wheels {
                wheel.runAction(
                    .sequence([
                        .wait(duration: 0.4),
                        .rotateBy(x: 54 / CGFloat(BrickNodes.wheelRadius), y: 0, z: 0, duration: 2.45),
                    ]))
            }
        }
    }

    private func hop(_ height: CGFloat) -> SCNAction {
        let up = SCNAction.moveBy(x: 0, y: height, z: 0, duration: 0.17)
        let down = SCNAction.moveBy(x: 0, y: -height, z: 0, duration: 0.17)
        up.timingMode = .easeOut
        down.timingMode = .easeIn
        return .sequence([up, down])
    }

    private func spin(_ duration: Double) -> SCNAction {
        let action = SCNAction.rotateBy(x: 0, y: 2 * .pi, z: 0, duration: duration)
        action.timingMode = .easeInEaseOut
        return action
    }

    private func tilt(_ angle: CGFloat, _ duration: Double) -> SCNAction {
        let action = SCNAction.rotateBy(x: angle, y: 0, z: 0, duration: duration)
        action.timingMode = .easeInEaseOut
        return action
    }

    private func sway(x: Float, y: Float, z: Float, period: Double, count: Int) -> SCNAction {
        let reach = SIMD3(x, y, z)
        let total = period * Double(count)
        return .customAction(duration: total) { node, time in
            node.simdEulerAngles = reach * Float(sin(Double(time) / period * 2 * .pi))
        }
    }
}
