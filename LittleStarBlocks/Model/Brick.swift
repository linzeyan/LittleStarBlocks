import Foundation

struct Cell: Hashable, Codable {
    var x: Int
    var z: Int
}

enum BrickKind: String, CaseIterable, Codable {
    case b12
    case b22
    case b24
    case slope
    case eye
    case snout
    case wheels
    case window

    var width: Int {
        switch self {
        case .b24, .wheels: return 4
        default: return 2
        }
    }

    var depth: Int {
        switch self {
        case .b12, .window: return 1
        default: return 2
        }
    }

    func hasStud(column: Int, row: Int) -> Bool { self != .slope || row == 0 }
}

enum BrickColor: String, CaseIterable, Codable {
    case red
    case orange
    case yellow
    case green
    case blue
    case purple
    case pink
    case white
}

struct Brick: Codable, Equatable, Identifiable {
    var id: Int
    var kind: BrickKind
    var color: BrickColor
    var x: Int
    var z: Int
    var level: Int
    var turn: Int

    var width: Int { turn.isMultiple(of: 2) ? kind.width : kind.depth }
    var depth: Int { turn.isMultiple(of: 2) ? kind.depth : kind.width }

    var cells: [Cell] {
        (0..<depth).flatMap { row in (0..<width).map { Cell(x: x + $0, z: z + row) } }
    }

    var center: SIMD3<Float> {
        SIMD3(
            Float(x) + Float(width) / 2, Float(level) * Brick.height,
            Float(z) + Float(depth) / 2)
    }

    func hasStud(at cell: Cell) -> Bool {
        let column = cell.x - x
        let row = cell.z - z
        guard column >= 0, row >= 0, column < width, row < depth else { return false }
        switch turn & 3 {
        case 0: return kind.hasStud(column: column, row: row)
        case 1: return kind.hasStud(column: depth - 1 - row, row: column)
        case 2: return kind.hasStud(column: width - 1 - column, row: depth - 1 - row)
        default: return kind.hasStud(column: row, row: width - 1 - column)
        }
    }

    static let height: Float = 1.2
}
