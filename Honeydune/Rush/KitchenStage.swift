import MetalKit
import SwiftUI

struct StageFrame {
    var aspect: Float
    var time: Float
    var delta: TimeInterval
    var gentle: Bool
}

@MainActor
struct KitchenStage: UIViewRepresentable {
    let active: Bool
    let rate: Int
    let gentle: Bool
    var still = false
    let error: (String) -> Void
    let draw: @MainActor (inout Clay, StageFrame) -> (WorldCamera, StageLighting)

    func makeCoordinator() -> Painter { Painter(self) }

    func makeUIView(context: Context) -> MTKView {
        let gpu = MTLCreateSystemDefaultDevice()
        let view = MTKView(frame: .zero, device: gpu)
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        view.accessibilityElementsHidden = true
        view.isOpaque = true
        view.autoResizeDrawable = true
        view.clearColor = MTLClearColorMake(0.233,0.742,0.806,1)
        view.clearDepth = 1
        view.colorPixelFormat = .bgra8Unorm
        view.depthStencilPixelFormat = .depth32Float
        view.framebufferOnly = true
        view.enableSetNeedsDisplay = false
        view.isPaused = true
        do {
            guard let gpu else { throw KilnError.noGPU }
            let studio = try Painter.studio(device:gpu)
            view.sampleCount = studio.samples
            context.coordinator.kiln = studio
            view.delegate = context.coordinator
        } catch {
            context.coordinator.report(error)
        }
        return view
    }

    func updateUIView(_ view: MTKView, context: Context) {
        let painter = context.coordinator
        painter.settings = self
        let pausing = !active || still
        let low = ProcessInfo.processInfo.isLowPowerModeEnabled
        let desired = low ? min(30,rate) : rate
        if view.preferredFramesPerSecond != desired { view.preferredFramesPerSecond = desired }
        if view.isPaused != pausing {
            painter.lastTime = nil
            view.isPaused = pausing
        }
        if still && active { painter.requestStill(view) }
    }

    static func dismantleUIView(_ view:MTKView, coordinator:Painter) {
        view.isPaused = true
        view.delegate = nil
        view.releaseDrawables()
        coordinator.kiln = nil
    }

    @MainActor
    final class Painter: NSObject, MTKViewDelegate {
        private static var shared: Kiln?
        static func studio(device:MTLDevice) throws -> Kiln {
            if let shared { return shared }
            let kiln = try Kiln(device:device,samples:4,shadowSide:1536)
            shared = kiln
            return kiln
        }

        var kiln: Kiln?
        var settings: KitchenStage
        var lastTime: CFTimeInterval?
        private var elapsed = 0.0
        private var clay = Clay()
        private var failed = false

        init(_ stage: KitchenStage) { settings = stage }

        func report(_ issue: Error) {
            guard !failed else { return }
            failed = true
            #if DEBUG
            print("Kitchen renderer: \(issue.localizedDescription)")
            #endif
            let callback = settings.error
            Task { @MainActor in callback(issue.localizedDescription) }
        }

        func requestStill(_ view: MTKView) {
            Task { @MainActor [weak self, weak view] in
                guard let self, let view, settings.active, view.isPaused, view.window != nil else { return }
                view.draw()
            }
        }

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
            if settings.still { requestStill(view) }
        }

        func draw(in view: MTKView) {
            guard !failed, let kiln, settings.active, view.window != nil,
                  view.drawableSize.width > 0, view.drawableSize.height > 0,
                  let pass = view.currentRenderPassDescriptor, let drawable = view.currentDrawable else {
                lastTime = nil
                return
            }
            let now = CACurrentMediaTime()
            let dt = min(0.10,max(0,now - (lastTime ?? now)))
            lastTime = now
            if !settings.still { elapsed += dt }
            let aspect = Float(view.drawableSize.height) / Float(view.drawableSize.width)
            let frame = StageFrame(aspect: aspect, time: Float(elapsed.truncatingRemainder(dividingBy: 3600)),
                                   delta: dt, gentle: settings.gentle)
            clay.clear()
            let (camera,light) = settings.draw(&clay,frame)
            do {
                try kiln.draw(clay,camera:camera,lighting:light,target:pass,drawable:drawable)
            } catch {
                report(error)
                view.isPaused = true
            }
        }
    }
}

