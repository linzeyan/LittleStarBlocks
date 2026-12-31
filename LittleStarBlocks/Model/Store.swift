import Foundation

struct Store {
    struct Saved: Codable, Equatable {
        var board = Board()
        var placed: [String: [Int]] = [:]
        var finished: Set<String> = []
    }

    struct Own: Codable, Equatable {
        var id = UUID()
        var bricks: [Brick]
        var figureID: String { "mine-\(id)" }

        private enum CodingKeys: CodingKey {
            case id
            case bricks
        }

        init(bricks: [Brick]) { self.bricks = bricks }

        init(from decoder: Decoder) throws {
            let values = try decoder.container(keyedBy: CodingKeys.self)
            id = try values.decode(UUID.self, forKey: .id)
            bricks = Self.unpacked(Array(try values.decode(Data.self, forKey: .bricks)))
        }

        func encode(to encoder: Encoder) throws {
            var values = encoder.container(keyedBy: CodingKeys.self)
            try values.encode(id, forKey: .id)
            try values.encode(Data(bricks.flatMap(Self.packed)), forKey: .bricks)
        }

        private static func packed(_ brick: Brick) -> [UInt8] {
            let kind = BrickKind.allCases.firstIndex(of: brick.kind)!
            let color = BrickColor.allCases.firstIndex(of: brick.color)!
            return [kind, color, brick.x + 128, brick.z + 128, brick.level, brick.turn].map { UInt8($0) }
        }

        private static func unpacked(_ bytes: [UInt8]) -> [Brick] {
            let kinds = BrickKind.allCases
            let colors = BrickColor.allCases
            return stride(from: 0, to: bytes.count - 5, by: 6).compactMap { start in
                let part = bytes[start..<start + 6].map(Int.init)
                guard part[0] < kinds.count, part[1] < colors.count else { return nil }
                return Brick(
                    id: start / 6 + 1, kind: kinds[part[0]], color: colors[part[1]], x: part[2] - 128, z: part[3] - 128,
                    level: part[4], turn: part[5])
            }
        }
    }

    let url: URL
    private var ownURL: URL { url.deletingPathExtension().appendingPathExtension("mine.json") }

    static let standard: Store = {
        let manager = FileManager.default
        let folder = manager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? manager.createDirectory(at: folder, withIntermediateDirectories: true)
        return Store(url: folder.appendingPathComponent("play.json"))
    }()

    func load() -> Saved {
        read(url) { file in
            func start(_ key: String) -> Data.Index? { file.range(of: Data("\"\(key)\":".utf8))?.upperBound }
            return Saved(
                board: Self.part(of: file, from: start("board")) ?? Board(),
                placed: Self.part(of: file, from: start("placed")) ?? [:],
                finished: Self.part(of: file, from: start("finished")) ?? [])
        } ?? Saved()
    }

    @discardableResult func save(_ saved: Saved) -> Bool { write(saved, to: url) }

    func loadOwn() -> [Own] {
        read(ownURL) { file in
            file.indices.filter { file[$0] == UInt8(ascii: "{") }.compactMap { Self.part(of: file, from: $0) }
        } ?? []
    }

    @discardableResult func saveOwn(_ own: [Own]) -> Bool { write(own, to: ownURL) }

    func erase() {
        for file in [url, ownURL] { try? FileManager.default.removeItem(at: file) }
    }

    private func read<Value: Codable>(_ file: URL, rescue: (Data) -> Value) -> Value? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        if let value = try? JSONDecoder().decode(Value.self, from: data) { return value }
        let value = rescue(data)
        let aside = file.appendingPathExtension("damaged-\(Int(Date().timeIntervalSince1970))")
        if (try? FileManager.default.copyItem(at: file, to: aside)) != nil { write(value, to: file) }
        return value
    }

    private static func part<Value: Decodable>(of file: Data, from start: Data.Index?) -> Value? {
        guard let start else { return nil }
        var depth = 0
        let end = file[start...].firstIndex { byte in
            switch byte {
            case UInt8(ascii: "{"), UInt8(ascii: "["): depth += 1
            case UInt8(ascii: "}"), UInt8(ascii: "]"): depth -= 1
            default: break
            }
            return depth == 0
        }
        guard let end else { return nil }
        return try? JSONDecoder().decode(Value.self, from: file[start...end])
    }

    @discardableResult private func write(_ value: some Encodable, to file: URL) -> Bool {
        (try? JSONEncoder().encode(value).write(to: file, options: .atomic)) != nil
    }
}
