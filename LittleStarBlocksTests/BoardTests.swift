import XCTest

@testable import LittleStarBlocks

final class BoardTests: XCTestCase {
    private func board(_ bricks: [(BrickKind, Int, Int, Int, Int)]) -> Board {
        var board = Board()
        for (kind, x, z, level, turn) in bricks { board.add(kind, .red, x: x, z: z, level: level, turn: turn) }
        return board
    }

    func testABrickLandsOnTheTallestThingUnderIt() {
        let board = board([(.b22, 0, 0, 0, 0), (.b22, 0, 0, 1, 0)])
        XCTAssertEqual(Board.landing(.b24, turn: 0, x: -2, z: 0, on: board.topBricks), 2)
        XCTAssertEqual(Board.landing(.b22, turn: 0, x: 2, z: 0, on: board.topBricks), 0)
    }

    func testNothingRestsOnlyOnTheSlantOfASlope() {
        let board = board([(.slope, 0, 0, 0, 0)])
        XCTAssertNil(Board.landing(.b12, turn: 0, x: 0, z: 1, on: board.topBricks))
        XCTAssertEqual(Board.landing(.b12, turn: 0, x: 0, z: 0, on: board.topBricks), 1)
    }

    func testNothingRestsOnlyOnAWheel() {
        for turn in 0..<4 {
            let board = board([(.wheels, 0, 0, 0, turn)])
            let wheels = board.bricks[0]
            let long = wheels.width > wheels.depth
            func landing(_ along: Int) -> Int? {
                Board.landing(
                    .b12, turn: long ? 1 : 0, x: long ? along : 0, z: long ? 0 : along, on: board.topBricks)
            }
            XCTAssertEqual((0..<4).map(landing), [nil, 1, 1, nil], "turn \(turn)")
        }
    }

    func testTheStudsOfASlopeTurnWithIt() {
        let studs = (0..<4).map { turn -> Set<Cell> in
            let slope = Brick(id: 1, kind: .slope, color: .red, x: 0, z: 0, level: 0, turn: turn)
            return Set(slope.cells.filter(slope.hasStud))
        }
        XCTAssertEqual(studs[0], [Cell(x: 0, z: 0), Cell(x: 1, z: 0)], "slants towards +z")
        XCTAssertEqual(studs[1], [Cell(x: 0, z: 0), Cell(x: 0, z: 1)], "slants towards +x")
        XCTAssertEqual(studs[2], [Cell(x: 0, z: 1), Cell(x: 1, z: 1)], "slants towards -z")
        XCTAssertEqual(studs[3], [Cell(x: 1, z: 0), Cell(x: 1, z: 1)], "slants towards -x")
    }

    func testBricksStayOnTheRoundMoon() {
        XCTAssertNil(Board.landing(.b22, turn: 0, x: 6, z: 6, on: [:]))
        XCTAssertNil(Board.landing(.b22, turn: 0, x: 7, z: 0, on: [:]))
        XCTAssertEqual(Board.landing(.b22, turn: 0, x: 6, z: -1, on: [:]), 0)
    }

    func testOnlyABrickWithNothingOnItCanBeLifted() {
        let board = board([(.b24, 0, 0, 0, 0), (.b12, 3, 1, 1, 0)])
        XCTAssertTrue(board.isCovered(board.bricks[0]))
        XCTAssertFalse(board.isCovered(board.bricks[1]))
    }

    func testTurningABrickKeepsItOnItsLevelOrRefuses() throws {
        let free = board([(.b24, 0, 0, 0, 0)])
        let turned = try XCTUnwrap(free.turned(free.bricks[0]))
        XCTAssertEqual([turned.x, turned.z, turned.level, turned.turn], [1, -1, 0, 1])
        let blocked = board([(.b24, 0, 0, 0, 0), (.b24, 0, 2, 0, 0), (.b24, 0, -2, 0, 0)])
        XCTAssertNil(blocked.turned(blocked.bricks[0]))
    }

    func testFourTurnsOfASmallBrickComeBackToTheSamePlace() {
        var board = board([(.b12, 0, 0, 0, 0)])
        for _ in 0..<4 { board.replace(board.turned(board.bricks[0])!) }
        XCTAssertLessThanOrEqual(abs(board.bricks[0].x), 1)
        XCTAssertLessThanOrEqual(abs(board.bricks[0].z), 1)
        XCTAssertEqual(board.bricks[0].turn, 0)
    }
}
