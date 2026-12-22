import SwiftUI
import RacingCore

enum RaceHUDSize: String, CaseIterable {
    case auto = "Auto", large = "Large"

    func scale(in viewport: CGSize) -> CGFloat {
        let normal = min(viewport.width/1280,viewport.height/720)
        let room = min(viewport.width/980,viewport.height/620)
        return max(1,min(room,normal*(self == .large ? 1.25 : 1)))
    }
}

/// Reserve the actual displayed height for the timing and instrument rows,
/// including in cameras that place these rows outside the road viewport.
private struct RaceHUDRow: Layout {
    let scale: CGFloat
    private func unscaled(_ size: ProposedViewSize) -> ProposedViewSize {
        ProposedViewSize(width:size.width.map { $0/scale },height:size.height.map { $0/scale })
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let size = subviews[0].sizeThatFits(unscaled(proposal))
        return CGSize(width:size.width*scale,height:size.height*scale)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews[0].place(at:bounds.origin,anchor:.topLeading,proposal:unscaled(ProposedViewSize(bounds.size)))
    }
}

enum RaceHUDHeight: String, CaseIterable {
    case low = "Low", raised = "Raised", high = "High"

    func clearance(in height: CGFloat) -> CGFloat {
        switch self {
        case .low: return 0
        case .raised: return height * 0.19
        case .high: return height * 0.36
        }
    }
}

extension View {
    func scaledRaceHUD(_ scale: CGFloat) -> some View {
        RaceHUDRow(scale:scale) { self.scaleEffect(scale,anchor:.topLeading) }
    }

    /// The available region starts below the timing header and start lights.
    func positionedRaceInstruments(_ height: RaceHUDHeight) -> some View {
        GeometryReader { geometry in
            self.padding(.bottom,height.clearance(in:geometry.size.height))
                .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.bottom)
        }
    }
}

struct DrivingInstruments: View {
    let pose: Pose
    let vehicle: Vehicle
    let formula: FormulaSystem?
    let showBattery: Bool
    var compact = false
    var reverse = false
    var circuit: Circuit?

    private var rpm: Float? {
        formula?.rpm ?? circuit?.kartRPM(vehicle,speed:pose.speed,throttle:pose.input.gas) ?? vehicle.kartRPM(speed:pose.speed,throttle:pose.input.gas)
    }
    var body: some View {
        let rpm = self.rpm
        VStack(spacing:4) {
            if let rpm {
                let limit: Float = vehicle == .two ? 13000 : vehicle == .formula ? 13500 : 4000
                DashStrip(value:rpm/limit,tint:.ice,tach:true)
                    .frame(height:5).accessibilityHidden(true)
            }
            HStack(spacing:compact ? 8 : 14) {
                pedal(pose.input.brake,brake:true)
                HStack(alignment:.lastTextBaseline,spacing:5) {
                    Text(String(pose.kmh)).font(.system(size:compact ? 29 : 38,weight:.heavy,design:.rounded))
                    Text("KM/H").font(.system(size:10,weight:.bold)).foregroundStyle(Color.muted)
                    if reverse || formula != nil {
                        Text(reverse ? "R" : String(formula?.gear ?? 1)).font(.system(size:19,weight:.heavy))
                            .foregroundStyle(reverse ? Color.orange : Color.ice)
                    }
                }.frame(minWidth:compact ? 85 : 107)
                 .accessibilityLabel("Speed, \(pose.kmh) kilometres per hour"+(reverse ? ", reverse" : formula.map { ", gear \($0.gear)" } ?? ""))
                pedal(pose.input.gas,brake:false)
            }
            if let rpm {
                HStack(spacing:10) {
                    Text("\(Int((rpm/50).rounded())*50, format:.number.grouping(.never)) RPM")
                    if showBattery, let formula { Label("\(Int(clamp(formula.stored/4000)*100))%",systemImage:"bolt.fill") }
                }.font(.system(size:10,weight:.semibold)).foregroundStyle(.white.opacity(0.84))
            }
        }.foregroundStyle(.white).monospacedDigit().lineLimit(1).fixedSize(horizontal:true,vertical:true)
         .padding(.horizontal,compact ? 12 : 18).padding(.vertical,compact ? 6 : 8)
         .background(.linearGradient(colors:[Color(white:0.12).opacity(0.96),Color.base.opacity(0.94)],startPoint:.top,endPoint:.bottom),in:DashPanel())
         .overlay(DashPanel().stroke(.white.opacity(0.20),lineWidth:1))
    }

    private func pedal(_ value: Float,brake: Bool) -> some View {
        let tint: Color = brake ? .stop : .acid
        return VStack(alignment:brake ? .trailing : .leading,spacing:4) {
            HStack(spacing:5) {
                if !brake { Image(systemName:"chevron.forward.2").foregroundStyle(tint) }
                Text("\(Int((100*clamp(value)).rounded()))%")
                if brake { Image(systemName:"circle.slash").foregroundStyle(tint) }
            }.font(.system(size:compact ? 11 : 13,weight:.bold))
            DashStrip(value:value,tint:tint,reverse:brake).frame(width:compact ? 56 : 81,height:6)
        }.accessibilityElement(children:.ignore).accessibilityLabel(brake ? "Brake" : "Throttle")
         .accessibilityValue("\(Int((100*value).rounded())) percent").help(brake ? "Brake pressure" : "Throttle opening")
    }
}

private struct DashPanel: Shape {
    func path(in r: CGRect) -> Path {
        let cut: CGFloat = 9
        var p = Path()
        p.move(to:CGPoint(x:r.minX+cut,y:r.minY)); p.addLine(to:CGPoint(x:r.maxX-cut,y:r.minY))
        p.addLine(to:CGPoint(x:r.maxX,y:r.minY+cut)); p.addLine(to:CGPoint(x:r.maxX-cut,y:r.maxY))
        p.addLine(to:CGPoint(x:r.minX+cut,y:r.maxY)); p.addLine(to:CGPoint(x:r.minX,y:r.minY+cut)); p.closeSubpath()
        return p
    }
}

private struct DashStrip: View {
    let value: Float
    let tint: Color
    var reverse = false
    var tach = false
    var body: some View {
        Canvas { ctx,size in
            let count = tach ? 30 : 10
            let pitch = size.width/CGFloat(count), fill = CGFloat(clamp(value))*CGFloat(count)
            for i in 0..<count {
                let x = CGFloat(reverse ? count-1-i : i)*pitch
                let r = CGRect(x:x,y:0,width:max(1,pitch-1.5),height:size.height)
                ctx.fill(Path(r),with:.color(.white.opacity(0.16)))
                let fraction = min(1,max(0,fill-CGFloat(i)))
                let w = r.width*fraction
                let color: Color = tach ? (i >= 26 ? .stop : i >= 21 ? .yellow : .ice) : tint
                ctx.fill(Path(CGRect(x:reverse ? r.maxX-w : x,y:0,width:w,height:r.height)),with:.color(color))
            }
        }
    }
}
