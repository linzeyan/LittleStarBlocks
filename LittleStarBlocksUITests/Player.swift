import XCTest

@MainActor
struct Player {
    let app = XCUIApplication(bundleIdentifier: "com.zeyanlin.littlestarblocks")

    init(_ arguments: String...) {
        app.launchArguments = ["-silent", "YES"] + arguments
        XCUIDevice.shared.orientation = .landscapeLeft
        app.launch()
    }

    func element(_ id: String) -> XCUIElement { app.descendants(matching: .any)[id].firstMatch }

    func tap(_ id: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element(id).waitForExistence(timeout: 5), "\(id) is missing", file: file, line: line)
        element(id).tap()
    }

    func point(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate {
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y))
    }

    func drag(_ id: String, to place: CGPoint) {
        element(id).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4))
            .press(forDuration: 0.05, thenDragTo: point(place.x, place.y), withVelocity: 900, thenHoldForDuration: 0.05)
    }

    var screenHeight: CGFloat { min(app.frame.width, app.frame.height) }

    func scrollShelf(to id: String, file: StaticString = #filePath, line: UInt = #line) {
        let toy = element(id)
        func isWhole() -> Bool { toy.exists && toy.frame.minY >= 0 && toy.frame.maxY <= screenHeight }
        for _ in 0..<4 where !isWhole() {
            if toy.exists && toy.frame.minY < 0 { app.swipeDown() } else { app.swipeUp() }
        }
        XCTAssertTrue(isWhole(), "\(id) is at most four swipes away", file: file, line: line)
    }

    var pieces: [XCUIElement] {
        app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'tray-'"))
            .allElementsBoundByIndex
    }

    func slot(for piece: String) -> XCUIElement { element(piece.replacingOccurrences(of: "tray-", with: "slot-")) }

    func dragNextPieceToItsStar() {
        var piece = pieces[0].identifier
        if !slot(for: piece).waitForExistence(timeout: 1) { piece = pieces[0].identifier }
        let star = slot(for: piece).frame
        drag(piece, to: CGPoint(x: star.midX, y: star.midY + 58))
    }
}

@MainActor
class JourneyCase: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
        if let only = ProcessInfo.processInfo.environment["TEST_ONLY"] { try XCTSkipUnless(name.contains(only)) }
    }

    func snap(_ name: String, after delay: TimeInterval = 0.4) {
        Thread.sleep(forTimeInterval: delay)
        let picture = XCUIScreen.main.screenshot()
        let shot = XCTAttachment(screenshot: picture)
        shot.name = "landscape-" + name
        shot.lifetime = .keepAlways
        add(shot)
        #if !targetEnvironment(simulator)
            let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try? picture.pngRepresentation.write(to: folder.appendingPathComponent(name + ".png"))
        #endif
    }
}
