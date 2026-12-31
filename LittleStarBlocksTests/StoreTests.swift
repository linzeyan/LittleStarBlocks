import XCTest

@testable import LittleStarBlocks

@MainActor
final class StoreTests: XCTestCase {
    private var folder: URL!
    private var store: Store!
    private var ownURL: URL { folder.appendingPathComponent("play.mine.json") }

    private let works = (0..<3).map { index in
        Store.Own(bricks: [Brick(id: 1, kind: .b24, color: .red, x: index, z: 0, level: 0, turn: 0)])
    }

    private let game: Store.Saved = {
        var board = Board()
        board.add(.b22, .blue, x: 1, z: 2, level: 0, turn: 1)
        return Store.Saved(board: board, placed: ["01-puppy": [1, 2, 3]], finished: ["02-car"])
    }()

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID())")
        store = Store(url: folder.appendingPathComponent("play.json"))
        try addFolder()
    }

    override func tearDown() async throws { try? FileManager.default.removeItem(at: folder) }

    private func addFolder() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    private func files() throws -> [String: Data] {
        let urls = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        return try Dictionary(uniqueKeysWithValues: urls.map { ($0.lastPathComponent, try Data(contentsOf: $0)) })
    }

    private func json(_ value: some Encodable) throws -> String {
        try XCTUnwrap(String(data: JSONEncoder().encode(value), encoding: .utf8))
    }

    private func change(_ text: String, in data: Data, by offset: Int = 0, to byte: UInt8) throws -> Data {
        var data = data
        let place = try XCTUnwrap(data.range(of: Data(text.utf8)), "\(text) is not in the file")
        data[place.lowerBound + offset] = byte
        return data
    }

    // MARK: A damaged file

    func test_regression_fb20261231e_oneBadBuildDoesNotEmptyTheShelf() throws {
        let parts = try works.map(json)
        let good = "[\(parts.joined(separator: ","))]"
        let whole = Data(good.utf8)
        let cases: [(String, Data, [Int])] = [
            ("the first is bad", try change("\(works[0].id)", in: whole, to: 0x78), [1, 2]),
            ("one in the middle is bad", try change("\(works[1].id)", in: whole, to: 0x78), [0, 2]),
            ("a byte that is no text", try change("\(works[1].id)", in: whole, to: 0xFF), [0, 2]),
            ("a bracket inside a build", try change("\(works[1].id)", in: whole, to: 0x7B), [0, 2]),
            ("a build does not begin", try change(parts[1], in: whole, to: 0x78), [0, 2]),
            ("a build does not end", try change(parts[1], in: whole, by: parts[1].utf8.count - 1, to: 0x78), [0, 2]),
            ("no comma between two", try change(parts[1], in: whole, by: -1, to: 0x78), [0, 1, 2]),
            ("the last is cut off", whole.prefix(whole.count - 9), [0, 1]),
            ("the list does not end", whole.prefix(whole.count - 1), [0, 1, 2]),
            ("all are bad", Data(good.replacingOccurrences(of: "\"id\":\"", with: "\"id\":\"x").utf8), []),
            ("all zeros", Data(count: whole.count), []),
            ("nothing is left", Data(), []),
        ]
        for (what, damaged, left) in cases {
            try FileManager.default.removeItem(at: folder)
            try addFolder()
            try damaged.write(to: ownURL)
            XCTAssertEqual(store.loadOwn(), left.map { works[$0] }, what)
            let after = try files()
            XCTAssertEqual(after.count, 2, "\(what): one copy beside the save")
            XCTAssertTrue(after.values.contains(damaged), "\(what): the damaged file is kept as it was")
            XCTAssertEqual(store.loadOwn(), left.map { works[$0] }, "\(what): the next time")
            XCTAssertEqual(try files(), after, "\(what): the next time there is nothing left to repair")
        }
    }

    func test_regression_fb20261231e_oneBadPartOfTheGameKeepsTheOthers() throws {
        let parts = (try json(game.board), try json(game.placed), try json(game.finished))
        let good = "{\"board\":\(parts.0),\"placed\":\(parts.1),\"finished\":\(parts.2)}"
        let withoutBoard = Store.Saved(placed: game.placed, finished: game.finished)
        let withoutPlaced = Store.Saved(board: game.board, finished: game.finished)
        let withoutFinished = Store.Saved(board: game.board, placed: game.placed)
        let cases: [(String, String, Store.Saved)] = [
            ("the moon is no moon", good.replacingOccurrences(of: parts.0, with: "7"), withoutBoard),
            ("a brick of no known kind", good.replacingOccurrences(of: "b22", with: "b2x"), withoutBoard),
            ("the moon does not end", good.replacingOccurrences(of: "},\"placed", with: "x,\"placed"), withoutBoard),
            ("the name of a part", good.replacingOccurrences(of: "placed", with: "plaxed"), withoutPlaced),
            ("a number that is none", good.replacingOccurrences(of: "[1,2,3]", with: "[1,x,3]"), withoutPlaced),
            ("the end is cut off", String(good.dropLast(4)), withoutFinished),
            ("only the last bracket is gone", String(good.dropLast()), game),
            ("everything is bad", "x", Store.Saved()),
        ]
        for (what, damaged, left) in cases {
            try FileManager.default.removeItem(at: folder)
            try addFolder()
            try Data(damaged.utf8).write(to: store.url)
            XCTAssertEqual(store.load(), left, what)
            let after = try files()
            XCTAssertEqual(after.count, 2, "\(what): one copy beside the save")
            XCTAssertTrue(after.values.contains(Data(damaged.utf8)), "\(what): the damaged file is kept as it was")
            XCTAssertEqual(store.load(), left, "\(what): the next time")
            XCTAssertEqual(try files(), after, "\(what): the next time there is nothing left to repair")
        }
    }

    func test_regression_fb20261231e_aDamagedSaveStaysUntilTheRepairIsWritten() throws {
        store.saveOwn(works)
        let damaged = try Data(contentsOf: ownURL).dropLast(9)
        try damaged.write(to: ownURL)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)
        XCTAssertEqual(store.loadOwn(), Array(works.prefix(2)))
        XCTAssertEqual(try files(), ["play.mine.json": damaged], "or the shelf is empty the next time")
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path)
        XCTAssertEqual(store.loadOwn(), Array(works.prefix(2)))
        XCTAssertEqual(try files().count, 2)
    }

    func testReadingAGoodSaveChangesNothing() throws {
        store.save(game)
        store.saveOwn(works)
        let before = try files()
        XCTAssertEqual(store.load(), game)
        XCTAssertEqual(store.loadOwn(), works)
        XCTAssertEqual(try files(), before)
        XCTAssertEqual(before.count, 2)
    }

    // MARK: A full iPad

    func test_regression_fb20261231f_aFailedSaveIsShownUntilOneWorks() throws {
        try FileManager.default.removeItem(at: folder)
        let app = AppModel(store: store, sound: SoundBox(isSilent: true))
        app.openFree()
        let build = try XCTUnwrap(app.build)
        XCTAssertFalse(app.isUnsaved, "nothing has failed yet")
        build.putAnywhere(build.item(.b22))
        app.saveNow()
        XCTAssertTrue(app.isUnsaved, "nobody is told that the build is not saved")
        build.putAnywhere(build.item(.b24))
        XCTAssertEqual(build.board.bricks.count, 2, "the child plays on")
        app.saveNow()
        XCTAssertTrue(app.isUnsaved)
        try addFolder()
        app.saveNow()
        XCTAssertFalse(app.isUnsaved)
        XCTAssertEqual(store.load().board, build.board)
    }

    func test_regression_fb20261231f_aBuildKeptOnAFullIPadIsSavedWhenThereIsRoom() throws {
        try FileManager.default.createDirectory(at: ownURL, withIntermediateDirectories: false)
        let app = AppModel(store: store, sound: SoundBox(isSilent: true))
        _ = app.keep(works[0].bricks)
        app.saveNow()
        XCTAssertTrue(app.isUnsaved, "the moon is saved, but the kept build is not")
        try FileManager.default.removeItem(at: ownURL)
        app.saveNow()
        XCTAssertFalse(app.isUnsaved)
        XCTAssertEqual(store.loadOwn(), app.own, "the note went away, so the build has to be there tomorrow")
    }
}
