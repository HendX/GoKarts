import SwiftUI
import RacingCore

enum SpeedDisplay: String, CaseIterable {
    case metric = "km/h", imperial = "mph"
    static let key = "apex.speedUnits"
    static var current: Self { UserDefaults.standard.string(forKey:key).flatMap(Self.init(rawValue:)) ?? .metric }
    var factor: Float { self == .metric ? 3.6 : 3600/1609.344 }
    func reading(_ mps: Float) -> Int { Int((mps*factor).rounded()) }
    func label(_ mps: Float) -> String { "\(reading(mps)) "+rawValue }
}

extension Camera {
    static let driving: [Camera] = [.chase,.driver]
    var roadView: Camera { self == .driver ? .driver : .chase }
}

extension EventTrack {
    static func publicLabel(_ key: String) -> String {
        switch key {
        case "Drift City · Onboard study": "Elizabeth South"
        case "P1 Hindmarsh": "Hindmarsh"
        case "Auscarts Port Melbourne": "Port Melbourne"
        case "OZ EKARTS · Holden Hill · Indoor": "Holden Hill"
        case "Kingston · Indoor Sprint": "Kingston"
        case "Oxley · May 2026 · Custom clockwise": "Oxley · Custom CW"
        case "Power Kart Raceway · Canberra": "Canberra"
        case "Nuriootpa · Robinson Park": "Nuriootpa"
        default: key
        }
    }
    var consumerTitle: String { Self.publicLabel(name) }
}

struct SpeedReadout: View {
    let speed: Float
    let size: CGFloat
    @AppStorage(SpeedDisplay.key) private var units = SpeedDisplay.metric
    var body: some View {
        HStack(alignment:.lastTextBaseline,spacing:6) {
            Text(String(units.reading(speed)))
                .font(.system(size:size,weight:.black).width(.condensed).italic().monospacedDigit())
                .frame(width:size*1.75,alignment:.trailing)
            Text(units.rawValue.uppercased()).tracking(0.6)
                .font(.system(size:max(10,size*0.28),weight:.heavy).width(.condensed))
                .foregroundStyle(Color.acid).frame(width:42,alignment:.leading)
        }.foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.75)
         .accessibilityElement(children:.ignore).accessibilityLabel("Speed "+units.label(speed))
    }
}

struct StartLights: View {
    let lit: Int
    var handover = false
    var diameter: CGFloat = 34
    private var count: Int { handover && lit > 0 ? SprintRace.lampCount+1-lit : lit }
    var body: some View {
        HStack(spacing:diameter*0.25) {
            ForEach(0..<SprintRace.lampCount,id:\.self) { index in
                let on = index < count
                Circle().fill(RadialGradient(colors:on
                    ? [Color(red:1,green:0.42,blue:0.22),.red,Color(red:0.68,green:0.02,blue:0.01)]
                    : [Color(white:0.21),Color(white:0.085)],
                    center:.center,startRadius:0,endRadius:diameter/2))
                    .frame(width:diameter,height:diameter)
                    .overlay(Circle().strokeBorder(.white.opacity(on ? 0.42 : 0.15),lineWidth:1))
                    .shadow(color:on ? .red.opacity(0.58) : .clear,radius:4)
            }
        }.padding(diameter*0.26).background(.black.opacity(0.9),in:RoundedRectangle(cornerRadius:10))
         .accessibilityElement(children:.ignore)
         .accessibilityLabel(lit == 0 ? "Lights out" : "\(count) of \(SprintRace.lampCount) red start lights")
    }
}
