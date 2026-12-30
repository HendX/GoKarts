import RacingCore
import simd

extension Mesh {
    // Cross section measured from the pavement. Each metre of kerb shares
    // endpoints with the next one, including transitions in track width.
    func ripple(_ track: Circuit, _ i: Int, _ side: Float, _ tint: P) {
        let j = track.index(i+1)
        let a = track.road[i], b = track.road[j]
        let wa = track.width(at:track.station(i))/2, wb = track.width(at:track.station(i+1))/2
        let section = track.rippleProfile
        let profile = RippleProfile.fractions.enumerated().map { ($0.element,section.height($0.offset)) } + [(1,-0.026)]
        func pair(_ pt: (Float,Float)) -> (P,P) {
            let u = pt.0*track.kerbWidth
            return (ground(a.across(side*(wa+u)),pt.1),ground(b.across(side*(wb+u)),pt.1))
        }
        var prev = pair(profile[0])
        for k in 1..<profile.count {
            let next = pair(profile[k])
            let shade: Float = k == 1 ? 0.79 : k >= 7 ? 0.76 : 1
            quad(prev.0,next.0,next.1,prev.1,tint*shade,16)
            if k<profile.count-1 {
                if !track.hasKerb(at:track.station(track.index(i-1)),side:side) {
                    quad(prev.0,next.0,P(next.0.x,next.0.y,0),P(prev.0.x,prev.0.y,0),tint*0.71,16)
                }
                if !track.hasKerb(at:track.station(j),side:side) {
                    quad(prev.1,next.1,P(next.1.x,next.1.y,0),P(prev.1.x,prev.1.y,0),tint*0.71,16)
                }
            }
            prev = next
        }
    }

    // Blend the slightly recessed terrain into the tarmac. Leave access
    // lanes and timing paint above the fillet.
    func verge(_ track: Circuit,_ i: Int,_ side: Float) {
        let a = track.road[i], b = track.road[track.index(i+1)]
        let u = track.width(at:track.station(i))/2, v = track.width(at:track.station(i+1))/2
        let meadow = track.worldCircuit == .portElliot
        let color = meadow ? rgb(0x83885c) : rgb(0xa78a67)
        var prev = (ground(a.across(u*side),-0.003),ground(b.across(v*side),-0.003))
        for (x,z): (Float,Float) in [(0.24,-0.012),(0.73,-0.034),(1.65,-0.21)] {
            let next = (ground(a.across((u+x)*side),z),ground(b.across((v+x)*side),z))
            quad(prev.0,next.0,next.1,prev.1,x<0.3 ? color*0.87 : color,2)
            prev = next
        }
        if track.hasKerb(at:track.station(i),side:side) || i%5==0 { return }
        let dir = left(a.forward)*side
        for k in 0..<5 {
            let seed = Float(i*9+k)*side
            let p = a.across(side*(u+0.49+0.25*sinf(seed*7)))+a.forward*(track.step*Float(k)/5)
            let base = ground(p,-0.046)
            let scale = (0.065+0.036*sinf(seed))*(meadow ? 1 : 0.76)
            let tone = (meadow ? rgb(0x828946) : rgb(0xc4a369))*(0.9+0.21*cosf(seed))
            for j in 0..<3 {
                let tip = base + up*scale + ground(dir*(Float(j)-1)*0.036+a.forward*sin(seed)*0.026)
                let edge = ground(a.forward*0.009)
                tri(base-edge,base+edge,tip,tone)
            }
        }
    }

    // Irregular distant shelter belts and two layers of rolling country.
    // Keep all silhouettes outside the mapped site and in world space.
    func ruralBackdrop(_ track: Circuit) {
        place(track.mapCenter)
        let radius = length(track.mapSpan)*0.5
        let coastal = track.worldCircuit == .portElliot
        let park = track.worldCircuit == .nuriootpa
        func noise(_ k: Int) -> Float {
            let a = sinf(Float(k)*132.19+0.5)*836.83
            return a-floor(a)
        }
        if !mappedHorizon { foothills(radius:radius,coastal:coastal) }
        if mappedHorizon && coastal { place(); return }
        // The mapped park has its own stands, road corridor and gaps.
        if park, track.siteFrame != nil { place(); return }
        for group in 0..<61 {
            let angle = Float(group)*2.39996
            let center = unit(angle)*(radius+42+noise(group)*57)
            for k in 0..<(3+group%6) {
                let seed = group*9+k
                let base = ground(center+unit(Float(seed)*2.1)*(noise(seed+182)*18),-0.36)
                let h = (coastal ? 4 : 5)+noise(seed)*8
                let tint = [rgb(0x45563a),rgb(0x555f3b),rgb(0x495849),rgb(0x69704e)][seed%4]
                tube(base,base+up*h*0.72,h*0.032,rgb(0x63584a),4,end:0.06)
                for l in 0..<13 {
                    let head = base+up*h*(0.45+0.034*Float(l))+ground(unit(Float(l+seed)*2.4)*h*0.19)
                    let size = h*(0.23+0.14*noise(seed+l))
                    leafSpray(head,P(size,size,size*0.81),tint*(0.8+0.036*Float(l)),seed*19+l)
                }
            }
        }
        place()
    }
}

extension Mesh {
    /// Portable shade tent, workbench and tyre rack on a paddock hardstand.
    func serviceBay(at point: V, forward direction: V, shade: P, rack: Bool) {
        place(point,direction)
        let ridge = P(0,0,3.27)
        for i in 0..<4 {
            let a = unit(Float(i)*Float.pi/2+Float.pi/4)
            let b = unit(Float(i+1)*Float.pi/2+Float.pi/4)
            let p = ground(a*2.57,2.48), q = ground(b*2.57,2.48)
            let mid = (p+q)*0.5-up*0.046
            let top = (p+ridge)*0.5-up*0.055
            let light = i.isMultiple(of:2) ? shade : shade*0.92
            tri(ridge,p,mid,light)
            tri(ridge,mid,q,light*0.95)
            for end in [p,q] {
                quad(end,mid,mid-up*0.22,end-up*0.21,light*0.84)
                quad(end-up*0.2,mid-up*0.21,mid-up*0.23,end-up*0.22,white)
            }
            tube(p,top,0.023,alloy,6,material:12)
            tube(top,ridge,0.023,alloy,6,material:12)
            let foot = P(p.x,p.y,0)
            tube(foot,p,0.031,steel,8,material:12)
            tube(p-up*0.46,mid-up*0.05,0.014,alloy,5,material:12)
            box(foot+up*0.08,P(0.23,0.23,0.16),graphite,7)
        }
        box(P(0,0.86,0.91),P(2.65,0.84,0.075),steel,12)
        for x: Float in [-1.12,1.12] {
            for y: Float in [0.61,1.11] {
                box(P(x,y,0.45),P(0.042,0.042,0.9),steel,12)
            }
        }
        box(P(0.54,0.83,1.12),P(0.59,0.37,0.34),rgb(0xa8271d),18)
        for z: Float in [1.02,1.13,1.22] { box(P(0.54,0.636,z),P(0.50,0.02,0.026),alloy,12) }
        if rack {
            for x: Float in [-1.2,-0.56] {
                for i in 0..<4 {
                    barrierTyre(P(x,-0.82,0.095+Float(i)*0.19),axle:up,radius:0.25,halfWidth:0.095)
                }
            }
        }
        place()
    }

    func marshalHut(_ point: V, lookingAt target: V, board: String) {
        place(point,normalize(point-target))
        let panel = rgb(0x40595c)
        box(P(0,0,0.48),P(2.55,1.9,0.96),panel,13)
        for s: Float in [-1,1] {
            for end: Float in [-1,1] {
                tube(P(s*1.22,end*0.9,0.95),P(s*1.22,end*0.9,2.30),0.043,steel,8,material:12)
            }
        }
        box(P(0,0,2.35),P(3.1,2.56,0.14),rgb(0xadb1ab),8)
        box(P(0,-0.98,0.66),P(1.25,0.046,0.44),white)
        word(board,P(0,-1.01,0.63),0.26,graphite)
        for i in 0..<3 {
            let pivot = P(-0.87+Float(i)*0.14,-0.71,0.97)
            tube(pivot,pivot+P(-0.12,0,0.69),0.012,steel,5)
            quad(pivot+up*0.26,pivot+P(-0.12,0,0.69),pivot+P(-0.20,0.14,0.55),
                 pivot+P(-0.16,0.12,0.19),[red,rgb(0xf6c730),rgb(0x3b9247)][i])
        }
        place()
    }
}
