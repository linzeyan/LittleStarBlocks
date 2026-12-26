import SceneKit
import UIKit

@MainActor
enum Pictures {
    private static let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.totalCostLimit = 32 << 20
        return cache
    }()
    private static let renderer = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
    private static let brickStage: Stage = {
        let stage = Stage(showsMoon: false, background: UIColor.clear)
        stage.castsShadows = false
        return stage
    }()

    static func snapshot(_ stage: Stage, size: CGSize, scale: CGFloat = 2) -> UIImage {
        renderer.scene = stage.scene
        renderer.pointOfView = stage.camera
        SCNTransaction.flush()
        let pixels = CGSize(width: size.width * scale, height: size.height * scale)
        let image = renderer.snapshot(atTime: CACurrentMediaTime(), with: pixels, antialiasingMode: .multisampling4X)
        guard let bitmap = image.cgImage else { return image }
        return UIImage(cgImage: bitmap, scale: scale, orientation: .up)
    }

    private static func cached(_ key: String, make: () -> UIImage) -> UIImage {
        if let picture = cache.object(forKey: key as NSString) { return picture }
        let picture = make()
        cache.setObject(
            picture, forKey: key as NSString, cost: (picture.cgImage?.bytesPerRow ?? 0) * (picture.cgImage?.height ?? 0)
        )
        return picture
    }

    static func brick(_ kind: BrickKind, _ color: BrickColor, turn: Int, size: CGSize) -> UIImage {
        cached("\(kind.rawValue) \(color.rawValue) \(turn) \(size.width)x\(size.height)") {
            drawn(kind, color, turn: turn, size: size)
        }
    }

    private static func drawn(_ kind: BrickKind, _ color: BrickColor, turn: Int, size: CGSize) -> UIImage {
        let brick = Brick(id: 0, kind: kind, color: color, x: 0, z: 0, level: 0, turn: turn)
        var view = Viewpoint()
        view.yaw = 0.5
        view.pitch = 0.55
        view.size = size
        let isToy = !(0..<kind.width).contains { kind.hasStud(column: $0, row: 0) }
        let least = kind.width == 1 || isToy ? SIMD2<Float>(0.8, 0.6) : SIMD2(1.3, 1.1)
        let far = BrickNodes.geometry(kind, color).boundingBox.max
        let body = isToy ? SIMD2(far.x, far.z) : SIMD2(Float(kind.width), Float(kind.depth)) / 2
        let side = turn.isMultiple(of: 2) ? body : SIMD2(body.y, body.x)
        let half = SIMD3(max(least.x, side.x + 0.05), 0, max(least.y, side.y + 0.05))
        view.fit(corners(half, height: 1.45), in: CGRect(origin: .zero, size: size).insetBy(dx: 3, dy: 3))
        return render(brick, view)
    }

    static func warmUp(_ figures: [Figure], side: CGFloat) async {
        for kind in BrickKind.pages[0] { _ = brick(kind, .red, turn: 0, size: CGSize(width: 84, height: 64)) }
        for toy in figures {
            try? await Task.sleep(nanoseconds: 40_000_000)
            _ = figure(toy, side: side)
        }
    }

    static func held(_ brick: Brick, like view: Viewpoint, at place: SIMD3<Float>) -> UIImage {
        var close = view
        let stud = CGFloat(view.focal / view.depth(place))
        let span = CGFloat(hypotf(Float(brick.width), Float(brick.depth))) + 1.4
        close.size = CGSize(width: (span * stud).rounded(.up), height: ((span * 0.7 + 1.6) * stud).rounded(.up))
        close.center = CGPoint(x: close.size.width / 2, y: close.size.height / 2)
        close.target = SIMD3(0, Brick.height / 2, 0)
        close.distance = view.depth(place) * close.focal / view.focal
        return render(brick, close)
    }

    private static func render(_ brick: Brick, _ view: Viewpoint) -> UIImage {
        let node = BrickNodes.node(brick)
        node.simdPosition = .zero
        brickStage.bricks.addChildNode(node)
        brickStage.viewpoint = view
        defer { node.removeFromParentNode() }
        return snapshot(brickStage, size: view.size)
    }

    static func figure(_ figure: Figure, side: CGFloat) -> UIImage {
        cached(key(figure, side)) {
            defer { lastFigure = CACurrentMediaTime() }
            return drawn(figure, side: side)
        }
    }

    static func ready(_ figure: Figure, side: CGFloat) -> UIImage? {
        cache.object(forKey: key(figure, side) as NSString)
    }

    static func figureInTurn(_ figure: Figure, side: CGFloat) async throws -> UIImage {
        while ready(figure, side: side) == nil, CACurrentMediaTime() - lastFigure < 0.012 {
            try await Task.sleep(nanoseconds: 16_000_000)
        }
        return self.figure(figure, side: side)
    }

    private static var lastFigure: CFTimeInterval = 0

    private static func key(_ figure: Figure, _ side: CGFloat) -> String { "\(figure.id) \(side)" }

    private static func drawn(_ figure: Figure, side: CGFloat) -> UIImage {
        let stage = Stage(showsMoon: false, background: UIColor.clear)
        stage.castsShadows = false
        for piece in figure.pieces { stage.add(piece.brick) }
        var view = Viewpoint()
        view.yaw = 0.62
        view.pitch = 0.3
        view.size = CGSize(width: side, height: side)
        let points = figure.pieces.flatMap { piece -> [SIMD3<Float>] in
            let half = SIMD3(Float(piece.brick.width) / 2, 0, Float(piece.brick.depth) / 2)
            return corners(half, height: 1.4).map { $0 + piece.brick.center }
        }
        view.fit(points, in: CGRect(x: 8, y: 8, width: side - 16, height: side - 16))
        view.center.y += side - 8 - (points.map { view.project($0).y }.max() ?? side - 8)
        stage.viewpoint = view
        return snapshot(stage, size: view.size)
    }

    static func door(_ bricks: [Brick], ghosts: [Brick], on color: UIColor, yaw: Float, size: CGSize) -> UIImage {
        let stage = Stage(background: color)
        for brick in bricks { stage.add(brick) }
        stage.ghosts.show(faint: ghosts, open: [])
        var view = Viewpoint()
        view.yaw = yaw
        view.pitch = 0.4
        view.size = size
        let levels = (bricks + ghosts).map(\.level).max() ?? 0
        view.fit(
            Stage.ring(radius: 6.6, y: 0) + Stage.ring(radius: 2, y: Float(levels + 1) * Brick.height),
            in: CGRect(x: 0, y: 40, width: size.width, height: size.height - 20))
        stage.viewpoint = view
        return snapshot(stage, size: size)
    }

    private static func corners(_ half: SIMD3<Float>, height: Float) -> [SIMD3<Float>] {
        [Float(0), height].flatMap { y in
            [(-1, -1), (-1, 1), (1, -1), (1, 1)].map { (x: Float, z: Float) in SIMD3(x * half.x, y, z * half.z) }
        }
    }
}
