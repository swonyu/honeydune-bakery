import Foundation
import Metal
import simd

enum KilnError: LocalizedError {
    case noGPU, noSurface, noShader, noMemory
    var errorDescription: String? {
        switch self {
        case .noGPU: "Metal is not available."
        case .noSurface: "Couldn’t open a drawing surface."
        case .noShader: "Couldn’t load the kitchen lighting."
        case .noMemory: "There is too little space for the kitchen scene."
        }
    }
}

private struct Lighting {
    var camera: M4
    var sun: M4
    var lamp: V4
    var eye: V4
    var mood: V4
}

struct StageLighting {
    var time: Float = 0
    var heading: Float = -0.98
    var elevation: Float = 0.96
    var night: Float = 0
    var mist: Float = 0
}

private final class Figurine {
    let vertices: MTLBuffer
    let indices: MTLBuffer
    let count: Int
    init(device: MTLDevice, form: Form) throws {
        let shape = StudioMesh(form)
        guard let v = device.makeBuffer(bytes:shape.vertices, length:shape.vertices.count * MemoryLayout<StudioVertex>.stride),
              let i = device.makeBuffer(bytes:shape.triangles, length:shape.triangles.count * MemoryLayout<UInt16>.stride)
        else { throw KilnError.noMemory }
        vertices = v
        indices = i
        count = shape.triangles.count
    }
}

/// Instanced rendering. The room, chefs and food share meshes. The number
/// of draw commands depends on types of shapes, never the number of tiles.
final class Kiln {
    let device: MTLDevice
    let queue: MTLCommandQueue
    private let shapes: [Figurine]
    private let paints: MTLRenderPipelineState
    private let lightPass: MTLRenderPipelineState
    private let depthTest: MTLDepthStencilState
    private let shadow: MTLTexture
    private let sunPass: MTLRenderPassDescriptor
    private let roomDepth: MTLTexture
    private let roomPass: MTLRenderPassDescriptor
    private var nextSlot = 0
    private let slots = DispatchSemaphore(value: 3)
    private var pieces = [MTLBuffer?](repeating:nil,count:3)
    let samples: Int

    init(device: MTLDevice, samples requested: Int = 4, shadowSide: Int = 1536) throws {
        guard let queue = device.makeCommandQueue() else { throw KilnError.noGPU }
        self.queue = queue
        self.device = device
        self.samples = device.supportsTextureSampleCount(requested) ? requested : 1
        let lib = try device.makeLibrary(source: StudioLight.source,options: nil)
        guard let vertex = lib.makeFunction(name:"sculpt"),
              let fragment = lib.makeFunction(name:"finishClay"),
              let depth = lib.makeFunction(name:"castShade") else { throw KilnError.noShader }
        let main = MTLRenderPipelineDescriptor()
        main.label = "Glaze and sunlight"
        main.vertexFunction = vertex
        main.fragmentFunction = fragment
        main.colorAttachments[0].pixelFormat = .bgra8Unorm
        main.depthAttachmentPixelFormat = .depth32Float
        main.rasterSampleCount = samples
        paints = try device.makeRenderPipelineState(descriptor: main)
        let lamp = MTLRenderPipelineDescriptor()
        lamp.label = "Window light"
        lamp.vertexFunction = depth
        lamp.depthAttachmentPixelFormat = .depth32Float
        lightPass = try device.makeRenderPipelineState(descriptor: lamp)
        let test = MTLDepthStencilDescriptor()
        test.depthCompareFunction = .less
        test.isDepthWriteEnabled = true
        guard let compare = device.makeDepthStencilState(descriptor: test) else { throw KilnError.noSurface }
        depthTest = compare
        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.depth32Float,width:shadowSide,height:shadowSide,mipmapped:false)
        desc.storageMode = .private
        desc.usage = [.renderTarget,.shaderRead]
        guard let depthMap = device.makeTexture(descriptor:desc) else { throw KilnError.noMemory }
        shadow = depthMap
        let pass = MTLRenderPassDescriptor()
        pass.depthAttachment.texture = depthMap
        pass.depthAttachment.storeAction = .store
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.clearDepth = 1
        sunPass = pass
        let room = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.depth32Float,width:768,height:1024,mipmapped:false)
        room.storageMode = .private
        room.usage = [.renderTarget,.shaderRead]
        guard let near = device.makeTexture(descriptor:room) else { throw KilnError.noMemory }
        roomDepth = near
        let occlusion = MTLRenderPassDescriptor()
        occlusion.depthAttachment.texture = near
        occlusion.depthAttachment.storeAction = .store
        occlusion.depthAttachment.loadAction = .clear
        occlusion.depthAttachment.clearDepth = 1
        roomPass = occlusion
        shapes = try Form.allCases.map { try Figurine(device:device, form:$0) }
    }

    @discardableResult
    func draw(_ world: Clay, camera: WorldCamera, lighting: StageLighting,
              target: MTLRenderPassDescriptor, drawable: MTLDrawable? = nil,
              blocking: Bool = false) throws -> MTLCommandBuffer? {
        guard slots.wait(timeout:blocking ? .distantFuture : .now()) == .success else { return nil }
        var submitted = false
        defer { if !submitted { slots.signal() } }
        let slot = nextSlot
        nextSlot = (nextSlot+1)%3
        let total = world.count
        let step = MemoryLayout<Piece>.stride
        if (pieces[slot]?.length ?? 0) < max(1,total)*step {
            pieces[slot] = device.makeBuffer(length:max(1024,total+256)*step,options:.storageModeShared)
        }
        guard let all = pieces[slot], let buffer = queue.makeCommandBuffer() else { throw KilnError.noMemory }
        var written = 0
        for group in world.bins where !group.isEmpty {
            group.withUnsafeBytes { data in
                if let pointer = data.baseAddress {
                    all.contents().advanced(by:written).copyMemory(from:pointer,byteCount:data.count)
                }
                written += data.count
            }
        }
        let cast = max(4.5,min(20,max(camera.width,camera.height)*1.6))
        let lamp = WorldCamera(aim:camera.aim,heading:lighting.heading,elevation:lighting.elevation,width:cast,height:cast)
        var uniforms = Lighting(camera:camera.matrix,sun:lamp.matrix,lamp:V4(lamp.eye,lighting.time),
                                eye:V4(camera.eye,0),mood:V4(lighting.night,camera.width,camera.height,lighting.mist))
        for pass in 0..<3 {
            let depth = pass < 2
            uniforms.sun = pass == 1 ? camera.matrix : lamp.matrix
            let surface = pass == 0 ? sunPass : (pass == 1 ? roomPass : target)
            guard let enc = buffer.makeRenderCommandEncoder(descriptor: surface) else {
                throw KilnError.noSurface
            }
            enc.label = pass == 0 ? "Cast shadows" : (pass == 1 ? "Contact shadows" : "Paint kitchen")
            enc.setRenderPipelineState(depth ? lightPass : paints)
            enc.setDepthStencilState(depthTest)
            enc.setFrontFacing(.counterClockwise)
            enc.setCullMode(.back)
            enc.setVertexBytes(&uniforms,length:MemoryLayout<Lighting>.stride,index:2)
            if pass == 0 {
                enc.setDepthBias(0.0004,slopeScale:1.2,clamp:0.002)
            } else if !depth {
                enc.setFragmentBytes(&uniforms,length:MemoryLayout<Lighting>.stride,index:2)
                enc.setFragmentTexture(shadow,index:0)
                enc.setFragmentTexture(roomDepth,index:1)
            }
            var offset = 0
            enc.setVertexBuffer(all,offset:0,index:1)
            for (id,items) in world.bins.enumerated() where !items.isEmpty {
                let mesh = shapes[id]
                enc.setVertexBuffer(mesh.vertices,offset:0,index:0)
                enc.setVertexBufferOffset(offset,index:1)
                enc.drawIndexedPrimitives(type:.triangle,indexCount:mesh.count,indexType:.uint16,
                                          indexBuffer:mesh.indices,indexBufferOffset:0,instanceCount:items.count)
                offset += items.count*step
            }
            enc.endEncoding()
        }
        if let drawable { buffer.present(drawable) }
        buffer.addCompletedHandler { [slots] _ in slots.signal() }
        submitted = true
        buffer.commit()
        if blocking { buffer.waitUntilCompleted() }
        return buffer
    }
}
