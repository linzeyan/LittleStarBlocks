import SwiftUI
import UIKit

@MainActor
final class BuildModel: ObservableObject {
    struct Item: Identifiable, Equatable {
        var id: String
        var kind: BrickKind
        var color: BrickColor
        var turn: Int
        var count = 0
    }

    struct Hint: Equatable {
        var id = UUID()
        var item: Item
        var from: CGPoint
        var to: CGPoint
    }

    struct Keepsake: Equatable {
        var id = UUID()
        var picture: UIImage
        var from: CGPoint
    }

    private struct Held {
        var kind: BrickKind
        var color: BrickColor
        var turn: Int
        var trayID: String?
        var spot: Spot?
        var slot: Brick?
    }

    enum Panel: String {
        case colors
        case bricks
    }

    private enum Touch {
        case tray(Item, CGPoint)
        case surface(CGPoint, Brick?)
        case holding
        case turning(CGPoint, Float, Float, [SIMD3<Float>])
    }

    let figure: Figure?
    let stage: Stage
    private unowned let app: AppModel
    @Published private(set) var board = Board()
    @Published private(set) var placed: Set<Int> = []
    @Published private(set) var isFinished = false
    @Published private(set) var canUndo = false
    @Published private(set) var picked: String?
    @Published private(set) var hint: Hint?
    @Published private(set) var hopping: String?
    @Published private(set) var isKept = false
    @Published private(set) var keepsake: Keepsake?
    @Published private(set) var turns: [BrickKind: Int] = [:]
    @Published var color = BrickColor.red {
        didSet {
            noteTouch()
            app.sound.play(.tick)
        }
    }
    @Published var page = 0 {
        didSet {
            noteTouch()
            picked = nil
            app.sound.play(.tick)
        }
    }
    @Published private(set) var closed: Set<Panel> = []
    let heldView = UIImageView()
    var trayFrames: [String: CGRect] = [:]
    private var touch: (id: ObjectIdentifier, state: Touch)?
    private var touchBegan = 0.0
    private var zoom: Float = 1
    private var offset = CGPoint.zero
    private var rise: Float = 0
    private var pinch: (base: Base, tops: [SIMD3<Float>], half: CGSize, zoom: Float, center: CGPoint, middle: CGPoint)?
    private var held: Held?
    private var before: Board?
    private var tops: [Cell: Brick] = [:]
    private var undos: [Board] = [] { didSet { canUndo = !undos.isEmpty } }
    private var alive: Alive?
    private var lastTouch = CACurrentMediaTime()
    private var lastHint = 0.0
    private var lastShow = 0.0
    private var placedHere = 0
    private var clock: Task<Void, Never>?
    private var waking: Task<Void, Never>?
    private var area = CGRect.zero

    static let lift: CGFloat = 58
    static let widestStud: Float = 66
    static let trayKinds = 8
    static let smallest: Float = 0.6
    static let largest: Float = 2.5
    static let nearest: Float = 14
    static let room = 10
    static let usual = 6
    static let headroom = 3

    init(figure: Figure?, app: AppModel) {
        self.figure = figure
        self.app = app
        stage = Stage(background: SkyPicture.image)
        if let figure {
            placed = Set(app.saved.placed[figure.id] ?? []).intersection(figure.pieces.map(\.brick.id))
            for piece in figure.pieces where placed.contains(piece.brick.id) { stage.add(piece.brick) }
            isFinished = placed.count == figure.pieces.count
        } else {
            board = app.saved.board
            stage.show(board)
            isKept = app.hasKept(board.centered)
        }
        refreshGhosts()
        if isFinished { wake(after: 0.5) }
        clock = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 500_000_000)
                self?.tick()
            }
        }
    }

    func stop() {
        clock?.cancel()
        waking?.cancel()
        stage.stopGliding()
        app.sound.stop()
        app.saveNow()
    }

    // MARK: Tray

    var items: [Item] {
        guard figure != nil else {
            return BrickKind.pages[page].map(item)
        }
        var items: [Item] = []
        for brick in openSlots {
            let id = Self.id(brick)
            if let index = items.firstIndex(where: { $0.id == id }) {
                items[index].count += 1
            } else {
                items.append(Item(id: id, kind: brick.kind, color: brick.color, turn: brick.turn, count: 1))
            }
        }
        return items
    }

    func toggle(_ panel: Panel) {
        guard touch == nil, pinch == nil else { return }
        noteTouch()
        if closed.remove(panel) == nil { closed.insert(panel) }
        app.sound.play(.tick)
    }

    func item(_ kind: BrickKind) -> Item {
        Item(id: kind.rawValue, kind: kind, color: color, turn: turns[kind] ?? 0)
    }

    private static func id(_ brick: Brick) -> String { "\(brick.kind.rawValue)-\(brick.color.rawValue)" }

    var openSlots: [Brick] {
        let rest = (figure?.pieces ?? []).map(\.brick).filter { !placed.contains($0.id) }
        guard let level = rest.map(\.level).min() else { return [] }
        var ids: Set<String> = []
        return rest.filter { brick in
            guard brick.level == level else { return false }
            if ids.count < Self.trayKinds { ids.insert(Self.id(brick)) }
            return ids.contains(Self.id(brick))
        }
    }

    private func refreshGhosts() {
        guard let figure else { return }
        let open = openSlots
        let now = Set(open.map(\.id))
        let later = figure.pieces.map(\.brick).filter { !placed.contains($0.id) && !now.contains($0.id) }
        stage.ghosts.show(faint: later, open: open)
        stage.ghosts.mark(open)
        stage.ghosts.wave()
        if let picked, !items.contains(where: { $0.id == picked }) { self.picked = nil }
    }

    // MARK: Camera

    func layout(size: CGSize, area: CGRect) {
        guard size.width > 0, area.width > 0, area != self.area else { return }
        let isFirst = self.area.isEmpty || size != stage.viewpoint.size
        let isAtWork = board.bricks.last.map { self.area.contains(stage.viewpoint.project($0.center)) } ?? true
        self.area = area
        guard isFirst else { return reframe(following: isAtWork) }
        var view = stage.viewpoint
        view.size = size
        stage.stopGliding()
        stage.viewpoint = view
        settle()
        stage.viewpoint = framed()
    }

    private struct Base {
        var near: Viewpoint
        var whole: Viewpoint
        var wholeZoom: Float { min(1, near.distance / whole.distance) }

        func view(zoom: Float, offset: CGPoint, rise: Float) -> Viewpoint {
            var view = near
            let far = wholeZoom < 1 ? CGFloat(min(1, max(0, (1 / zoom - 1) / (1 / wholeZoom - 1)))) : 0
            view.distance = near.distance / zoom
            view.center.x += offset.x + (whole.center.x - near.center.x) * far
            view.center.y += offset.y + (whole.center.y - near.center.y) * far
            view.target.y = rise
            return view
        }
    }

    private func outline(levels: Int) -> [SIMD3<Float>] {
        guard let figure else {
            return Stage.ring(radius: 8.5, y: 0) + Stage.ring(radius: 8.5, y: -0.9)
                + Stage.ring(radius: 3.4, y: Float(max(4, levels)) * Brick.height)
        }
        return Stage.ring(radius: figure.radius + 0.6, y: 0)
            + Stage.ring(radius: 2.4, y: Float(levels) * Brick.height + 0.4)
            + figureRings.prefix(levels).joined()
    }

    private lazy var figureRings: [[SIMD3<Float>]] = (0..<(figure?.levels ?? 0)).map {
        Stage.ring(radius: figure?.radius(at: $0) ?? 0, y: Float($0 + 1) * Brick.height)
    }

    private lazy var figureGoals: [SIMD3<Float>] = (figure?.pieces ?? []).map { goal(above: $0.brick) }

    private func fitted(_ points: [SIMD3<Float>]) -> Viewpoint {
        var view = stage.viewpoint
        view.fit(points, in: area)
        if figure != nil { view.distance = max(view.distance, view.focal / Self.widestStud) }
        return view
    }

    private var base: Base {
        let levels = figure?.levels ?? board.levels + Self.headroom
        let seen = figure == nil ? Self.usual : Self.room
        var near = fitted(outline(levels: figure == nil ? seen : min(seen, levels)))
        if figure == nil { near.settle(outline(levels: min(Self.room, levels)), in: area) }
        guard levels > seen else { return Base(near: near, whole: near) }
        return Base(near: near, whole: fitted(outline(levels: levels) + goals))
    }

    private var goals: [SIMD3<Float>] {
        guard figure == nil else { return figureGoals }
        return Array(Set(board.topBricks.values.map(goal)))
    }

    private func goal(above brick: Brick) -> SIMD3<Float> {
        let level = min(brick.level + Self.headroom, figure?.levels ?? .max)
        return SIMD3(brick.center.x, Float(level) * Brick.height, brick.center.z)
    }

    private func highest(_ goals: [SIMD3<Float>], from view: Viewpoint) -> Float {
        var view = view
        view.target.y = 0
        return max(0, goals.map { view.rise(bringing: $0, to: area.minY) }.max() ?? 0)
    }

    private func framed(following: Bool = false) -> Viewpoint {
        let base = base
        if following { follow(from: base) }
        let view = base.view(zoom: zoom, offset: offset, rise: 0)
        rise = min(rise, highest(goals, from: view))
        return base.view(zoom: zoom, offset: offset, rise: rise)
    }

    private func follow(from base: Base) {
        guard let brick = figure == nil ? board.bricks.last : openSlots.first else { return }
        let view = base.view(zoom: zoom, offset: offset, rise: rise)
        let up = view.rise(bringing: goal(above: brick), to: area.minY)
        let down = view.rise(bringing: brick.center, to: area.maxY - Self.lift * 1.5)
        rise = max(0, up > 0 ? rise + up : min(rise, rise + down))
    }

    private func reframe(following: Bool = false) {
        let view = framed(following: following)
        if view != stage.viewpoint { stage.glide(to: view) }
    }

    func pinchBegan(at middle: CGPoint) -> Bool {
        switch touch?.state {
        case .tray, .holding: return false
        default: break
        }
        noteTouch()
        touch = nil
        stage.stopGliding()
        let base = base
        let levels = min(Self.room, figure?.levels ?? board.levels + Self.headroom)
        let shown = outline(levels: levels).map(base.near.project)
        let half = CGSize(
            width: shown.map { abs($0.x - area.midX) }.max() ?? 0,
            height: shown.map { abs($0.y - area.midY) }.max() ?? 0)
        pinch = (base, goals, half, base.near.distance / stage.viewpoint.distance, stage.viewpoint.center, middle)
        return true
    }

    func pinched(by scale: CGFloat, at middle: CGPoint) {
        guard let pinch else { return }
        lastTouch = CACurrentMediaTime()
        let largest = max(1, min(Self.largest, pinch.base.near.distance / Self.nearest))
        zoom = min(largest, max(min(Self.smallest, pinch.base.wholeZoom), pinch.zoom * Float(scale)))
        let growth = CGFloat(zoom / pinch.zoom)
        let reach = CGFloat(max(0, zoom - 1))
        func held(_ value: CGFloat, _ length: CGFloat) -> CGFloat { min(length * reach, max(-length * reach, value)) }
        let rest = pinch.base.near.center
        offset.x = held(middle.x - (pinch.middle.x - pinch.center.x) * growth - rest.x, pinch.half.width)
        offset.y = held(middle.y - (pinch.middle.y - pinch.center.y) * growth - rest.y, pinch.half.height)
        let view = pinch.base.view(zoom: zoom, offset: offset, rise: 0)
        rise = min(rise, highest(pinch.tops, from: view))
        stage.viewpoint = pinch.base.view(zoom: zoom, offset: offset, rise: rise)
    }

    func pinchEnded() { pinch = nil }

    private func settle() {
        let base = base
        zoom = isFinished ? base.wholeZoom : 1
        offset = .zero
        if isFinished { rise = 0 } else { follow(from: base) }
    }

    private func showEverything() {
        pinch = nil
        settle()
        reframe()
    }

    private func showOpenSlots() {
        guard figure != nil else { return }
        let view = framed(following: true)
        let isLost = openSlots.allSatisfy { !area.contains(view.project($0.center)) }
        if isLost { showEverything() } else if view != stage.viewpoint { stage.glide(to: view) }
    }

    private func reach(_ points: CGFloat) -> CGFloat { points * CGFloat(max(1, zoom)) }

    // MARK: Touches

    func trayBegan(_ item: Item, id: ObjectIdentifier, at point: CGPoint) {
        switch touch?.state {
        case .tray, .holding: return
        default: break
        }
        guard pinch == nil else { return }
        noteTouch()
        touch = (id, .tray(item, point))
        app.sound.play(.lift)
    }

    func surfaceBegan(id: ObjectIdentifier, at point: CGPoint) {
        switch touch?.state {
        case nil, .surface: break
        default: return
        }
        guard pinch == nil else { return }
        noteTouch()
        touchBegan = lastTouch
        let bricks = figure == nil ? board.bricks : []
        touch = (id, .surface(point, Aim.brick(under: point, from: stage.viewpoint, in: bricks)))
    }

    func secondFingerBegan() {
        guard let touch else { return }
        switch touch.state {
        case .surface, .turning: self.touch = nil
        case .holding where before != nil && CACurrentMediaTime() - touchBegan < 0.4: cancelled(id: touch.id)
        default: break
        }
    }

    func moved(id: ObjectIdentifier, to point: CGPoint) {
        guard let touch, touch.id == id else { return }
        lastTouch = CACurrentMediaTime()
        switch touch.state {
        case .tray(let item, let start):
            guard point.distance(to: start) > Fingers.slop else { return }
            picked = figure == nil ? nil : item.id
            pickUp(Held(kind: item.kind, color: item.color, turn: item.turn, trayID: item.id), at: point)
            self.touch?.state = .holding
        case .surface(let start, let brick):
            guard point.distance(to: start) > Fingers.slop else { return }
            if let brick, !board.isCovered(brick) {
                before = board
                picked = nil
                board.remove(id: brick.id)
                stage.remove(id: brick.id)
                app.sound.play(.lift)
                pickUp(Held(kind: brick.kind, color: brick.color, turn: brick.turn), at: point)
                self.touch?.state = .holding
            } else {
                stage.stopGliding()
                self.touch?.state = .turning(point, stage.viewpoint.yaw, rise, goals)
            }
        case .holding:
            carry(to: point)
        case .turning(let start, let yaw, let height, let goals):
            var view = stage.viewpoint
            view.yaw = yaw - Float((point.x - start.x) / 150)
            rise = height + Float(point.y - start.y) * view.distance / view.focal / view.up.y
            rise = min(max(0, rise), highest(goals, from: view))
            view.target.y = rise
            stage.viewpoint = view
        }
    }

    func ended(id: ObjectIdentifier, at point: CGPoint) {
        guard let touch, touch.id == id else { return }
        self.touch = nil
        lastTouch = CACurrentMediaTime()
        switch touch.state {
        case .tray(let item, _): tap(item)
        case .surface(_, let brick): tap(brick, at: point)
        case .holding: letGo()
        case .turning: break
        }
    }

    func cancelled(id: ObjectIdentifier) {
        guard let touch, touch.id == id else { return }
        self.touch = nil
        guard held != nil else { return }
        if let before {
            board = before
            self.before = nil
            stage.show(board)
        }
        stage.ghosts.showLanding(nil)
        stage.ghosts.mark(openSlots)
        stage.ghosts.wave()
        held = nil
        heldView.isHidden = true
    }

    private func noteTouch() {
        lastTouch = CACurrentMediaTime()
        hint = nil
        hopping = nil
    }

    // MARK: Taps

    private func tap(_ item: Item) {
        if figure == nil, picked == item.id { turns[item.kind] = (item.turn + 1) & 3 }
        picked = item.id
    }

    private func tap(_ brick: Brick?, at point: CGPoint) {
        if isFinished { return perform() }
        if figure != nil {
            guard let picked, let item = items.first(where: { $0.id == picked }) else {
                hopping = items.first?.id
                return
            }
            let slots = openSlots.filter { Self.id($0) == item.id }
            let slot =
                Aim.brick(under: point, from: stage.viewpoint, in: slots)
                ?? Aim.nearest(slots, to: point, from: stage.viewpoint, reach: reach(90))
            if let slot { fill(slot) }
            return
        }
        let choice = items.first { $0.id == picked }
        if let choice, let hit = Aim.hit(point, from: stage.viewpoint, in: board.bricks) {
            let spot = Aim.onTop(of: hit.brick, choice.kind, turn: choice.turn, at: hit.place, on: board.topBricks)
            if let spot { return put(choice.kind, choice.color, at: spot, undo: board) }
            return stage.wobble(id: hit.brick.id)
        }
        if let brick {
            guard !board.isCovered(brick), let turned = board.turned(brick) else { return stage.wobble(id: brick.id) }
            remember(board)
            board.replace(turned)
            stage.remove(id: brick.id)
            stage.drop(turned)
            app.sound.play(.tick)
            save()
            return
        }
        guard let choice else { return }
        let spot = Aim.best(
            choice.kind, turn: choice.turn, at: point, from: stage.viewpoint, on: board.topBricks, reach: reach(60))
        if let spot { put(choice.kind, choice.color, at: spot, undo: board) } else { picked = nil }
    }

    // MARK: Holding a brick

    private func pickUp(_ new: Held, at point: CGPoint) {
        held = new
        tops = board.topBricks
        if figure != nil {
            stage.ghosts.mark(openSlots.filter { $0.kind == new.kind && $0.color == new.color })
            stage.ghosts.wave(forever: true)
        }
        drawHeld()
        heldView.isHidden = false
        heldView.alpha = 1
        heldView.transform = CGAffineTransform(scaleX: 0.8, y: 0.8)
        UIView.animate(withDuration: 0.16, delay: 0, options: [.curveEaseOut, .allowUserInteraction]) {
            self.heldView.transform = .identity
        }
        carry(to: point)
    }

    private func drawHeld() {
        guard let held else { return }
        let brick = Brick(id: 0, kind: held.kind, color: held.color, x: 0, z: 0, level: 0, turn: held.turn)
        let place = held.spot.map { Aim.center(held.kind, $0) } ?? SIMD3(0, Brick.height * 2, 0)
        let picture = Pictures.held(brick, like: stage.viewpoint, at: place)
        heldView.image = picture
        heldView.bounds.size = picture.size
    }

    private func carry(to finger: CGPoint) {
        guard var held else { return }
        let point = CGPoint(x: finger.x, y: finger.y - Self.lift)
        heldView.center = point
        let isOverTray = finger.x > area.maxX + 24
        if figure != nil {
            let slots = openSlots.filter { $0.kind == held.kind && $0.color == held.color }
            let slot = isOverTray ? nil : Aim.nearest(slots, to: point, from: stage.viewpoint, reach: reach(120))
            guard slot != held.slot else { return }
            held.slot = slot
            let mustTurn = slot.map { $0.turn != held.turn } ?? false
            if let slot { held.turn = slot.turn }
            self.held = held
            if mustTurn { drawHeld() }
            stage.ghosts.showLanding(slot)
        } else {
            let spot =
                isOverTray
                ? nil
                : Aim.best(
                    held.kind, turn: held.turn, at: point, from: stage.viewpoint, on: tops,
                    keeping: held.spot, reach: reach(Aim.reach))
            guard spot != held.spot else { return }
            held.spot = spot
            self.held = held
            stage.ghosts.showLanding(
                spot.map {
                    Brick(id: 0, kind: held.kind, color: held.color, x: $0.x, z: $0.z, level: $0.level, turn: $0.turn)
                })
        }
    }

    private func letGo() {
        guard let held else { return }
        self.held = nil
        stage.ghosts.showLanding(nil)
        stage.ghosts.mark(openSlots)
        stage.ghosts.wave()
        if let slot = held.slot {
            heldView.isHidden = true
            fill(slot)
        } else if let spot = held.spot {
            heldView.isHidden = true
            put(held.kind, held.color, at: spot, undo: before ?? board)
        } else {
            app.sound.play(.back)
            if let before {
                remember(before)
                save()
                reframe()
            }
            let home = held.trayID.flatMap { trayFrames[$0] }
            UIView.animate(withDuration: 0.2, delay: 0, options: .curveEaseIn) {
                if let home { self.heldView.center = CGPoint(x: home.midX, y: home.midY) }
                self.heldView.transform = CGAffineTransform(scaleX: 0.5, y: 0.5)
                self.heldView.alpha = 0
            } completion: { _ in
                if self.held == nil { self.heldView.isHidden = true }
            }
        }
        before = nil
    }

    private func put(_ kind: BrickKind, _ color: BrickColor, at spot: Spot, undo: Board) {
        remember(undo)
        let brick = board.add(kind, color, x: spot.x, z: spot.z, level: spot.level, turn: spot.turn)
        stage.drop(brick)
        app.sound.playNextNote()
        placedHere += 1
        save()
        reframe(following: true)
    }

    func putAnywhere(_ item: Item) {
        if figure != nil {
            if let slot = openSlots.first(where: { Self.id($0) == item.id }) { fill(slot) }
            return
        }
        let middle = stage.viewpoint.project(SIMD3(0, 0, 0))
        let spot = Aim.best(
            item.kind, turn: item.turn, at: middle, from: stage.viewpoint, on: board.topBricks, reach: .infinity)
        if let spot { put(item.kind, item.color, at: spot, undo: board) }
    }

    func fill(_ slot: Brick) {
        guard let figure, !placed.contains(slot.id) else { return }
        placed.insert(slot.id)
        stage.drop(slot)
        app.sound.playNextNote()
        placedHere += 1
        refreshGhosts()
        if placed.count < figure.pieces.count { showOpenSlots() }
        UIAccessibility.post(notification: .layoutChanged, argument: nil)
        app.update { $0.placed[figure.id] = placed.sorted() }
        if placed.count == figure.pieces.count { finish(figure) }
    }

    // MARK: Undo

    private func remember(_ board: Board) {
        undos.append(board)
        if undos.count > 80 { undos.removeFirst() }
    }

    private func save() {
        isKept = app.hasKept(board.centered)
        app.update { $0.board = board }
    }

    func keep() {
        guard touch == nil, !isKept, !board.bricks.isEmpty else { return }
        noteTouch()
        let kept = app.keep(board.centered)
        isKept = true
        app.sound.play(.cheer)
        UIAccessibility.post(notification: .announcement, argument: "存好了，在挑形狀裡")
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        let side = ShelfView.side(in: stage.viewpoint.size.height, count: app.shelf.count)
        let toy = Keepsake(picture: Pictures.figure(kept, side: side), from: CGPoint(x: area.midX, y: area.midY))
        keepsake = toy
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            if self?.keepsake == toy { self?.keepsake = nil }
        }
    }

    func undo() {
        guard touch == nil, let last = undos.popLast() else { return }
        noteTouch()
        let wasEmpty = board.bricks.isEmpty
        board = last
        stage.show(board)
        app.sound.play(.back)
        save()
        reframe(following: wasEmpty)
    }

    func clear() {
        guard touch == nil, !board.bricks.isEmpty else { return }
        noteTouch()
        remember(board)
        board.removeAll()
        stage.show(board)
        app.sound.play(.back)
        save()
        reframe()
    }

    // MARK: Finished figures

    private func finish(_ figure: Figure) {
        isFinished = true
        showEverything()
        app.update { $0.finished.insert(figure.id) }
        app.sound.play(.cheer)
        UIAccessibility.post(notification: .announcement, argument: "\(figure.name)拼好了")
        wake(after: 1.1)
    }

    private func wake(after delay: Double) {
        lastShow = CACurrentMediaTime() + delay
        waking = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1e9))
            guard !Task.isCancelled, let self, self.isFinished, let figure = self.figure else { return }
            if self.alive == nil {
                self.stage.show(Board())
                self.alive = Alive(figure, on: self.stage)
            }
            self.lastShow = 0
            self.perform()
        }
    }

    private func perform() {
        guard let alive, let figure, CACurrentMediaTime() - lastShow > 3 else { return }
        lastShow = CACurrentMediaTime()
        alive.perform()
        if let effect = SoundBox.Effect(rawValue: figure.show.rawValue) { app.sound.play(effect) }
    }

    func startAgain() {
        guard let figure else { return }
        alive?.remove()
        alive = nil
        stage.show(Board())
        isFinished = false
        placed = []
        app.update { $0.placed[figure.id] = [] }
        app.sound.play(.back)
        refreshGhosts()
        showEverything()
    }

    // MARK: Hints

    private func tick() {
        let now = CACurrentMediaTime()
        let patience = now - lastTouch < 30 ? 4.5 : 15
        guard touch == nil, !isFinished, hint == nil, now - max(lastTouch, lastHint) > patience else { return }
        lastHint = now
        guard let item = items.first(where: { $0.id == picked }) ?? items.first else { return }
        if figure == nil, !board.bricks.isEmpty { return }
        showOpenSlots()
        stage.ghosts.wave()
        let isHidden = closed.contains(.bricks)
        hopping = isHidden ? Panel.bricks.rawValue : item.id
        let slot = openSlots.first { Self.id($0) == item.id }
        let goal = slot.map { $0.center + SIMD3(0, Brick.height / 2, 0) } ?? .zero
        if placedHere == 0, !isHidden, let from = trayFrames[item.id], !UIAccessibility.isReduceMotionEnabled {
            hint = Hint(item: item, from: CGPoint(x: from.midX, y: from.midY), to: stage.viewpoint.project(goal))
        }
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_300_000_000)
            self?.hint = nil
            self?.hopping = nil
        }
    }
}
