import Foundation

public enum TrackWeather: String, CaseIterable, Codable {
    case dry = "Dry", damp = "Damp", wet = "Wet", showers = "Showers"

    public var title: String {
        switch self { case .dry: "Clear"; case .wet: "Rain"; default: rawValue }
    }
    public var recommendedTyres: TyreFitment { water == 1 ? .rain : .slick }

    /// Showers pass over an already wet circuit. The road stays wet during
    /// the breaks between showers on the time scale of a kart session.
    public func rainfall(at seconds: Float) -> Float {
        switch self {
        case .dry,.damp: 0
        case .wet: 0.86
        case .showers: max(0,0.30-0.62*cos(seconds*2 * .pi/92)+0.08*sin(seconds*2 * .pi/27))
        }
    }
    public var water: Float {
        switch self { case .dry: 0; case .damp: 0.35; case .wet,.showers: 1 }
    }
    public var pavementC: Float {
        switch self { case .dry: 30; case .damp: 21; case .wet,.showers: 16 }
    }
}

public enum TimeOfDay: String, CaseIterable, Codable {
    case morning = "Morning", day = "Day", dusk = "Dusk"
}

public enum TyreFitment: String, CaseIterable, Codable {
    case slick = "Slicks", rain = "Wets"
}

/// Repeatable training presets. Multipliers are engineering estimates.
public struct TrackConditions: Equatable, Codable {
    public var weather: TrackWeather
    public var tyres: TyreFitment
    public var timeOfDay: TimeOfDay
    public init(_ weather: TrackWeather = .dry, tyres: TyreFitment = .slick, timeOfDay: TimeOfDay = .day) {
        self.timeOfDay = timeOfDay
        self.weather = weather
        self.tyres = tyres
    }
    public var pavementC: Float {
        let offset: Float = timeOfDay == .morning ? -5 : timeOfDay == .dusk ? -3 : 0
        return weather.pavementC+offset*(1-0.65*weather.water)
    }
    public var surfaceGrip: Float {
        switch (weather,tyres) {
        case (.dry,.slick): 1
        case (.dry,.rain): 0.92
        case (.damp,.slick): 0.82
        case (.damp,.rain): 0.89
        case (.wet,.slick),(.showers,.slick): 0.53
        case (.wet,.rain),(.showers,.rain): 0.76
        }
    }
    static func cleanAsphalt(at offset: Float, halfTrack: Float) -> Float {
        let outside = clamp((abs(offset)-halfTrack)/0.85)
        return outside*outside*(3-2*outside)
    }

    func contactGrip(paint: Float, grass: Float, cleanAsphalt: Float = 0) -> Float {
        // Preset grip is specified relative to the reference groove. Water on
        // deposited rubber leaves the unpolished asphalt grippier off line.
        let offLine = 0.12*weather.water*cleanAsphalt*(1-grass)*(1-paint)
        return 1+offLine-(0.045+0.29*weather.water)*paint-(0.35+0.22*weather.water)*grass
    }
}

/// Per-axle bulk temperature and used tread fraction. Tyre forces are
/// expressed per kilogram of vehicle mass; divide by axle load for work
/// per supported kilogram. The thermal mass and wear scales are estimates.
public struct TreadState {
    public private(set) var temperature: Float
    public private(set) var wear: Float
    private let lower, upper, wearEnergy: Float

    init(vehicle: Vehicle, conditions: TrackConditions, rolling: Bool, used: Bool) {
        if conditions.tyres == .rain {
            lower = 30; upper = vehicle == .formula ? 80 : 58
        } else {
            lower = vehicle == .formula ? 72 : vehicle == .two ? 40 : 31
            upper = vehicle == .formula ? 106 : vehicle == .two ? 83 : 67
        }
        // Formula starts on prepared tyres. Rolling drills begin in the working window.
        temperature = rolling || vehicle == .formula ? (lower+upper)/2 : conditions.pavementC
        wear = used ? 0.75 : 0
        wearEnergy = (vehicle == .formula ? 580_000 : vehicle == .two ? 260_000 : 1_250_000)
            * (conditions.tyres == .rain ? 0.68 : 1)
    }
    var grip: Float {
        let cold = clamp((lower-temperature)/36), hot = clamp((temperature-upper)/36)
        return (1-0.13*cold-0.20*hot)*(1-0.16*wear)
    }
    mutating func advance(axle: TyreState, speed: Float, spin: Bool, conditions: TrackConditions, dt: Float, wearScale: Float = 1) {
        let load = max(0.15,axle.load)
        let longitudinalSlip: Float = axle.locked ? 1 : spin ? 0.26 : 0.075*axle.usage
        let slipWork = speed*(abs(axle.lateral)*min(1,abs(tan(axle.slip))) +
                              abs(axle.longitudinal)*longitudinalSlip)/load
        let flexWork = speed*(0.08+0.10*axle.usage)
        // Above the working window, the hotter tread sheds more heat to its
        // surroundings. Brief surface flashes only partly heat the bulk rubber.
        let excess = max(0,temperature-upper)
        let cooling = 0.0024+0.00009*speed+conditions.weather.water*0.004+excess*0.00045
        let heat = min(320,slipWork+flexWork)*0.015
        let equilibrium = conditions.pavementC+heat/cooling
        temperature += (equilibrium-temperature) * -expm1(-cooling*dt)
        let abrasion = 1+clamp((temperature-upper)/20,0,2)
        wear = clamp(wear+(slipWork+0.12*flexWork)*dt*abrasion*wearScale/wearEnergy)
    }
}
