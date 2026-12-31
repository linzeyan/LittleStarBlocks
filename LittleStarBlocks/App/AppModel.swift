import SwiftUI

@MainActor
final class AppModel: ObservableObject {
    enum Screen: Equatable {
        case home
        case shelf
        case build
    }

    @Published var screen = Screen.home
    @Published private(set) var saved: Store.Saved
    @Published private(set) var build: BuildModel?
    @Published private(set) var own: [Store.Own]
    @Published private(set) var isUnsaved = false
    private(set) var cameFrom: Figure.ID?
    let sound: SoundBox
    let figures = Figure.all
    private let store: Store
    private var saving: Task<Void, Never>?
    private var isOwnSaved = true

    init(store: Store = .standard, sound: SoundBox = SoundBox()) {
        self.sound = sound
        self.store = store
        saved = store.load()
        own = store.loadOwn()
    }

    var shelf: [Figure] { own.reversed().map(Figure.init) + figures }

    func hasKept(_ bricks: [Brick]) -> Bool { own.contains { $0.bricks == bricks } }

    func keep(_ bricks: [Brick]) -> Figure {
        let new = Store.Own(bricks: bricks)
        own.append(new)
        isOwnSaved = store.saveOwn(own)
        let figure = Figure(new)
        update { $0.finished.insert(figure.id) }
        return figure
    }

    func delete(_ figure: Figure) {
        own.removeAll { $0.figureID == figure.id }
        isOwnSaved = store.saveOwn(own)
        update {
            $0.finished.remove(figure.id)
            $0.placed[figure.id] = nil
        }
        sound.play(.back)
    }

    func openFree() { open(nil) }

    func open(_ figure: Figure?) {
        build?.stop()
        sound.play(.tick)
        build = BuildModel(figure: figure, app: self)
        screen = .build
    }

    func openShelf() {
        cameFrom = nil
        sound.play(.tick)
        screen = .shelf
    }

    func back() {
        cameFrom = build?.figure?.id
        build?.stop()
        sound.play(.tick)
        build = nil
        screen = screen == .build && cameFrom != nil ? .shelf : .home
    }

    func next(after figure: Figure) -> Figure? {
        let shelf = shelf
        guard let index = shelf.firstIndex(of: figure) else { return nil }
        let later = shelf[(index + 1)...] + shelf[..<index]
        return later.first { !saved.finished.contains($0.id) } ?? later.first
    }

    func update(_ change: (inout Store.Saved) -> Void) {
        change(&saved)
        saving?.cancel()
        saving = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 400_000_000)
            if !Task.isCancelled { self?.saveNow() }
        }
    }

    func saveNow() {
        saving?.cancel()
        if !isOwnSaved { isOwnSaved = store.saveOwn(own) }
        let isSaved = store.save(saved) && isOwnSaved
        if isUnsaved == isSaved { isUnsaved = !isSaved }
    }
}
