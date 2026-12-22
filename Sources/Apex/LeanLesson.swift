import SwiftUI
import RacingCore

/// Rear axle seen from above. The two paths sweep the same angle about
/// one centre, so the outside tyre traces a longer arc. Schematic only.
private struct RearPaths: View {
    let r: LeanReading
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            let y = h-34
            let direction: CGFloat = r.leftTurn ? -1 : 1
            let centre = w/2 + direction*140
            let angle = min(0.84,(y-10)/200)
            let left = w/2-55, right = w/2+55
            var axle = Path()
            axle.move(to:CGPoint(x:left,y:y))
            axle.addLine(to:CGPoint(x:right,y:y))
            context.stroke(axle,with:.color(.muted),lineWidth:6)
            for isLeft in [true,false] {
                let x = isLeft ? left : right
                let inside = isLeft == r.leftTurn
                let color = r.tyre(left:isLeft).color
                let radius = abs(x-centre)
                func point(_ t: CGFloat) -> CGPoint {
                    if !r.cornering { return CGPoint(x:x,y:y-t*(y-10)) }
                    return CGPoint(x:centre-direction*radius*cos(t*angle),y:y-radius*sin(t*angle))
                }
                var line = Path()
                for i in 0...32 {
                    let p = point(CGFloat(i)/32)
                    if i == 0 { line.move(to:p) } else { line.addLine(to:p) }
                }
                context.stroke(line,with:.color(color.opacity(0.12)),lineWidth:14)
                context.stroke(line,with:.color(color),style:StrokeStyle(lineWidth:2.5,lineCap:.round,dash:[5,5]))
                let end = point(1)
                let name = !r.cornering ? "Similar" : inside ? "Shorter" : "Longer"
                let label = Text(name).font(.caption.bold()).foregroundColor(color)
                context.draw(label,at:CGPoint(x:end.x+(r.leftTurn ? -12 : 12),y:max(11,end.y-3)),anchor:r.leftTurn ? .trailing : .leading)
                let tyre = Path(roundedRect:CGRect(x:x-12,y:y-15,width:24,height:30),cornerRadius:5)
                context.fill(tyre,with:.color(.base))
                context.stroke(tyre,with:.color(color),lineWidth:1.5)
                let load = isLeft ? 1-r.rear : r.rear
                let height = CGFloat(load)*24
                context.fill(Path(roundedRect:CGRect(x:x-9,y:y+12-height,width:18,height:height),cornerRadius:2),with:.color(color))
                let text = (isLeft ? "L  " : "R  ")+String(format:"%.0f%%",load*100)
                context.draw(Text(text).font(.caption.bold().monospacedDigit()).foregroundColor(color),at:CGPoint(x:x,y:h-8))
            }
            let driver = CGPoint(x:w/2+CGFloat(r.shift)*27,y:y)
            context.fill(Path(ellipseIn:CGRect(x:driver.x-9,y:driver.y-9,width:18,height:18)),with:.color(.base))
            context.stroke(Path(ellipseIn:CGRect(x:driver.x-6,y:driver.y-6,width:12,height:12)),with:.color(r.tint),lineWidth:3)
        }.background(Color.base,in:RoundedRectangle(cornerRadius:10))
    }
}

struct LeanLesson: View {
    let s: Session
    let practice: LeanPractice
    private func row(_ title: String,_ a: String,_ b: String,_ tint: Color) -> some View {
        HStack {
            Text(title)
            Spacer(minLength:0)
            Text(a).foregroundStyle(Color.muted).frame(width:72,alignment:.trailing)
            Text(b).bold().foregroundStyle(tint).frame(width:67,alignment:.trailing)
        }.monospacedDigit()
    }
    var body: some View {
        let r = s.scene.lean ?? LeanReading(practice.motion(s.course.lap,at:s.pose.station),s.vehicle)
        let showing = practice.exampleTime != nil
        GeometryReader { g in
            let compact = g.size.height < 645
            VStack(alignment:.leading,spacing:compact ? 10 : 15) {
                HStack {
                    Text("Why lean?").font(.system(size:21,weight:.heavy,design:.rounded))
                    Spacer()
                    Button { s.showLeanExample() } label: {
                        Label(showing ? "Stop demo" : "Show me",systemImage:showing ? "stop.fill" : "play.fill")
                            .font(.system(size:12,weight:.bold)).padding(.horizontal,11).padding(.vertical,8)
                            .foregroundStyle(Color.base).background(Color.acid,in:Capsule())
                    }.help("Freeze at the apex and compare both directions. Press A or D to take over.")
                }
                RearPaths(r:r).frame(height:compact ? 110 : 140)
                    .accessibilityLabel("Rear axle. Left \(Int((1-r.rear)*100)) percent, right \(Int(r.rear*100)) percent.")
                HStack(spacing:10) {
                    Label("Lighter",systemImage:"arrow.down").foregroundStyle(Color.ice)
                    Label("Heavier",systemImage:"arrow.up").foregroundStyle(Color(red:1,green:0.68,blue:0.26))
                    Spacer()
                    Text("vs neutral").foregroundStyle(Color.muted)
                }.font(.system(size:12,weight:.semibold))
                Text("The rear wheels turn together on one axle. In a bend the inside tyre takes a shorter path, so it rubs against the track. That drag is called **scrub**.")
                    .lineSpacing(2).fixedSize(horizontal:false,vertical:true)
                Divider()
                VStack(alignment:.leading,spacing:compact ? 7 : 10) {
                    row("Rear axle","Neutral",showing ? "Demo" : "Your lean",r.tint).font(.caption.bold()).foregroundStyle(Color.muted)
                    row(r.cornering ? "Inside load" : "Left load",
                        String(format:"%.1f%%",100*(r.cornering ? r.baseline : 1-r.neutral)),
                        String(format:"%.1f%%",100*(r.cornering ? r.inside : 1-r.rear)),r.tint)
                    row("Speed lost to scrub",String(format:"%.2f",r.reference.drag*3.6),String(format:"%.2f",r.axle.drag*3.6),r.tint)
                    Text("km/h lost per second at this instant").font(.caption).foregroundStyle(Color.muted)
                }
                VStack(alignment:.leading,spacing:6) {
                    HStack {
                        Text("Turning moment").bold()
                        Spacer()
                        Text(r.effect == 0 ? "Similar" : String(format:"%+.1f%%",r.turnChange))
                            .font(.system(size:18,weight:.heavy,design:.rounded)).monospacedDigit().foregroundStyle(r.tint)
                    }
                    Text(r.detail).lineSpacing(2).fixedSize(horizontal:false,vertical:true)
                }.padding(12).background(r.tint.opacity(0.085),in:RoundedRectangle(cornerRadius:10))
                Spacer(minLength:0)
                Text("Estimated effect on drag and turning moment. Lean practice holds speed and line fixed.")
                    .font(.caption).foregroundStyle(Color.muted).fixedSize(horizontal:false,vertical:true)
            }.font(.system(size:13,weight:.medium)).padding(.horizontal,18).padding(.vertical,compact ? 14 : 22)
                .frame(width:g.size.width,height:g.size.height,alignment:.top)
        }.background(Color.panel)
    }
}
