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

    private var leftWidth: CGFloat { model.figure == nil ? Self.swatch * 2 + 8 : Self.swatch }

    var body: some View {
        GeometryReader { proxy in
            let area = CGRect(
                x: Self.margin + leftWidth + 12, y: 14,
                width: proxy.size.width - Self.margin * 2 - leftWidth - Self.trayWidth - 24,
                height: proxy.size.height - 28)
            ZStack {
                SurfaceView(model: model, area: area)
                HStack(spacing: 0) {
                    left.frame(width: leftWidth)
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
            Spacer()
            if model.figure == nil {
                LazyVGrid(
                    columns: [GridItem(.fixed(Self.swatch), spacing: 8), GridItem(.fixed(Self.swatch))], spacing: 8
                ) {
                    ForEach(BrickColor.allCases, id: \.self) { swatch($0) }
                }
                .background(
                    RoundedRectangle(cornerRadius: 32, style: .continuous).fill(Color.dusk.opacity(0.62)).padding(-8))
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

    private func swatch(_ color: BrickColor) -> some View {
        let isChosen = model.color == color
        return Button {
            model.color = color
        } label: {
            Star().fill(Color(Palette.brick(color)))
                .frame(width: 46, height: 46)
                .frame(width: Self.swatch, height: Self.swatch)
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
        } else {
            let items = model.items
            let isWide = items.count > 4
            let cell = isWide ? CGSize(width: Self.cell, height: Self.cell) : CGSize(width: 128, height: 116)
            VStack(spacing: 8) {
                if model.figure == nil { pages }
                LazyVGrid(
                    columns: Array(repeating: GridItem(.fixed(cell.width), spacing: 8), count: isWide ? 2 : 1),
                    spacing: 8
                ) {
                    ForEach(items) {
                        TrayCell(
                            item: $0, size: cell, isPicked: model.picked == $0.id, isHopping: model.hopping == $0.id,
                            model: model)
                    }
                }
            }
            .padding(8)
            .frame(width: (cell.width + 8) * (isWide ? 2 : 1) + 8)
            .background(RoundedRectangle(cornerRadius: 32, style: .continuous).fill(Color.dusk.opacity(0.62)))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .bottom) { if model.figure == nil { keep } }
        }
    }

    private var pages: some View {
        HStack(spacing: 8) {
            page(0, symbol: "cube.fill", side: 30, name: "積木")
            page(1, symbol: "face.smiling.fill", side: 38, name: "造型")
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
                .frame(width: Self.cell, height: Self.swatch)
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
        }
    }
}
