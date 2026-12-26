import SceneKit
import SwiftUI
import UIKit

struct SurfaceView: UIViewRepresentable {
    let model: BuildModel
    let area: CGRect

    func makeUIView(context: Context) -> Surface { Surface(model: model) }

    func updateUIView(_ view: Surface, context: Context) {
        view.area = area
        view.setNeedsLayout()
    }
}

final class Surface: UIView, UIGestureRecognizerDelegate {
    var area = CGRect.zero
    private let model: BuildModel
    private let scene = SCNView()
    private var fingers = Fingers()
    private var elements: (slots: [Brick], view: Viewpoint, made: [SlotElement])?

    init(model: BuildModel) {
        self.model = model
        super.init(frame: .zero)
        scene.scene = model.stage.scene
        scene.pointOfView = model.stage.camera
        scene.antialiasingMode = .multisampling4X
        scene.isUserInteractionEnabled = false
        scene.backgroundColor = Palette.sky
        addSubview(scene)
        isMultipleTouchEnabled = true
        accessibilityIdentifier = "surface"
        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(pinched))
        pinch.delegate = self
        pinch.delaysTouchesEnded = false
        addGestureRecognizer(pinch)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { nil }

    override func layoutSubviews() {
        super.layoutSubviews()
        scene.frame = bounds
        model.layout(size: bounds.size, area: area)
    }

    override func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
        !fingers.hasRestingHand && model.pinchBegan(at: recognizer.location(in: self))
    }

    @objc private func pinched(_ pinch: UIPinchGestureRecognizer) {
        switch pinch.state {
        case .began, .changed:
            if pinch.numberOfTouches > 1 { model.pinched(by: pinch.scale, at: pinch.location(in: self)) }
        default: model.pinchEnded()
        }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            let point = touch.location(in: self)
            fingers.land(ObjectIdentifier(touch), at: point, time: touch.timestamp)
            if fingers.acting > 1 {
                model.secondFingerBegan()
            } else {
                model.surfaceBegan(id: ObjectIdentifier(touch), at: point)
            }
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            let point = touch.location(in: self)
            fingers.move(ObjectIdentifier(touch), to: point)
            model.moved(id: ObjectIdentifier(touch), to: point)
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            fingers.lift(ObjectIdentifier(touch))
            model.ended(id: ObjectIdentifier(touch), at: touch.location(in: self))
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            fingers.lift(ObjectIdentifier(touch))
            model.cancelled(id: ObjectIdentifier(touch))
        }
    }

    override var accessibilityElements: [Any]? {
        get {
            let slots = model.openSlots
            let view = model.stage.viewpoint
            if let elements, elements.slots == slots, elements.view == view { return elements.made }
            let made = slots.map { slot -> SlotElement in
                let element = SlotElement(accessibilityContainer: self)
                let place = view.project(slot.center + SIMD3(0, Brick.height / 2, 0))
                element.accessibilityLabel = "\(slot.color.name)\(slot.kind.name)的位置"
                element.accessibilityIdentifier = "slot-\(slot.kind.rawValue)-\(slot.color.rawValue)"
                element.accessibilityFrameInContainerSpace = CGRect(
                    x: place.x - 30, y: place.y - 30, width: 60, height: 60)
                element.accessibilityTraits = .button
                element.action = { [weak model] in model?.fill(slot) }
                return element
            }
            elements = (slots, view, made)
            return made
        }
        set {}
    }
}

private final class SlotElement: UIAccessibilityElement {
    var action: (() -> Void)?

    override func accessibilityActivate() -> Bool {
        action?()
        return action != nil
    }
}

struct TouchPad: UIViewRepresentable {
    @Binding var isPressed: Bool
    let item: BuildModel.Item
    let model: BuildModel

    func makeUIView(context: Context) -> Pad { Pad(model: model) }

    func updateUIView(_ pad: Pad, context: Context) {
        pad.item = item
        pad.onPress = { isPressed = $0 }
        pad.setNeedsLayout()
    }

    final class Pad: UIView {
        var item: BuildModel.Item?
        var onPress: (Bool) -> Void = { _ in }
        private let model: BuildModel

        init(model: BuildModel) {
            self.model = model
            super.init(frame: .zero)
            isMultipleTouchEnabled = false
        }

        @available(*, unavailable) required init?(coder: NSCoder) { nil }

        override func layoutSubviews() {
            super.layoutSubviews()
            if let item, window != nil { model.trayFrames[item.id] = convert(bounds, to: nil) }
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard let touch = touches.first, let item else { return }
            onPress(true)
            model.trayBegan(item, id: ObjectIdentifier(touch), at: touch.location(in: nil))
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
            for touch in touches { model.moved(id: ObjectIdentifier(touch), to: touch.location(in: nil)) }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
            onPress(false)
            for touch in touches { model.ended(id: ObjectIdentifier(touch), at: touch.location(in: nil)) }
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
            onPress(false)
            for touch in touches { model.cancelled(id: ObjectIdentifier(touch)) }
        }
    }
}

struct HeldLayer: UIViewRepresentable {
    let view: UIImageView

    func makeUIView(context: Context) -> UIView {
        let layer = UIView()
        layer.isUserInteractionEnabled = false
        layer.isAccessibilityElement = false
        view.isHidden = true
        layer.addSubview(view)
        return layer
    }

    func updateUIView(_ layer: UIView, context: Context) {}
}
