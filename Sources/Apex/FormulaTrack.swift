import RacingCore
import simd
import Foundation

extension Mesh {
    func trainingGround(_ plan: FormulaPlan) {
        let t = plan.lap.track, w = t.width/2
        let teal = rgb(0x047c83), navy = rgb(0x15223a)
        box(P(320,0,-0.18),P(2600,2600,0.32),rgb(0x7b984d))
        // Layered treeline beyond the service roads, kept outside the
        // space between the approach and return straight of the hairpin.
        for i in 0..<85 {
            let a = Float(i)*0.41
            let x = Float(i*11)-165
            let y = -plan.turn.sign*(68+sin(a)*11)
            let height = 8+cos(4*a)*2.6
            for p in [P(x,y,0),P(620+cos(a)*14,x-355,0)] {
                tube(p,p+up*height,0.35,rubber,5)
                oval(p+up*height,P(5.5,5.5,height*0.59),i%2 == 0 ? rgb(0x365d43) : rgb(0x527849),7,rings:4)
            }
        }
        for i in 0..<48 {
            let angle = Float(i)*Float.pi/24
            let q = ground(V(305,0)+unit(angle)*860)
            let h = 130+sin(angle*9)*42+cos(angle*5)*45
            oval(q-up*40,P(184,215,h+40),rgb(0x658592),10,rings:6)
        }
        for i in 0..<(t.count-1) {
            let a = t.road[i], b = t.road[i+1]
            func strip(_ x: Float,_ y: Float,_ h: Float,_ color: P,_ material: Float = 0) {
                quad(ground(a.across(x),h),ground(a.across(y),h),ground(b.across(y),h),ground(b.across(x),h),color,material)
            }
            strip(-w,w,0,rgb(0x535660),1)
            let laneA = dot(plan.lap.samples[i].point-a.point,left(a.forward))
            let laneB = dot(plan.lap.samples[i+1].point-b.point,left(b.forward))
            let lanes = [-w-laneA,w-laneA,w-laneB,w-laneB,-w-laneB,-w-laneA]
            let base = vertices.count-6
            for j in 0..<6 { vertices[base+j].normal = Q(lanes[j],0,0,-1) }
            for side: Float in [-1,1] {
                let wall = t.wallOffset*side, edge = side*w
                strip(edge-side*0.16,edge,0.008,white)
                let kerb = Float(i) > plan.turnIn-15 && Float(i) < plan.unwind+24
                strip(edge,edge+side*0.57,0.004,kerb ? (i%4 < 2 ? white : red) : teal)
                strip(edge+side*0.57,wall,0.002,kerb ? teal : rgb(0x728c48))
                let p = ground(a.across(wall)), q = ground(b.across(wall))
                quad(p,q,q+up*1.1,p+up*1.1,i%60 < 30 ? navy : teal)
                quad(p+up,q+up,q+up*1.08,p+up*1.08,white)
                if i%8 == 0 && i+8 < t.count {
                    tube(p+up,p+up*3.6,0.055,steel,5)
                    let end = ground(t.road[i+8].across(wall))
                    for h: Float in [1.3,2.4,3.5] { quad(p+up*h,end+up*h,end+up*(h+0.04),p+up*(h+0.04),steel) }
                }
                if i%40 == 0 {
                    place(a.across(wall-side*0.04),left(a.forward)*side)
                    word("APEX",P(0,0,0.54),0.73,white)
                    place()
                }
            }
        }
        for d in stride(from:50,through:250,by:50) {
            let q = t.section(plan.turnIn-Float(d))
            place(q.across(-plan.turn.sign*9.5),q.forward)
            box(P(0,0,2),P(0.14,0.16,4),steel)
            box(P(0,0,3.52),P(3.6,0.16,1.68),white)
            word(String(d),P(0,-0.1,3.5),1.18,ink)
            // Keep a reference at road level as the board leaves the cockpit view.
            place(q.point,q.forward)
            box(P(plan.turn.sign*(w-0.8),0,0.009),P(1.6,0.32,0.008),white)
        }
        let tangent = t.section(plan.turnIn)
        place(tangent.across(-plan.turn.sign*(w+0.87)),tangent.forward)
        let orange = rgb(0xff630b)
        box(P(0,0,0.06),P(0.6,0.6,0.12),rubber)
        tube(up*0.12,up*0.73,0.23,orange,end:0.15)
        tube(up*0.73,up*1.03,0.15,white,end:0.11)
        tube(up*1.03,up*1.4,0.11,orange,end:0.06)
        for i in 0..<8 {
            let q = t.section(plan.turn.start+Float(i)/8*(plan.turn.end-plan.turn.start))
            place(q.across(-plan.turn.sign*9.65),normalize(q.forward-left(q.forward)*plan.turn.sign))
            box(P(0,0,2),P(1.4,0.14,1.5),ink)
            for h: Float in [-1,1] {
                let a = P(0.46*plan.turn.sign,-0.08,2+h*0.6)
                let b = P(-0.06*plan.turn.sign,-0.08,2)
                let dx = P(-0.4*plan.turn.sign,0,0)
                quad(a,b,b+dx,a+dx,lime)
            }
        }
        // Cantilevered canopies and stepped spectator seating.
        for s in stride(from:60,through:325,by:22) {
            let q = t.section(Float(s))
            place(q.across(-plan.turn.sign*18),q.forward)
            for i in 0..<9 {
                let x = Float(i)*plan.turn.sign
                let z = Float(i)*0.66
                box(P(x,0,z+1.7),P(1.02,21.98,3.4),navy)
                for j in 0..<21 {
                    let shade = [cyan,white,teal,navy,red][(j*j+i+s)%5]
                    box(P(x,Float(j)-10,z+3.7),P(0.53,0.68,0.59),shade)
                }
            }
            box(P(4*plan.turn.sign,0,11.4),P(13,21.93,0.32),white)
            box(P(-2.5*plan.turn.sign,0,11.15),P(0.1,21.93,0.4),teal)
            for y: Float in [-10,10] {
                tube(P(9*plan.turn.sign,y,0),P(9*plan.turn.sign,y,12.8),0.18,steel)
                tube(P(9*plan.turn.sign,y,12.8),P(-2*plan.turn.sign,y,11.5),0.1,steel)
            }
        }
        for s in [plan.exit,plan.finish] {
            let q = t.section(s)
            place(q.point,q.forward)
            let finish = s == plan.finish
            for side: Float in [-1,1] {
                box(P(side*9.6,0,3),P(0.36,0.51,6),navy)
                box(P(side*9.38,-0.24,3),P(0.12,0.12,5),finish ? lime : cyan)
            }
            box(P(0,0,6),P(20,1,1.9),navy)
            word(finish ? "APEX" : "EXIT",P(0,-0.51,5.96),1.3,finish ? lime : cyan)
            for j in -14..<14 {
                box(P(Float(j)*0.5+0.25,0,0.01),P(0.5,0.42,0.012),finish ? (j%2 == 0 ? white : ink) : cyan)
            }
        }
        place()
    }

    func trainingGuide(_ plan: FormulaPlan, brake: Float) {
        for i in Int(plan.start)..<Int(plan.finish) {
            let a = plan.lap.samples[i], b = plan.lap.samples[i+1]
            let x = ground(a.point,0.021), y = ground(b.point,0.021)
            let u = ground(left(a.forward))*0.29, v = ground(left(b.forward))*0.29
            let s = Float(i)
            let tint = s < brake ? lime : s < plan.turnIn ? red : s < plan.unwind-6 ? rgb(0xffb544) : lime
            quad(x-u,x+u,y+v,y-v,tint)
            tagPedalSegment(i)
        }
    }
}
