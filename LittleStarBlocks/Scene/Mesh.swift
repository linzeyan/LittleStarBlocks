import SceneKit
import simd

struct Mesh {
    enum Paint: Int, CaseIterable {
        case brick
        case dark
        case light
        case glass
    }

    private var positions: [SIMD3<Float>] = []
    private var normals: [SIMD3<Float>] = []
    private var indices = [[UInt16]](repeating: [], count: Paint.allCases.count)
    var transform = matrix_identity_float4x4
    var paint = Paint.brick

    var paints: [Paint] { Paint.allCases.filter { !indices[$0.rawValue].isEmpty } }

    private mutating func vertex(_ position: SIMD3<Float>, _ normal: SIMD3<Float>) -> UInt16 {
        let p = transform * SIMD4(position, 1)
        let n = transform * SIMD4(normal, 0)
        positions.append(SIMD3(p.x, p.y, p.z))
        normals.append(normalize(SIMD3(n.x, n.y, n.z)))
        return UInt16(positions.count - 1)
    }

    private mutating func face(_ corners: [(SIMD3<Float>, SIMD3<Float>)]) {
        let ids = corners.map { vertex($0.0, $0.1) }
        for index in 1..<(ids.count - 1) { indices[paint.rawValue] += [ids[0], ids[index], ids[index + 1]] }
    }

    mutating func prism(_ profile: [SIMD2<Float>], from: Float, to: Float, bevel: Float) {
        let count = profile.count
        let directions = (0..<count).map { normalize(profile[($0 + 1) % count] - profile[$0]) }
        let outward = directions.map { SIMD2($0.y, -$0.x) }
        func at(_ point: SIMD2<Float>, _ x: Float) -> SIMD3<Float> { SIMD3(x, point.y, point.x) }
        func normal(_ index: Int) -> SIMD3<Float> { SIMD3(0, outward[index].y, outward[index].x) }
        let starts = (0..<count).map { profile[$0] + directions[$0] * bevel }
        let ends = (0..<count).map { profile[($0 + 1) % count] - directions[$0] * bevel }
        let caps = (0..<count).map { profile[$0] + (directions[$0] - directions[($0 + count - 1) % count]) * bevel }
        func solid(_ corners: [(SIMD3<Float>, SIMD3<Float>)]) { face(corners.reversed()) }
        let near = to - bevel
        let far = from + bevel
        for index in 0..<count {
            let previous = (index + count - 1) % count
            let next = (index + 1) % count
            let n = normal(index)
            solid([
                (at(starts[index], near), n), (at(starts[index], far), n), (at(ends[index], far), n),
                (at(ends[index], near), n),
            ])
            let m = normal(previous)
            solid([
                (at(ends[previous], near), m), (at(ends[previous], far), m), (at(starts[index], far), n),
                (at(starts[index], near), n),
            ])
            let right = SIMD3<Float>(1, 0, 0)
            solid([
                (at(starts[index], near), n), (at(ends[index], near), n), (at(caps[next], to), right),
                (at(caps[index], to), right),
            ])
            solid([
                (at(ends[index], far), n), (at(starts[index], far), n), (at(caps[index], from), -right),
                (at(caps[next], from), -right),
            ])
            solid([(at(ends[previous], near), m), (at(starts[index], near), n), (at(caps[index], to), right)])
            solid([(at(starts[index], far), n), (at(ends[previous], far), m), (at(caps[index], from), -right)])
        }
        solid((0..<count).map { (at(caps[$0], to), SIMD3(1, 0, 0)) })
        solid((0..<count).reversed().map { (at(caps[$0], from), SIMD3(-1, 0, 0)) })
    }

    mutating func box(_ size: SIMD3<Float>, bevel: Float) {
        let z = size.z / 2
        prism(
            [SIMD2(z, 0), SIMD2(z, size.y), SIMD2(-z, size.y), SIMD2(-z, 0)], from: -size.x / 2, to: size.x / 2,
            bevel: bevel)
    }

    mutating func peg(_ outline: [SIMD2<Float>], height: Float, bevel: Float) {
        let count = outline.count
        let normals = (0..<count).map { index -> SIMD3<Float> in
            let tangent = normalize(outline[(index + 1) % count] - outline[(index + count - 1) % count])
            return SIMD3(tangent.y, 0, -tangent.x)
        }
        let reach = outline.map { length($0) }.max() ?? 1
        let scale = 1 - bevel / reach
        let top = SIMD3<Float>(0, 1, 0)
        func ring(_ y: Float, _ scale: Float, _ normal: (Int) -> SIMD3<Float>) -> [UInt16] {
            (0..<count).map { vertex(SIMD3(outline[$0].x * scale, y, outline[$0].y * scale), normal($0)) }
        }
        let bottom = ring(0, 1) { normals[$0] }
        let edge = ring(height - bevel, 1) { normals[$0] }
        let lip = ring(height, scale) { _ in top }
        let middle = vertex(SIMD3(0, height, 0), top)
        for index in 0..<count {
            let next = (index + 1) % count
            for (low, high) in [(bottom, edge), (edge, lip)] {
                indices[paint.rawValue] += [low[index], high[index], high[next], low[index], high[next], low[next]]
            }
            indices[paint.rawValue] += [middle, lip[next], lip[index]]
        }
    }

    mutating func ribbon(_ points: [SIMD2<Float>], width: Float) {
        for index in 0..<(points.count - 1) {
            let direction = normalize(points[index + 1] - points[index])
            let side = SIMD2(-direction.y, direction.x) * width / 2
            let ahead = direction * width * 0.3
            let corners = [
                points[index] - ahead - side, points[index + 1] + ahead - side, points[index + 1] + ahead + side,
                points[index] - ahead + side,
            ]
            face(corners.map { (SIMD3($0.x, $0.y, 0), SIMD3(0, 0, 1)) })
        }
    }

    func geometry() -> SCNGeometry {
        let used = paints
        return SCNGeometry(
            sources: [
                SCNGeometrySource(vertices: positions.map { SCNVector3($0.x, $0.y, $0.z) }),
                SCNGeometrySource(normals: normals.map { SCNVector3($0.x, $0.y, $0.z) }),
            ],
            elements: used.map { SCNGeometryElement(indices: indices[$0.rawValue], primitiveType: .triangles) })
    }

    static func circle(_ radius: Float, sides: Int) -> [SIMD2<Float>] {
        (0..<sides).map { index in
            let angle = Float(index) / Float(sides) * 2 * .pi
            return SIMD2(cos(angle), sin(angle)) * radius
        }
    }

    static func star(_ radius: Float) -> [SIMD2<Float>] {
        (0..<5).flatMap { tip -> [SIMD2<Float>] in
            let angle = Float(tip) / 5 * 2 * .pi - .pi / 2
            func point(_ offset: Float, _ reach: Float) -> SIMD2<Float> {
                SIMD2(cos(angle + offset), sin(angle + offset)) * reach * radius
            }
            return [point(-0.17, 0.9), point(0, 0.97), point(0.17, 0.9), point(0.2 * .pi, 0.66)]
        }
    }

    static func move(_ x: Float, _ y: Float, _ z: Float) -> simd_float4x4 {
        var matrix = matrix_identity_float4x4
        matrix.columns.3 = SIMD4(x, y, z, 1)
        return matrix
    }

    static func turn(_ angle: Float, _ axis: SIMD3<Float>) -> simd_float4x4 {
        simd_float4x4(simd_quatf(angle: angle, axis: axis))
    }
}
