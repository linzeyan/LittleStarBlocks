import CoreGraphics
import simd

struct Spot: Equatable {
    var x: Int
    var z: Int
    var level: Int
    var turn: Int
}

enum Aim {
    static let reach: CGFloat = 84
    static let stickiness: CGFloat = 7
    static let stackPull: CGFloat = 14
    static let fall: CGFloat = 200

    static func center(_ kind: BrickKind, _ spot: Spot) -> SIMD3<Float> {
        let brick = Brick(id: 0, kind: kind, color: .red, x: spot.x, z: spot.z, level: spot.level, turn: spot.turn)
        return brick.center + SIMD3(0, Brick.height / 2, 0)
    }

    static func best(
        _ kind: BrickKind, turn: Int, at point: CGPoint, from view: Viewpoint, on tops: [Cell: Brick],
        keeping current: Spot? = nil, reach: CGFloat = reach
    ) -> Spot? {
        var found: [(spot: Spot, distance: CGFloat)] = []
        var below: (spot: Spot, distance: CGFloat)?
        for x in -Board.radius..<Board.radius {
            for z in -Board.radius..<Board.radius {
                guard let level = Board.landing(kind, turn: turn, x: x, z: z, on: tops) else { continue }
                let spot = Spot(x: x, z: z, level: level, turn: turn)
                let shown = view.project(center(kind, spot))
                var distance = shown.distance(to: point)
                if distance < reach {
                    if spot == current { distance -= stickiness }
                    if isStacked(kind, spot, on: tops) { distance -= stackPull }
                    found.append((spot, distance))
                } else if level > 0, abs(shown.x - point.x) < reach / 2, 0..<fall ~= shown.y - point.y,
                    distance < below?.distance ?? .infinity
                {
                    below = (spot, distance)
                }
            }
        }
        if found.isEmpty { return below?.spot }
        found.sort { $0.distance < $1.distance }
        let ceiling = ceiling(tops)
        return
            (found.first { isVisible(center(kind, $0.spot), from: view, over: tops, below: ceiling) } ?? found.first)?
            .spot
    }

    private static func isStacked(_ kind: BrickKind, _ spot: Spot, on tops: [Cell: Brick]) -> Bool {
        guard spot.level > 0 else { return false }
        let brick = Brick(id: 0, kind: kind, color: .red, x: spot.x, z: spot.z, level: spot.level, turn: spot.turn)
        return brick.cells.allSatisfy { tops[$0]?.level == spot.level - 1 }
    }

    static func onTop(of brick: Brick, _ kind: BrickKind, turn: Int, at place: SIMD3<Float>, on tops: [Cell: Brick])
        -> Spot?
    {
        let new = Brick(id: 0, kind: kind, color: .red, x: 0, z: 0, level: 0, turn: turn)
        func start(_ place: Float, _ low: Int, _ length: Int, _ size: Int) -> Int {
            guard length > size else { return low - (size - length) / 2 }
            return min(low + length - size, max(low, Int((place - Float(size) / 2).rounded())))
        }
        let x = start(place.x, brick.x, brick.width, new.width)
        let z = start(place.z, brick.z, brick.depth, new.depth)
        return Board.landing(kind, turn: turn, x: x, z: z, on: tops).map { Spot(x: x, z: z, level: $0, turn: turn) }
    }

    static func nearest(_ slots: [Brick], to point: CGPoint, from view: Viewpoint, reach: CGFloat) -> Brick? {
        slots.map { ($0, view.project($0.center + SIMD3(0, Brick.height / 2, 0)).distance(to: point)) }
            .filter { $0.1 < reach }
            .min { $0.1 < $1.1 }?.0
    }

    static func ceiling(_ tops: [Cell: Brick]) -> Float {
        Float((tops.values.lazy.map(\.level).max() ?? -1) + 1) * Brick.height
    }

    static func isVisible(
        _ point: SIMD3<Float>, from view: Viewpoint, over tops: [Cell: Brick], below ceiling: Float
    ) -> Bool {
        let step = view.back * 0.3
        var place = point + SIMD3(0, Brick.height / 2 + 0.05, 0)
        while place.y < ceiling {
            let cell = Cell(x: Int(place.x.rounded(.down)), z: Int(place.z.rounded(.down)))
            if let top = tops[cell], Float(top.level + 1) * Brick.height > place.y { return false }
            place += step
        }
        return true
    }

    static func brick(under point: CGPoint, from view: Viewpoint, in bricks: [Brick]) -> Brick? {
        hit(point, from: view, in: bricks)?.brick
    }

    static func hit(
        _ point: CGPoint, from view: Viewpoint, in bricks: [Brick]
    ) -> (brick: Brick, place: SIMD3<Float>)? {
        let ray = view.ray(through: point)
        var nearest: (brick: Brick, distance: Float)?
        for brick in bricks {
            let half = SIMD3(Float(brick.width) / 2, Brick.height / 2 + 0.1, Float(brick.depth) / 2)
            let middle = brick.center + SIMD3(0, half.y, 0)
            let a = (middle - half - view.eye) / ray
            let b = (middle + half - view.eye) / ray
            let enter = simd_reduce_max(simd_min(a, b))
            let leave = simd_reduce_min(simd_max(a, b))
            guard enter <= leave, leave > 0, enter < nearest?.distance ?? .infinity else { continue }
            nearest = (brick, enter)
        }
        return nearest.map { ($0.brick, view.eye + ray * $0.distance) }
    }
}

extension CGPoint {
    func distance(to other: CGPoint) -> CGFloat { hypot(x - other.x, y - other.y) }
}
