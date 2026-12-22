import Foundation

/// Clicks are integers, including for fractional units. Ranges and defaults
/// are training values. They are not read from an EA setup file.
public enum SetupGroup: String, CaseIterable {
    case aero = "Aerodynamics", differential = "Transmission", geometry = "Suspension geometry"
    case suspension = "Suspension", brakes = "Brakes", tyres = "Tyre pressures", fuel = "Fuel load"
}

public enum Adjustment: String, CaseIterable {
    case frontWing, rearWing, onPower, offPower, frontCamber, rearCamber, frontToe, rearToe
    case frontSpring, rearSpring, frontBar, rearBar, frontHeight, rearHeight
    case pressure, bias, frontRight, frontLeft, rearRight, rearLeft, fuel

    public struct Spec {
        public let group: SetupGroup
        public let name: String
        public let range: ClosedRange<Int>
        public let initial, step: Int
        public let unit: String
        public let divisor: Int
        init(_ group: SetupGroup,_ name: String,_ range: ClosedRange<Int>,_ initial: Int,
             _ step: Int = 1,_ unit: String = "",_ divisor: Int = 1) {
            self.group = group
            self.name = name
            self.range = range
            self.initial = initial
            self.step = step
            self.unit = unit
            self.divisor = divisor
        }
        public func display(_ number: Int) -> String {
            if divisor == 1 { return String(number)+unit }
            return String(format:divisor == 10 ? "%.1f" : "%.2f",Double(number)/Double(divisor))+unit
        }
    }

    public var spec: Spec {
        switch self {
        case .frontWing: Spec(.aero,"Front wing",0...50,31)
        case .rearWing: Spec(.aero,"Rear wing",0...50,25)
        case .onPower: Spec(.differential,"On-throttle diff",10...100,55,5,"%")
        case .offPower: Spec(.differential,"Off-throttle diff",10...100,30,5,"%")
        case .frontCamber: Spec(.geometry,"Front camber",-350 ... -250,-300,10,"°",100)
        case .rearCamber: Spec(.geometry,"Rear camber",-200 ... -100,-150,10,"°",100)
        case .frontToe: Spec(.geometry,"Front toe-out",0...20,7,1,"°",100)
        case .rearToe: Spec(.geometry,"Rear toe-in",10...25,15,1,"°",100)
        case .frontSpring: Spec(.suspension,"Front suspension",1...41,30)
        case .rearSpring: Spec(.suspension,"Rear suspension",1...41,10)
        case .frontBar: Spec(.suspension,"Front anti-roll bar",1...21,8)
        case .rearBar: Spec(.suspension,"Rear anti-roll bar",1...21,10)
        case .frontHeight: Spec(.suspension,"Front ride height",15...35,23)
        case .rearHeight: Spec(.suspension,"Rear ride height",40...60,50)
        case .pressure: Spec(.brakes,"Brake pressure",80...100,100,1,"%")
        case .bias: Spec(.brakes,"Front brake bias",50...70,55,1,"%")
        case .frontRight: Spec(.tyres,"Front right",225...295,260,1," psi",10)
        case .frontLeft: Spec(.tyres,"Front left",225...295,260,1," psi",10)
        case .rearRight: Spec(.tyres,"Rear right",205...265,235,1," psi",10)
        case .rearLeft: Spec(.tyres,"Rear left",205...265,235,1," psi",10)
        case .fuel: Spec(.fuel,"Fuel load",5...110,10,1," kg")
        }
    }
}

extension FormulaSetup {
    public static func savedGarageSetup(from data: Data) throws -> Self {
        var setup = try JSONDecoder().decode(Self.self,from:data)
        guard setup.presetRevision == nil else { return setup }
        // Older custom setups stored only deviations from the old stock car.
        if setup.clicks != nil || setup.bias != 55 {
            let previous: [(Adjustment,Int)] = [(.frontWing,25),(.onPower,70),(.offPower,35),(.frontToe,5),(.frontBar,10)]
            for (key,value) in previous where setup.clicks?[key.rawValue] == nil { setup[key] = value }
        }
        setup.presetRevision = 2
        return setup
    }

    public subscript(_ key: Adjustment) -> Int {
        get {
            if key == .bias { return bias }
            return clicks?[key.rawValue] ?? key.spec.initial
        }
        set {
            let spec = key.spec
            let n = min(spec.range.upperBound,max(spec.range.lowerBound,newValue))
            let value = spec.range.lowerBound + ((n-spec.range.lowerBound)/spec.step)*spec.step
            if key == .bias { bias = value; return }
            if value == spec.initial {
                clicks?[key.rawValue] = nil
                if clicks?.isEmpty == true { clicks = nil }
            } else {
                if clicks == nil { clicks = [:] }
                clicks?[key.rawValue] = value
            }
        }
    }
    public mutating func copyCar(from other: FormulaSetup) {
        clicks = other.clicks
        bias = other.bias
    }
}

/// Precompute the parameters that stay constant throughout a run. The
/// dimensionless gains below are tunable estimates about a neutral setup.
struct CarTrim {
    let mass, drag, downforce, aeroBalance, rolling, brake, onDiff, offDiff: Float
    let frontSpring, rearSpring, rollBalance, frontBump, rearBump: Float
    let frontAngle, rearAngle, frontToe, rearToe: Float
    let frontPressure, rearPressure: SIMD2<Float>
    init(_ s: FormulaSetup) {
        func change(_ key: Adjustment) -> Float { Float(s[key]-key.spec.initial) }
        // Keep the physical reference independent of the garage preset.
        let fw = Float(s[.frontWing]-25)/25, rw = change(.rearWing)/25
        let nose = change(.frontHeight)/20, tail = change(.rearHeight)/16
        let rake = tail-nose
        let floor = 1-0.065*(nose+tail)-0.12*max(0,-nose-0.3)
        mass = (s.modern ? 768 : 790)+Float(s[.fuel])
        drag = 1+0.085*fw+0.19*rw+0.035*rake
        downforce = (floor+0.13*fw+0.16*rw)*(s.modern ? 778 : 800)/mass
        aeroBalance = 0.085*fw-0.085*rw+0.024*rake
        brake = Float(s[.pressure])/100
        onDiff = Float(s[.onPower]-70)/60
        offDiff = Float(s[.offPower]-35)/65
        frontSpring = change(.frontSpring)/30
        rearSpring = change(.rearSpring)/30
        rollBalance = Float(s[.frontBar]-s[.rearBar])/20 + (frontSpring-rearSpring)*0.27
        frontBump = max(0,0.06+frontSpring*0.04-nose*0.07)
        rearBump = max(0,0.06+rearSpring*0.04-tail*0.06)
        frontAngle = -change(.frontCamber)/50
        rearAngle = -change(.rearCamber)/50
        frontToe = Float(s[.frontToe]-5)/15
        rearToe = change(.rearToe)/10
        frontPressure = SIMD2(change(.frontLeft),change(.frontRight))/35
        rearPressure = SIMD2(change(.rearLeft),change(.rearRight))/30
        rolling = 0.046*frontToe+0.075*rearToe-0.033*(frontPressure.x+frontPressure.y+rearPressure.x+rearPressure.y)
    }
}
