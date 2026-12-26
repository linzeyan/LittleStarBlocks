import XCTest

@MainActor
final class OwnJourneyTests: JourneyCase {
    func testAChildKeepsABuildBuildsItAgainAndThrowsItAway() {
        var player = Player("-fresh", "YES")
        player.tap("home-free")
        XCTAssertTrue(player.element("tray-b24").waitForExistence(timeout: 5))
        XCTAssertFalse(player.element("keep").isEnabled, "an empty moon has nothing to keep")
        player.tap("page-1")
        player.drag("tray-wheels", to: CGPoint(x: 480, y: 470))
        player.tap("page-0")
        player.tap("color-blue")
        player.drag("tray-b24", to: CGPoint(x: 480, y: 440))
        snap("own-1-before-keeping")
        player.tap("keep")
        snap("own-2-flying", after: 0)
        XCTAssertEqual(player.element("keep").value as? String, "存好了")
        snap("own-3-kept", after: 1)
        XCTAssertEqual(player.element("clear").value as? String, "2 塊", "the build stays on the moon")
        player.tap("back")
        player.tap("home-figures")
        XCTAssertTrue(player.element("mine-1").waitForExistence(timeout: 5))
        snap("own-4-shelf")

        player.tap("mine-1")
        XCTAssertTrue(player.element("tray-wheels-red").waitForExistence(timeout: 5))
        snap("own-5-rebuild")
        player.dragNextPieceToItsStar()
        player.dragNextPieceToItsStar()
        XCTAssertTrue(player.element("again").waitForExistence(timeout: 3))
        snap("own-6-dance", after: 1.7)
        player.tap("back")

        player.tap("mine-1-trash")
        XCTAssertTrue(player.element("mine-1-stay").waitForExistence(timeout: 3))
        snap("own-7-really")
        player.tap("mine-1-stay")
        XCTAssertTrue(player.element("mine-1-trash").waitForExistence(timeout: 3))
        XCTAssertTrue(player.element("mine-1").exists)
        player.tap("mine-1-trash")
        player.tap("mine-1-delete")
        XCTAssertTrue(player.element("mine-1").waitForNonExistence(timeout: 3))
        snap("own-8-gone")
        Thread.sleep(forTimeInterval: 0.6)
        player.app.terminate()

        player = Player()
        player.tap("home-figures")
        XCTAssertTrue(player.element("figure-01-puppy").waitForExistence(timeout: 5))
        XCTAssertFalse(player.element("mine-1").exists)
    }
}
