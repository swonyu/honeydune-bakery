import SwiftUI
import UIKit

/// Keep gesture coordinates tied to the printed chart, even in a right-to-left
/// layout. Each square remains a real button for accessibility activation.
struct ChartControls: UIViewRepresentable {
    let trace: ChartTrace
    let language: Language
    let enter: (Int, Bool) -> Void
    let release: () -> Void

    func makeUIView(context: Context) -> ChartTouchView {
        ChartTouchView(frame: .zero)
    }

    func updateUIView(_ view: ChartTouchView, context: Context) {
        view.enter = enter
        view.release = release
        view.refresh(trace, language)
    }
}

final class ChartTouchView: UIView {
    private var cells = [SeaSquare]()
    private var side = 0
    private var current: Int?
    private let stroke = SeaStroke()
    var enter: (Int, Bool) -> Void = { _, _ in }
    var release: () -> Void = {}

    override init(frame: CGRect) {
        super.init(frame: frame)
        isAccessibilityElement = false
        isExclusiveTouch = true
        semanticContentAttribute = .forceLeftToRight
        stroke.cross = { [weak self] index, began in self?.enter(index, began) }
        stroke.end = { [weak self] in self?.release() }
        addGestureRecognizer(stroke)
        let tap = UITapGestureRecognizer(target: self, action: #selector(tapped))
        tap.require(toFail: stroke)
        addGestureRecognizer(tap)
    }

    required init?(coder: NSCoder) { nil }

    func refresh(_ trace: ChartTrace, _ l: Language) {
        let puzzle = trace.puzzle
        if side != puzzle.n {
            cells.forEach { $0.removeFromSuperview() }
            current = nil
            side = puzzle.n
            stroke.side = side
            cells = (0..<(side * side)).map { i in
                let button = SeaSquare(frame: .zero)
                button.isAccessibilityElement = true
                button.choose = { [weak self] in self?.activate(i) }
                button.accessibilityIdentifier = "sea.\(i)"
                addSubview(button)
                return button
            }
            setNeedsLayout()
        }
        let destinations = trace.options
        stroke.origins = Set(destinations + [trace.current])
        for (index, cell) in cells.enumerated() {
            let row = l.number(index / side + 1)
            let column = l.number(index % side + 1)
            let label = description(of: index, trace, l)
            var value = ""
            if index == trace.current {
                value = l("Nunu is here", "نونو هنا")
            } else if trace.path.contains(index) {
                value = l("Return to this spot", "ارجع لهذا المكان")
            } else if destinations.contains(index) {
                value = l("Can sail here", "تقدر تبحر هنا")
            }
            cell.accessibilityLanguage = l == .en ? "en-US" : "ar-SA"
            cell.accessibilityLabel = l("\(label), row \(row), column \(column)", "\(label)، الصف \(row)، العمود \(column)")
            cell.accessibilityValue = value.isEmpty ? nil : value
            cell.accessibilityTraits = index == trace.current ? [.button, .selected] : [.button]
        }
        if let old = current, old != trace.current, UIAccessibility.isVoiceOverRunning,
           cells[old].accessibilityElementIsFocused() {
            UIAccessibility.post(notification: .layoutChanged, argument: cells[trace.current])
        }
        current = trace.current
    }

    private func description(of i: Int, _ trace: ChartTrace, _ l: Language) -> String {
        let p = trace.puzzle
        if let stop = trace.trip.deliveries.first(where: { $0.guest == i || $0.pickup == i }) {
            let food = l(stop.food.name)
            let name = l(stop.customer.name)
            if stop.guest == i {
                if trace.path.contains(i) { return l("\(name), delivered", "وصل الطلب إلى \(name)") }
                return l("\(name) needs \(food)", "\(name) ينتظر \(food)")
            }
            return trace.path.contains(i) ? l("\(food) collected", "استلمت \(food)") :
                l("Pick up \(food) for \(name)", "خذ \(food) إلى \(name)")
        }
        if i == p.start { return l("Starting point", "بداية الرحلة") }
        if i == p.finish { return l("Flag, finish here after all deliveries", "العلم، اختم هنا بعد توصيل كل الطلبات") }
        if i == p.pearl { return l("Pearl", "لؤلؤة") }
        if p.reefs.contains(i) { return l("Reef, blocked", "شعاب، الطريق مسدود") }
        return l("Water", "ماء")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard side > 0 else { return }
        let w = bounds.width / CGFloat(side), h = bounds.height / CGFloat(side)
        for (i, button) in cells.enumerated() {
            button.frame = CGRect(x: CGFloat(i % side) * w, y: CGFloat(i / side) * h, width: w, height: h)
        }
    }

    @objc private func tapped(_ gesture: UITapGestureRecognizer) {
        let p = gesture.location(in: self)
        guard let index = cells.firstIndex(where: { $0.frame.contains(p) }) else { return }
        activate(index)
    }

    private func activate(_ index: Int) {
        enter(index, true)
        release()
    }
}

// A UIControl holds the touch after a long press, preventing a vertical scroll
// at large text sizes. A plain view retains button semantics and lets iOS cancel
// a tap when a drag has become a page scroll.
private final class SeaSquare: UIView {
    var choose: () -> Void = {}
    override func accessibilityActivate() -> Bool {
        choose()
        return true
    }
}

private final class SeaStroke: UIGestureRecognizer {
    var side = 0
    var origins = Set<Int>()
    var cross: (Int, Bool) -> Void = { _, _ in }
    var end: () -> Void = {}
    private weak var finger: UITouch?
    private var previous: Int?

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        guard finger == nil else {
            for touch in touches { ignore(touch, for: event) }
            return
        }
        // Let the scroll view own swipes that start away from the boat.
        // A normal tap on those cells still reaches its underlying button.
        guard let touch = touches.first, let view, side > 0, view.bounds.width > 0,
              view.bounds.height > 0 else { state = .failed; return }
        let p = touch.location(in: view)
        let x = Int(p.x * CGFloat(side) / view.bounds.width)
        let y = Int(p.y * CGFloat(side) / view.bounds.height)
        guard origins.contains(y * side + x) else { state = .failed; return }
        finger = touch
        state = .began
        sample(touch, began: true)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let finger, touches.contains(finger) else { return }
        for touch in event.coalescedTouches(for: finger) ?? [finger] { sample(touch) }
        state = .changed
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let finger, touches.contains(finger) else { return }
        sample(finger)
        end()
        state = .ended
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        if finger != nil { end() }
        state = .cancelled
    }

    override func reset() {
        finger = nil
        previous = nil
        super.reset()
    }

    private func sample(_ touch: UITouch, began: Bool = false) {
        guard let view, side > 0, view.bounds.width > 0, view.bounds.height > 0 else { return }
        let p = touch.location(in: view)
        guard view.bounds.contains(p) else { return }
        let x = p.x * CGFloat(side) / view.bounds.width
        let y = p.y * CGFloat(side) / view.bounds.height
        let next = Int(y) * side + Int(x)
        guard previous != next else { return }
        if let from = previous {
            // Dead band around each border prevents a shaky hand adding and
            // immediately undoing the same square. Taps use the full target.
            let fx = abs(x - CGFloat(Int(x)) - 0.5)
            let fy = abs(y - CGFloat(Int(y)) - 0.5)
            guard max(fx, fy) <= 0.425 else { return }
            if from / side == next / side || from % side == next % side {
                let distance = from / side == next / side ? 1 : side
                let step = from < next ? distance : -distance
                for i in stride(from: from + step, to: next, by: step) { cross(i, false) }
            }
        }
        cross(next, began)
        previous = next
    }
}
