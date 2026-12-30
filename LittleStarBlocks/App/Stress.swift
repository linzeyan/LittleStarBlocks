#if PROBE
    import SceneKit
    import UIKit

    @MainActor
    final class Stress: NSObject, SCNSceneRendererDelegate {
        private let app: AppModel
        private var lines: [String] = []
        private var drawn = 0
        private var worst = 0.0
        private var last = 0.0
        private var late = 0
        private var steps: [Double] = []
        private var step: ((Int) -> Void)?
        private var count = 0
        private var most = 0
        private var kept = 0
        private let finger = NSObject()
        private var id: ObjectIdentifier { ObjectIdentifier(finger) }

        init(_ app: AppModel) { self.app = app }

        func run(_ group: String) {
            UIApplication.shared.isIdleTimerDisabled = true
            Task {
                await pause(3)
                switch group {
                case "idle": await idle()
                case "work": await work()
                case "place": await place()
                case "tower": await tower()
                case "shelf": await shelf()
                case "largest": await largest()
                case "damaged": damaged()
                case "leave": await leave()
                case "long": await long()
                default: await grow()
                }
                Probe.write((lines + ["DONE"]).joined(separator: "\n"), to: "stress.txt")
            }
        }

        // MARK: Groups

        private func idle() async {
            await watch("home, untouched", 5)
            await drive("open the shelf", 1) { [app] step in if step == 1 { app.openShelf() } }
            await watch("shelf, untouched", 5)
            app.openFree()
            await pause(1)
            await watch("free, empty moon, with the hand hint", 9)
            open(bricks: 12)
            await pause(1.5)
            await watch("free, 12 bricks, untouched", 5)
            open(bricks: 300)
            await pause(1.5)
            await watch("free, 300 bricks, untouched", 5)
            app.build?.toggle(.bricks)
            app.build?.toggle(.colors)
            await pause(1)
            await watch("free, 300 bricks, both panels folded, untouched", 5)
            app.open(app.figures[0])
            await pause(1)
            await watch("puppy, nothing placed, untouched", 9)
            await pause(21)
            await watch("puppy, left alone for half a minute", 15)
            app.open(Figure(Store.Own(bricks: Self.pile(300).centered)))
            await pause(1)
            await watch("own shape of 300, nothing placed, untouched", 6)
            app.open(app.figures[0])
            finish()
            await pause(5)
            await watch("puppy, finished, after its show", 5)
        }

        private func work() async {
            open(bricks: 300)
            await pause(1)
            guard let build = app.build else { return }
            build.surfaceBegan(id: id, at: CGPoint(x: 470, y: 30))
            await drive("turn the moon, 300 bricks", 5) { [id] step in
                build.moved(id: id, to: CGPoint(x: 470 + 250 * sin(Double(step) / 30), y: 30))
            }
            build.ended(id: id, at: .zero)
            build.trayBegan(build.item(.b24), id: id, at: CGPoint(x: 900, y: 300))
            await drive("drag a brick over 300 bricks", 5) { [id] step in
                build.moved(
                    id: id, to: CGPoint(x: 470 + 230 * sin(Double(step) / 40), y: 430 + 200 * cos(Double(step) / 23)))
            }
            build.cancelled(id: id)
            _ = build.pinchBegan(at: CGPoint(x: 470, y: 380))
            await drive("pinch, 300 bricks", 5) { step in
                build.pinched(by: 1.5 + 0.9 * sin(Double(step) / 30), at: CGPoint(x: 470, y: 380))
            }
            build.pinchEnded()
            for (name, panel) in [("tray", BuildModel.Panel.bricks), ("colours", .colors)] {
                time("fold the \(name)") {
                    build.toggle(panel)
                    draw(build)
                }
                await pause(0.7)
            }
            build.surfaceBegan(id: id, at: CGPoint(x: 470, y: 30))
            await drive("turn the moon, 300 bricks, both panels folded", 5) { [id] step in
                build.moved(id: id, to: CGPoint(x: 470 + 250 * sin(Double(step) / 30), y: 30))
            }
            build.ended(id: id, at: .zero)
            await drive("fold and unfold, 300 bricks", 5) { step in
                if step % 40 == 0 { build.toggle(step % 80 == 0 ? .bricks : .colors) }
            }
            for figure in app.figures + [Figure(Store.Own(bricks: Self.pile(100).centered))] {
                app.open(figure)
                finish()
                await pause(1)
                await drive("show: \(figure.show.rawValue), \(figure.pieces.count) bricks", 3.2) { _ in }
            }
            app.openFree()
            for page in [1, 2, 3, 0] {
                time("first look at page \(page), 8 new kinds") {
                    build.page = page
                    draw(build)
                }
                await pause(0.3)
            }
            for color in BrickColor.allCases {
                time("another colour, 8 pictures") {
                    build.color = color
                    draw(build)
                }
            }
            app.sound.volume = 0
            await drive("100 notes in 5 s", 5) { [app] step in if step % 3 == 0 { app.sound.playNextNote() } }
        }

        private func place() async {
            app.openFree()
            await pause(0.6)
            guard let build = app.build else { return }
            for goal in [100, 200, 300] {
                var times: [Double] = []
                while build.board.bricks.count < goal {
                    let before = build.board.bricks.count
                    times.append(
                        clock { build.putAnywhere(build.item(BrickKind.allCases[build.board.bricks.count * 5 % 8])) })
                    if build.board.bricks.count == before { break }
                    if times.count % 10 == 0 { await pause(0.02) }
                }
                log("put a brick, up to \(build.board.bricks.count)", times)
            }
            log("save the game", (0..<5).map { _ in clock { app.saveNow() } })
            for size in [30, 100, 300] {
                let bricks = Self.pile(size).centered
                var kept: Figure?
                log("keep \(size) bricks", [clock { kept = app.keep(bricks) }])
                guard let kept else { return }
                let side = ShelfView.side(in: 768)
                log("shelf picture of \(size)", [clock { _ = Pictures.figure(kept, side: side) }])
                log("open the shape of \(size)", [clock { app.open(kept) }])
                await pause(0.7)
                var times: [Double] = []
                while let build = app.build, let slot = build.openSlots.first {
                    times.append(clock { build.fill(slot) })
                    if times.count % 10 == 0 { await pause(0.02) }
                }
                log("fill a place, shape of \(size)", times)
                await pause(1.5)
            }
            app.openFree()
            await pause(0.5)
            guard let build = app.build else { return }
            var times: [Double] = []
            for index in 0..<10 {
                times.append(clock { index % 2 == 0 ? build.clear() : build.undo() })
                await pause(0.3)
            }
            log("clear and undo 300 bricks", times)
        }

        private func turn(_ name: String) async {
            guard let build = app.build else { return }
            let places = [100, 300, 500, 650].flatMap { y in
                stride(from: 200, to: 740, by: 20).map { CGPoint(x: $0, y: y) }
            }
            let start = places.first {
                Aim.brick(under: $0, from: build.stage.viewpoint, in: build.board.bricks).map(build.board.isCovered)
                    ?? true
            }
            guard let start else { return log("nowhere to turn: \(name)", []) }
            let bricks = build.board.bricks.count
            build.surfaceBegan(id: id, at: start)
            await drive(name, 4) { [id] step in
                build.moved(id: id, to: CGPoint(x: start.x + 130 * sin(Double(step) / 30), y: start.y))
            }
            build.ended(id: id, at: .zero)
            if build.board.bricks.count != bricks { log("picked up a brick: \(name)", []) }
        }

        private func tower() async {
            app.openFree()
            await pause(0.6)
            guard let build = app.build else { return }
            for goal in [20, 60, 120] {
                var times: [Double] = []
                while build.board.levels < goal {
                    let level = build.board.levels
                    let spot = Spot(x: -1, z: -1, level: level, turn: 0)
                    let place = build.stage.viewpoint.project(Aim.center(.b22, spot))
                    let point = CGPoint(x: place.x, y: place.y + BuildModel.lift)
                    times.append(
                        clock {
                            build.trayBegan(build.item(.b22), id: id, at: CGPoint(x: 900, y: 300))
                            build.moved(id: id, to: CGPoint(x: 800, y: 300))
                            build.moved(id: id, to: point)
                            build.ended(id: id, at: point)
                        })
                    await pause(0.03)
                    if build.board.levels == level { break }
                }
                log("drag a brick onto the tower, up to \(build.board.levels) levels", times)
            }
            await turn("turn a tower of \(build.board.levels) levels")
            _ = build.pinchBegan(at: CGPoint(x: 470, y: 380))
            await drive("pinch the tower out and in", 4) { step in
                build.pinched(by: 0.55 + 0.45 * cos(Double(step) / 30), at: CGPoint(x: 470, y: 380))
            }
            build.pinchEnded()
            for size in [300, 600, 1000] {
                open(bricks: size)
                await pause(1)
                await turn("turn the moon, \(size) bricks, \(app.build?.board.levels ?? 0) levels")
                await watch("free, \(size) bricks, untouched", 3)
                guard let build = app.build else { return }
                log(
                    "put a brick on \(size)",
                    (0..<12).map { index in clock { build.putAnywhere(build.item(BrickKind.allCases[index])) } })
                log("save \(size) bricks", (0..<3).map { _ in clock { app.saveNow() } })
            }
        }

        private func grow() async {
            for round in 0...3 {
                for _ in 0..<(round == 0 ? 0 : 15) {
                    app.open(app.figures[0])
                    await pause(0.05)
                    finish()
                    await pause(0.05)
                    app.back()
                    await pause(0.02)
                }
                await level("puppy built \(round * 15) times")
            }
            open(bricks: 300)
            for round in 1...3 {
                for _ in 0..<10 {
                    app.back()
                    app.openFree()
                    await pause(0.08)
                }
                await level("300 bricks opened \(round * 10) times")
            }
            for round in 1...2 {
                for _ in 0..<30 { _ = app.keep(Self.pile(100, seed: UInt64(app.own.count + 11)).centered) }
                app.back()
                app.openShelf()
                await level("shelf with \(round * 30) own shapes of 100")
            }
            await scroll()
            await level("after scrolling past all of them")
            log("read 60 own shapes", [clock { _ = AppModel(store: Probe.store, sound: SoundBox(isSilent: true)) }])
            while let own = app.own.last { app.delete(Figure(own)) }
            await level("after deleting them all")
            app.back()
            await level("back home")
        }

        private func shelf() async {
            for goal in [10, 50, 100] {
                var times: [Double] = []
                while app.own.count < goal {
                    let bricks = Self.pile(100, seed: UInt64(app.own.count + 11)).centered
                    times.append(clock { _ = app.keep(bricks) })
                    if times.count % 10 == 0 { await pause(0.02) }
                }
                log("keep a shape of 100, up to \(goal) on the shelf", Array(times.suffix(10)))
            }
            await level("100 own shapes kept")
            await drive("open the shelf with 100 own shapes", 2) { [app] step in if step == 1 { app.openShelf() } }
            await watch("shelf with 100 own shapes, untouched", 5)
            await scroll()
            await scroll()
            await level("after scrolling past 100 own shapes twice")
            open(bricks: 300)
            await pause(1)
            guard let build = app.build else { return }
            log(
                "put a brick on 300, 100 own shapes",
                (0..<12).map { index in clock { build.putAnywhere(build.item(BrickKind.allCases[index])) } })
            log("save the game, 100 own shapes", (0..<5).map { _ in clock { app.saveNow() } })
            log(
                "read 100 own shapes",
                (0..<3).map { _ in clock { _ = AppModel(store: Probe.store, sound: SoundBox(isSilent: true)) } })
            log(
                "read 100 own shapes, files only",
                (0..<5).map { _ in clock { _ = (Probe.store.load(), Probe.store.loadOwn()) } })
            log("load the sounds", (0..<3).map { _ in clock { _ = SoundBox(isSilent: true) } })
            log("delete one of 100 own shapes", (0..<5).map { _ in clock { app.delete(Figure(app.own[0])) } })
        }

        private func largest() async {
            var tall = Board()
            for level in 0..<Board.maxLevels { tall.add(.b22, .red, x: -1, z: -1, level: level, turn: 0) }
            var full = 1000
            while Self.pile(full).levels < Board.maxLevels - 1 { full += 500 }
            for (name, board) in [("tower of 256", tall), ("pile", Self.pile(full))] {
                let title = "\(name), \(board.bricks.count) bricks, \(board.levels) levels"
                var kept: Figure?
                log("keep \(title)", [clock { kept = app.keep(board.centered) }])
                guard let kept else { return }
                log("shelf picture of \(title)", [clock { _ = Pictures.figure(kept, side: ShelfView.side(in: 768)) }])
                app.update { $0.board = board }
                app.openFree()
                await pause(1)
                await turn("turn \(title)")
                keep("{\"name\":\"on the screen, \(name)\",\"nodes\":\(app.build?.stage.nodes.count ?? 0)}")
                app.back()
                for goal in [10, 30, 50] {
                    var saves: [Double] = []
                    var games: [Double] = []
                    var shapes: [Double] = []
                    for _ in 0..<(goal == 10 ? 10 : 20) {
                        saves.append(clock { app.saveNow() })
                        games.append(clock { app.openFree() })
                        await pause(0.15)
                        app.back()
                        shapes.append(clock { app.open(kept) })
                        await pause(0.15)
                        app.back()
                        await pause(0.05)
                    }
                    log("save \(title), up to \(goal) times", saves)
                    log("open it in free mode, up to \(goal) times, \(title)", games)
                    log("open its shape, up to \(goal) times, \(title)", shapes)
                    await level("\(title) opened \(goal) times")
                }
            }
        }

        private func damaged() {
            let manager = FileManager.default
            let folder = manager.temporaryDirectory.appendingPathComponent("damaged")
            let store = Store(url: folder.appendingPathComponent("play.json"))
            let files = ["play.json", "play.mine.json"].map(folder.appendingPathComponent)
            let game = Store.Saved(board: Self.pile(100), placed: ["puppy": [1, 2, 3]], finished: ["puppy"])
            let works = (0..<20).map { Store.Own(bricks: Self.pile(30, seed: UInt64($0 + 1)).centered) }
            func spoil(_ text: String) -> (Data) -> Data {
                { data in
                    guard var all = String(data: data, encoding: .utf8), let place = all.range(of: text) else {
                        return data
                    }
                    all.insert("x", at: place.upperBound)
                    return Data(all.utf8)
                }
            }
            let ways: [(String, (Data) -> Data, (Data) -> Data)] = [
                ("nothing wrong", { $0 }, { $0 }),
                ("cut in half", { $0.prefix($0.count / 2) }, { $0.prefix($0.count / 2) }),
                ("empty", { _ in Data() }, { _ in Data() }),
                ("all zeros", { Data(count: $0.count) }, { Data(count: $0.count) }),
                ("one bad entry", spoil("\"kind\":\""), spoil("\"id\":\"")),
            ]
            for (name, first, second) in ways {
                try? manager.removeItem(at: folder)
                try? manager.createDirectory(at: folder, withIntermediateDirectories: true)
                store.save(game)
                store.saveOwn(works)
                var broken: [Data] = []
                for (file, change) in zip(files, [first, second]) {
                    guard let data = try? Data(contentsOf: file) else { return log("no save file", []) }
                    broken.append(change(data))
                    try? broken.last?.write(to: file)
                }
                let model = AppModel(store: store, sound: SoundBox(isSilent: true))
                let read = (model.saved.board.bricks.count, model.saved.finished.count, model.own.count)
                _ = model.keep(Self.pile(12).centered)
                model.saveNow()
                let after = AppModel(store: store, sound: SoundBox(isSilent: true))
                let left = ((try? manager.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [])
                    .compactMap { try? Data(contentsOf: $0) }
                keep(
                    "{\"name\":\"damaged save: \(name)\",\"bricks_read\":\(read.0),\"finished_read\":\(read.1),"
                        + "\"works_read\":\(read.2),\"works_after_keeping_one\":\(after.own.count),"
                        + "\"originals_still_on_disk\":\(broken.filter(left.contains).count)}")
            }
        }

        private func leave() async {
            let isBusy = UserDefaults.standard.bool(forKey: "busy")
            open(bricks: 600)
            await pause(0.5)
            guard let build = app.build else { return }
            var index = 0
            while UIApplication.shared.applicationState == .active, index < 2000 {
                build.putAnywhere(build.item(BrickKind.allCases[index % 8]))
                Probe.write("\(build.board.bricks.count) \(app.own.count)", to: "leave.txt")
                index += 1
                if isBusy { app.saveNow() }
                if index % 10 == 0 {
                    build.keep()
                    Probe.write("\(build.board.bricks.count) \(app.own.count)", to: "leave.txt")
                }
                await pause(0.02)
            }
            await pause(60)
        }

        private func long() async {
            let minutes = max(1, UserDefaults.standard.integer(forKey: "minutes"))
            var rounds = 0
            for minute in 1...minutes {
                most = 0
                let began = CACurrentMediaTime()
                let cpu = Self.cpu
                var actions = 0
                while CACurrentMediaTime() - began < 60 {
                    rounds += 1
                    actions += await playOnce(rounds)
                }
                let share = ((Self.cpu - cpu) / (CACurrentMediaTime() - began) * 1000).rounded() / 10
                keep(
                    "{\"name\":\"long play, minute \(minute)\",\"mb\":\(Probe.footprint()),\"cpu_percent\":\(share),"
                        + "\"count\":\(actions),\"rounds\":\(rounds),\"works\":\(app.own.count),"
                        + "\"kept\":\(kept),\"most_bricks\":\(most)}")
            }
        }

        private func playOnce(_ round: Int) async -> Int {
            var actions = 0
            app.openFree()
            await pause(0.4)
            guard let build = app.build else { return 0 }
            build.page = round % BrickKind.pages.count
            build.color = BrickColor.allCases[round % BrickColor.allCases.count]
            for index in 0..<20 {
                let item = build.items[(index + round) % build.items.count]
                build.trayBegan(item, id: id, at: CGPoint(x: 900, y: 300))
                for step in 0...6 {
                    let point = CGPoint(
                        x: 900 - step * 60 - (index * 41 + round * 67) % 230,
                        y: 330 + (index * 37 + round * 53 + step * 11) % 190)
                    build.moved(id: id, to: point)
                    let bricks = build.board.bricks.count
                    if step == 6 { build.ended(id: id, at: point) }
                    if build.board.bricks.count > bricks { actions += 1 }
                    await pause(0.016)
                }
            }
            most = max(most, build.board.bricks.count)
            let isFull = actions < 10
            build.surfaceBegan(id: id, at: CGPoint(x: 470, y: 30))
            for step in 0..<40 {
                build.moved(id: id, to: CGPoint(x: 470 + 6 * step, y: 30))
                await pause(0.016)
            }
            build.ended(id: id, at: .zero)
            if build.pinchBegan(at: CGPoint(x: 470, y: 380)) {
                for step in 0..<40 {
                    build.pinched(by: 1 + 0.6 * sin(Double(step) / 8), at: CGPoint(x: 470, y: 380))
                    await pause(0.016)
                }
                build.pinchEnded()
            }
            for _ in 0..<5 {
                build.undo()
                await pause(0.1)
            }
            let works = app.own.count
            build.keep()
            if app.own.count > works { kept += 1 }
            await pause(1.1)
            if app.own.count > 20, let oldest = app.own.first { app.delete(Figure(oldest)) }
            if isFull || build.board.bricks.count > 150 { build.clear() }
            await pause(0.5)
            app.back()
            app.openShelf()
            await pause(0.6)
            let shelf = app.shelf
            app.open(shelf[round % shelf.count])
            await pause(0.3)
            while let slot = app.build?.openSlots.first {
                app.build?.fill(slot)
                actions += 1
                await pause(0.03)
            }
            await pause(3)
            app.build?.startAgain()
            await pause(0.3)
            app.back()
            await pause(0.4)
            app.back()
            return actions
        }

        // MARK: Tools

        private var window: UIWindow? {
            UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.windows.first }.first
        }

        private func find<View: UIView>(_ kind: View.Type, in view: UIView? = nil) -> View? {
            guard let view = view ?? window else { return nil }
            if let found = view as? View { return found }
            for child in view.subviews { if let found = find(kind, in: child) { return found } }
            return nil
        }

        private func scroll() async {
            guard let view = find(UIScrollView.self) else { return log("no scroll view", []) }
            let end = view.contentSize.height - view.bounds.height
            await drive("scroll past \(app.own.count) own shapes", 8) { step in
                view.contentOffset.y = min(end, end * CGFloat(step) / 440)
            }
        }

        private func open(bricks: Int) {
            app.update { $0.board = Self.pile(bricks) }
            app.openFree()
        }

        private func finish() { while let slot = app.build?.openSlots.first { app.build?.fill(slot) } }

        private func draw(_ build: BuildModel) {
            for item in build.items {
                _ = Pictures.brick(item.kind, item.color, turn: 0, size: CGSize(width: 84, height: 64))
            }
        }

        static func pile(_ count: Int, seed: UInt64 = 7) -> Board {
            var board = Board()
            var seed = seed
            func next(_ limit: Int) -> Int {
                seed &+= 0x9E37_79B9_7F4A_7C15
                var mixed = (seed ^ (seed >> 30)) &* 0xBF58_476D_1CE4_E5B9
                mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
                return Int((mixed ^ (mixed >> 31)) >> 33) % limit
            }
            var tops: [Cell: Brick] = [:]
            while board.bricks.count < count {
                let kind = BrickKind.allCases[next(8)]
                let turn = next(4)
                let spots = (0..<12).compactMap { _ -> Spot? in
                    let x = next(16) - 8
                    let z = next(16) - 8
                    return Board.landing(kind, turn: turn, x: x, z: z, on: tops)
                        .map { Spot(x: x, z: z, level: $0, turn: turn) }
                }
                guard let spot = spots.min(by: { $0.level < $1.level }) else { continue }
                let brick = board.add(
                    kind, BrickColor.allCases[next(8)], x: spot.x, z: spot.z, level: spot.level, turn: turn)
                for cell in brick.cells { tops[cell] = brick }
            }
            return board
        }

        private func pause(_ seconds: Double) async { try? await Task.sleep(nanoseconds: UInt64(seconds * 1e9)) }

        private func clock(_ work: () -> Void) -> Double {
            let began = CACurrentMediaTime()
            work()
            return (CACurrentMediaTime() - began) * 1000
        }

        private func time(_ name: String, _ work: () -> Void) { log(name, [clock(work)]) }

        private static var cpu: Double {
            var use = rusage()
            getrusage(RUSAGE_SELF, &use)
            return Double(use.ru_utime.tv_sec + use.ru_stime.tv_sec)
                + Double(use.ru_utime.tv_usec + use.ru_stime.tv_usec) / 1e6
        }

        private func watch(_ name: String, _ seconds: Double) async {
            find(SCNView.self)?.delegate = self
            drawn = 0
            let cpu = Self.cpu
            let began = CACurrentMediaTime()
            await pause(seconds)
            add(name, began, cpu, extra: "")
        }

        private func drive(_ name: String, _ seconds: Double, _ step: @escaping (Int) -> Void) async {
            find(SCNView.self)?.delegate = self
            (drawn, worst, last, count, late, steps) = (0, 0, 0, 0, 0, [])
            self.step = step
            let link = CADisplayLink(target: self, selector: #selector(tick))
            link.add(to: .main, forMode: .common)
            let cpu = Self.cpu
            let began = CACurrentMediaTime()
            await pause(seconds)
            link.invalidate()
            self.step = nil
            let mean = (steps.reduce(0, +) / Double(max(1, steps.count)) * 10).rounded() / 10
            let slowest = ((steps.max() ?? 0) * 10).rounded() / 10
            add(
                name, began, cpu,
                extra:
                    ",\"worst_gap_ms\":\(Int(worst * 1000)),\"late_frames\":\(late),\"step_ms\":\(mean),\"worst_step_ms\":\(slowest)"
            )
        }

        @objc private func tick() {
            let now = CACurrentMediaTime()
            if last > 0 {
                worst = max(worst, now - last)
                if now - last > 0.025 { late += 1 }
            }
            last = now
            count += 1
            steps.append(clock { step?(count) })
        }

        nonisolated func renderer(_ renderer: SCNSceneRenderer, didRenderScene scene: SCNScene, atTime time: Double) {
            DispatchQueue.main.async { MainActor.assumeIsolated { self.drawn += 1 } }
        }

        private func add(_ name: String, _ began: Double, _ cpu: Double, extra: String) {
            let wall = CACurrentMediaTime() - began
            let share = ((Self.cpu - cpu) / wall * 1000).rounded() / 10
            keep(
                "{\"name\":\"\(name)\",\"cpu_percent\":\(share),\"drawn_per_s\":\(Int((Double(drawn) / wall).rounded()))"
                    + extra + ",\"mb\":\(Probe.footprint()),\"heat\":\(ProcessInfo.processInfo.thermalState.rawValue)}")
        }

        private func log(_ name: String, _ times: [Double]) {
            let mean = times.reduce(0, +) / Double(max(1, times.count))
            func short(_ value: Double) -> Double { (value * 10).rounded() / 10 }
            keep(
                "{\"name\":\"\(name)\",\"count\":\(times.count),\"mean_ms\":\(short(mean)),"
                    + "\"max_ms\":\(short(times.max() ?? 0)),\"mb\":\(Probe.footprint())}")
        }

        private func level(_ name: String) async {
            await pause(1.2)
            keep("{\"name\":\"\(name)\",\"mb\":\(Probe.footprint())}")
        }

        private func keep(_ line: String) {
            lines.append("PERF " + line)
            Probe.write(lines.joined(separator: "\n"), to: "stress.txt")
        }
    }
#endif
