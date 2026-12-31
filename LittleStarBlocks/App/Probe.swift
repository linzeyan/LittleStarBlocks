#if PROBE
    import SceneKit
    import UIKit

    @MainActor
    enum Probe {
        private static let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        private static var meter: FrameMeter?

        static func takesOver(_ window: UIWindow) -> Bool {
            let defaults = UserDefaults.standard
            guard ["sheet", "frames", "layers"].contains(where: defaults.bool(forKey:)) else { return false }
            window.rootViewController = UIViewController()
            window.makeKeyAndVisible()
            if defaults.bool(forKey: "sheet") { sheet() }
            if defaults.bool(forKey: "layers") { layers() }
            if defaults.bool(forKey: "frames") { meter = FrameMeter(window) }
            return true
        }

        static var isSilent: Bool { UserDefaults.standard.bool(forKey: "silent") }

        static var store: Store {
            guard isSilent else { return .standard }
            let folder = Store.standard.url.deletingLastPathComponent()
            if UserDefaults.standard.bool(forKey: "full") {
                return Store(url: folder.appendingPathComponent("full/probe.json"))
            }
            return Store(url: folder.appendingPathComponent("probe.json"))
        }

        private static func fillTheDisk() {
            let folder = store.url.deletingLastPathComponent()
            try? FileManager.default.removeItem(at: folder)
            NotificationCenter.default.addObserver(
                forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: nil
            ) { _ in try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
        }

        private static var stress: Stress?

        static func prepare() {
            if UserDefaults.standard.bool(forKey: "full") { fillTheDisk() }
            if UserDefaults.standard.bool(forKey: "fresh") {
                store.erase()
            }
            if let piles = UserDefaults.standard.string(forKey: "piles") {
                store.save(Store.Saved(board: board(piles)))
            }
        }

        static func board(_ piles: String) -> Board {
            var board = Board()
            for (index, pile) in piles.split(separator: ",").enumerated() {
                let words = pile.split(separator: ":").map(String.init)
                let kinds = words[0].split(separator: "+").compactMap { BrickKind(rawValue: String($0)) }
                let numbers = words.dropFirst().compactMap(Int.init)
                for level in 0..<numbers[2] {
                    let kind = kinds[level % kinds.count]
                    let color = BrickColor.allCases[(index + level) % BrickColor.allCases.count]
                    guard
                        let place = Board.landing(
                            kind, turn: numbers[3], x: numbers[0], z: numbers[1], on: board.topBricks)
                    else { break }
                    board.add(kind, color, x: numbers[0], z: numbers[1], level: place, turn: numbers[3])
                }
            }
            return board
        }

        static func run(_ app: AppModel) {
            let defaults = UserDefaults.standard
            switch defaults.string(forKey: "open") {
            case "shelf": app.openShelf()
            case "free":
                app.openFree()
                if let build = app.build {
                    if defaults.integer(forKey: "page") > 0 { build.page = defaults.integer(forKey: "page") }
                    for name in (defaults.string(forKey: "closed") ?? "").split(separator: ",") {
                        if let panel = BuildModel.Panel(rawValue: String(name)) { build.toggle(panel) }
                    }
                    for index in 0..<defaults.integer(forKey: "steps") {
                        build.putAnywhere(build.item(BrickKind.allCases[index % BrickKind.allCases.count]))
                    }
                }
            case "figure":
                app.open(app.figures.first { $0.id == defaults.string(forKey: "figure") })
                for _ in 0..<defaults.integer(forKey: "steps") {
                    if let slot = app.build?.openSlots.first { app.build?.fill(slot) }
                }
            default: break
            }
            let zoom = defaults.double(forKey: "zoom")
            if zoom > 0 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                    let middle = CGPoint(x: 470, y: 380)
                    guard let build = app.build, build.pinchBegan(at: middle) else { return }
                    build.pinched(by: zoom, at: middle)
                    build.pinchEnded()
                }
            }
            if let group = defaults.string(forKey: "stress") {
                stress = Stress(app)
                stress?.run(group)
            }
            if defaults.bool(forKey: "measure") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { measure(app) }
            }
            if defaults.bool(forKey: "touch") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { touch(app) }
            }
            if defaults.bool(forKey: "hold") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { hold(app) }
            }
        }

        private static func touch(_ app: AppModel) {
            guard let build = app.build,
                let window = UIApplication.shared.connectedScenes
                    .compactMap({ ($0 as? UIWindowScene)?.windows.first }).first
            else { return }
            var points = [
                ("back", CGPoint(x: 48, y: 48)), ("moon", CGPoint(x: window.bounds.midX, y: window.bounds.midY)),
            ]
            points += build.trayFrames.map { ("tray \($0.key)", CGPoint(x: $0.value.midX, y: $0.value.midY)) }
            let lines = points.map { name, point -> String in
                var chain: [String] = []
                var view = window.hitTest(point, with: nil)
                while let shown = view, chain.count < 3 {
                    chain.append(String(describing: type(of: shown)).prefix(60).description)
                    view = shown.superview
                }
                return "\(name): \(chain.joined(separator: " < "))"
            }
            write(lines.sorted().joined(separator: "\n"), to: "probe.txt")
        }

        private static func measure(_ app: AppModel) {
            var lines = ["memory \(footprint()) MB at home"]
            func time(_ name: String, _ work: () -> Void) {
                let began = CACurrentMediaTime()
                work()
                lines.append("\(name): \(((CACurrentMediaTime() - began) * 10000).rounded() / 10) ms")
            }
            let size = CGSize(width: 84, height: 64)
            for color in [BrickColor.red, .blue] {
                time("all tray pictures, \(color)") {
                    for kind in BrickKind.allCases { _ = Pictures.brick(kind, color, turn: 0, size: size) }
                }
            }
            let side = ShelfView.side(in: 768)
            for figure in app.figures { time("shelf picture \(figure.id)") { _ = Pictures.figure(figure, side: side) } }
            time("open free mode") { app.openFree() }
            guard let build = app.build else { return }
            build.layout(size: CGSize(width: 1024, height: 768), area: CGRect(x: 164, y: 14, width: 610, height: 740))
            time("put 40 bricks") {
                for index in 0..<40 { build.putAnywhere(build.item(BrickKind.allCases[index % 8])) }
            }
            let brick = Brick(id: 0, kind: .b24, color: .red, x: 0, z: 0, level: 0, turn: 0)
            for round in 1...3 {
                time("held picture \(round)") {
                    _ = Pictures.held(brick, like: build.stage.viewpoint, at: SIMD3(0, 1, 0))
                }
            }
            let tops = build.board.topBricks
            time("aim 60 times over \(build.board.bricks.count) bricks") {
                for step in 0..<60 {
                    _ = Aim.best(
                        .b24, turn: 0, at: CGPoint(x: 300 + step * 5, y: 300 + step * 3), from: build.stage.viewpoint,
                        on: tops)
                }
            }
            time("find the tops 60 times") { for _ in 0..<60 { _ = build.board.topBricks } }
            lines.append("memory \(footprint()) MB after")
            write(lines.joined(separator: "\n"), to: "probe.txt")
        }

        private static let finger = NSObject()

        private static func hold(_ app: AppModel) {
            guard let build = app.build else { return }
            let item = build.items[min(2, build.items.count - 1)]
            let slot = build.openSlots.last { $0.kind == item.kind && $0.color == item.color }
            let place = build.stage.viewpoint.project(slot.map { $0.center + SIMD3(0, 0.6, 0) } ?? SIMD3(3, 0.6, 2))
            let id = ObjectIdentifier(finger)
            build.trayBegan(item, id: id, at: CGPoint(x: 1000, y: 300))
            build.moved(id: id, to: CGPoint(x: 900, y: 300))
            build.moved(id: id, to: CGPoint(x: place.x + 26, y: place.y + BuildModel.lift - 14))
        }

        static func write(_ text: String, to name: String) {
            NSLog("probe %@", text)
            try? text.write(to: folder.appendingPathComponent(name), atomically: true, encoding: .utf8)
        }

        private static func layers() {
            guard let figure = Figure.all.first else { return }
            let bricks = figure.pieces.map(\.brick)
            let size = CGSize(width: 1200, height: 900)
            for done in 0...figure.levels {
                let stage = Stage(background: UIColor.clear)
                for brick in bricks where brick.level < done { stage.add(brick) }
                let open = bricks.filter { $0.level == done }
                stage.ghosts.show(faint: bricks.filter { $0.level > done }, open: open)
                stage.ghosts.mark(open)
                var view = Viewpoint()
                view.size = size
                view.yaw = 0.5
                view.pitch = 0.45
                view.fit(
                    Stage.ring(radius: 8.5, y: 0) + Stage.ring(radius: 8.5, y: -0.9)
                        + Stage.ring(radius: 2.4, y: Float(figure.levels) * Brick.height + 1.4),
                    in: CGRect(origin: .zero, size: size).insetBy(dx: 10, dy: 10))
                stage.viewpoint = view
                let picture = Pictures.snapshot(stage, size: size, scale: 1)
                try? picture.pngData()?.write(to: folder.appendingPathComponent("layer-\(done).png"))
            }
        }

        private static func sheet() {
            let size = CGSize(width: 760, height: 760)
            var report: [String] = []
            for figure in Figure.all {
                for (index, yaw) in [Float(0.6), -0.7, 1.57, 3.7].enumerated() {
                    let stage = Stage(background: Palette.sky)
                    for piece in figure.pieces { stage.add(piece.brick) }
                    var view = Viewpoint()
                    view.size = size
                    view.yaw = yaw
                    view.pitch = 0.42
                    view.fit(
                        Stage.ring(radius: 8.5, y: 0) + Stage.ring(radius: 3, y: Float(figure.levels) * Brick.height),
                        in: CGRect(x: 20, y: 20, width: 720, height: 720))
                    stage.viewpoint = view
                    let renderer = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
                    renderer.scene = stage.scene
                    renderer.pointOfView = stage.camera
                    let image = renderer.snapshot(atTime: 0, with: size, antialiasingMode: .multisampling4X)
                    try? image.pngData()?.write(to: folder.appendingPathComponent("sheet-\(figure.id)-\(index).png"))
                }
                var half = figure
                half.id += "-half"
                half.pieces = Array(
                    figure.pieces.sorted { $0.brick.level < $1.brick.level }.prefix((figure.pieces.count + 1) / 2))
                for (name, toy) in [("thumb", figure), ("half", half)] {
                    try? Pictures.figure(toy, side: ShelfView.side(in: 768)).pngData()?
                        .write(to: folder.appendingPathComponent("\(name)-\(figure.id).png"))
                }
                report.append("\(figure.id) \(figure.pieces.count) bricks, \(figure.levels) levels")
            }
            for (index, kind) in BrickKind.pages.joined().enumerated() {
                let color = BrickColor.allCases[index % 7]
                for turn in 0..<2 {
                    let picture = Pictures.brick(kind, color, turn: turn * 3, size: CGSize(width: 210, height: 160))
                    try? picture.pngData()?.write(
                        to: folder.appendingPathComponent(String(format: "kind-%d-%02d.png", turn, index)))
                }
            }
            write(report.joined(separator: "\n"), to: "sheet.txt")
        }

        @MainActor
        final class FrameMeter: NSObject, SCNSceneRendererDelegate {
            private let view: SCNView
            private let stage = Stage(background: Palette.sky)
            private var board = Board()
            private var link: CADisplayLink?
            private let rounds = [40, 100, 200, 300]
            private var round = 0
            private var frames = 0
            private var ticks = 0
            private var began = CACurrentMediaTime()
            private var lines: [String] = []

            init(_ window: UIWindow) {
                view = SCNView(frame: window.bounds)
                super.init()
                view.scene = stage.scene
                view.pointOfView = stage.camera
                view.antialiasingMode =
                    UserDefaults.standard.integer(forKey: "aa") == 2 ? .multisampling2X : .multisampling4X
                view.delegate = self
                window.rootViewController?.view.addSubview(view)
                var viewpoint = Viewpoint()
                viewpoint.size = window.bounds.size
                viewpoint.fit(
                    Stage.ring(radius: 8.5, y: 0) + Stage.ring(radius: 5, y: 8),
                    in: window.bounds.insetBy(dx: 60, dy: 30))
                stage.viewpoint = viewpoint
                fill(rounds[0])
                link = CADisplayLink(target: self, selector: #selector(tick))
                link?.add(to: .main, forMode: .common)
            }

            private func fill(_ count: Int) {
                var seed: UInt64 = 7
                func next(_ limit: Int) -> Int {
                    seed = seed &* 6_364_136_223_846_793_005 &+ 1
                    return Int(seed >> 33) % limit
                }
                while board.bricks.count < count {
                    let kind = BrickKind.allCases[next(8)]
                    let turn = next(4)
                    let x = next(16) - 8
                    let z = next(16) - 8
                    guard let level = Board.landing(kind, turn: turn, x: x, z: z, on: board.topBricks) else { continue }
                    stage.add(board.add(kind, BrickColor.allCases[next(8)], x: x, z: z, level: level, turn: turn))
                }
            }

            nonisolated func renderer(
                _ renderer: SCNSceneRenderer, didRenderScene scene: SCNScene, atTime time: TimeInterval
            ) {
                DispatchQueue.main.async { MainActor.assumeIsolated { self.frames += 1 } }
            }

            @objc private func tick() {
                stage.viewpoint.yaw += 0.012
                ticks += 1
                let elapsed = CACurrentMediaTime() - began
                guard elapsed > 5 else { return }
                lines.append(
                    "\(board.bricks.count) bricks: \(Int((Double(frames) / elapsed).rounded())) fps drawn, "
                        + "\(Int((Double(ticks) / elapsed).rounded())) main-thread ticks/s, \(Probe.footprint()) MB")
                Probe.write(lines.joined(separator: "\n"), to: "frames.txt")
                round += 1
                guard round < rounds.count else {
                    link?.invalidate()
                    return
                }
                fill(rounds[round])
                frames = 0
                ticks = 0
                began = CACurrentMediaTime()
            }
        }

        static func footprint() -> Int {
            var info = task_vm_info_data_t()
            var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
            _ = withUnsafeMutablePointer(to: &info) {
                $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                    task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
                }
            }
            return Int(info.phys_footprint / 1_048_576)
        }
    }
#endif
