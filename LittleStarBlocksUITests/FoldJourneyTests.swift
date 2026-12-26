import XCTest

@MainActor
final class FoldJourneyTests: JourneyCase {
    private func count(_ player: Player) -> String? { player.element("clear").value as? String }

    func testAChildFoldsThePanelsAwayAndKeepsBuilding() {
        let player = Player("-fresh", "YES")
        player.tap("home-free")
        for page in 1...4 {
            player.tap("page-\(page % 4)")
            snap("fold-\(page)-page")
        }
        player.tap("tray-b24")
        let colors = player.element("fold-colors")
        let bricks = player.element("fold-bricks")
        let corner = bricks.frame
        bricks.tap()
        XCTAssertTrue(player.element("tray-b24").waitForNonExistence(timeout: 3))
        XCTAssertTrue(corner.contains(CGPoint(x: bricks.frame.midX, y: bricks.frame.minY + 10)), "fold it back there")
        colors.tap()
        XCTAssertTrue(player.element("color-blue").waitForNonExistence(timeout: 3))
        snap("fold-5-both-away", after: 0.8)
        let middle = player.point(player.app.frame.midX, player.app.frame.midY + 40)
        for _ in 0..<4 { middle.tap() }
        XCTAssertEqual(count(player), "4 塊")
        snap("fold-6-stacked", after: 0.8)
        colors.tap()
        player.tap("color-blue")
        colors.tap()
        middle.tap()
        XCTAssertEqual(count(player), "5 塊")
        bricks.tap()
        player.tap("page-2")
        player.drag("tray-crown", to: CGPoint(x: player.app.frame.midX - 40, y: 200))
        XCTAssertEqual(count(player), "6 塊")
        snap("fold-7-back-again", after: 0.8)
    }
}
