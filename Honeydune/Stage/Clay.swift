import Foundation
import simd

// The entire kitchen is built in tile units. +Y is up, +Z points to the cook
// standing at the near end of the room, and the counters are one tile wide.
typealias V2 = SIMD2<Float>
typealias V3 = SIMD3<Float>
typealias V4 = SIMD4<Float>
typealias M4 = simd_float4x4

func pigment(_ hex: Int) -> V3 {
    V3(Float(hex >> 16 & 255), Float(hex >> 8 & 255), Float(hex & 255)) / 255
}

struct Pose {
    var origin: V3 = .zero
    var rotation = simd_quatf(real: 1, imag: .zero)
    var scale: Float = 1

    init(_ x: Float = 0, _ y: Float = 0, _ z: Float = 0) { origin = V3(x,y,z) }
    init(_ position: V3) { origin = position }

    func move(_ offset: V3) -> Self {
        var c = self
        c.origin += rotation.act(offset * scale)
        return c
    }
    func move(_ x: Float, _ y: Float, _ z: Float) -> Self { move(V3(x,y,z)) }

    func spin(_ angle: Float, axis: V3) -> Self {
        var c = self
        c.rotation = rotation * simd_quatf(angle: angle, axis: axis)
        return c
    }
    func yaw(_ angle: Float) -> Self { spin(angle, axis: V3(0,1,0)) }
    func pitch(_ angle: Float) -> Self { spin(angle, axis: V3(1,0,0)) }
    func roll(_ angle: Float) -> Self { spin(angle, axis: V3(0,0,1)) }
    func scaled(_ factor: Float) -> Self {
        var c = self
        c.scale *= factor
        return c
    }
    var matrix: M4 {
        var m = M4(rotation)
        m.columns.3 = V4(origin,1)
        return m
    }
}

enum Glaze: Int {
    case clay, wood, sugar, brass, glow, sea, felt, tile, leaf, band, mist, brick, marble, fur, velvet, eye, bib, cloth, sky
}

enum Form: Int, CaseIterable {
    case bevel, ball, tube, drum, almond, ring, drop, bud, lowBall, arc, point, face, ear, swirl, petal, wedge, bell
}

// SIMD4 groups guarantee identical memory layout in Swift and Metal.
struct Piece {
    var pose: M4
    var extent: V4
    var paint: V4
    var extras: V4
}

struct Clay {
    var bins = Array(repeating: [Piece](), count: Form.allCases.count)
    var count: Int { bins.reduce(0) { $0 + $1.count } }

    mutating func clear() {
        for i in bins.indices { bins[i].removeAll(keepingCapacity: true) }
    }

    mutating func stamp(_ form: Form, _ transform: Pose, _ dimensions: V3,
                        _ tint: V3, _ finish: Glaze = .clay, _ radius: Float = 0, _ detail: Float = 0) {
        let half = dimensions * (transform.scale * 0.5)
        let rounding = form == .bevel ? min(simd_reduce_min(half), radius * transform.scale) : 0
        bins[form.rawValue].append(Piece(pose: transform.matrix, extent: V4(half,rounding),
            paint: V4(tint, Float(finish.rawValue)), extras: V4(Float(form.rawValue), detail, 0, 0)))
    }

    mutating func block(_ p: Pose, _ x: Float, _ y: Float, _ z: Float, _ radius: Float,
                        _ color: Int, _ finish: Glaze = .clay, _ detail: Float = 0) {
        stamp(.bevel,p,V3(x,y,z),pigment(color),finish,radius,detail)
    }

    mutating func oval(_ p: Pose, _ x: Float, _ y: Float, _ z: Float, _ color: Int,
                       _ finish: Glaze = .clay, _ detail: Float = 0) {
        stamp(max(x,max(y,z)) * p.scale < 0.13 ? .lowBall : .ball,p,V3(x,y,z),pigment(color),finish,0,detail)
    }

    mutating func bead(_ p: Pose, _ size: Float, _ color: Int, _ finish: Glaze = .clay) {
        oval(p,size,size,size,color,finish)
    }

    mutating func round(_ p: Pose, _ diameter: Float, _ height: Float, _ color: Int, _ finish: Glaze = .clay) {
        stamp(.tube,p,V3(diameter,height,diameter),pigment(color),finish)
    }

    mutating func hoop(_ p: Pose, _ diameter: Float, _ depth: Float, _ color: Int, _ finish: Glaze = .clay) {
        stamp(.ring,p,V3(diameter,depth,diameter),pigment(color),finish)
    }

    mutating func stem(_ p: Pose, _ a: V3, _ b: V3, _ width: Float, _ color: Int, _ finish: Glaze = .clay) {
        let vector = b - a
        let length = simd_length(vector)
        guard length > 0.0001 else { return }
        var at = p.move((a+b)*0.5)
        at.rotation = at.rotation * simd_quatf(from: V3(0,1,0), to: vector/length)
        round(at,width,length,color,finish)
    }

    mutating func shape(_ form: Form, _ p: Pose, _ x: Float, _ y: Float, _ z: Float, _ color: Int,
                        _ finish: Glaze = .clay, _ detail: Float = 0) {
        stamp(form,p,V3(x,y,z),pigment(color),finish,0,detail)
    }
}

struct WorldCamera: Equatable {
    var aim = V3(0,0.35,0)
    var heading: Float = 0
    var elevation: Float = 0.986
    var width: Float = 7.75
    var height: Float = 8.6

    var eye: V3 {
        V3(sin(heading)*cos(elevation), sin(elevation),cos(heading)*cos(elevation))
    }

    /// Ortho projection with Metal's 0...1 depth range. A point at the center
    /// of interest is at half depth, and the near side has smaller values.
    var matrix: M4 {
        let n = eye
        let r = simd_normalize(simd_cross(V3(0,1,0),n)) * (2/width)
        let t = simd_normalize(simd_cross(n,r)) * (2/height)
        let d = -n / 44
        return M4(rows: [
            V4(r,-simd_dot(r,aim)), V4(t,-simd_dot(t,aim)),
            V4(d,0.5-simd_dot(d,aim)), V4(0,0,0,1)
        ])
    }

    func project(_ point: V3) -> V2 {
        let ndc = matrix * V4(point,1)
        return V2(0.5 + 0.5 * ndc.x, 0.5 - 0.5 * ndc.y)
    }

    func position(_ uv: V2, on plane: Float) -> V2 {
        let n = eye
        let r = simd_normalize(simd_cross(V3(0,1,0),n))
        let t = simd_cross(n,r)
        let center = aim + r * ((uv.x-0.5)*width) + t * ((0.5-uv.y)*height)
        let p = center + n * ((plane-center.y) / max(0.1,n.y))
        return V2(p.x,p.z)
    }
}
