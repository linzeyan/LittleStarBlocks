import SwiftUI
import UIKit

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

enum Palette {
    static let sky = UIColor(hex: 0x2E3F86)
    static let dusk = UIColor(hex: 0x1D2A63)
    static let ivory = UIColor(hex: 0xFFF8EA)
    static let ink = UIColor(hex: 0x18214D)
    static let star = UIColor(hex: 0xFFD84A)
    static let moon = UIColor(hex: 0x7F90DC)
    static let moonStar = UIColor(hex: 0xA6B4F2)

    static let freeDoor = UIColor(hex: 0xFFD456)
    static let figureDoor = UIColor(hex: 0x3DB9A4)

    static func ghost(_ color: UIColor) -> UIColor {
        var parts = (CGFloat(0), CGFloat(0), CGFloat(0), CGFloat(0))
        color.getRed(&parts.0, green: &parts.1, blue: &parts.2, alpha: &parts.3)
        func pale(_ part: CGFloat) -> CGFloat { part + (1 - part) * 0.36 }
        return UIColor(red: pale(parts.0), green: pale(parts.1), blue: pale(parts.2), alpha: 1)
    }

    static func brick(_ color: BrickColor) -> UIColor {
        switch color {
        case .red: return UIColor(hex: 0xF4564E)
        case .orange: return UIColor(hex: 0xFF9534)
        case .yellow: return UIColor(hex: 0xFFCF2E)
        case .green: return UIColor(hex: 0x45BF62)
        case .blue: return UIColor(hex: 0x2FA8EC)
        case .purple: return UIColor(hex: 0x9A78F0)
        case .pink: return UIColor(hex: 0xFA82BE)
        case .white: return UIColor(hex: 0xFFF6E6)
        }
    }
}

extension Color {
    static let sky = Color(Palette.sky)
    static let dusk = Color(Palette.dusk)
    static let ivory = Color(Palette.ivory)
    static let ink = Color(Palette.ink)
    static let star = Color(Palette.star)
}

extension Font {
    static func round(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

struct Sky: View {
    var body: some View {
        LinearGradient(colors: [.dusk, .sky], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
    }
}

@MainActor
enum SkyPicture {
    static let image: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 512)).image { context in
        let colors = [Palette.dusk.cgColor, Palette.sky.cgColor] as CFArray
        let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors, locations: nil)
        context.cgContext.drawLinearGradient(gradient!, start: .zero, end: CGPoint(x: 0, y: 512), options: [])
    }
}

struct Star: Shape {
    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY + rect.height * 0.04)
        let outer = min(rect.width, rect.height) / 2
        let points = (0..<10).map { index -> CGPoint in
            let radius = index.isMultiple(of: 2) ? outer : outer * 0.6
            let angle = Double(index) * .pi / 5 - .pi / 2
            return CGPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle))
        }
        let path = CGMutablePath()
        path.move(to: CGPoint(x: (points[9].x + points[0].x) / 2, y: (points[9].y + points[0].y) / 2))
        for index in 0..<10 {
            path.addArc(tangent1End: points[index], tangent2End: points[(index + 1) % 10], radius: outer * 0.17)
        }
        path.closeSubpath()
        return Path(path)
    }
}

struct PressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .brightness(configuration.isPressed ? -0.08 : 0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct RoundButton: View {
    let symbol: String
    let label: String
    var isOn = true
    var nudge = CGSize.zero
    var fill = Palette.ivory
    var ink = Palette.ink
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 26, weight: .bold))
                .foregroundColor(Color(ink))
                .offset(nudge)
                .frame(width: 64, height: 64)
                .background(Circle().fill(Color(fill)))
                .contentShape(Circle())
        }
        .buttonStyle(PressStyle())
        .opacity(isOn ? 1 : 0.32)
        .animation(.easeOut(duration: 0.15), value: isOn)
        .disabled(!isOn)
        .accessibilityLabel(Text(label))
    }
}
