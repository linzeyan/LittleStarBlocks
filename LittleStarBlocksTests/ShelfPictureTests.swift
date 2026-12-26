import XCTest

@testable import LittleStarBlocks

@MainActor
final class ShelfPictureTests: XCTestCase {
    func testScrollingToARowDoesNotDrawAllItsPicturesInOneFrame() async throws {
        let cards = Figure.all.prefix(3).map { toy in
            Task { @MainActor in
                _ = try await Pictures.figureInTurn(toy, side: 61)
                return CACurrentMediaTime()
            }
        }
        var drawn: [CFTimeInterval] = []
        for card in cards { drawn.append(try await card.value) }
        drawn.sort()
        for (earlier, later) in zip(drawn, drawn.dropFirst()) { XCTAssertGreaterThan(later - earlier, 0.012) }
    }

    func testARowThatFlewPastIsNotDrawn() async {
        _ = Pictures.figure(Figure.all[0], side: 62)
        let card = Task { @MainActor in try await Pictures.figureInTurn(Figure.all[1], side: 62) }
        card.cancel()
        _ = await card.result
        XCTAssertNil(Pictures.ready(Figure.all[1], side: 62))
    }
}
