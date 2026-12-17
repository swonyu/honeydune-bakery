import SwiftUI
import UIKit

/// Brief visits in the painted sky. No game state, continuous timer or display link.
struct MarketSky: UIViewRepresentable {
    let site: District
    let resting: Bool
    @Environment(\.scenePhase) private var phase
    @Environment(\.quietGame) private var quiet

    func makeUIView(context: Context) -> SkyWindow { SkyWindow(frame: .zero) }

    func updateUIView(_ view: SkyWindow, context: Context) {
        view.site = !resting && !quiet && phase == .active ? site : nil
    }

    static func dismantleUIView(_ view: SkyWindow, coordinator: ()) {
        view.site = nil
    }
}

final class SkyWindow: UIView {
    var site: District? { didSet { if oldValue != site { schedule() } } }
    private var playing: District?
    private var lastSize: CGSize = .zero
    private var visits: Task<Void, Never>?
    private let stage = CALayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        accessibilityElementsHidden = true
        backgroundColor = .clear
        clipsToBounds = true
        layer.addSublayer(stage)
        NotificationCenter.default.addObserver(self, selector: #selector(powerChanged),
                                               name: .NSProcessInfoPowerStateDidChange, object: nil)
    }

    required init?(coder: NSCoder) { nil }
    override func didMoveToWindow() { super.didMoveToWindow(); schedule() }
    override func layoutSubviews() { super.layoutSubviews(); schedule() }
    @objc private func powerChanged() { schedule() }

    private func schedule() {
        let visible = window != nil && !bounds.isEmpty && !ProcessInfo.processInfo.isLowPowerModeEnabled
        let current = visible ? site : nil
        guard playing != current || bounds.size != lastSize else { return }
        visits?.cancel()
        stage.sublayers = nil
        stage.frame = bounds
        lastSize = bounds.size
        playing = current
        guard let current else { return }
        visits = Task { [weak self] in
            do {
                try await Task.sleep(for: .seconds(1.7))
                while let delay = self?.performVisit(current), !Task.isCancelled {
                    try await Task.sleep(for: .seconds(delay))
                    self?.stage.sublayers = nil
                    try await Task.sleep(for: .seconds(Double.random(in: 11...20)))
                }
            } catch { return }
        }
    }

    private func performVisit(_ district: District) -> TimeInterval {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        let art = StreetIllustrations(stage: stage)
        switch district {
        case .palm: art.pollinator()
        case .rose: art.petals()
        case .pier: art.flock()
        case .mountain: art.kite()
        case .palace: art.paperLights()
        }
        return 8.7
    }
}

@MainActor private struct StreetIllustrations {
    let stage: CALayer
    private let ink = UIColor(red: 0.26, green: 0.11, blue: 0.10, alpha: 1)
    private let sun = UIColor(red: 1, green: 0.72, blue: 0.055, alpha: 1)
    private let light = UIColor(red: 1, green: 0.97, blue: 0.80, alpha: 1)
    private let rose = UIColor(red: 0.89, green: 0.18, blue: 0.28, alpha: 1)

    // Coordinates in the sky use the full width and height of the background.
    // Layers for the individual wings, tails and bodies use local point units.
    private func sprite(scale: CGFloat = 1) -> CALayer {
        let item = CALayer()
        item.bounds = CGRect(x: -18, y: -18, width: 36, height: 36)
        item.sublayerTransform = CATransform3DMakeScale(scale, scale, 1)
        item.opacity = 0
        stage.addSublayer(item)
        return item
    }

    @discardableResult
    private func paint(_ object: CALayer, _ path: UIBezierPath, _ fill: UIColor?, edge: UIColor? = nil, width: CGFloat = 1) -> CAShapeLayer {
        let brush = CAShapeLayer()
        brush.path = path.cgPath
        brush.fillColor = fill?.cgColor
        brush.strokeColor = edge?.cgColor
        brush.lineWidth = width
        brush.lineJoin = .round
        brush.lineCap = .round
        object.addSublayer(brush)
        return brush
    }

    private func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> UIBezierPath {
        UIBezierPath(ovalIn: CGRect(x: x, y: y, width: w, height: h))
    }

    private func path(_ points: [(CGFloat, CGFloat)], closed: Bool = true) -> UIBezierPath {
        let result = UIBezierPath()
        for (index, pt) in points.enumerated() {
            let p = CGPoint(x: pt.0, y: pt.1)
            if index == 0 { result.move(to: p) } else { result.addLine(to: p) }
        }
        if closed { result.close() }
        return result
    }

    private func fly(_ object: CALayer, route: [(CGFloat, CGFloat)], tilts: [Double],
                     after delay: TimeInterval = 0, length: TimeInterval, opacity: Float = 1) {
        let track = CAKeyframeAnimation(keyPath: "position")
        track.values = route.map { NSValue(cgPoint: CGPoint(x: $0.0 * stage.bounds.width, y: $0.1 * stage.bounds.height)) }
        track.calculationMode = .cubic
        let sway = CAKeyframeAnimation(keyPath: "transform.rotation.z")
        sway.values = tilts.map { $0 * .pi / 180.0 }
        sway.calculationMode = .cubic
        let fade = CAKeyframeAnimation(keyPath: "opacity")
        fade.values = [0, opacity, opacity, 0]
        fade.keyTimes = [0, 0.11, 0.84, 1]
        for part in [track, sway, fade] { part.duration = length }
        let journey = CAAnimationGroup()
        journey.beginTime = CACurrentMediaTime() + delay
        journey.duration = length
        journey.animations = [track, sway, fade]
        object.add(journey, forKey: "flight")
    }

    private func flutter(_ wing: CALayer, frequency: Double, turns: [Double], duration: TimeInterval = 7.5) {
        let turn = CAKeyframeAnimation(keyPath: "transform.rotation.z")
        turn.values = turns.map { $0 * .pi / 180 }
        turn.duration = 1 / frequency
        turn.repeatDuration = duration
        wing.add(turn, forKey: "flap")
    }

    func pollinator() {
        let bee = sprite(scale: 0.96)
        let wing = UIColor(red: 0.92, green: 0.98, blue: 1, alpha: 0.94)
        let far = paint(bee, oval(-3, -10, 5, 9), wing, edge: ink.withAlphaComponent(0.5), width: 0.7)
        flutter(far, frequency: 6, turns: [4, 46, 4])
        let near = paint(bee, oval(-3, -10, 6.5, 11), wing, edge: ink.withAlphaComponent(0.75), width: 0.7)
        flutter(near, frequency: 6, turns: [-18, -64, -18])
        paint(bee, path([(-9, 2),(-5, 0),(-5, 4)]), ink)
        paint(bee, oval(-7,-3.5,14,10), sun, edge: ink, width: 1.25)
        let stripe = UIBezierPath()
        stripe.move(to: .init(x: -1, y: -3.25))
        stripe.addQuadCurve(to: .init(x: -2.5, y: 5.5), controlPoint: .init(x: -3.9, y: 0))
        paint(bee, stripe, nil, edge: ink, width: 2.7)
        paint(bee, oval(2.5, -0.8, 2.2, 2.8), ink)
        paint(bee, oval(1, 2.3, 2.8, 1.9), rose.withAlphaComponent(0.66))
        paint(bee, path([(4,-3),(5,-5),(6,-5)], closed: false), nil, edge: ink, width: 0.8)
        fly(bee, route: [(0.025,0.42),(0.14,0.40),(0.23,0.41),(0.315,0.33),
                         (0.40,0.292),(0.51,0.313),(0.58,0.33),(0.615,0.306),
                         (0.64,0.304),(0.74,0.329),(0.86,0.382),(0.95,0.37)],
            tilts: [-13,-18,15,-27,-12,17,3,-6,10,-22,8,21], length: 6.7)
    }

    func petals() {
        for (i, offset) in [0.0, -0.23, 0.08, -0.53, -0.19].enumerated() {
            let petal = sprite(scale: [0.95,0.68,0.86,0.72,0.72][i])
            let form = UIBezierPath()
            form.move(to: CGPoint(x: -4.5, y: 2))
            form.addCurve(to: .init(x: 5, y: -3.5), controlPoint1: .init(x: -4.5, y: -4), controlPoint2: .init(x: 0.6, y: -4))
            form.addCurve(to: .init(x: -4.5, y: 2), controlPoint1: .init(x: 3, y: 3.5), controlPoint2: .init(x: -2, y: 5))
            let color = i.isMultiple(of: 2) ? rose : UIColor(red: 1, green: 0.57, blue: 0.59, alpha: 1)
            paint(petal, form, color, edge: UIColor(red: 0.71, green: 0.14, blue: 0.22, alpha: 1), width: 0.6)
            paint(petal, oval(-1.6, -2.3, 3, 1.2), light.withAlphaComponent(0.68))
            let drift = CGFloat(offset)
            let wave = CGFloat(i % 3) * 0.018
            fly(petal, route: [(0.9 + drift,0.21),(0.81 + drift,0.27 - wave),(0.73 + drift,0.3),
                                (0.74 + drift,0.37 + wave),(0.68 + drift,0.43),(0.59 + drift,0.46),
                                (0.54 + drift,0.55 + wave),(0.58 + drift,0.63)],
                tilts: [20, -40, 40, 210, 280, 340, 390, 440], after: Double(i)*0.52,
                length: 4.9 + 0.27 * Double(i), opacity: 0.94)
        }
    }

    func flock() {
        let shade = UIColor(red: 0.17, green: 0.29, blue: 0.41, alpha: 0.95)
        for i in 0...2 {
            let bird = sprite(scale: [0.88,0.56,0.62][i])
            let billow = CGFloat(i % 2) * 0.045
            for side: CGFloat in [-1,1] {
                let feather = UIBezierPath()
                feather.move(to: CGPoint.zero)
                feather.addQuadCurve(to: CGPoint(x: 10 * side, y: -3), controlPoint: CGPoint(x: 4 * side, y: -5))
                feather.addQuadCurve(to: CGPoint.zero, controlPoint: CGPoint(x: 6 * side, y: -5.5))
                let wing = paint(bird, feather, shade, edge: shade, width: 1)
                flutter(wing, frequency: 0.8 + Double(i) / 8, turns: [3, -9, -11, 19, 3].map { Double($0) * side })
            }
            paint(bird, oval(-1.5,-0.9,3,1.75), light, edge: shade, width: 0.6)
            fly(bird, route: [(0.32,0.433 - billow),(0.42,0.41 - billow),(0.48,0.37 - billow),
                              (0.51,0.335 - billow),(0.55,0.313 - billow),(0.61,0.288 - billow),(0.67,0.254 - billow)],
                tilts: [-8,16,17,3,-10,-15,-6], after: Double(i) * 0.72, length: 5.4, opacity: 0.88)
        }
    }

    func kite() {
        let kite = sprite()
        let twine = ink.withAlphaComponent(0.67)
        let tail = CALayer()
        kite.addSublayer(tail)
        tail.position = CGPoint(x: 0, y: 11)
        let line = UIBezierPath()
        line.move(to: .zero)
        line.addCurve(to: CGPoint(x: -6, y: 24), controlPoint1: CGPoint(x: -3,y: 12), controlPoint2: CGPoint(x: 4,y: 8))
        paint(tail, line, nil, edge: twine, width: 0.8)
        for j in [0,1] {
            let x = j == 0 ? -1.0 : -3.0
            let y = j == 0 ? 7.0 : 18.0
            paint(tail, path([(x-3,y-3),(x+3,y+2),(x+4,y-1),(x-4,y+1)]),
                  j == 1 ? sun : rose, edge: ink.withAlphaComponent(0.8), width: 0.65)
        }
        flutter(tail, frequency: 0.78, turns: [9,-13,-5,10,9])
        paint(kite, path([(0,-9),(8,0),(0,12),(-8,0)]), light, edge: ink, width: 1)
        paint(kite, path([(0,-9),(0,0),(-8,0)]), rose, edge: ink, width: 0.6)
        paint(kite, path([(0,12),(0,0),(8,0)]), UIColor(Color.mintLeaf), edge: ink, width: 0.6)
        paint(kite, oval(-1.5,-1.5,3,3), sun, edge: ink, width: 0.5)
        fly(kite, route: [(0.17,0.52),(0.245,0.414),(0.27,0.368),(0.26,0.324),(0.31,0.30),
                          (0.33,0.326),(0.30,0.31),(0.354,0.304),(0.392,0.285),(0.4,0.21)],
            tilts: [20,28,13,-9,12,28,-5,3,22,9], length: 8.26)
    }

    func paperLights() {
        for (i, x) in [0.665,0.306,0.566,0.775].enumerated() {
            let obj = sprite(scale: [0.83,0.95,0.60,0.53][i])
            paint(obj, oval(-13, -13, 26, 26), sun.withAlphaComponent(0.105))
            paint(obj, oval(-9, -9, 18, 18), sun.withAlphaComponent(0.18))
            let shell = UIBezierPath(roundedRect: .init(x: -5, y: -7, width: 10, height: 14), cornerRadius: 3)
            paint(obj, shell, UIColor(red: 1, green: 0.43, blue: 0.21, alpha: 0.96), edge: sun, width: 1.1)
            paint(obj, oval(-3, -3, 6, 9), sun)
            paint(obj, oval(-1.7, 1, 3.4, 5), light)
            paint(obj, path([(-3,7),(3,7)], closed: false), nil, edge: ink, width: 1)
            let direction: CGFloat = i.isMultiple(of: 2) ? -1 : 1
            let initial = CGFloat(x)
            fly(obj, route: [(initial,0.505), (initial+0.021*direction,0.452), (initial-0.009*direction,0.38),
                             (initial+0.028*direction,0.32), (initial+0.053*direction,0.285), (initial+0.05*direction,0.214)],
                tilts: [-11,7,-9,6,9,-7], after: Double(i) * 0.67, length: 6.27 - Double(i)*0.21, opacity: 0.95)
        }
    }
}
