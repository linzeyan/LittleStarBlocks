import SceneKit
import XCTest

@testable import LittleStarBlocks

@MainActor
final class TowerTests: XCTestCase {
    private final class Finger {}

    private var url: URL!
    private var app: AppModel!
    private let area = CGRect(x: 92, y: 14, width: 696, height: 740)
    private let tray = CGPoint(x: 900, y: 380)

    override func setUp() async throws {
        url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).json")
        app = AppModel(store: Store(url: url), sound: SoundBox(isSilent: true))
    }

    override func tearDown() async throws { Store(url: url).erase() }

    private func area(in size: CGSize, _ closed: Set<BuildModel.Panel>) -> CGRect {
        let left: CGFloat = closed.contains(.colors) ? 16 : 92
        let right: CGFloat = closed.contains(.bricks) ? 16 : 236
        return CGRect(x: left, y: 14, width: size.width - left - right, height: size.height - 28)
    }

    private let screens = [CGSize(width: 1024, height: 768), CGSize(width: 1133, height: 744)]
    private let folds: [Set<BuildModel.Panel>] = [[], [.colors], [.bricks], [.colors, .bricks]]

    private func open(_ figure: Figure? = nil, with board: Board = Board()) throws -> BuildModel {
        app.update { $0.board = board }
        app.open(figure)
        let model = try XCTUnwrap(app.build)
        model.stage.glideTime = 0
        model.layout(size: CGSize(width: 1024, height: 768), area: area)
        return model
    }

    private func tower(_ levels: Int, x: Int = -1, z: Int = -1, in board: Board = Board()) -> Board {
        var board = board
        for level in 0..<levels {
            board.add(.b22, BrickColor.allCases[level % 8], x: x, z: z, level: level, turn: 0)
        }
        return board
    }

    private func next(on board: Board, x: Int = -1, z: Int = -1) -> Spot {
        Spot(x: x, z: z, level: (board.topBrick(at: Cell(x: x, z: z))?.level ?? -1) + 1, turn: 0)
    }

    private func drop(_ kind: BrickKind, over place: CGPoint, _ model: BuildModel) {
        let finger = Finger()
        let id = ObjectIdentifier(finger)
        let point = CGPoint(x: place.x, y: place.y + BuildModel.lift)
        model.trayBegan(model.item(kind), id: id, at: tray)
        model.moved(id: id, to: CGPoint(x: 800, y: 400))
        model.moved(id: id, to: point)
        model.ended(id: id, at: point)
    }

    private func swipe(from start: CGPoint, to end: CGPoint, _ model: BuildModel) {
        let finger = Finger()
        let id = ObjectIdentifier(finger)
        model.surfaceBegan(id: id, at: start)
        for step in 1...10 {
            let part = CGFloat(step) / 10
            model.moved(
                id: id, to: CGPoint(x: start.x + (end.x - start.x) * part, y: start.y + (end.y - start.y) * part))
        }
        model.ended(id: id, at: end)
    }

    private func tap(_ point: CGPoint, _ model: BuildModel) {
        let finger = Finger()
        model.surfaceBegan(id: ObjectIdentifier(finger), at: point)
        model.ended(id: ObjectIdentifier(finger), at: point)
    }

    private func pick(_ kind: BrickKind, _ model: BuildModel) {
        let finger = Finger()
        model.trayBegan(model.item(kind), id: ObjectIdentifier(finger), at: tray)
        model.ended(id: ObjectIdentifier(finger), at: tray)
    }

    private func screen(_ spot: Spot, _ model: BuildModel) -> CGPoint {
        model.stage.viewpoint.project(Aim.center(.b22, spot))
    }

    // MARK: Going up

    func test_regression_fb20261226c_theSameBrickCanBeStackedAsOftenAsAChildLikes() throws {
        let model = try open()
        for count in 1...60 {
            drop(.b22, over: screen(next(on: model.board), model), model)
            XCTAssertEqual(model.board.levels, count, "brick \(count) did not go on top")
            guard model.board.levels == count else { return }
        }
        XCTAssertEqual(Set(model.board.bricks.map { [$0.x, $0.z] }), [[-1, -1]])
    }

    func test_regression_fb20261226d_theNextPlaceNeverShrinksOrLeavesTheScreen() throws {
        for size in screens {
            for closed in folds {
                let area = area(in: size, closed)
                for (x, z) in [(-1, -1), (-3, -8), (5, 3), (-7, 2)] {
                    var first: Float = 0
                    for levels in Array(1...12) + [25, 40] {
                        let model = try open(with: tower(levels, x: x, z: z))
                        model.layout(size: size, area: area)
                        let view = model.stage.viewpoint
                        let place = Aim.center(.b22, next(on: model.board, x: x, z: z))
                        let point = view.project(place)
                        let situation = "\(levels) levels at \(x), \(z), \(size.width) wide, closed: \(closed)"
                        let stud = view.focal / view.depth(place)
                        if levels == 1 { first = stud }
                        XCTAssertGreaterThan(stud, first * 0.97, "the bricks got smaller, \(situation)")
                        XCTAssertGreaterThan(point.y, area.minY + 40, "no room for the brick in the hand, \(situation)")
                        XCTAssertLessThan(point.y, area.maxY - BuildModel.lift, "no room for the finger, \(situation)")
                        XCTAssertTrue(area.minX...area.maxX ~= point.x, situation)
                    }
                }
            }
        }
    }

    func test_regression_fb20261226e_aShakyHandStillStacks() throws {
        for levels in [1, 3, 8, 14, 30] {
            let board = tower(levels)
            for angle in stride(from: 0.0, to: 2 * .pi, by: .pi / 6) {
                let model = try open(with: board)
                let place = screen(next(on: board), model)
                drop(.b22, over: CGPoint(x: place.x + 18 * cos(angle), y: place.y + 18 * sin(angle)), model)
                let last = try XCTUnwrap(model.board.bricks.last)
                XCTAssertEqual(
                    [last.x, last.z, last.level], [-1, -1, levels],
                    "18 points off at \(Int(angle * 180 / .pi)) degrees, \(levels) levels")
            }
        }
    }

    func testABrickLetGoHighAboveATowerFallsOntoIt() throws {
        for levels in [2, 6, 20] {
            let model = try open(with: tower(levels))
            let place = screen(next(on: model.board), model)
            drop(.b22, over: CGPoint(x: place.x + 10, y: max(20, place.y - 150)), model)
            XCTAssertEqual(model.board.levels, levels + 1)
        }
    }

    func testABrickNextToTheTowerStillGoesOnTheMoon() throws {
        let model = try open(with: tower(3))
        let beside = Spot(x: 3, z: 1, level: 0, turn: 0)
        drop(.b22, over: screen(beside, model), model)
        XCTAssertEqual(model.board.bricks.last.map { [$0.x, $0.z, $0.level] }, [3, 1, 0])
    }

    func testABrickCanStillGoHalfOverTheEdgeOrCloseBehind() throws {
        let places = [(0, -1, 3), (-2, -1, 3), (-1, 0, 3), (-1, -2, 3), (-3, -1, 0), (1, -1, 0), (-1, 1, 0)]
        for (x, z, level) in places + [(-1, -3, 0)] {
            let model = try open(with: tower(level == 0 ? 1 : 3))
            drop(.b22, over: screen(Spot(x: x, z: z, level: level, turn: 0), model), model)
            XCTAssertEqual(model.board.bricks.last.map { [$0.x, $0.z, $0.level] }, [x, z, level])
        }
    }

    func testTappingATowerWithABrickPickedStacksIt() throws {
        let model = try open(with: tower(2))
        pick(.b22, model)
        for count in 3...9 {
            let top = try XCTUnwrap(model.board.topBrick(at: Cell(x: -1, z: -1)))
            let corner = SIMD3(top.center.x + 0.8, top.center.y + Brick.height * 0.9, top.center.z + 0.8)
            tap(model.stage.viewpoint.project(corner), model)
            XCTAssertEqual(model.board.levels, count)
        }
        XCTAssertEqual(Set(model.board.bricks.map { [$0.x, $0.z, $0.turn] }), [[-1, -1, 0]])
    }

    func testTappingABrickTurnsItAgainOnceSomethingWasDragged() throws {
        let model = try open()
        pick(.b24, model)
        drop(.b24, over: screen(Spot(x: -2, z: -1, level: 0, turn: 0), model), model)
        let brick = try XCTUnwrap(model.board.bricks.first)
        tap(model.stage.viewpoint.project(brick.center + SIMD3(0, 0.6, 0)), model)
        XCTAssertEqual(model.board.bricks.map(\.turn), [1])
    }

    // MARK: Folding the colours and the tray

    func testFoldingAPanelMakesTheBricksBiggerAndTheTowerStaysInSight() throws {
        let size = screens[0]
        for levels in [1, 5, 12, 40] {
            let model = try open(with: tower(levels))
            func stud() -> Float { model.stage.viewpoint.focal / model.stage.viewpoint.distance }
            let before = (stud(), model.stage.viewpoint)
            for closed in folds.dropFirst() {
                model.layout(size: size, area: area(in: size, closed))
                XCTAssertGreaterThan(stud(), before.0 * 1.08, "\(levels) levels, closed: \(closed)")
                XCTAssertTrue(area(in: size, closed).contains(screen(next(on: model.board), model)))
            }
            model.layout(size: size, area: area)
            XCTAssertEqual(stud(), before.0, accuracy: 0.01)
            XCTAssertEqual(model.stage.viewpoint.target.y, before.1.target.y, accuracy: 0.5)
        }
    }

    func testFoldingLeavesAChildWhoIsLookingAtTheGroundThere() throws {
        let model = try open(with: tower(30))
        for _ in 0..<6 { swipe(from: CGPoint(x: 250, y: 380), to: CGPoint(x: 250, y: 20), model) }
        model.layout(size: screens[0], area: area(in: screens[0], [.colors, .bricks]))
        XCTAssertEqual(model.stage.viewpoint.target.y, 0)
    }

    func testAPickedBrickKeepsStackingWhileTheTrayIsFolded() throws {
        let model = try open()
        pick(.b22, model)
        model.toggle(.bricks)
        XCTAssertEqual(model.closed, [.bricks])
        for count in 1...5 {
            tap(screen(next(on: model.board), model), model)
            XCTAssertEqual(model.board.bricks.count, count)
        }
        model.toggle(.bricks)
        XCTAssertEqual(model.closed, [])
        XCTAssertEqual(model.picked, "b22")
    }

    func testAPanelStaysPutWhileABrickIsInTheHand() throws {
        let model = try open()
        let finger = Finger()
        model.trayBegan(model.item(.b22), id: ObjectIdentifier(finger), at: tray)
        model.moved(id: ObjectIdentifier(finger), to: CGPoint(x: 500, y: 400))
        model.toggle(.bricks)
        XCTAssertEqual(model.closed, [])
        model.ended(id: ObjectIdentifier(finger), at: CGPoint(x: 500, y: 400))
        model.toggle(.bricks)
        XCTAssertEqual(model.closed, [.bricks])
    }

    func testTheHandShowsABrickThatIsOnTheOpenPage() async throws {
        let model = try open()
        model.trayFrames = ["b22": CGRect(x: 820, y: 200, width: 92, height: 92)]
        for _ in 0..<80 where model.hint == nil { try await Task.sleep(nanoseconds: 100_000_000) }
        XCTAssertEqual(model.hint?.item.kind, .b22)
        model.page = 2
        XCTAssertNil(model.hint)
        XCTAssertNil(model.hopping)
    }

    func testAFoldedTrayAsksToBeOpenedWhenNothingHappens() async throws {
        let model = try open()
        model.trayFrames = ["b22": CGRect(x: 820, y: 200, width: 92, height: 92)]
        model.toggle(.bricks)
        for _ in 0..<80 where model.hopping == nil { try await Task.sleep(nanoseconds: 100_000_000) }
        XCTAssertEqual(model.hopping, BuildModel.Panel.bricks.rawValue)
        XCTAssertNil(model.hint, "no hand over a tray that is not there")
    }

    // MARK: Looking around a tall tower

    func testSwipingTheSkyGoesDownToTheMoonAndBackUp() throws {
        let model = try open(with: tower(30))
        let sky = CGPoint(x: 250, y: 380)
        XCTAssertGreaterThan(model.stage.viewpoint.target.y, 10)
        for _ in 0..<6 { swipe(from: sky, to: CGPoint(x: 250, y: 20), model) }
        XCTAssertEqual(model.stage.viewpoint.target.y, 0)
        XCTAssertTrue(area.contains(model.stage.viewpoint.project(.zero)))
        for _ in 0..<6 { swipe(from: sky, to: CGPoint(x: 250, y: 740), model) }
        XCTAssertTrue(area.contains(screen(next(on: model.board), model)))
        XCTAssertEqual(model.board.bricks.count, 30)
    }

    func testPinchingOutShowsAWholeTower() throws {
        for levels in [6, 14, 40, 100] {
            let model = try open(with: tower(levels))
            XCTAssertTrue(model.pinchBegan(at: CGPoint(x: 470, y: 380)))
            for step in 1...20 { model.pinched(by: 1 / CGFloat(step), at: CGPoint(x: 470, y: 380)) }
            model.pinchEnded()
            let shown = model.board.bricks.map { model.stage.viewpoint.project($0.center) }
            XCTAssertTrue(shown.allSatisfy(area.contains), "\(levels) levels")
        }
    }

    func testATallShapeOfYourOwnCanBeBuiltAgainAndIsShownWhole() throws {
        let free = try open(with: tower(25))
        free.keep()
        let model = try open(app.shelf[0])
        var count = 0
        while let slot = model.openSlots.first, count < 99 {
            let place = Aim.center(slot.kind, Spot(x: slot.x, z: slot.z, level: slot.level, turn: slot.turn))
            let point = model.stage.viewpoint.project(place)
            XCTAssertTrue(area.insetBy(dx: 0, dy: 30).contains(point), "level \(slot.level) is off the screen")
            let view = model.stage.viewpoint
            XCTAssertGreaterThan(view.focal / view.depth(place), 34)
            model.fill(slot)
            count += 1
        }
        XCTAssertTrue(model.isFinished)
        let view = model.stage.viewpoint
        XCTAssertTrue((0..<25).allSatisfy { area.contains(view.project(SIMD3(0, Float($0) * Brick.height, 0))) })
    }

    func testTheViewStandsStillWhileABuiltInShapeIsBuilt() throws {
        for figure in app.figures {
            let model = try open(figure)
            let view = model.stage.viewpoint
            while let slot = model.openSlots.first {
                model.fill(slot)
                XCTAssertEqual(model.stage.viewpoint, view, "\(figure.id), level \(slot.level)")
            }
        }
    }

    func testAnEmptyMoonIsShownFromTheGroundAgain() throws {
        let model = try open(with: tower(30))
        let high = model.stage.viewpoint
        model.clear()
        XCTAssertEqual(model.stage.viewpoint.target.y, 0)
        model.undo()
        XCTAssertEqual(model.stage.viewpoint, high)
    }

    func testTheTallestTowerCanBeKept() throws {
        let board = tower(Board.maxLevels)
        XCTAssertNil(Board.landing(.b22, turn: 0, x: -1, z: -1, on: board.topBricks))
        let own = Store.Own(bricks: board.bricks)
        Store(url: url).saveOwn([own])
        XCTAssertEqual(Store(url: url).loadOwn(), [own])
    }

    // MARK: The picture

    func test_regression_fb20261226f_everyBrickStandsInsideTheLight() throws {
        for levels in [4, 14, 40, 120] {
            let model = try open(with: tower(levels, x: 5, z: 3, in: tower(levels, x: -7, z: -3)))
            var light: SCNNode?
            model.stage.scene.rootNode.enumerateHierarchy { node, _ in
                if node.light?.castsShadow == true { light = node }
            }
            let lamp = try XCTUnwrap(light)
            let source = try XCTUnwrap(lamp.light)
            for yaw in [Float(0.5), 2, 4] {
                model.stage.viewpoint.yaw = yaw
                for brick in model.board.bricks {
                    for (x, z) in [(-1, -1), (-1, 1), (1, -1), (1, 1)] as [(Float, Float)] {
                        let corner = brick.center + SIMD3(x, Brick.height, z)
                        let seen = lamp.simdConvertPosition(corner, from: nil)
                        XCTAssertLessThan(max(abs(seen.x), abs(seen.y)), Float(source.orthographicScale))
                        XCTAssertTrue(Float(source.zNear)...Float(source.zFar) ~= -seen.z)
                    }
                }
            }
        }
    }

    func test_regression_fb20261226g_noBrickReachesIntoTheOneAboveOrBesideIt() {
        for kind in BrickKind.allCases {
            let node = BrickNodes.node(kind, .red)
            var low = SIMD3<Float>(repeating: .infinity)
            var high = -low
            node.enumerateHierarchy { child, _ in
                guard let geometry = child.geometry else { return }
                let box = geometry.boundingBox
                for corner in [box.min, box.max] {
                    let point = node.simdConvertPosition(SIMD3(corner), from: child)
                    low = simd_min(low, point)
                    high = simd_max(high, point)
                }
            }
            let half = SIMD3(Float(kind.width) / 2, 0, Float(kind.depth) / 2)
            XCTAssertGreaterThanOrEqual(low.y, -0.001, "\(kind)")
            XCTAssertLessThanOrEqual(high.y, Brick.height + BrickNodes.studHeight + 0.001, "\(kind) is too tall")
            XCTAssertLessThan(max(high.x, -low.x), half.x + 0.2, "\(kind) is too wide")
            XCTAssertLessThan(max(high.z, -low.z), half.z + 0.2, "\(kind) is too deep")
        }
    }

    func testEveryKindIsOnExactlyOnePageOfTheTray() {
        XCTAssertEqual(Set(BrickKind.pages.joined()), Set(BrickKind.allCases))
        XCTAssertEqual(BrickKind.pages.joined().count, BrickKind.allCases.count)
        XCTAssertTrue(BrickKind.pages.allSatisfy { $0.count == BuildModel.trayKinds })
    }

    private func triangles(_ kind: BrickKind) -> [[SIMD3<Float>]] {
        var found: [[SIMD3<Float>]] = []
        let geometry = BrickNodes.geometry(kind, .red)
        let source = geometry.sources(for: .vertex)[0]
        func place(_ index: Int) -> SIMD3<Float> {
            source.data.withUnsafeBytes { bytes in
                let start = source.dataOffset + index * source.dataStride
                let numbers = (0..<3).map { bytes.loadUnaligned(fromByteOffset: start + $0 * 4, as: Float.self) }
                return SIMD3(numbers[0], numbers[1], numbers[2])
            }
        }
        for element in geometry.elements {
            element.data.withUnsafeBytes { bytes in
                let ids = (0..<element.primitiveCount * 3).map {
                    Int(bytes.loadUnaligned(fromByteOffset: $0 * 2, as: UInt16.self))
                }
                for start in stride(from: 0, to: ids.count, by: 3) {
                    found.append((0..<3).map { place(ids[start + $0]) })
                }
            }
        }
        return found
    }

    func testNoToyIsHollowFromBehind() {
        let faces: Set<BrickKind> = [.eye, .snout, .mouth, .beak, .paw]
        for kind in BrickKind.allCases where !faces.contains(kind) {
            let sum = triangles(kind).reduce(SIMD3<Float>()) { $0 + cross($1[1] - $1[0], $1[2] - $1[0]) / 2 }
            XCTAssertLessThan(max(abs(sum.x), abs(sum.z)), 0.02, "\(kind) has an open side: \(sum)")
        }
    }

    func testAStudIsClaimedExactlyWhereOneIsDrawn() {
        for kind in BrickKind.allCases {
            let high = triangles(kind).joined().filter { $0.y > Brick.height + 0.1 }
            for row in 0..<kind.depth {
                for column in 0..<kind.width {
                    let x = Float(column) - Float(kind.width) / 2
                    let z = Float(row) - Float(kind.depth) / 2
                    let isDrawn = high.contains { x...(x + 1) ~= $0.x && z...(z + 1) ~= $0.z }
                    XCTAssertEqual(kind.hasStud(column: column, row: row), isDrawn, "\(kind) \(column), \(row)")
                }
            }
        }
    }

    func testNoPartIsInsideOut() {
        for kind in BrickKind.allCases {
            BrickNodes.node(kind, .red).enumerateHierarchy { child, _ in
                XCTAssertGreaterThan(simd_determinant(child.simdWorldTransform), 0, "\(kind) has a mirrored part")
            }
        }
    }
}
