import SceneKit
import XCTest

@testable import LittleStarBlocks

@MainActor
final class BuildModelTests: XCTestCase {
    private final class Finger {}

    private var url: URL!
    private var app: AppModel!
    private let area = CGRect(x: 160, y: 14, width: 600, height: 740)
    private let tray = CGPoint(x: 940, y: 380)

    override func setUp() async throws {
        url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).json")
        app = AppModel(store: Store(url: url), sound: SoundBox(isSilent: true))
    }

    override func tearDown() async throws { Store(url: url).erase() }

    private func open(_ figure: Figure?) throws -> BuildModel {
        app.open(figure)
        let model = try XCTUnwrap(app.build)
        model.layout(size: CGSize(width: 1024, height: 768), area: area)
        return model
    }

    private func screen(_ brick: Brick, _ model: BuildModel) -> CGPoint {
        let middle = model.stage.viewpoint.project(brick.center + SIMD3(0, Brick.height / 2, 0))
        return CGPoint(x: middle.x, y: middle.y + BuildModel.lift)
    }

    private func drag(_ item: BuildModel.Item, to point: CGPoint, _ model: BuildModel) {
        let finger = Finger()
        let id = ObjectIdentifier(finger)
        model.trayBegan(item, id: id, at: tray)
        model.moved(id: id, to: CGPoint(x: 800, y: 400))
        model.moved(id: id, to: point)
        model.ended(id: id, at: point)
    }

    private func grab(_ brick: Brick, to point: CGPoint, _ model: BuildModel) {
        let finger = Finger()
        let id = ObjectIdentifier(finger)
        let start = model.stage.viewpoint.project(brick.center + SIMD3(0, Brick.height / 2, 0))
        model.surfaceBegan(id: id, at: start)
        model.moved(id: id, to: CGPoint(x: start.x + 20, y: start.y))
        model.moved(id: id, to: point)
        model.ended(id: id, at: point)
    }

    func testDraggingEveryBrickToItsGhostFinishesEveryFigure() throws {
        for figure in app.figures {
            let model = try open(figure)
            var drags = 0
            while !model.isFinished, drags < 100 {
                let item = try XCTUnwrap(model.items.first)
                let slot = try XCTUnwrap(model.openSlots.first { $0.kind == item.kind && $0.color == item.color })
                drag(item, to: screen(slot, model), model)
                drags += 1
                XCTAssertEqual(model.placed.count, drags, "\(figure.id): drag \(drags) did not land")
            }
            XCTAssertEqual(drags, figure.pieces.count)
            XCTAssertTrue(app.saved.finished.contains(figure.id))
        }
    }

    func testABrickLetGoAwayFromItsPlaceGoesBackWithoutAScolding() throws {
        let model = try open(app.figures[0])
        let before = model.items
        drag(model.items[0], to: CGPoint(x: 170, y: 80), model)
        XCTAssertEqual(model.items, before)
        XCTAssertEqual(app.sound.played.last, "back")
    }

    func testOnlyTheLowestUnfinishedLayerIsOffered() throws {
        let model = try open(app.figures[0])
        while model.openSlots.first?.level == 0 { model.fill(model.openSlots[0]) }
        XCTAssertEqual(Set(model.openSlots.map(\.level)), [1])
    }

    func testAHalfBuiltFigureIsStillThereNextTime() throws {
        let model = try open(app.figures[0])
        for _ in 0..<5 { model.fill(model.openSlots[0]) }
        app.back()
        let again = AppModel(store: Store(url: url), sound: SoundBox(isSilent: true))
        again.open(again.figures[0])
        XCTAssertEqual(again.build?.placed.count, 5)
    }

    func testThePuppyDoesNotBarkOverTheNextFigure() async throws {
        let model = try open(app.figures[0])
        while let slot = model.openSlots.first { model.fill(slot) }
        XCTAssertTrue(model.isFinished)
        app.open(try XCTUnwrap(app.next(after: app.figures[0])))
        try await Task.sleep(nanoseconds: 1_600_000_000)
        XCTAssertFalse(app.sound.played.contains("bark"))
    }

    func testEachBrickPlaysTheNextNoteOfTwinkleTwinkle() throws {
        let model = try open(app.figures[0])
        for _ in 0..<7 { model.fill(model.openSlots[0]) }
        XCTAssertEqual(
            app.sound.played.filter { $0.hasPrefix("note-") }.map { $0.suffix(1) }.joined(), "CCGGAAG")
    }

    func testABrickDraggedOntoTheMoonStaysAndCanBeUndone() throws {
        let model = try open(nil)
        let goal = Brick(id: 0, kind: .b24, color: .red, x: -2, z: -1, level: 0, turn: 0)
        drag(model.item(.b24), to: screen(goal, model), model)
        XCTAssertEqual(model.board.bricks.map { [$0.x, $0.z, $0.level] }, [[-2, -1, 0]])
        model.undo()
        XCTAssertTrue(model.board.bricks.isEmpty)
        XCTAssertFalse(model.canUndo)
    }

    func testDraggingABrickOffTheMoonRemovesItAndUndoBringsItBack() throws {
        let model = try open(nil)
        model.putAnywhere(model.item(.b22))
        let brick = try XCTUnwrap(model.board.bricks.first)
        grab(brick, to: tray, model)
        XCTAssertTrue(model.board.bricks.isEmpty)
        model.undo()
        XCTAssertEqual(model.board.bricks, [brick])
        XCTAssertEqual(model.stage.nodes.count, 1)
    }

    func testAnInterruptedDragLeavesTheBrickWhereItWas() throws {
        let model = try open(nil)
        model.putAnywhere(model.item(.b22))
        let board = model.board
        let finger = Finger()
        let id = ObjectIdentifier(finger)
        let start = model.stage.viewpoint.project(board.bricks[0].center + SIMD3(0, 0.6, 0))
        model.surfaceBegan(id: id, at: start)
        model.moved(id: id, to: CGPoint(x: start.x + 60, y: start.y))
        XCTAssertTrue(model.board.bricks.isEmpty)
        model.cancelled(id: id)
        XCTAssertEqual(model.board, board)
        XCTAssertEqual(model.stage.nodes.count, 1)
        XCTAssertTrue(model.heldView.isHidden)
    }

    func testAPalmOnTheScreenDoesNotDisturbTheDraggingFinger() throws {
        let model = try open(app.figures[0])
        let slot = model.openSlots[0]
        let finger = Finger()
        let palm = Finger()
        model.trayBegan(model.items[0], id: ObjectIdentifier(finger), at: tray)
        model.moved(id: ObjectIdentifier(finger), to: screen(slot, model))
        let yaw = model.stage.viewpoint.yaw
        model.surfaceBegan(id: ObjectIdentifier(palm), at: CGPoint(x: 300, y: 600))
        model.moved(id: ObjectIdentifier(palm), to: CGPoint(x: 500, y: 600))
        model.ended(id: ObjectIdentifier(palm), at: CGPoint(x: 500, y: 600))
        XCTAssertEqual(model.stage.viewpoint.yaw, yaw)
        model.ended(id: ObjectIdentifier(finger), at: screen(slot, model))
        XCTAssertEqual(model.placed.count, 1)
    }

    func testDraggingEmptySkyTurnsTheMoon() throws {
        let model = try open(nil)
        let finger = Finger()
        let yaw = model.stage.viewpoint.yaw
        model.surfaceBegan(id: ObjectIdentifier(finger), at: CGPoint(x: 300, y: 60))
        model.moved(id: ObjectIdentifier(finger), to: CGPoint(x: 320, y: 60))
        model.moved(id: ObjectIdentifier(finger), to: CGPoint(x: 470, y: 60))
        XCTAssertEqual(model.stage.viewpoint.yaw, yaw - 1, accuracy: 0.001)
        XCTAssertTrue(model.board.bricks.isEmpty)
    }

    func testTappingInsteadOfDraggingAlsoBuilds() throws {
        let model = try open(app.figures[0])
        let finger = Finger()
        let id = ObjectIdentifier(finger)
        model.trayBegan(model.items[0], id: id, at: tray)
        model.ended(id: id, at: tray)
        let slot = model.openSlots[0]
        let place = model.stage.viewpoint.project(slot.center + SIMD3(0, 0.6, 0))
        model.surfaceBegan(id: id, at: place)
        model.ended(id: id, at: place)
        XCTAssertEqual(model.placed, [slot.id])
    }

    func testClearingEverythingCanBeUndone() throws {
        let model = try open(nil)
        for item in model.items { model.putAnywhere(item) }
        let board = model.board
        XCTAssertEqual(board.bricks.count, 8)
        model.clear()
        XCTAssertTrue(model.board.bricks.isEmpty)
        model.undo()
        XCTAssertEqual(model.board, board)
    }

    func testNothingKeepsMovingWhileNobodyTouches() throws {
        let model = try open(app.figures[0])
        let renderer = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
        renderer.scene = model.stage.scene
        renderer.pointOfView = model.stage.camera
        func isMoving(at time: Double) -> Bool {
            _ = renderer.snapshot(atTime: time, with: CGSize(width: 64, height: 48), antialiasingMode: .none)
            var isMoving = false
            model.stage.scene.rootNode.enumerateHierarchy { node, _ in isMoving = isMoving || node.hasActions }
            return isMoving
        }
        XCTAssertTrue(isMoving(at: 0), "the stars wave when the shape opens")
        for step in 1...6 { _ = isMoving(at: Double(step) / 2) }
        XCTAssertFalse(isMoving(at: 3.5), "and then rest, so an iPad left on the table does no work")
    }

    // MARK: Two fingers

    private func pinch(_ model: BuildModel, by scale: CGFloat, at middle: CGPoint, to end: CGPoint? = nil) {
        XCTAssertTrue(model.pinchBegan(at: middle))
        for step in 1...8 {
            let part = CGFloat(step) / 8
            let end = end ?? middle
            model.pinched(
                by: 1 + (scale - 1) * part,
                at: CGPoint(x: middle.x + (end.x - middle.x) * part, y: middle.y + (end.y - middle.y) * part))
        }
        model.pinchEnded()
    }

    func testPinchingMagnifiesWhatIsUnderTheFingers() throws {
        let model = try open(nil)
        let middle = CGPoint(x: 560, y: 420)
        let start = model.stage.viewpoint
        let place = start.point(at: middle, depth: start.distance)
        pinch(model, by: 1.8, at: middle)
        let view = model.stage.viewpoint
        XCTAssertEqual(start.distance / view.distance, 1.8, accuracy: 0.01)
        XCTAssertLessThan(view.project(place).distance(to: middle), 1)
    }

    func testAPinchCannotLoseTheMoon() throws {
        for figure in [nil, app.figures[0]] {
            let model = try open(figure)
            let whole = model.stage.viewpoint
            for corner in [CGPoint(x: 160, y: 14), CGPoint(x: 760, y: 754)] {
                pinch(model, by: 9, at: corner, to: CGPoint(x: 920 - corner.x, y: 768 - corner.y))
                XCTAssertGreaterThanOrEqual(model.stage.viewpoint.distance, BuildModel.nearest - 0.01)
                let shown = Stage.ring(radius: 5, y: 0).map(model.stage.viewpoint.project)
                XCTAssertTrue(shown.contains(where: area.contains), "nothing of the moon is left at \(corner)")
            }
            pinch(model, by: 0.01, at: CGPoint(x: 460, y: 380))
            XCTAssertEqual(whole.distance / model.stage.viewpoint.distance, BuildModel.smallest, accuracy: 0.01)
            XCTAssertLessThan(model.stage.viewpoint.center.distance(to: whole.center), 1)
        }
    }

    func testBricksLandWhereTheyArePutAfterZooming() throws {
        for scale in [CGFloat(0.7), 1.5] {
            let model = try open(app.figures[0])
            app.update { $0.placed = [:] }
            pinch(model, by: scale, at: CGPoint(x: 460, y: 420))
            let slot = model.openSlots[0]
            drag(model.items[0], to: screen(slot, model), model)
            XCTAssertEqual(model.placed, [slot.id])
            model.startAgain()
        }
        let model = try open(nil)
        pinch(model, by: 2, at: CGPoint(x: 460, y: 380))
        let goal = Brick(id: 0, kind: .b24, color: .red, x: -2, z: -1, level: 0, turn: 0)
        drag(model.item(.b24), to: screen(goal, model), model)
        XCTAssertEqual(model.board.bricks.map { [$0.x, $0.z] }, [[-2, -1]])
    }

    func testAPinchNeverTakesTheBrickOutOfTheHand() throws {
        let model = try open(app.figures[0])
        let slot = model.openSlots[0]
        let finger = Finger()
        let id = ObjectIdentifier(finger)
        model.trayBegan(model.items[0], id: id, at: tray)
        XCTAssertFalse(model.pinchBegan(at: CGPoint(x: 400, y: 400)))
        model.moved(id: id, to: screen(slot, model))
        model.secondFingerBegan()
        XCTAssertFalse(model.pinchBegan(at: CGPoint(x: 400, y: 400)))
        model.ended(id: id, at: screen(slot, model))
        XCTAssertEqual(model.placed, [slot.id])
    }

    func testPinchingOverABuildDoesNotPickABrickUp() throws {
        let model = try open(nil)
        model.putAnywhere(model.item(.b22))
        let board = model.board
        let finger = Finger()
        let id = ObjectIdentifier(finger)
        let start = model.stage.viewpoint.project(board.bricks[0].center + SIMD3(0, 0.6, 0))
        model.surfaceBegan(id: id, at: start)
        model.moved(id: id, to: CGPoint(x: start.x + 20, y: start.y))
        model.secondFingerBegan()
        pinch(model, by: 1.5, at: start)
        model.ended(id: id, at: CGPoint(x: start.x + 90, y: start.y))
        XCTAssertEqual(model.board, board)
        XCTAssertEqual(model.stage.nodes.count, 1)
        XCTAssertTrue(model.heldView.isHidden)
    }

    func testAThumbRestingOnTheSkyDoesNotStopTheOtherHand() throws {
        let model = try open(app.figures[0])
        let thumb = Finger()
        model.surfaceBegan(id: ObjectIdentifier(thumb), at: CGPoint(x: 200, y: 700))
        let slot = model.openSlots[0]
        drag(model.items[0], to: screen(slot, model), model)
        XCTAssertEqual(model.placed, [slot.id])
    }

    func testTheWholeToyIsShownWhenItIsFinishedAndWhenTheNextPlaceIsOutOfSight() async throws {
        let model = try open(app.figures[1])
        let whole = model.stage.viewpoint.distance
        pinch(model, by: 1.6, at: CGPoint(x: 460, y: 380), to: CGPoint(x: 1400, y: 380))
        XCTAssertLessThan(model.stage.viewpoint.distance, whole * 0.8)
        while let slot = model.openSlots.first { model.fill(slot) }
        try await Task.sleep(nanoseconds: 700_000_000)
        XCTAssertEqual(model.stage.viewpoint.distance, whole, accuracy: 0.01)
    }

    // MARK: Own builds

    private func freeBuild(_ places: [(BrickKind, BrickColor, Int, Int, Int)]) throws -> BuildModel {
        var board = Board()
        for (kind, color, x, z, level) in places { board.add(kind, color, x: x, z: z, level: level, turn: 0) }
        app.update { $0.board = board }
        return try open(nil)
    }

    func testAKeptBuildIsOnTheShelfTomorrowAndCanBeBuiltAgain() throws {
        let model = try freeBuild([(.b24, .red, 2, 3, 0), (.b22, .blue, 3, 3, 1), (.eye, .green, 3, 3, 2)])
        let board = model.board
        model.keep()
        XCTAssertTrue(model.isKept)
        XCTAssertEqual(model.board, board, "keeping a build leaves it on the moon")
        app.back()

        app = AppModel(store: Store(url: url), sound: SoundBox(isSilent: true))
        XCTAssertEqual(app.shelf.count, app.figures.count + 1)
        let again = try open(try XCTUnwrap(app.shelf.first))
        XCTAssertFalse(again.isFinished)
        for _ in 0..<3 { drag(again.items[0], to: screen(again.openSlots[0], again), again) }
        XCTAssertTrue(again.isFinished)
        XCTAssertNotNil(app.next(after: app.shelf[0]))
    }

    func testTheSameBuildIsKeptOnceEvenWhenItStandsSomewhereElse() throws {
        let model = try freeBuild([(.b24, .red, 0, 0, 0), (.b22, .blue, 0, 0, 1)])
        model.keep()
        model.keep()
        XCTAssertEqual(app.own.count, 1)
        XCTAssertTrue(try freeBuild([(.b24, .red, -5, 1, 0), (.b22, .blue, -5, 1, 1)]).isKept)
        let other = try freeBuild([(.b24, .red, 0, 0, 0), (.b22, .green, 0, 0, 1)])
        XCTAssertFalse(other.isKept)
        other.keep()
        XCTAssertEqual(app.own.count, 2)
        other.undo()
        other.clear()
        XCTAssertFalse(other.isKept)
    }

    func testADeletedBuildStaysGoneAndLeavesNothingBehind() throws {
        let model = try freeBuild([(.b24, .red, 0, 0, 0), (.b22, .blue, 0, 0, 1)])
        model.keep()
        let kept = app.shelf[0]
        let half = try open(kept)
        half.fill(half.openSlots[0])
        app.back()
        app.delete(kept)
        XCTAssertEqual(app.shelf, app.figures)
        app.saveNow()
        let tomorrow = AppModel(store: Store(url: url), sound: SoundBox(isSilent: true))
        XCTAssertEqual(tomorrow.shelf, tomorrow.figures)
        XCTAssertNil(tomorrow.saved.placed[kept.id])
        XCTAssertFalse(tomorrow.saved.finished.contains(kept.id))
    }

    func testALayerWithManyKindsNeverOverfillsTheTray() throws {
        var places: [(BrickKind, BrickColor, Int, Int, Int)] = []
        for (index, color) in BrickColor.allCases.enumerated() {
            places.append((.b22, color, index % 4 * 2 - 4, index / 4 * 2 - 4, 0))
            places.append((.b12, color, index % 4 * 2 - 4, index / 4 * 2, 0))
        }
        try freeBuild(places).keep()
        let model = try open(app.shelf[0])
        XCTAssertEqual(model.items.count, BuildModel.trayKinds)
        var count = 0
        while let slot = model.openSlots.first, count < 99 {
            XCTAssertLessThanOrEqual(model.items.count, BuildModel.trayKinds)
            drag(try XCTUnwrap(model.items.first), to: screen(slot, model), model)
            count += 1
        }
        XCTAssertEqual(count, 16)
        XCTAssertTrue(model.isFinished)
    }

    func test_regression_fb20261230a_aDamagedSaveIsSetAsideNotOverwritten() throws {
        let ownURL = url.deletingPathExtension().appendingPathExtension("mine.json")
        let store = Store(url: url)
        store.save(Store.Saved(finished: ["puppy"]))
        store.saveOwn([Store.Own(bricks: Board().centered), Store.Own(bricks: [])])
        var damaged: [Data] = []
        for file in [url!, ownURL] {
            let whole = try Data(contentsOf: file)
            damaged.append(whole.prefix(whole.count / 2))
            try damaged.last?.write(to: file)
        }
        let app = AppModel(store: store, sound: SoundBox(isSilent: true))
        _ = app.keep([Brick(id: 1, kind: .b22, color: .red, x: 0, z: 0, level: 0, turn: 0)])
        app.saveNow()
        XCTAssertEqual(store.loadOwn().count, 2, "the one still whole is there, and the child can go on keeping builds")
        let name = url.deletingPathExtension().lastPathComponent
        let folder = url.deletingLastPathComponent()
        let left = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix(name) }
        defer { for file in left { try? FileManager.default.removeItem(at: file) } }
        let contents = try left.map { try Data(contentsOf: $0) }
        for (data, what) in zip(damaged, ["the moon and the progress", "the kept builds"]) {
            XCTAssertTrue(contents.contains(data), "every kept build is gone for good: \(what) was overwritten")
        }
    }

    func testEveryKindAndColourSurvivesBeingKept() throws {
        var bricks: [Brick] = []
        for (index, kind) in BrickKind.allCases.enumerated() {
            for (row, color) in BrickColor.allCases.enumerated() {
                let id = bricks.count + 1
                bricks.append(
                    Brick(
                        id: id, kind: kind, color: color, x: index % 16 - 8, z: 7 - row, level: row, turn: index % 4))
            }
        }
        let store = Store(url: url)
        let own = Store.Own(bricks: bricks)
        store.saveOwn([own])
        XCTAssertEqual(store.loadOwn(), [own])
        XCTAssertEqual(
            BrickKind.allCases.map(\.rawValue),
            [
                "b12", "b22", "b24", "slope", "eye", "snout", "wheels", "window", "b11", "b14", "b44", "arch", "round",
                "cone", "flower", "star", "b13", "b23", "roof", "dome", "pillar", "corner", "mouth", "beak", "ear",
                "horn", "crown", "paw", "door", "tree", "flag", "heart",
            ],
            "kept builds store the position in this list: only add to its end")
        XCTAssertEqual(
            BrickColor.allCases.map(\.rawValue),
            ["red", "orange", "yellow", "green", "blue", "purple", "pink", "white"],
            "kept builds store the position in this list: only add to its end")
    }
}
