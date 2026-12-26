import SceneKit
import XCTest

@testable import LittleStarBlocks

@MainActor
final class AimTests: XCTestCase {
    private var view: Viewpoint {
        var view = Viewpoint()
        view.size = CGSize(width: 1024, height: 768)
        view.fit(Stage.ring(radius: 8.5, y: 0), in: CGRect(x: 170, y: 20, width: 620, height: 720))
        return view
    }

    func testPointingAtAPlaceChoosesIt() {
        for turn in 0..<4 {
            let spot = Spot(x: -3, z: 2, level: 0, turn: turn)
            let point = view.project(Aim.center(.b24, spot))
            XCTAssertEqual(Aim.best(.b24, turn: turn, at: point, from: view, on: [:]), spot)
        }
    }

    func testPointingAtTheTopOfATowerStacksInsteadOfHidingTheBrickBehindIt() {
        var board = Board()
        for level in 0..<5 { board.add(.b22, .red, x: -1, z: -1, level: level, turn: 0) }
        let top = Spot(x: -1, z: -1, level: 5, turn: 0)
        XCTAssertEqual(
            Aim.best(.b22, turn: 0, at: view.project(Aim.center(.b22, top)), from: view, on: board.topBricks), top)
        for x in stride(from: 200, through: 760, by: 20) {
            for y in stride(from: 100, through: 700, by: 20) {
                let point = CGPoint(x: x, y: y)
                guard let spot = Aim.best(.b22, turn: 0, at: point, from: view, on: board.topBricks) else { continue }
                XCTAssertTrue(
                    Aim.isVisible(
                        Aim.center(.b22, spot), from: view, over: board.topBricks, below: Aim.ceiling(board.topBricks)),
                    "hidden at \(point): \(spot)")
            }
        }
    }

    func testFarFromTheMoonMeansNoPlace() {
        XCTAssertNil(Aim.best(.b22, turn: 0, at: CGPoint(x: 1000, y: 20), from: view, on: [:]))
    }

    func testAShakyFingerDoesNotFlipBetweenTwoPlaces() {
        let left = Spot(x: 0, z: 0, level: 0, turn: 0)
        let right = Spot(x: 1, z: 0, level: 0, turn: 0)
        let a = view.project(Aim.center(.b22, left))
        let b = view.project(Aim.center(.b22, right))
        let middle = CGPoint(x: a.x * 0.48 + b.x * 0.52, y: a.y * 0.48 + b.y * 0.52)
        XCTAssertEqual(Aim.best(.b22, turn: 0, at: middle, from: view, on: [:]), right)
        XCTAssertEqual(Aim.best(.b22, turn: 0, at: middle, from: view, on: [:], keeping: left), left)
    }

    func testAFingerGrabsTheBrickInFront() {
        var board = Board()
        let back = board.add(.b22, .red, x: -1, z: -5, level: 0, turn: 0)
        let front = board.add(.b22, .blue, x: 1, z: 3, level: 0, turn: 0)
        for brick in [back, front] {
            let point = view.project(brick.center + SIMD3(0, 0.6, 0))
            XCTAssertEqual(Aim.brick(under: point, from: view, in: board.bricks), brick)
        }
        XCTAssertNil(Aim.brick(under: CGPoint(x: 180, y: 60), from: view, in: board.bricks))
    }

    func testARayGoesThroughThePointItWasMadeFrom() {
        let point = SIMD3<Float>(2, 3, -4)
        let ray = view.ray(through: view.project(point))
        XCTAssertLessThan(simd_length(simd_cross(ray, simd_normalize(point - view.eye))), 0.001)
    }

    func testSceneKitDrawsWhereWeAim() {
        let stage = Stage(background: UIColor.black)
        stage.viewpoint = view
        let scene = SCNView(frame: CGRect(x: 0, y: 0, width: 1024, height: 768))
        scene.scene = stage.scene
        scene.pointOfView = stage.camera
        for point in [SIMD3<Float>(0, 0, 0), SIMD3(5, 2, -3), SIMD3(-6, 0, 4)] {
            let drawn = scene.projectPoint(SCNVector3(point))
            let aimed = view.project(point)
            XCTAssertEqual(CGFloat(drawn.x), aimed.x, accuracy: 0.5)
            XCTAssertEqual(CGFloat(drawn.y), aimed.y, accuracy: 0.5)
        }
    }
}
