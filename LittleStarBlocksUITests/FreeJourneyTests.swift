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
        player.tap("page-3")
        player.drag("tray-wheels", to: CGPoint(x: 480, y: 470))
        player.tap("color-blue")
        player.tap("page-0")
        player.drag("tray-b24", to: CGPoint(x: 480, y: 440))
        player.tap("color-yellow")
        player.tap("page-2")
        player.drag("tray-eye", to: CGPoint(x: 480, y: 420))
        snap("free-2-three-bricks")
        XCTAssertEqual(value(player), "3 塊")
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

    func test_regression_fb20261231f_aFullIPadIsNotedForTheGrownUpWhileTheChildPlaysOn() {
        let player = Player("-full", "YES")
        let note = player.element("unsaved")
        player.tap("home-free")
        XCTAssertTrue(player.element("tray-b24").waitForExistence(timeout: 5))
        XCTAssertFalse(note.exists)
        snap("full-1-nothing-wrong")
        player.drag("tray-b24", to: CGPoint(x: 480, y: 440))
        XCTAssertTrue(note.waitForExistence(timeout: 5), "nobody is told that the build is not saved")
        snap("full-2-noted")
        player.drag("tray-b22", to: CGPoint(x: 480, y: 440))
        XCTAssertEqual(value(player), "2 塊", "the child plays on")
        player.tap("keep")
        snap("full-2b-kept", after: 1.2)
        player.tap("back")
        XCTAssertTrue(player.element("home-figures").waitForExistence(timeout: 5))
        snap("full-3-home")
        player.tap("home-figures")
        XCTAssertTrue(player.element("figure-01-puppy").waitForExistence(timeout: 5))
        snap("full-4-shelf")
        note.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8)).tap()
        XCTAssertTrue(
            player.element("figure-01-puppy").waitForNonExistence(timeout: 5), "a touch goes through the note")
        snap("full-5-figure")

        XCUIDevice.shared.press(.home)
        let left = NSPredicate(format: "state != %lu", XCUIApplication.State.runningForeground.rawValue)
        wait(for: [expectation(for: left, evaluatedWith: player.app)], timeout: 10)
        player.app.activate()
        XCTAssertTrue(note.waitForNonExistence(timeout: 5), "there is room again, and everything is saved")
        snap("full-6-saved")
    }
}
