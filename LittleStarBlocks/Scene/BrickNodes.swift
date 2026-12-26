import SceneKit
import UIKit

@MainActor
enum BrickNodes {
    static let gap: Float = 0.025
    static let bevel: Float = 0.07
    static let studHeight: Float = 0.2
    static let stud = Mesh.star(0.4)
    static let wheelRadius: Float = 0.86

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
                let wheel = SCNNode(geometry: wheelGeometry())
                wheel.name = "wheel"
                wheel.simdPosition = SIMD3(side * 2, wheelRadius, 0)
                wheel.simdScale = SIMD3(side, 1, 1)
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

    private static func wheelGeometry() -> SCNGeometry {
        if let geometry = painted["wheel"] { return geometry }
        var mesh = Mesh()
        mesh.transform = Mesh.move(-0.12, 0, 0) * Mesh.turn(-.pi / 2, SIMD3(0, 0, 1))
        mesh.paint = .dark
        mesh.peg(Mesh.circle(wheelRadius, sides: 28), height: 0.62, bevel: 0.14)
        mesh.transform = Mesh.move(0.47, 0, 0) * Mesh.turn(-.pi / 2, SIMD3(0, 0, 1))
        mesh.paint = .light
        mesh.peg(Mesh.star(0.56), height: 0.1, bevel: 0.05)
        let geometry = mesh.geometry()
        geometry.materials = [plastic(Palette.ink), plastic(Palette.star)]
        painted["wheel"] = geometry
        return geometry
    }

    static func mesh(_ kind: BrickKind) -> Mesh {
        var mesh = Mesh()
        let width = Float(kind.width) - gap * 2
        let depth = Float(kind.depth) - gap * 2
        let height = Brick.height
        if kind == .slope {
            let z = depth / 2
            mesh.prism(
                [SIMD2(z, 0), SIMD2(z, 0.28), SIMD2(0, height), SIMD2(-z, height), SIMD2(-z, 0)],
                from: -width / 2, to: width / 2, bevel: bevel)
        } else {
            mesh.box(SIMD3(width, height, depth), bevel: bevel)
        }
        for row in 0..<kind.depth {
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
