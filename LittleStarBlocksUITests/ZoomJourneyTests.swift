import XCTest

@MainActor
final class ZoomJourneyTests: JourneyCase {
    private func spread(_ player: Player) -> CGFloat {
        let slots = player.app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier == 'slot-b12-white'"))
        let xs = slots.allElementsBoundByIndex.map(\.frame.midX)
        return (xs.max() ?? 0) - (xs.min() ?? 0)
    }

    func test_regression_fb20261226b_twoFingersMakeTheMoonBiggerAndSmallerAndBricksStillLand() {
        let player = Player("-fresh", "YES", "-open", "figure", "-figure", "01-puppy")
        XCTAssertTrue(player.element("tray-b12-white").waitForExistence(timeout: 8))
        let normal = spread(player)
        XCTAssertGreaterThan(normal, 0)
        player.app.pinch(withScale: 1.7, velocity: 1.5)
        snap("zoom-1-bigger")
        XCTAssertGreaterThan(spread(player), normal * 1.2)
        player.dragNextPieceToItsStar()
        XCTAssertEqual(player.element("tray-b12-white").value as? String, "還要 3 個")
        player.app.pinch(withScale: 0.3, velocity: -1.5)
        snap("zoom-2-smaller")
        XCTAssertLessThan(spread(player), normal)
        player.dragNextPieceToItsStar()
        XCTAssertEqual(player.element("tray-b12-white").value as? String, "還要 2 個")
    }

    func testPinchingOverAFreeBuildLeavesItAlone() {
        let player = Player("-fresh", "YES", "-open", "free", "-steps", "12")
        XCTAssertTrue(player.element("clear").waitForExistence(timeout: 8))
        XCTAssertEqual(player.element("clear").value as? String, "12 塊")
        player.app.pinch(withScale: 2, velocity: 2)
        snap("zoom-3-free-bigger")
        XCTAssertEqual(player.element("clear").value as? String, "12 塊")
    }
}
