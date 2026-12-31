import SwiftUI

struct RootView: View {
    @ObservedObject var app: AppModel

    var body: some View {
        ZStack {
            Sky()
            switch app.screen {
            case .home: HomeView(app: app).transition(.opacity)
            case .shelf: ShelfView(app: app).transition(.opacity)
            case .build:
                if let build = app.build {
                    BuildScreen(app: app, model: build).id(ObjectIdentifier(build)).transition(.opacity)
                }
            }
        }
        .animation(.easeOut(duration: 0.18), value: app.screen)
        .overlay(alignment: .top) {
            ZStack {
                if app.isUnsaved { UnsavedNote().transition(.opacity) }
            }
            .animation(.easeOut(duration: 0.22), value: app.isUnsaved)
        }
    }
}

private struct UnsavedNote: View {
    private let text = "作品存不起來，請看看 iPad 還有沒有空間"

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(Color(Palette.brick(.orange)))
                .offset(y: -1)
            Text(text).foregroundColor(.ivory)
        }
        .font(.round(20))
        .padding(.leading, 16)
        .padding(.trailing, 20)
        .frame(height: 44)
        .background(Capsule().fill(Color.sky))
        .padding(.top, 16)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(text))
        .accessibilityIdentifier("unsaved")
        .onAppear { UIAccessibility.post(notification: .announcement, argument: text) }
    }
}

struct HomeView: View {
    let app: AppModel

    var body: some View {
        GeometryReader { proxy in
            let size = CGSize(width: (proxy.size.width - 44 * 2 - 28) / 2, height: min(proxy.size.height * 0.68, 620))
            HStack(alignment: .top, spacing: 28) {
                door("自由拼", id: "home-free", fill: Palette.freeDoor, size: size, action: app.openFree) {
                    HomePictures.free(size)
                }
                door("挑形狀", id: "home-figures", fill: Palette.figureDoor, size: size, action: app.openShelf) {
                    HomePictures.figures(size, app.figures)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func door(
        _ title: String, id: String, fill: UIColor, size: CGSize, action: @escaping () -> Void,
        picture: () -> UIImage
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 14) {
                Image(uiImage: picture())
                    .frame(width: size.width, height: size.height)
                    .background(Color(fill))
                    .clipShape(RoundedRectangle(cornerRadius: 48, style: .continuous))
                Text(title).font(.round(26)).foregroundColor(.ivory)
            }
        }
        .buttonStyle(PressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(id)
    }
}

@MainActor
enum HomePictures {
    private static var made: [String: UIImage] = [:]

    private static let house = """
        b24 red -3 -2 0 1
        b24 yellow 1 -2 0 1
        b22 blue -1 -2 0 0
        window white -1 1 0 0
        b24 red -3 -2 1 1
        b24 yellow 1 -2 1 1
        b22 green -1 -2 1 0
        b12 pink -1 1 1 0
        b24 white -3 0 2 0
        b24 white -1 -2 2 0
        b22 white -3 -2 2 0
        b22 white 1 0 2 0
        slope purple -3 0 3 0
        slope purple -1 0 3 0
        slope purple 1 0 3 0
        slope purple -3 -2 3 2
        slope purple -1 -2 3 2
        slope purple 1 -2 3 2
        b12 orange 1 -1 4 0
        eye green 4 2 0 0
        """

    static func free(_ size: CGSize) -> UIImage {
        picture("free", size) {
            let bricks = ((try? Figure(id: "house", text: house))?.pieces ?? []).map(\.brick)
            return Pictures.door(bricks, ghosts: [], on: Palette.freeDoor, yaw: 0.5, size: size)
        }
    }

    static func figures(_ size: CGSize, _ figures: [Figure]) -> UIImage {
        picture("figures", size) {
            let bricks = (figures.first?.pieces ?? []).map(\.brick)
            return Pictures.door(
                bricks.filter { $0.level < 2 }, ghosts: bricks.filter { $0.level >= 2 }, on: Palette.figureDoor,
                yaw: 0.5,
                size: size)
        }
    }

    private static func picture(_ name: String, _ size: CGSize, make: () -> UIImage) -> UIImage {
        let key = "\(name) \(size)"
        if let picture = made[key] { return picture }
        let picture = make()
        made[key] = picture
        return picture
    }
}

struct ShelfView: View {
    @ObservedObject var app: AppModel
    @State private var asked: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let gap: CGFloat = 16
    private static let margin: CGFloat = 24
    private static let nameHeight: CGFloat = 46
    private static let columns = 3

    static func side(in height: CGFloat) -> CGFloat {
        ((height - margin - gap * 2) / 2.5 - nameHeight).rounded(.down)
    }

    var body: some View {
        let shelf = app.shelf
        GeometryReader { proxy in
            let side = Self.side(in: proxy.size.height)
            ScrollViewReader { reader in
                ScrollView(showsIndicators: false) {
                    LazyVGrid(
                        columns: Array(repeating: GridItem(.flexible(), alignment: .top), count: Self.columns),
                        spacing: Self.gap
                    ) {
                        ForEach(shelf) { card($0, side: side) }
                    }
                    .padding(Self.margin)
                }
                .onAppear {
                    guard let index = shelf.firstIndex(where: { $0.id == app.cameFrom }) else { return }
                    let isLastRow = index / Self.columns == (shelf.count - 1) / Self.columns
                    let bottom = 1 - Self.margin / (proxy.size.height - side - Self.nameHeight)
                    reader.scrollTo(shelf[index].id, anchor: UnitPoint(x: 0.5, y: isLastRow ? bottom : 0.5))
                }
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: shelf.map(\.id))
        .animation(.easeOut(duration: 0.15), value: asked)
        .ignoresSafeArea()
        .overlay(alignment: .topLeading) {
            RoundButton(symbol: "house.fill", label: "回首頁", nudge: CGSize(width: 0, height: -1)) { app.back() }
                .padding(16)
                .accessibilityIdentifier("back")
        }
    }

    private func card(_ figure: Figure, side: CGFloat) -> some View {
        let index = app.own.firstIndex { $0.figureID == figure.id }
        let name = index.map { "\(figure.name)\($0 + 1)" } ?? figure.name
        return VStack(spacing: 0) {
            Button {
                app.open(figure)
            } label: {
                toy(figure, side: side).opacity(asked == figure.id ? 0.45 : 1)
            }
            .buttonStyle(PressStyle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(name))
            .accessibilityValue(Text(app.saved.finished.contains(figure.id) ? "拼好了" : "還沒拼好"))
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier(index.map { "mine-\($0 + 1)" } ?? "figure-\(figure.id)")
            Group {
                if let index {
                    trash(figure, name: name, number: index + 1)
                } else {
                    Text(figure.name).font(.round(24)).foregroundColor(.ivory).accessibilityHidden(true)
                        .frame(height: Self.nameHeight, alignment: .bottom)
                }
            }
        }
        .frame(width: side)
        .transition(.scale(scale: 0.6).combined(with: .opacity))
    }

    @ViewBuilder private func trash(_ figure: Figure, name: String, number: Int) -> some View {
        if asked == figure.id {
            HStack(spacing: 44) {
                RoundButton(symbol: "xmark", label: "不要刪") { asked = nil }
                    .accessibilityIdentifier("mine-\(number)-stay")
                RoundButton(symbol: "trash.fill", label: "刪掉\(name)", fill: Palette.brick(.red), ink: .white) {
                    asked = nil
                    app.delete(figure)
                }
                .accessibilityIdentifier("mine-\(number)-delete")
            }
        } else {
            Button {
                asked = figure.id
            } label: {
                Image(systemName: "trash.fill")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(.ivory)
                    .frame(width: 48, height: 48)
                    .background(Circle().fill(Color.ivory.opacity(0.16)))
                    .frame(width: 64, height: 64)
                    .contentShape(Circle())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel(Text("要刪掉\(name)嗎"))
            .accessibilityIdentifier("mine-\(number)-trash")
        }
    }

    private func toy(_ figure: Figure, side: CGFloat) -> some View {
        let isDone = app.saved.finished.contains(figure.id)
        return ZStack(alignment: .bottom) {
            Ellipse().fill(Color(Palette.moon).opacity(isDone ? 1 : 0.45))
                .frame(width: side * 0.94, height: side * 0.3)
                .offset(y: side * 0.06)
            ToyPicture(figure: figure, side: side)
                .grayscale(isDone ? 0 : 1)
                .contrast(isDone ? 1 : 0.62)
                .brightness(isDone ? 0 : 0.2)
                .colorMultiply(isDone ? .white : Color(Palette.moonStar))
        }
        .contentShape(Rectangle())
    }
}

private struct ToyPicture: View {
    let figure: Figure
    let side: CGFloat
    @State private var picture: UIImage?

    var body: some View {
        Image(uiImage: Pictures.ready(figure, side: side) ?? picture ?? UIImage())
            .resizable()
            .frame(width: side, height: side)
            .task(id: side) {
                guard let drawn = try? await Pictures.figureInTurn(figure, side: side) else { return }
                picture = drawn
            }
    }
}
