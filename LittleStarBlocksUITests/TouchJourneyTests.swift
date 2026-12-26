import XCTest

@MainActor
final class TouchJourneyTests: JourneyCase {
    func test_regression_fb20261226a_everythingOnTheBuildScreenAnswersATouch() {
        let player = Player("-fresh", "YES")
        player.tap("home-figures")
        player.tap("figure-01-puppy")
        XCTAssertTrue(player.element("tray-b12-white").waitForExistence(timeout: 5))
        player.dragNextPieceToItsStar()
        XCTAssertEqual(player.element("tray-b12-white").value as? String, "還要 3 個")
        snap("touch-1-figure")
        player.tap("back")
        XCTAssertTrue(player.element("figure-01-puppy").waitForExistence(timeout: 5))
        player.tap("back")
        player.tap("home-free")
        player.tap("color-green")
        XCTAssertTrue(player.element("color-green").isSelected)
        player.drag("tray-b24", to: CGPoint(x: 480, y: 440))
        XCTAssertEqual(player.element("clear").value as? String, "1 塊")
        snap("touch-2-free")
        player.tap("undo")
        XCTAssertEqual(player.element("clear").value as? String, "0 塊")
        player.tap("back")
        XCTAssertTrue(player.element("home-free").waitForExistence(timeout: 5))
    }
}
