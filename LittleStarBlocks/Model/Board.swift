import Foundation

struct Board: Codable, Equatable {
    static let radius = 8
    static let maxLevels = 256

    private(set) var bricks: [Brick] = []
    private var lastID = 0

    static func contains(_ cell: Cell) -> Bool {
        let x = Double(max(abs(cell.x), abs(cell.x + 1)))
        let z = Double(max(abs(cell.z), abs(cell.z + 1)))
        return x * x + z * z <= Double(radius * radius) + 2
    }

    func topBrick(at cell: Cell) -> Brick? {
        bricks.filter { $0.cells.contains(cell) }.max { $0.level < $1.level }
    }

    var topBricks: [Cell: Brick] {
        var tops: [Cell: Brick] = [:]
        for brick in bricks {
            for cell in brick.cells where (tops[cell]?.level ?? -1) < brick.level { tops[cell] = brick }
        }
        return tops
    }

    var levels: Int { (bricks.map(\.level).max() ?? -1) + 1 }

    static func landing(
        _ kind: BrickKind, turn: Int, x: Int, z: Int, on tops: [Cell: Brick]
    ) -> Int? {
        let brick = Brick(id: 0, kind: kind, color: .red, x: x, z: z, level: 0, turn: turn)
        var level = 0
        var isHeld = true
        for cellZ in z..<z + brick.depth {
            for cellX in x..<x + brick.width {
                let cell = Cell(x: cellX, z: cellZ)
                guard contains(cell) else { return nil }
                guard let below = tops[cell], below.level + 1 >= level else { continue }
                if below.level + 1 > level {
                    level = below.level + 1
                    isHeld = false
                }
                isHeld = isHeld || below.hasStud(at: cell)
            }
        }
        return isHeld && level < maxLevels ? level : nil
    }

    func turned(_ brick: Brick) -> Brick? {
        var rest = self
        rest.remove(id: brick.id)
        let tops = rest.topBricks
        let shift = (brick.width - brick.depth) / 2
        let turn = (brick.turn + 1) & 3
        let spare = (brick.width - brick.depth) % 2
        for (dx, dz) in [(0, 0), (spare, 0), (0, -spare), (spare, -spare)] {
            let x = brick.x + shift + dx
            let z = brick.z - shift + dz
            guard Self.landing(brick.kind, turn: turn, x: x, z: z, on: tops) == brick.level else { continue }
            var turned = brick
            (turned.x, turned.z, turned.turn) = (x, z, turn)
            return turned
        }
        return nil
    }

    mutating func replace(_ brick: Brick) {
        guard let index = bricks.firstIndex(where: { $0.id == brick.id }) else { return }
        bricks[index] = brick
    }

    func isCovered(_ brick: Brick) -> Bool {
        let cells = Set(brick.cells)
        return bricks.contains { $0.level > brick.level && !cells.isDisjoint(with: $0.cells) }
    }

    @discardableResult
    mutating func add(_ kind: BrickKind, _ color: BrickColor, x: Int, z: Int, level: Int, turn: Int) -> Brick {
        lastID += 1
        let brick = Brick(id: lastID, kind: kind, color: color, x: x, z: z, level: level, turn: turn & 3)
        bricks.append(brick)
        return brick
    }

    mutating func remove(id: Int) { bricks.removeAll { $0.id == id } }

    mutating func removeAll() { bricks = [] }

    var centered: [Brick] {
        guard let first = bricks.first else { return [] }
        let edges = bricks.reduce(into: (left: first.x, right: first.x, far: first.z, near: first.z)) { edges, brick in
            edges.left = min(edges.left, brick.x)
            edges.right = max(edges.right, brick.x + brick.width)
            edges.far = min(edges.far, brick.z)
            edges.near = max(edges.near, brick.z + brick.depth)
        }
        let shift = Cell(x: -((edges.left + edges.right) >> 1), z: -((edges.far + edges.near) >> 1))
        let fits = bricks.allSatisfy { brick in
            brick.cells.allSatisfy { Self.contains(Cell(x: $0.x + shift.x, z: $0.z + shift.z)) }
        }
        var moved = bricks.sorted { ($0.level, $0.z, $0.x) < ($1.level, $1.z, $1.x) }
        for index in moved.indices {
            moved[index].id = index + 1
            if fits {
                moved[index].x += shift.x
                moved[index].z += shift.z
            }
        }
        return moved
    }
}
