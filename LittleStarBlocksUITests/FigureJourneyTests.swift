import XCTest

@MainActor
final class FigureJourneyTests: JourneyCase {
    func testAChildBuildsThePuppyWithoutBeingToldHow() {
        let player = Player("-fresh", "YES")
        XCTAssertTrue(player.element("home-figures").waitForExistence(timeout: 8))
        snap("1-home")
        player.tap("home-figures")
        XCTAssertTrue(player.element("figure-01-puppy").waitForExistence(timeout: 5))
        snap("2-shelf")
        XCTAssertTrue(player.element("figure-07-robot").isHittable, "a third row peeks out: there is more below")
        player.tap("figure-01-puppy")
        XCTAssertTrue(player.element("tray-b12-white").waitForExistence(timeout: 5))
        snap("3-puppy-start")
        player.drag("tray-b12-white", to: CGPoint(x: 200, y: 120))
        XCTAssertEqual(player.element("tray-b12-white").value as? String, "還要 4 個", "let go in the sky, it goes back")
        var drags = 0
        while !player.element("next").exists, drags < 17 {
            player.dragNextPieceToItsStar()
            drags += 1
            if drags == 8 { snap("4-puppy-half") }
        }
        snap("5-puppy-cheer", after: 0.1)
        XCTAssertTrue(player.element("next").waitForExistence(timeout: 3), "17 drags finish 17 bricks")
        XCTAssertEqual(drags, 17)
        snap("6-puppy-alive", after: 1.2)
        player.tap("next")
        XCTAssertTrue(player.element("tray-wheels-red").waitForExistence(timeout: 5))
        snap("7-car-start")
        player.tap("back")
        XCTAssertEqual(player.element("figure-01-puppy").value as? String, "拼好了")
        snap("8-shelf-one-done")
    }

    func testTheShelfComesBackToTheToyAChildJustPlayedWith() {
        let player = Player("-fresh", "YES")
        player.tap("home-figures")
        XCTAssertTrue(player.element("figure-01-puppy").waitForExistence(timeout: 5))
        player.scrollShelf(to: "figure-12-unicorn")
        snap("shelf-1-end")
        player.tap("figure-12-unicorn")
        XCTAssertTrue(player.element("tray-pillar-pink").waitForExistence(timeout: 5))
        player.dragNextPieceToItsStar()
        player.dragNextPieceToItsStar()
        snap("shelf-2-unicorn")
        player.tap("back")
        XCTAssertTrue(player.element("figure-12-unicorn").waitForExistence(timeout: 5))
        snap("shelf-3-back-again")
        XCTAssertTrue(player.element("figure-12-unicorn").isHittable, "not the top of the shelf, a swipe away from it")
        XCTAssertLessThan(
            player.screenHeight - player.element("figure-12-unicorn").frame.maxY, 90,
            "the last row rests at the bottom of the screen, with no empty sky below its names")
        player.tap("back")
        player.tap("home-figures")
        XCTAssertTrue(player.element("figure-01-puppy").waitForExistence(timeout: 5))
        XCTAssertTrue(player.element("figure-01-puppy").isHittable, "from the home screen it starts at the top")
    }
}
