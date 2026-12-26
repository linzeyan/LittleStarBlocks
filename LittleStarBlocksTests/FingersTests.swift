import XCTest

@testable import LittleStarBlocks

final class FingersTests: XCTestCase {
    private final class Finger {}
    private let left = Finger()
    private let right = Finger()
    private var fingers = Fingers()

    private func land(_ finger: Finger, _ x: CGFloat, at time: Double) {
        fingers.land(ObjectIdentifier(finger), at: CGPoint(x: x, y: 400), time: time)
    }

    func testTwoFingersLandingTogetherActTogether() {
        land(left, 60, at: 10)
        land(right, 700, at: 10.3)
        XCTAssertEqual(fingers.acting, 2)
        XCTAssertFalse(fingers.hasRestingHand)
    }

    func testAHandHoldingTheTabletIsNotHalfOfAPinch() {
        land(left, 60, at: 10)
        land(right, 500, at: 14)
        XCTAssertEqual(fingers.acting, 1)
        XCTAssertTrue(fingers.hasRestingHand)
        fingers.lift(ObjectIdentifier(right))
        land(right, 520, at: 20)
        XCTAssertEqual(fingers.acting, 1, "it still rests while the other hand puts the next brick")
    }

    func testAFingerThatIsTurningTheMoonIsNotResting() {
        land(left, 300, at: 10)
        fingers.move(ObjectIdentifier(left), to: CGPoint(x: 360, y: 400))
        land(right, 600, at: 12)
        XCTAssertEqual(fingers.acting, 2)
    }
}
