import CoreGraphics

struct Fingers {
    private struct Finger {
        var landed: Double
        var start: CGPoint
        var hasMoved = false
    }

    static let patience = 0.5
    static let slop: CGFloat = 9

    private var down: [ObjectIdentifier: Finger] = [:]

    mutating func land(_ id: ObjectIdentifier, at point: CGPoint, time: Double) {
        down[id] = Finger(landed: time, start: point)
    }

    mutating func move(_ id: ObjectIdentifier, to point: CGPoint) {
        guard let start = down[id]?.start, point.distance(to: start) > Self.slop else { return }
        down[id]?.hasMoved = true
    }

    mutating func lift(_ id: ObjectIdentifier) { down[id] = nil }

    var hasRestingHand: Bool { acting < down.count }

    var acting: Int {
        let newest = down.values.map(\.landed).max() ?? 0
        return down.values.filter { $0.hasMoved || newest - $0.landed < Self.patience }.count
    }
}
