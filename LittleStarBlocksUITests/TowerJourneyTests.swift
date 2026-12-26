import XCTest

@MainActor
final class TowerJourneyTests: JourneyCase {
    private func count(_ player: Player) -> String? { player.element("clear").value as? String }

    func testAChildTapsAndDragsATowerHigherThanTheScreen() {
        let player = Player("-fresh", "YES")
        player.tap("home-free")
        player.tap("tray-b22")
        XCTAssertTrue(player.element("tray-b22").isSelected)
        let place = player.point(480, 430)
        place.tap()
        XCTAssertEqual(count(player), "1 塊")
        for _ in 0..<5 { place.tap() }
        XCTAssertEqual(count(player), "6 塊")
        snap("tower-1-six", after: 0.8)
        player.tap("color-blue")
        for _ in 0..<9 { place.tap() }
        XCTAssertEqual(count(player), "15 塊")
        snap("tower-2-fifteen", after: 0.8)
        player.tap("page-1")
        for (index, kind) in ["wheels", "round", "cone"].enumerated() {
            player.tap("color-\(["yellow", "pink", "green"][index])")
            player.drag("tray-\(kind)", to: CGPoint(x: 480, y: 170))
            Thread.sleep(forTimeInterval: 0.6)
        }
        XCTAssertEqual(count(player), "18 塊")
        snap("tower-3-dragged-on-top")
        for _ in 0..<3 {
            player.point(250, 520).press(forDuration: 0.05, thenDragTo: player.point(250, 120))
        }
        snap("tower-4-back-at-the-moon")
        for _ in 0..<2 { player.app.pinch(withScale: 0.3, velocity: -0.8) }
        snap("tower-5-all-of-it")
        XCTAssertEqual(count(player), "18 塊")
    }
}
