import Foundation

struct Figure: Identifiable, Equatable {
    struct Piece: Equatable {
        var brick: Brick
        var part: String
    }

    var id: String
    var name = ""
    var pieces: [Piece] = []
    var pivots: [String: SIMD3<Float>] = [:]

    enum Show: String, CaseIterable {
        case bark
        case drive
        case roar
        case dance
        case quack
        case sway
        case fly
        case wave
    }

    var show = Show.bark

    var levels: Int { (pieces.map(\.brick.level).max() ?? -1) + 1 }

    var radius: Float { Self.radius(pieces.map(\.brick)) }

    private static func radius(_ bricks: [Brick]) -> Float {
        bricks.map { brick in
            let x = Float(max(abs(brick.x), abs(brick.x + brick.width)))
            let z = Float(max(abs(brick.z), abs(brick.z + brick.depth)))
            return (x * x + z * z).squareRoot()
        }.max() ?? 1
    }

    func radius(at level: Int) -> Float { Self.radius(pieces.map(\.brick).filter { $0.level == level }) }

    struct Problem: Error, Equatable {
        var line: Int
        var text: String
    }

    init(_ own: Store.Own) {
        id = own.figureID
        name = "我的作品"
        show = .dance
        pieces = own.bricks.map { Piece(brick: $0, part: "body") }
    }

    init(id: String, text: String) throws {
        self.id = id
        var part = "body"
        for (index, raw) in text.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
            let words = raw.prefix { $0 != "#" }.split(separator: " ").map(String.init)
            guard let first = words.first else { continue }
            let problem = Problem(line: index + 1, text: String(raw))
            switch first {
            case "name":
                name = words.dropFirst().joined(separator: " ")
            case "show":
                guard words.count == 2, let show = Show(rawValue: words[1]) else { throw problem }
                self.show = show
            case "part":
                guard words.count == 2 else { throw problem }
                part = words[1]
            case "pivot":
                let numbers = words.dropFirst(2).compactMap(Float.init)
                guard words.count == 5, numbers.count == 3 else { throw problem }
                pivots[words[1]] = SIMD3(numbers[0], numbers[1], numbers[2])
            default:
                let numbers = words.dropFirst(2).compactMap(Int.init)
                guard let kind = BrickKind(rawValue: first), words.count == 6, numbers.count == 4,
                    let color = BrickColor(rawValue: words[1])
                else { throw problem }
                let brick = Brick(
                    id: pieces.count + 1, kind: kind, color: color, x: numbers[0], z: numbers[1], level: numbers[2],
                    turn: numbers[3] & 3)
                pieces.append(Piece(brick: brick, part: part))
            }
        }
    }

    static let all: [Figure] = {
        let folder = Bundle.main.url(forResource: "Figures", withExtension: nil)!
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "txt" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
            .compactMap { url in
                guard let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
                return try? Figure(id: url.deletingPathExtension().lastPathComponent, text: text)
            }
    }()
}
