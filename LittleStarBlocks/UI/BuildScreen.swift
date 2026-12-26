import SceneKit
import SwiftUI

struct BuildScreen: View {
    @ObservedObject var app: AppModel
    @ObservedObject var model: BuildModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let margin: CGFloat = 16
    static let swatch: CGFloat = 64
    static let cell: CGFloat = 92
    static let trayWidth: CGFloat = 92 * 2 + 8 * 3
    static let keepSide: CGFloat = 84

    private func area(in size: CGSize) -> CGRect {
        let left = Self.margin + (model.closed.contains(.colors) ? 0 : Self.swatch + 12)
        let right = Self.margin + (model.closed.contains(.bricks) ? 0 : Self.trayWidth + 12)
        return CGRect(x: left, y: 14, width: size.width - left - right, height: size.height - 28)
    }

    var body: some View {
        GeometryReader { proxy in
            let area = area(in: proxy.size)
            ZStack {
                SurfaceView(model: model, area: area)
                HStack(spacing: 0) {
                    left
                    Spacer()
                    right.frame(width: Self.trayWidth)
                }
                .padding(Self.margin)
                if model.isFinished { Celebration(center: CGPoint(x: area.midX, y: area.midY)) }
                if let hint = model.hint { HintView(hint: hint).id(hint.id) }
                if let toy = model.keepsake {
                    KeepsakeView(
                        toy: toy,
                        to: CGPoint(
                            x: proxy.size.width - Self.margin - Self.trayWidth / 2,
                            y: proxy.size.height - Self.margin - Self.keepSide / 2)
                    ).id(toy.id)
                }
                HeldLayer(view: model.heldView).allowsHitTesting(false)
            }
        }
        .ignoresSafeArea()
    }

    private var left: some View {
        VStack(alignment: .leading, spacing: 0) {
            RoundButton(
                symbol: model.figure == nil ? "house.fill" : "chevron.left", label: model.figure == nil ? "回首頁" : "返回",
                nudge: model.figure == nil ? CGSize(width: 0, height: -1) : CGSize(width: -2, height: 0)
            ) { app.back() }
            .accessibilityIdentifier("back")
            if model.figure == nil {
                colors.padding(-8).padding(.top, 20)
                Spacer()
                HStack(spacing: 8) {
                    RoundButton(symbol: "arrow.uturn.backward", label: "復原", isOn: model.canUndo, action: model.undo)
                        .accessibilityIdentifier("undo")
                    RoundButton(
                        symbol: "trash.fill", label: "全部收起來", isOn: !model.board.bricks.isEmpty, action: model.clear
                    )
                    .accessibilityValue(Text("\(model.board.bricks.count) 塊"))
                    .accessibilityIdentifier("clear")
                }
            }
        }
    }

    private var colors: some View {
        Drawer(panel: .colors, name: "顏色", width: Self.swatch, model: model) {
            Star().fill(Color(Palette.brick(model.color))).frame(width: 46, height: 46)
        } content: {
            VStack(spacing: 8) {
                ForEach(BrickColor.allCases, id: \.self) { swatch($0) }
            }
        }
    }

    private func swatch(_ color: BrickColor) -> some View {
        let isChosen = model.color == color
        return Button {
            model.color = color
        } label: {
            Star().fill(Color(Palette.brick(color)))
                .frame(width: 42, height: 42)
                .frame(width: Self.swatch, height: 54)
                .background(Circle().fill(Color.ivory.opacity(isChosen ? (color == .white ? 0.4 : 1) : 0)))
                .scaleEffect(isChosen ? 1 : 0.94)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: isChosen)
        .accessibilityLabel(Text(color.name))
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .accessibilityIdentifier("color-\(color.rawValue)")
    }

    @ViewBuilder private var right: some View {
        if model.isFinished, let figure = model.figure {
            finished(figure).transition(.opacity)
        } else if model.figure == nil {
            bricks
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .overlay(alignment: .bottom) { keep }
        } else {
            let isWide = model.items.count > 4
            tray(isWide ? CGSize(width: Self.cell, height: Self.cell) : CGSize(width: 128, height: 116), isWide)
                .padding(8)
                .background(RoundedRectangle(cornerRadius: 32, style: .continuous).fill(Color.dusk.opacity(0.62)))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func tray(_ cell: CGSize, _ isWide: Bool) -> some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.fixed(cell.width), spacing: 8), count: isWide ? 2 : 1), spacing: 8
        ) {
            ForEach(model.items) {
                TrayCell(
                    item: $0, size: cell, isPicked: model.picked == $0.id, isHopping: model.hopping == $0.id,
                    model: model)
            }
        }
        .frame(width: (cell.width + 8) * (isWide ? 2 : 1) - 8)
    }

    private var bricks: some View {
        let picked = model.items.first { $0.id == model.picked }
        return Drawer(panel: .bricks, name: "積木", width: 84, isPicked: picked != nil, model: model) {
            if let shown = picked ?? model.items.first {
                Image(
                    uiImage: Pictures.brick(
                        shown.kind, shown.color, turn: shown.turn, size: CGSize(width: 84, height: 64)))
            }
        } content: {
            VStack(spacing: 8) {
                pages
                tray(CGSize(width: Self.cell, height: Self.cell), true)
            }
        }
    }

    private var pages: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                page(0, symbol: "cube.fill", side: 28, name: "積木")
                page(1, symbol: "triangle.fill", side: 27, name: "形狀")
            }
            HStack(spacing: 8) {
                page(2, symbol: "face.smiling.fill", side: 34, name: "動物")
                page(3, symbol: "car.fill", side: 28, name: "小東西")
            }
        }
    }

    private func page(_ index: Int, symbol: String, side: CGFloat, name: String) -> some View {
        let isOpen = model.page == index
        return Button {
            model.page = index
        } label: {
            Image(systemName: symbol)
                .font(.system(size: side, weight: .bold))
                .foregroundColor(isOpen ? .ink : .ivory)
                .frame(width: Self.cell, height: 56)
                .background(
                    RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Color.ivory.opacity(isOpen ? 1 : 0.08))
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: isOpen)
        .accessibilityLabel(Text(name))
        .accessibilityAddTraits(isOpen ? .isSelected : [])
        .accessibilityIdentifier("page-\(index)")
    }

    private var keep: some View {
        let isOn = !model.board.bricks.isEmpty
        return Button(action: model.keep) {
            Image(systemName: model.isKept ? "heart.fill" : "heart")
                .font(.system(size: 38, weight: .bold))
                .foregroundColor(model.isKept ? Color(Palette.brick(.red)) : .ink)
                .offset(y: 1)
                .frame(width: Self.keepSide, height: Self.keepSide)
                .background(Circle().fill(Color.star))
                .contentShape(Circle())
        }
        .buttonStyle(PressStyle())
        .opacity(isOn ? 1 : 0.32)
        .animation(.easeOut(duration: 0.15), value: isOn)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2).delay(0.55), value: model.isKept)
        .disabled(!isOn || model.isKept)
        .accessibilityLabel(Text("存成形狀"))
        .accessibilityValue(Text(model.isKept ? "存好了" : ""))
        .accessibilityIdentifier("keep")
    }

    private func finished(_ figure: Figure) -> some View {
        VStack(spacing: 28) {
            Spacer()
            if let next = app.next(after: figure) {
                Button {
                    app.open(next)
                } label: {
                    VStack(spacing: 6) {
                        Image(uiImage: Pictures.figure(next, side: 132))
                            .grayscale(app.saved.finished.contains(next.id) ? 0 : 1)
                        Image(systemName: "arrow.right").font(.system(size: 34, weight: .heavy)).foregroundColor(.ink)
                    }
                    .frame(width: 176, height: 204)
                    .background(RoundedRectangle(cornerRadius: 40, style: .continuous).fill(Color.star))
                }
                .buttonStyle(PressStyle())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("下一個：\(next.name)"))
                .accessibilityAddTraits(.isButton)
                .accessibilityIdentifier("next")
            }
            RoundButton(
                symbol: "arrow.counterclockwise", label: "再拼一次", nudge: CGSize(width: 0, height: -1),
                action: model.startAgain
            )
            .accessibilityIdentifier("again")
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}

private struct Drawer<Thumbnail: View, Content: View>: View {
    let panel: BuildModel.Panel
    let name: String
    let width: CGFloat
    var isPicked = false
    @ObservedObject var model: BuildModel
    @ViewBuilder let thumbnail: Thumbnail
    @ViewBuilder let content: Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let isOpen = !model.closed.contains(panel)
        let isHopping = model.hopping == panel.rawValue
        VStack(spacing: 8) {
            Button {
                model.toggle(panel)
            } label: {
                VStack(spacing: 2) {
                    if !isOpen { thumbnail.frame(height: 64).transition(.opacity) }
                    Image(systemName: "chevron.up")
                        .font(.system(size: 20, weight: .heavy))
                        .rotationEffect(.degrees(isOpen ? 0 : 180))
                        .foregroundColor(.ivory)
                        .frame(height: isOpen ? 44 : 22)
                }
                .padding(.bottom, isOpen ? 0 : 6)
                .frame(minWidth: width, maxWidth: isOpen ? .infinity : width)
                .background(
                    RoundedRectangle(cornerRadius: 24, style: .continuous).fill(
                        Color.ivory.opacity(!isOpen && isPicked || isHopping ? 0.24 : 0.08))
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel(Text(isOpen ? "收起\(name)" : "打開\(name)"))
            .accessibilityIdentifier("fold-\(panel.rawValue)")
            if isOpen { content.transition(.opacity) }
        }
        .fixedSize()
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 32, style: .continuous).fill(Color.dusk.opacity(0.62)))
        .offset(y: isHopping && !reduceMotion ? -7 : 0)
        .animation(
            isHopping ? .easeInOut(duration: 0.24).repeatCount(5, autoreverses: true) : .easeOut(duration: 0.15),
            value: isHopping
        )
        .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: isOpen)
    }
}

private struct TrayCell: View {
    let item: BuildModel.Item
    let size: CGSize
    let isPicked: Bool
    let isHopping: Bool
    let model: BuildModel
    @State private var isPressed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            Image(
                uiImage: Pictures.brick(
                    item.kind, item.color, turn: item.turn,
                    size: CGSize(width: size.width - 8, height: size.height - 28)))
            if item.count > 0 {
                HStack(spacing: 3) {
                    ForEach(0..<(item.count > 5 ? 1 : item.count), id: \.self) { _ in
                        Star().fill(Color.star).frame(width: 15, height: 15)
                    }
                    if item.count > 5 {
                        Text("\(item.count)").font(.round(17).monospacedDigit()).foregroundColor(.star)
                    }
                }
                .frame(height: 16)
            }
        }
        .frame(width: size.width, height: size.height)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous).fill(
                Color.ivory.opacity(isPicked || isHopping ? 0.24 : 0.08))
        )
        .scaleEffect(isPressed && !reduceMotion ? 0.96 : 1)
        .offset(y: isHopping && !reduceMotion ? -7 : 0)
        .animation(.easeOut(duration: 0.12), value: isPressed)
        .animation(
            isHopping ? .easeInOut(duration: 0.24).repeatCount(5, autoreverses: true) : .easeOut(duration: 0.15),
            value: isHopping
        )
        .overlay(TouchPad(isPressed: $isPressed, item: item, model: model))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(item.color.name)\(item.kind.name)"))
        .accessibilityValue(Text(item.count > 0 ? "還要 \(item.count) 個" : ""))
        .accessibilityHint(Text("拖到星球上，或點兩下直接放上去"))
        .accessibilityAddTraits(isPicked ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { model.putAnywhere(item) }
        .accessibilityIdentifier("tray-\(item.id)")
    }
}

private struct HintView: View {
    let hint: BuildModel.Hint
    @State private var step = 0

    var body: some View {
        ZStack(alignment: .topLeading) {
            Image(
                uiImage: Pictures.brick(
                    hint.item.kind, hint.item.color, turn: hint.item.turn, size: CGSize(width: 84, height: 66)))
            Image(systemName: "hand.point.up.left.fill")
                .font(.system(size: 46, weight: .bold))
                .foregroundColor(.ivory)
                .shadow(color: Color.ink.opacity(0.5), radius: 5, y: 2)
                .offset(x: 44, y: 42)
        }
        .scaleEffect(step == 0 ? 1 : 1.12)
        .opacity(step == 2 ? 0 : 1)
        .position(step == 0 ? hint.from : hint.to)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.2).delay(0.35)) { step = 1 }
            withAnimation(.easeOut(duration: 0.3).delay(1.8)) { step = 2 }
        }
    }
}

private struct KeepsakeView: View {
    let toy: BuildModel.Keepsake
    let to: CGPoint
    @State private var step = 0

    var body: some View {
        Image(uiImage: toy.picture)
            .scaleEffect(step == 0 ? 0.9 : step == 1 ? 1.08 : 0.12)
            .opacity(step == 3 ? 0 : 1)
            .position(step < 2 ? toy.from : to)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear {
                withAnimation(.easeOut(duration: 0.16)) { step = 1 }
                withAnimation(.easeIn(duration: 0.4).delay(0.2)) { step = 2 }
                withAnimation(.easeOut(duration: 0.1).delay(0.6)) { step = 3 }
            }
    }
}

private struct Celebration: View {
    let center: CGPoint
    @State private var isOut = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            ForEach(0..<16, id: \.self) { index in
                let angle = Double(index) / 16 * 2 * .pi
                let reach = (index.isMultiple(of: 2) ? 330.0 : 240.0) * (isOut && !reduceMotion ? 1 : 0.25)
                Star().fill(Color(Palette.brick(BrickColor.allCases[index % 7])))
                    .frame(width: index.isMultiple(of: 3) ? 54 : 36, height: index.isMultiple(of: 3) ? 54 : 36)
                    .rotationEffect(.radians(isOut && !reduceMotion ? angle : 0))
                    .position(x: center.x + cos(angle) * reach, y: center.y + sin(angle) * reach)
            }
        }
        .opacity(isOut ? 0 : 1)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { withAnimation(.easeOut(duration: 1.3)) { isOut = true } }
    }
}

extension BrickColor {
    var name: String {
        switch self {
        case .red: return "紅色"
        case .orange: return "橘色"
        case .yellow: return "黃色"
        case .green: return "綠色"
        case .blue: return "藍色"
        case .purple: return "紫色"
        case .pink: return "粉紅色"
        case .white: return "白色"
        }
    }
}

extension BrickKind {
    var name: String {
        switch self {
        case .b12: return "小積木"
        case .b22: return "方積木"
        case .b24: return "長積木"
        case .slope: return "斜積木"
        case .eye: return "眼睛"
        case .snout: return "鼻子"
        case .wheels: return "輪子"
        case .window: return "窗戶"
        case .b11: return "小方塊"
        case .b14: return "長條積木"
        case .b44: return "大積木"
        case .arch: return "拱門"
        case .round: return "圓積木"
        case .cone: return "尖帽子"
        case .flower: return "花"
        case .star: return "星星"
        case .b13: return "短條積木"
        case .b23: return "中積木"
        case .roof: return "屋頂"
        case .dome: return "圓頂"
        case .pillar: return "圓柱"
        case .corner: return "圓角積木"
        case .mouth: return "嘴巴"
        case .beak: return "鳥嘴"
        case .ear: return "耳朵"
        case .horn: return "角"
        case .crown: return "皇冠"
        case .paw: return "腳掌"
        case .door: return "門"
        case .tree: return "樹"
        case .flag: return "旗子"
        case .heart: return "愛心"
        }
    }
}
