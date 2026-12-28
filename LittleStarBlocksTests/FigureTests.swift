import XCTest

@testable import LittleStarBlocks

final class FigureTests: XCTestCase {
    func testEveryFigureCanBeBuiltFromTheGroundUp() {
        XCTAssertEqual(Figure.all.count, 12, "a file with a mistake in it is left out of the shelf")
        for figure in Figure.all {
            var board = Board()
            for brick in figure.pieces.map(\.brick).sorted(by: { $0.level < $1.level }) {
                XCTAssertEqual(
                    Board.landing(brick.kind, turn: brick.turn, x: brick.x, z: brick.z, on: board.topBricks),
                    brick.level,
                    "\(figure.id): \(brick) overlaps, floats or is off the moon")
                board.add(brick.kind, brick.color, x: brick.x, z: brick.z, level: brick.level, turn: brick.turn)
            }
        }
    }

    func testEveryFigureHasANameAndItsMovingPartsHaveAPivot() {
        for figure in Figure.all {
            XCTAssertFalse(figure.name.isEmpty, figure.id)
            for part in Set(figure.pieces.map(\.part)) where part != "body" {
                XCTAssertNotNil(figure.pivots[part], "\(figure.id) \(part)")
            }
        }
    }

    func testEveryShowHasItsOwnSound() {
        for show in Figure.Show.allCases {
            XCTAssertNotNil(SoundBox.Effect(rawValue: show.rawValue), "\(show)")
            XCTAssertNotNil(
                Bundle.main.url(forResource: show.rawValue, withExtension: "m4a", subdirectory: "Sounds"), "\(show)")
        }
    }

    func testNoLayerNeedsMoreKindsOfBrickThanTheTrayHolds() {
        for figure in Figure.all {
            for level in 0..<figure.levels {
                let kinds = Set(
                    figure.pieces.map(\.brick).filter { $0.level == level }.map { "\($0.kind) \($0.color)" })
                XCTAssertTrue((1...8).contains(kinds.count), "\(figure.id) level \(level)")
            }
        }
    }

    func testAMistakeInAFigureNamesItsLine() {
        XCTAssertThrowsError(try Figure(id: "x", text: "name x\nb22 red 0 0 0")) {
            XCTAssertEqual($0 as? Figure.Problem, Figure.Problem(line: 2, text: "b22 red 0 0 0"))
        }
        XCTAssertThrowsError(try Figure(id: "x", text: "b22 grey 0 0 0 0"))
        XCTAssertThrowsError(try Figure(id: "x", text: "b99 red 0 0 0 0"))
    }
}
