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
    case b11
    case b14
    case b44
    case arch
    case round
    case cone
    case flower
    case star
    case b13
    case b23
    case roof
    case dome
    case pillar
    case corner
    case mouth
    case beak
    case ear
    case horn
    case crown
    case paw
    case door
    case tree
    case flag
    case heart

    static let pages: [[BrickKind]] = [
        [.b22, .b24, .b12, .b14, .b11, .b44, .b13, .b23],
        [.slope, .roof, .arch, .corner, .round, .pillar, .cone, .dome],
        [.eye, .snout, .mouth, .beak, .ear, .horn, .crown, .paw],
        [.wheels, .window, .door, .flag, .flower, .tree, .star, .heart],
    ]

    var width: Int {
        switch self {
        case .b11, .flower, .pillar, .horn: return 1
        case .b13, .b23: return 3
        case .b14, .b24, .b44, .arch, .wheels: return 4
        default: return 2
        }
    }

    var depth: Int {
        switch self {
        case .b11, .b12, .b13, .b14, .window, .door, .flower, .star, .pillar, .horn, .ear, .flag, .heart:
            return 1
        case .b44: return 4
        default: return 2
        }
    }

    func hasStud(column: Int, row: Int) -> Bool {
        switch self {
        case .slope, .beak: return row == 0
        case .corner: return column == 0 || row == 0
        case .wheels: return column == 1 || column == 2
        case .cone, .flower, .star, .roof, .dome, .ear, .horn, .crown, .tree, .flag, .heart: return false
        default: return true
        }
    }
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
