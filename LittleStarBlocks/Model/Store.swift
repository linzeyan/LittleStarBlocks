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

    func load() -> Saved { read(url) ?? Saved() }

    func save(_ saved: Saved) { write(saved, to: url) }

    func loadOwn() -> [Own] { read(ownURL) ?? [] }

    func saveOwn(_ own: [Own]) { write(own, to: ownURL) }

    func erase() {
        for file in [url, ownURL] { try? FileManager.default.removeItem(at: file) }
    }

    private func read<Value: Decodable>(_ file: URL) -> Value? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        if let value = try? JSONDecoder().decode(Value.self, from: data) { return value }
        let aside = file.appendingPathExtension("damaged-\(Int(Date().timeIntervalSince1970))")
        try? FileManager.default.moveItem(at: file, to: aside)
        return nil
    }

    private func write(_ value: some Encodable, to file: URL) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        try? data.write(to: file, options: .atomic)
    }
}
