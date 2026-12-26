import CoreGraphics
import simd

struct Viewpoint: Equatable {
    var yaw: Float = 0.5
    var pitch: Float = 0.62
    var distance: Float = 40
    var target = SIMD3<Float>(0, 0, 0)
    var size = CGSize(width: 1024, height: 768)
    var center = CGPoint(x: 512, y: 384)

    static let fieldOfView: Float = 0.5

    var focal: Float { Float(size.height) / 2 / tan(Self.fieldOfView / 2) }

    var back: SIMD3<Float> { SIMD3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) }
    var right: SIMD3<Float> { SIMD3(cos(yaw), 0, -sin(yaw)) }
    var up: SIMD3<Float> { cross(back, right) }
    var eye: SIMD3<Float> { target + back * distance }

    func depth(_ point: SIMD3<Float>) -> Float { dot(eye - point, back) }

    func project(_ point: SIMD3<Float>) -> CGPoint {
        let offset = point - eye
        let scale = focal / max(0.01, depth(point))
        return CGPoint(
            x: center.x + CGFloat(dot(offset, right) * scale), y: center.y - CGFloat(dot(offset, up) * scale))
    }

    func ray(through point: CGPoint) -> SIMD3<Float> {
        let x = Float(point.x - center.x) / focal
        let y = Float(center.y - point.y) / focal
        return normalize(right * x + up * y - back)
    }

    func point(at screen: CGPoint, depth: Float) -> SIMD3<Float> {
        let ray = ray(through: screen)
        return eye + ray * (depth / dot(ray, -back))
    }

    func rise(bringing place: SIMD3<Float>, to y: CGFloat) -> Float {
        let slope = Float(center.y - y) / focal
        let offset = place - eye
        return (dot(offset, up) + slope * dot(offset, back)) / (up.y + slope * back.y)
    }

    func mixed(with other: Viewpoint, _ amount: Float) -> Viewpoint {
        var view = other
        view.yaw = yaw + (other.yaw - yaw) * amount
        view.pitch = pitch + (other.pitch - pitch) * amount
        view.distance = distance + (other.distance - distance) * amount
        view.target = target + (other.target - target) * amount
        view.center.x = center.x + (other.center.x - center.x) * CGFloat(amount)
        view.center.y = center.y + (other.center.y - center.y) * CGFloat(amount)
        return view
    }

    mutating func fit(_ points: [SIMD3<Float>], in rect: CGRect) {
        center = CGPoint(x: rect.midX, y: rect.midY)
        target = .zero
        var low: Float = 2
        var high: Float = 2000
        for _ in 0..<28 {
            distance = (low + high) / 2
            let shown = points.map(project)
            let xs = shown.map(\.x)
            let ys = shown.map(\.y)
            let height = ys.max()! - ys.min()!
            let half = max(xs.max()! - rect.midX, rect.midX - xs.min()!)
            if height <= rect.height, half <= rect.width / 2 { high = distance } else { low = distance }
        }
        distance = high
        settle(points, in: rect)
    }

    mutating func settle(_ points: [SIMD3<Float>], in rect: CGRect) {
        let ys = points.map { project($0).y }
        let spare = max(0, rect.height - (ys.max()! - ys.min()!))
        center.y += rect.maxY - spare / 2 - ys.max()!
    }
}
