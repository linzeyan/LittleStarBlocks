import XCTest

@MainActor
final class FreeJourneyTests: JourneyCase {
    private func value(_ player: Player) -> String? { player.element("clear").value as? String }

    func testAChildBuildsFreelyAndItIsStillThereTomorrow() {
        var player = Player("-fresh", "YES")
        player.tap("home-free")
        XCTAssertTrue(player.element("tray-b24").waitForExistence(timeout: 5))
        XCTAssertFalse(player.element("undo").isEnabled)
        snap("free-1-empty")
        player.drag("tray-wheels", to: CGPoint(x: 480, y: 470))
        player.tap("color-blue")
        player.drag("tray-b24", to: CGPoint(x: 480, y: 440))
        player.tap("color-yellow")
        player.drag("tray-eye", to: CGPoint(x: 480, y: 420))
        snap("free-2-three-bricks")
        XCTAssertEqual(value(player), "3 塊")
        XCTAssertTrue(player.element("tray-eye").isSelected)
        XCTAssertFalse(player.element("tray-b24").isSelected, "only the last piece stays picked")
        player.tap("undo")
        XCTAssertEqual(value(player), "2 塊")
        player.tap("clear")
        XCTAssertEqual(value(player), "0 塊")
        XCTAssertFalse(player.element("clear").isEnabled)
        snap("free-3-cleared")
        player.tap("undo")
        XCTAssertEqual(value(player), "2 塊")
        player.point(480, 60).press(forDuration: 0.05, thenDragTo: player.point(620, 60))
        snap("free-4-turned")
        player.tap("back")
        Thread.sleep(forTimeInterval: 0.6)
        player.app.terminate()

        player = Player()
        player.tap("home-free")
        XCTAssertTrue(player.element("clear").waitForExistence(timeout: 5))
        XCTAssertEqual(value(player), "2 塊")
        snap("free-5-next-day")
    }
}
