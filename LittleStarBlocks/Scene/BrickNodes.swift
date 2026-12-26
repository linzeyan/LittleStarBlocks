import SceneKit
import UIKit

@MainActor
enum BrickNodes {
    static let gap: Float = 0.025
    static let bevel: Float = 0.07
    static let studHeight: Float = 0.2
    static let stud = Mesh.star(0.4)
    static let wheelRadius: Float = 0.6

    private static var bodies: [BrickKind: (geometry: SCNGeometry, paints: [Mesh.Paint])] = [:]
    private static var painted: [String: SCNGeometry] = [:]
    private static var materials: [String: SCNMaterial] = [:]

    static func node(_ brick: Brick) -> SCNNode {
        let node = node(brick.kind, brick.color)
        node.simdPosition = brick.center
        node.simdEulerAngles.y = Float(brick.turn) * .pi / 2
        return node
    }

    static func node(_ kind: BrickKind, _ color: BrickColor) -> SCNNode {
        let node = SCNNode(geometry: geometry(kind, color))
        if kind == .wheels {
            for side in [Float(-1), 1] {
                let wheel = SCNNode(geometry: wheelGeometry(side))
                wheel.name = "wheel"
                wheel.simdPosition = SIMD3(side * 1.12, wheelRadius, 0)
                node.addChildNode(wheel)
            }
        }
        return node
    }

    static func geometry(_ kind: BrickKind, _ color: BrickColor) -> SCNGeometry {
        let key = "\(kind.rawValue)-\(color.rawValue)"
        if let geometry = painted[key] { return geometry }
        let body =
            bodies[kind]
            ?? {
                let mesh = mesh(kind)
                return (mesh.geometry(), mesh.paints)
            }()
        bodies[kind] = body
        let geometry = body.geometry.copy() as! SCNGeometry
        geometry.materials = body.paints.map { material($0, color) }
        painted[key] = geometry
        return geometry
    }

    static func material(_ paint: Mesh.Paint, _ color: BrickColor) -> SCNMaterial {
        switch paint {
        case .brick: return plastic(Palette.brick(color))
        case .dark: return plastic(Palette.ink)
        case .light: return plastic(UIColor(hex: 0xFFFFFF))
        case .glass: return plastic(UIColor(hex: 0xBFE9FA))
        case .leaf: return plastic(UIColor(hex: 0x2FA45A))
        case .gold: return plastic(Palette.star)
        case .wood: return plastic(UIColor(hex: 0xA9714B))
        case .blush: return plastic(UIColor(hex: 0xFFA3B8))
        }
    }

    static func plastic(_ color: UIColor) -> SCNMaterial {
        let key = "\(color)"
        if let material = materials[key] { return material }
        let material = SCNMaterial()
        material.lightingModel = .blinn
        material.diffuse.contents = color
        material.specular.contents = UIColor(white: 0.34, alpha: 1)
        material.shininess = 0.35
        materials[key] = material
        return material
    }

    private static func wheelGeometry(_ side: Float) -> SCNGeometry {
        let key = "wheel \(side)"
        if let geometry = painted[key] { return geometry }
        var mesh = Mesh()
        let outward = Mesh.turn(-side * .pi / 2, SIMD3(0, 0, 1))
        mesh.transform = outward
        mesh.paint = .dark
        mesh.peg(Mesh.circle(wheelRadius, sides: 28), height: 0.88, bevel: 0.12)
        mesh.transform = Mesh.move(side * 0.87, 0, 0) * outward
        mesh.paint = .gold
        mesh.peg(Mesh.star(0.45), height: 0.12, bevel: 0.05)
        let geometry = mesh.geometry()
        geometry.materials = mesh.paints.map { material($0, .red) }
        painted[key] = geometry
        return geometry
    }

    static func mesh(_ kind: BrickKind) -> Mesh {
        var mesh = Mesh()
        let width = Float(kind.width) - gap * 2
        let depth = Float(kind.depth) - gap * 2
        let height = Brick.height
        switch kind {
        case .slope:
            let z = depth / 2
            mesh.prism(
                [SIMD2(z, 0), SIMD2(z, 0.28), SIMD2(0, height), SIMD2(-z, height), SIMD2(-z, 0)],
                from: -width / 2, to: width / 2, bevel: bevel)
        case .arch:
            let x = width / 2
            let gate = (0...14).map { step -> SIMD2<Float> in
                let angle = Float(step) / 14 * .pi
                return SIMD2(-cos(angle) * 1.2, sin(angle) * 0.84)
            }
            mesh.transform = Mesh.turn(.pi / 2, SIMD3(0, 1, 0))
            mesh.prism(
                [SIMD2(x, 0), SIMD2(x, height), SIMD2(-x, height), SIMD2(-x, 0)] + gate, from: -depth / 2,
                to: depth / 2, bevel: bevel)
        case .wheels:
            mesh.box(SIMD3(2.2, height, depth), bevel: bevel)
        case .round:
            mesh.peg(Mesh.circle(width / 2, sides: 40), height: height, bevel: bevel)
            mesh.transform = Mesh.move(0, height, 0)
            mesh.peg(Mesh.star(0.8), height: studHeight, bevel: 0.05)
        case .cone:
            mesh.peg(Mesh.circle(width / 2, sides: 40), height: 0.22, bevel: 0.05)
            mesh.lathe(
                [SIMD2(0.84, 0.2), SIMD2(0.2, 1.06), SIMD2(0.14, 1.14), SIMD2(0.07, 1.185), SIMD2(0, 1.2)], sides: 40)
        case .flower:
            mesh.paint = .leaf
            mesh.peg(Mesh.circle(0.4, sides: 24), height: 0.14, bevel: 0.05)
            mesh.peg(Mesh.circle(0.1, sides: 12), height: 0.9, bevel: 0.02)
            mesh.paint = .brick
            mesh.transform = Mesh.move(0, 0.82, 0) * Mesh.turn(0.42, SIMD3(1, 0, 0))
            mesh.peg(Mesh.petals(0.49), height: 0.16, bevel: 0.06, hasBack: true)
            mesh.paint = .gold
            mesh.transform = Mesh.move(0, 0.82, 0) * Mesh.turn(0.42, SIMD3(1, 0, 0)) * Mesh.move(0, 0.15, 0)
            mesh.peg(Mesh.circle(0.18, sides: 20), height: 0.08, bevel: 0.04, hasBack: true)
            mesh.paint = .brick
        case .star:
            mesh.peg(Mesh.circle(0.42, sides: 24), height: 0.16, bevel: 0.05)
            mesh.transform =
                Mesh.move(0, 0.63, 0) * Mesh.turn(.pi / 2 - 0.3, SIMD3(1, 0, 0)) * Mesh.move(0, -0.16, 0)
            mesh.peg(Mesh.star(0.62, inner: 0.52), height: 0.32, bevel: 0.08, hasBack: true)
        case .heart:
            mesh.peg(Mesh.circle(0.42, sides: 24), height: 0.16, bevel: 0.05)
            mesh.transform =
                Mesh.move(0, 0.7, 0) * Mesh.turn(.pi / 2 - 0.3, SIMD3(1, 0, 0)) * Mesh.move(0, -0.17, 0)
            mesh.peg(Mesh.heart(0.64), height: 0.34, bevel: 0.1, hasBack: true)
        case .roof:
            let z = depth / 2
            mesh.prism(
                [
                    SIMD2(z, 0), SIMD2(z, 0.24), SIMD2(0.1, height), SIMD2(-0.1, height), SIMD2(-z, 0.24),
                    SIMD2(-z, 0),
                ], from: -width / 2, to: width / 2, bevel: bevel)
        case .dome:
            let curve = (0...12).map { step -> SIMD2<Float> in
                let angle = Float(step) / 12 * .pi / 2
                return SIMD2(cos(angle) * width / 2, 0.2 + sin(angle) * (height - 0.2))
            }
            mesh.lathe([SIMD2(width / 2, 0)] + curve, sides: 40, isSmooth: true)
        case .corner:
            let side = width / 2
            let curve = (0...12).map { step -> SIMD2<Float> in
                let angle = Float(step - 12) / 12 * .pi / 2
                return SIMD2(cos(angle) * width - side, sin(angle) * width + side)
            }
            mesh.transform = Mesh.turn(.pi / 2, SIMD3(0, 0, 1))
            mesh.prism(curve + [SIMD2(-side, side)], from: 0, to: height, bevel: bevel)
        case .pillar:
            mesh.peg(Mesh.circle(0.47, sides: 28), height: height, bevel: bevel)
        case .beak:
            mesh.transform = Mesh.move(0, 0, -depth / 4 - gap / 2)
            mesh.box(SIMD3(width, height, depth / 2), bevel: bevel)
            mesh.paint = .gold
            mesh.transform = Mesh.move(0, 0.58, -0.08) * Mesh.turn(.pi / 2, SIMD3(1, 0, 0))
            mesh.lathe(
                [
                    SIMD2(0.54, 0), SIMD2(0.52, 0.2), SIMD2(0.42, 0.5), SIMD2(0.24, 0.84), SIMD2(0.1, 1),
                    SIMD2(0, 1.04),
                ], sides: 32, isSmooth: true)
            mesh.paint = .brick
        case .ear:
            let edge = [Float(0), 0.2, 0.4, 0.6, 0.8, 0.93].map { SIMD2(0.7 * (1 - pow($0, 1.4)), $0 * 1.28) }
            let outline = edge + edge.reversed().map { $0 * SIMD2(-1, 1) }
            mesh.transform = Mesh.turn(.pi / 2, SIMD3(0, 1, 0))
            mesh.prism(outline, from: -0.3, to: 0.24, bevel: 0.07)
            mesh.paint = .blush
            mesh.prism(outline.map { $0 * 0.58 + SIMD2(0, 0.16) }, from: -0.36, to: -0.2, bevel: 0.03)
            mesh.paint = .brick
        case .horn:
            mesh.peg(Mesh.circle(0.42, sides: 28), height: 0.16, bevel: 0.05)
            let rings = (0..<5).flatMap { ring -> [SIMD2<Float>] in
                let low = 0.29 - Float(ring) * 0.048
                let base = 0.14 + Float(ring) * 0.2
                return [SIMD2(low - 0.05, base), SIMD2(low, base + 0.05), SIMD2(low - 0.05, base + 0.19)]
            }
            mesh.lathe(rings + [SIMD2(0, height)], sides: 28)
        case .crown:
            mesh.peg(Mesh.circle(0.82, sides: 40), height: 0.5, bevel: 0.06)
            for index in 0..<6 {
                let around = Mesh.turn(Float(index) / 3 * .pi, SIMD3(0, 1, 0)) * Mesh.move(0, 0, 0.58)
                mesh.paint = .brick
                mesh.transform = around
                mesh.lathe([SIMD2(0.24, 0.42), SIMD2(0.2, 0.62), SIMD2(0.05, 1.08), SIMD2(0, 1.1)], sides: 20)
                mesh.paint = .gold
                mesh.transform = around * Mesh.move(0, 1.08, 0)
                mesh.ball(0.11)
            }
        case .tree:
            mesh.paint = .wood
            mesh.peg(Mesh.circle(0.36, sides: 24), height: 0.1, bevel: 0.04)
            mesh.peg(Mesh.circle(0.17, sides: 20), height: 0.6, bevel: 0.03)
            mesh.paint = .brick
            for (place, radius) in [
                (SIMD3<Float>(0, 0.82, 0), Float(0.37)), (SIMD3(-0.36, 0.62, 0.14), 0.29),
                (SIMD3(0.36, 0.64, 0.1), 0.3), (SIMD3(0.02, 0.64, -0.34), 0.3),
            ] {
                mesh.transform = Mesh.move(place.x, place.y, place.z)
                mesh.ball(radius)
            }
        case .flag:
            mesh.paint = .light
            mesh.transform = Mesh.move(-0.6, 0, 0)
            mesh.peg(Mesh.circle(0.34, sides: 24), height: 0.14, bevel: 0.05)
            mesh.peg(Mesh.circle(0.08, sides: 14), height: height, bevel: 0.03)
            mesh.paint = .brick
            mesh.transform = Mesh.turn(.pi / 2, SIMD3(0, 1, 0))
            mesh.prism(
                [SIMD2(-0.54, 0.44), SIMD2(0.8, 0.72), SIMD2(0.8, 0.86), SIMD2(-0.54, 1.14)], from: -0.09, to: 0.09,
                bevel: 0.04)
        default:
            mesh.box(SIMD3(width, height, depth), bevel: bevel)
        }
        mesh.paint = .brick
        for row in 0..<kind.depth where kind != .round {
            for column in 0..<kind.width where kind.hasStud(column: column, row: row) {
                mesh.transform = Mesh.move(
                    Float(column) + 0.5 - Float(kind.width) / 2, height, Float(row) + 0.5 - Float(kind.depth) / 2)
                mesh.peg(stud, height: studHeight, bevel: 0.05)
            }
        }
        let front = depth / 2
        func facing(_ x: Float, _ y: Float, _ out: Float = 0) -> simd_float4x4 {
            Mesh.move(x, y, front + out) * Mesh.turn(.pi / 2, SIMD3(1, 0, 0))
        }
        switch kind {
        case .eye:
            mesh.paint = .light
            mesh.transform = facing(0, 0.62)
            mesh.peg(Mesh.circle(0.52, sides: 28), height: 0.07, bevel: 0.04)
            mesh.paint = .dark
            mesh.transform = facing(0, 0.6, 0.06)
            mesh.peg(Mesh.circle(0.33, sides: 24), height: 0.05, bevel: 0.03)
            mesh.paint = .light
            mesh.transform = facing(0.12, 0.74, 0.1)
            mesh.peg(Mesh.circle(0.11, sides: 14), height: 0.03, bevel: 0.02)
        case .snout:
            mesh.paint = .dark
            mesh.transform = facing(0, 0.82)
            mesh.peg(Mesh.circle(1, sides: 24).map { $0 * SIMD2(0.36, 0.25) }, height: 0.18, bevel: 0.08)
            mesh.transform = Mesh.move(0, 0, front + 0.012)
            for side in [Float(-1), 1] {
                let arc = (0...8).map { step -> SIMD2<Float> in
                    let angle = Float.pi + Float(step) / 8 * .pi
                    return SIMD2(side * 0.24 + cos(angle) * 0.24, 0.48 + sin(angle) * 0.2)
                }
                mesh.ribbon(arc, width: 0.09)
            }
            mesh.ribbon([SIMD2(0, 0.48), SIMD2(0, 0.66)], width: 0.09)
        case .mouth:
            mesh.paint = .dark
            mesh.transform = facing(0, 0.72)
            let smile = (0...16).map { step -> SIMD2<Float> in
                let angle = Float(step) / 16 * .pi
                return SIMD2(cos(angle) * 0.62, sin(angle) * 0.52 - 0.12)
            }
            mesh.peg(smile, height: 0.06, bevel: 0.03)
            mesh.paint = .blush
            mesh.transform = facing(0, 0.44, 0.05)
            mesh.peg(Mesh.circle(1, sides: 24).map { $0 * SIMD2(0.3, 0.15) }, height: 0.05, bevel: 0.03)
            mesh.paint = .light
            mesh.transform = Mesh.move(0, 0.7, front + 0.07)
            mesh.box(SIMD3(0.7, 0.11, 0.05), bevel: 0.02)
        case .paw:
            mesh.paint = .light
            for x in [Float(-0.58), 0, 0.58] {
                mesh.transform = facing(x, 0.3, -0.02)
                mesh.peg(Mesh.circle(0.25, sides: 24), height: 0.2, bevel: 0.1)
            }
        case .door:
            for side in [Float(0), .pi] {
                let face = Mesh.turn(side, SIMD3(0, 1, 0))
                mesh.paint = .wood
                mesh.transform = face * facing(0, 0.52)
                let panel = (0...12).map { step -> SIMD2<Float> in
                    let angle = Float.pi + Float(step) / 12 * .pi
                    return SIMD2(cos(angle) * 0.56, sin(angle) * 0.5)
                }
                mesh.peg(panel + [SIMD2(0.56, 0.5), SIMD2(-0.56, 0.5)], height: 0.07, bevel: 0.03)
                mesh.paint = .gold
                mesh.transform = face * facing(0.34, 0.46, 0.06)
                mesh.peg(Mesh.circle(0.1, sides: 18), height: 0.08, bevel: 0.04)
            }
        case .window:
            mesh.paint = .glass
            for side in [Float(0), .pi] {
                mesh.transform = Mesh.turn(side, SIMD3(0, 1, 0)) * Mesh.move(0, 0.2, front - 0.02)
                mesh.box(SIMD3(width - 0.4, height - 0.4, 0.08), bevel: 0.03)
            }
        default: break
        }
        return mesh
    }
}
