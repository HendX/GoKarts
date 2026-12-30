import SwiftUI
import RacingCore

/// One focus stop for a continuous setting. The slider, mouse buttons,
/// accessibility action and controller edit the same binding.
struct RigAdjustment: View {
    let nav: PadNavigator
    let name: String
    let value: Binding<Float>
    let range: ClosedRange<Float>
    let step: Float
    let display: String
    @State private var id = UUID()

    let preferred: Bool
    private func change(_ direction: Int) {
        value.wrappedValue = clamp(value.wrappedValue+Float(direction)*step,range.lowerBound,range.upperBound)
    }
    private func bump(_ direction: Int) -> some View {
        Button { change(direction) } label: {
            Image(systemName:direction > 0 ? "plus" : "minus")
                .frame(width:25,height:28).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
    var body: some View {
        let selected = nav.focus == id
        let editing = nav.editing == id
        HStack(spacing:5) {
            Text(name).frame(width:137,alignment:.leading)
            bump(-1)
            Slider(value:value,in:range,step:step).labelsHidden()
            bump(1)
            Text(display).monospacedDigit().frame(width:63,alignment:.trailing)
        }
        .font(.system(size:14,weight:.semibold))
        .padding(.horizontal,10).frame(height:41)
        .foregroundStyle(editing ? Color.acid : .white)
        .background(editing ? Color.acid.opacity(0.14) : Color.white.opacity(0.055))
        .overlay { Rectangle().stroke(selected ? Color.acid : .clear,lineWidth:2).allowsHitTesting(false) }
        .onContinuousHover { if case .active = $0 { nav.hover(at:id) } }
        .background(GeometryReader { g in
            Color.clear.preference(key:Targets.self,value:[
                PadTarget(id:id,rect:g.frame(in:.named("padSurface")),preferred:preferred,
                          press:{},adjust:change,adjustmentName:name,adjustmentRange:range)
            ])
        })
        .accessibilityElement(children:.ignore)
        .accessibilityLabel(name).accessibilityValue(display)
        .accessibilityAdjustableAction { change($0 == .increment ? 1 : -1) }
    }
}

/// Sample the real control transformation, including saturation and the
/// centre gap. Horizontal distance is physical rim travel in either direction.
struct SteeringPlot: View {
    let session: Session
    var body: some View {
        let response = session.wheelResponse
        let raw = clamp(abs(session.rawWheelSteering))
        let range = session.wheelRange
        let half = range/2
        let percent = response.apply(Controls(steering:raw)).steering*100
        VStack(alignment:.leading,spacing:9) {
            HStack {
                Text("RIM TRAVEL").foregroundStyle(Color.muted)
                Spacer()
                Text(String(format:"%.1f°",raw*half))
                Image(systemName:"arrow.right").foregroundStyle(Color.muted)
                Text(String(format:"%.1f%% steering",percent)).foregroundStyle(Color.acid)
            }.font(.system(size:14,weight:.bold).monospacedDigit())
            Canvas { ctx,size in
                let w = size.width, h = size.height
                let dead = CGFloat(session.wheelDeadZone)*w
                ctx.fill(Path(CGRect(x:0,y:0,width:dead,height:h)),with:.color(.orange.opacity(0.5)))
                var grid = Path()
                for i in 0...4 {
                    let t = CGFloat(i)/4
                    grid.move(to:.init(x:t*w,y:0)); grid.addLine(to:.init(x:t*w,y:h))
                    grid.move(to:.init(x:0,y:t*h)); grid.addLine(to:.init(x:w,y:t*h))
                }
                ctx.stroke(grid,with:.color(.white.opacity(0.15)),lineWidth:1)
                var diagonal = Path()
                diagonal.move(to:.init(x:0,y:h)); diagonal.addLine(to:.init(x:w,y:0))
                ctx.stroke(diagonal,with:.color(.white.opacity(0.45)),style:StrokeStyle(lineWidth:1,dash:[4,4]))
                func at(_ x: Float) -> CGPoint {
                    .init(x:CGFloat(x)*w,y:h*(1-CGFloat(response.apply(Controls(steering:x)).steering)))
                }
                var curve = Path()
                curve.move(to:at(0))
                for i in 1...160 { curve.addLine(to:at(Float(i)/160)) }
                ctx.stroke(curve,with:.color(.acid),lineWidth:2.5)
                let cursor = at(raw)
                var indicator = Path()
                indicator.move(to:.init(x:cursor.x,y:h)); indicator.addLine(to:cursor)
                ctx.stroke(indicator,with:.color(.white),lineWidth:1.5)
                ctx.fill(Path(ellipseIn:CGRect(x:cursor.x-5,y:cursor.y-5,width:10,height:10)),with:.color(.white))
            }.frame(height:104)
            HStack {
                Text("Centre")
                Spacer()
                Text(String(format:"±%.1f° dead zone",half*session.wheelDeadZone)).foregroundStyle(.orange)
                Spacer()
                Text(String(format:"%.0f°",half))
            }.font(.system(size:13,weight:.medium).monospacedDigit()).foregroundStyle(Color.muted)
        }.padding(16).background(.black.opacity(0.30))
        .accessibilityElement(children:.combine)
    }
}

struct LiveAxis: View {
    let name: String
    let value: Float
    var signed = false
    var colour: Color = .ice
    var body: some View {
        let level = clamp(value,signed ? -1 : 0,1)
        HStack(spacing:12) {
            Text(name).frame(width:112,alignment:.leading)
            GeometryReader { g in
                let span = signed ? g.size.width/2 : g.size.width
                let x = signed ? span : 0
                let width = CGFloat(level)*span
                Rectangle().fill(Color.dim)
                Rectangle().fill(colour).frame(width:abs(width)).offset(x:x+min(0,width))
                if signed { Rectangle().fill(.white).frame(width:2).offset(x:x-1) }
            }.frame(height:9)
            Text(String(format:signed ? "%+.0f%%" : "%.0f%%",level*100))
                .monospacedDigit().frame(width:55,alignment:.trailing)
        }.font(.system(size:15,weight:.semibold)).frame(height:28)
            .accessibilityElement(children:.combine)
    }
}
