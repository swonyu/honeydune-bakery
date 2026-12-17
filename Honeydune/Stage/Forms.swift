import simd
import Foundation

struct StudioVertex {
    var position: V4
    var normal: V4
    init(_ p: V3, _ n: V3) {
        position = V4(p,1)
        normal = V4(n,0)
    }
}

struct StudioMesh {
    var vertices = [StudioVertex]()
    var triangles = [UInt16]()

    init(_ form: Form) {
        switch form {
        case .bevel:
            // For every corner the GPU expands its unit normals into a soft
            // radius in world units, preserving the radius on thin objects.
            let steps: [Float] = [-1,-0.46,0,0,0.46,1]
            for axis in 0..<3 {
                for dir: Float in [-1,1] {
                    let offset = vertices.count
                    let a = (axis + 1) % 3
                    let b = (axis + 2) % 3
                    for j in 0..<steps.count {
                        for i in 0..<steps.count {
                            var corner = V3.zero, normal = V3.zero
                            corner[axis] = dir
                            corner[a] = i < 3 ? -1 : 1
                            corner[b] = j < 3 ? -1 : 1
                            normal[axis] = dir
                            normal[a] = steps[i]
                            normal[b] = steps[j]
                            vertices.append(StudioVertex(corner,simd_normalize(normal)))
                            quad(offset: offset, x: i, y: j, nx: steps.count, reverse: dir < 0)
                        }
                    }
                }
            }
        case .ball, .lowBall, .almond, .drop, .bud, .point:
            let width = form == .lowBall ? 9 : (form == .ball ? 18 : 14)
            let height = form == .lowBall ? 6 : (form == .ball ? 13 : 10)
            var sections = [V2]()
            for i in 0...height {
                let t = Float(i) / Float(height)
                let phi = (t - 0.5) * .pi
                let s = sin(phi), c = cos(phi)
                switch form {
                case .almond: sections.append(V2(pow(max(c,0),1.48),s))
                case .drop: sections.append(V2(max(c,0)*(1-s*0.42)*0.93,s))
                case .bud: sections.append(V2(max(c,0)*(1+s*0.50)*0.91,s))
                case .point:
                    let radius = pow(1-t,0.79) * min(1,t*10)
                    sections.append(V2(1.095*radius,-1+2*t))
                default: sections.append(V2(max(0,c),s))
                }
            }
            lathe(sections, edges: width)
        case .face, .ear:
            var sections = [V2]()
            for i in 0...24 {
                let a = Float(i)/24
                let y = sin((a-0.5)*Float.pi)
                let r = max(0,cos((a-0.5)*Float.pi))
                if form == .face {
                    let width = pow(r,0.98) * (1-y*0.132)
                    let fluff: Float = 0.065*exp(-pow((y+0.34)*3.65,2))
                    sections.append(V2(width+fluff,y))
                } else {
                    let width = pow(r,1.44) * (1-y*0.52)
                    sections.append(V2(width,y))
                }
            }
            lathe(sections,edges:form == .face ? 32 : 24)
        case .swirl:
            for j in 0...64 {
                let u=Float(j)/64, angle=u*11.45
                let r: Float = 0.083+0.774*u
                let at = V3(r*cos(angle),0,r*sin(angle))
                for i in 0...8 {
                    let a = Float(i)/8 * .pi * 2
                    let n = V3(cos(angle)*cos(a),sin(a),sin(angle)*cos(a))
                    let pos = at+V3(0.1,1,0.1)*n
                    vertices.append(StudioVertex(pos,n*V3(0.1,1,0.1)))
                    quad(offset:0,x:i,y:j,nx:9,reverse:false)
                }
            }
        case .bell:
            lathe([V2(0,-1),V2(0.94,-1),V2(1,-0.9),V2(0.96,-0.81),V2(0.91,-0.79),
                   V2(0.87,-0.49),V2(0.81,-0.12),V2(0.72,0.201),V2(0.561,0.528),
                   V2(0.373,0.74),V2(0.178,0.852),V2(0,0.864)],edges:32)
        case .petal, .wedge:
            for j in 0...12 {
                let u=Float(j)/12
                let z=2*u-1
                let w = form == .petal ? pow(max(0,sin(u * .pi)),0.74) : (1-u*0.984)
                let sag = form == .petal ? sin(u * .pi)*0.458-0.27*u : 0
                for i in 0...10 {
                    let a = Float(i)/10 * Float.pi * 2
                    let x = cos(a)*w
                    let y = sin(a)*(form == .petal ? w:1)
                    let curve = form == .petal ? 0.36*abs(x) : 0
                    let slope = form == .petal ? -0.72*cos(u * .pi)+0.135 : 0
                    let p = V3(x,y*0.16+sag-curve,z)
                    let n = simd_normalize(V3(0.29*cos(a),sin(a),slope*sin(a)))
                    vertices.append(StudioVertex(p,n))
                    quad(offset:0,x:i,y:j,nx:11,reverse:false)
                }
            }
        case .tube:
            lathe([V2(0,-1),V2(0.89,-1),V2(0.97,-0.97),V2(1,-0.90),
                   V2(1,0.90),V2(0.97,0.97),V2(0.89,1),V2(0,1)],edges:22)
        case .drum:
            lathe([V2(0,-1),V2(0.67,-1),V2(0.76,-0.93),V2(0.81,-0.68),
                   V2(0.98,0.67),V2(1,0.89),V2(0.98,0.99),V2(0.86,1),V2(0.78,0.83),V2(0,0.75)],edges:20)
        case .ring, .arc:
            let profile: [V2] = (0...10).map { index in
                let angle = Float(index) / 10 * Float.pi * 2
                return V2(0.865+0.135*cos(angle),sin(angle))
            }
            lathe(profile,edges:form == .arc ? 14 : 28, fraction:form == .arc ? 0.5 : 1, closed:true)
        }
    }

    private mutating func lathe(_ outline: [V2], edges: Int, fraction: Float = 1, closed: Bool = false) {
        for (j,p) in outline.enumerated() {
            let lower = outline[j == 0 ? (closed ? outline.count - 2 : j) : j-1]
            let upper = outline[j == outline.count-1 ? (closed ? 1 : j) : (j+1)]
            let a = p - lower, b = upper - p
            let delta = (simd_length_squared(a) > 0 ? simd_normalize(a) : V2.zero) +
                        (simd_length_squared(b) > 0 ? simd_normalize(b) : V2.zero)
            var face = simd_normalize(V2(delta.y,-delta.x))
            if p.x <= 0.00001 { face = V2(0,p.y >= 0 ? 1 : -1) }
            for i in 0...edges {
                let theta = Float(i)/Float(edges) * Float.pi * 2 * fraction
                let u = sin(theta), v = cos(theta)
                vertices.append(.init(V3(p.x*u,p.y,p.x*v),V3(face.x*u,face.y,face.x*v)))
                quad(offset:0,x:i,y:j,nx:edges+1)
            }
        }
    }

    private mutating func quad(offset: Int, x: Int, y: Int, nx: Int, reverse: Bool = false) {
        guard x>0, y>0 else { return }
        let v = offset + y*nx + x
        let a = UInt16(v-nx-1), b = UInt16(v-nx), c = UInt16(v), d = UInt16(v-1)
        triangles.append(contentsOf: reverse ? [a,c,b,a,d,c] : [a,b,c,a,c,d])
    }
}
