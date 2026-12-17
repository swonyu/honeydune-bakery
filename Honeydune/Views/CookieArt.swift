import SwiftUI
import UIKit

extension Icing {
    var shade: Color {
        switch self {
        case .vanilla: Color(red: 1.0, green: 0.964, blue: 0.818)
        case .berry: Color(red: 1.0, green: 0.39, blue: 0.476)
        case .cocoa: Color(red: 0.344, green: 0.126, blue: 0.079)
        case .mint: Color(red: 0.166, green: 0.758, blue: 0.572)
        case .blueberry: Color(red: 0.404, green: 0.372, blue: 0.82)
        }
    }

    var edge: Color {
        switch self {
        case .vanilla: Color(red: 0.766, green: 0.464, blue: 0.189)
        case .berry: Color(red: 0.59, green: 0.085, blue: 0.15)
        case .cocoa: Color(red: 0.22, green: 0.061, blue: 0.009)
        case .mint: Color(red: 0.017, green: 0.334, blue: 0.253)
        case .blueberry: Color(red: 0.19, green: 0.117, blue: 0.394)
        }
    }
}

struct CookieArt: View {
    let cookie: Cookie
    var guide: CookiePattern?
    var marks: [Bool] = []

    var body: some View {
        ZStack {
            Painting("biscuit")
            Canvas { context, size in
                let d = min(size.width, size.height)
                context.translateBy(x: (size.width - d) / 2, y: (size.height - d) / 2)
                if let guide {
                    for (index, bead) in guide.dots.enumerated() where !(marks.indices.contains(index) && marks[index]) {
                        let rect = CGRect(x: (bead.x - 0.0115) * d, y: (bead.y - 0.0115) * d,
                                          width: d * 0.023, height: d * 0.023)
                        context.fill(Path(ellipseIn: rect.insetBy(dx: -d * 0.003, dy: -d * 0.003)), with: .color(.vanilla))
                        context.fill(Path(ellipseIn: rect), with: .color(Color.cocoa.opacity(0.78)))
                    }
                }
                for ribbon in cookie.ribbons {
                    Self.pipe(ribbon, in: &context, side: d)
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    fileprivate static func pipe(_ ribbon: Ribbon, in context: inout GraphicsContext, side: CGFloat) {
        guard let first = ribbon.points.first else { return }
        let width = max(2.1, side * 0.045)
        let points = ribbon.points
        func pixel(_ point: Crumb) -> CGPoint {
            CGPoint(x: side * point.x, y: side * point.y)
        }
        var path = Path()
        path.move(to: pixel(first))
        if points.count == 1 {
            path.addLine(to: CGPoint(x: first.x * side + 0.01, y: first.y * side))
        } else {
            for i in points.indices.dropFirst() {
                let a = pixel(points[i-1]), b = pixel(points[i])
                path.addQuadCurve(to: CGPoint(x: (a.x + b.x) * 0.5, y: (a.y + b.y) * 0.5), control: a)
            }
            if let last = points.last { path.addLine(to: pixel(last)) }
        }
        func pass(_ ink: Color, _ thickness: CGFloat, _ dx: CGFloat = 0, _ dy: CGFloat = 0) {
            let style = StrokeStyle(lineWidth: thickness * width, lineCap: .round, lineJoin: .round)
            context.stroke(path.offsetBy(dx: dx * width, dy: dy * width), with: .color(ink), style: style)
        }
        pass(Color.cocoa.opacity(0.27), 1.09, 0.05, 0.15)
        pass(ribbon.color.edge, 1.02)
        pass(ribbon.color.shade, 0.845, -0.015, -0.042)
        if side > 68 {
            pass(Color.white.opacity(0.26), 0.31, -0.095, -0.201)
            let p = pixel(first)
            let glint = CGRect(x: p.x - width * 0.225, y: p.y - width * 0.336,
                               width: width * 0.287, height: width * 0.218)
            context.fill(Path(ellipseIn: glint), with: .color(.white.opacity(0.56)))
        }
    }
}

struct Sign: View {
    let book: CookieBook
    let size: CGFloat
    var fallback = "shop"
    var body: some View {
        if let cookie = book.signature {
            CookieArt(cookie: cookie)
                .frame(width: size, height: size)
                .shadow(color: .cocoa.opacity(0.31), radius: 1.2, y: 2)
        } else {
            Painting(fallback, size)
        }
    }
}

// One immediate recognizer owns strokes that start on the cookie. A drag
// outside it still scrolls the page, including with extra-large text.
private final class PipeTouch: UIGestureRecognizer {
    var beginLine: () -> Void = {}
    var addPoint: (Crumb) -> Void = { _ in }
    var finishLine: () -> Void = {}
    private weak var drawingTouch: UITouch?

    private func point(_ touch: UITouch) -> Crumb? {
        guard let view, view.bounds.width > 0, view.bounds.height > 0 else { return nil }
        let local = touch.location(in: view)
        return Crumb(local.x / view.bounds.width, local.y / view.bounds.height)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        guard drawingTouch == nil else {
            for touch in touches { ignore(touch, for: event) }
            return
        }
        guard let touch = touches.first, let p = point(touch),
              p.squaredDistance(to: .center) <= 0.462 * 0.462 else { state = .failed; return }
        drawingTouch = touch
        state = .began
        beginLine()
        addPoint(p.projectedOntoCookie())
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let drawingTouch, touches.contains(drawingTouch) else { return }
        for sample in event.coalescedTouches(for: drawingTouch) ?? [drawingTouch] {
            if let p = point(sample) { addPoint(p.projectedOntoCookie()) }
        }
        state = .changed
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let drawingTouch, touches.contains(drawingTouch) else { return }
        if let p = point(drawingTouch) { addPoint(p.projectedOntoCookie()) }
        finishLine()
        state = .ended
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        if drawingTouch != nil { finishLine() }
        state = .cancelled
    }

    override func reset() {
        drawingTouch = nil
        super.reset()
    }
}

/// Updating a stroke must not redraw the baked biscuit, earlier strokes or
/// the rest of the editor for every coalesced touch delivered by UIKit.
struct LiveIcing: View {
    let color: Icing
    let limit: Int
    @Binding var drawing: Bool
    var commit: (Ribbon) -> Void
    @State private var line: Ribbon?

    var body: some View {
        ZStack {
            if let line {
                Canvas { context, size in
                    let side = min(size.width, size.height)
                    context.translateBy(x: (size.width - side) / 2, y: (size.height - side) / 2)
                    CookieArt.pipe(line, in: &context, side: side)
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            PipingSurface {
                guard limit > 0 else { return }
                drawing = true
                line = Ribbon(color: color, points: [])
            } addPoint: { point in
                guard let count = line?.points.count, count < limit else { return }
                if let previous = line?.points.last, previous.squaredDistance(to: point) < 0.000033 { return }
                line?.points.append(point)
            } finishLine: {
                guard let completed = line else { return }
                line = nil
                drawing = false
                if !completed.points.isEmpty { commit(completed) }
            }
        }
    }
}

private struct PipingSurface: UIViewRepresentable {
    var beginLine: () -> Void
    var addPoint: (Crumb) -> Void
    var finishLine: () -> Void

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        view.isExclusiveTouch = true
        view.addGestureRecognizer(PipeTouch())
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        guard let pipe = uiView.gestureRecognizers?.first as? PipeTouch else { return }
        pipe.beginLine = beginLine
        pipe.addPoint = addPoint
        pipe.finishLine = finishLine
    }
}

