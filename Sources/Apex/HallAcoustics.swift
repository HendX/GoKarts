import Foundation
import RacingCore
import simd

/// Shared with the visual hall's footprint, including pit and grandstand
/// clearances. Prepare coefficients during course construction, off the mixer.
struct HallAcoustics {
    let walls: [V]
    let screen: AcousticScreen
    let decaySeconds: Float
    let feedback: SIMD4<Float>
    private let mixed: RentalHall?
    private let panels: [(V,V)]
    init(_ building: IndoorVenue) {
        let center = building.center, r = building.span/2
        let footprint = building.p1 ? Hindmarsh.perimeter :
            [center-r,center+V(r.x,-r.y),center+r,center+V(-r.x,r.y)]
        self.init(site:building.site,walls:footprint,height:building.height,mixed:nil)
    }
    init(site: Circuit,hall: RentalHall) {
        self.init(site:site,walls:hall.walls,height:hall.height,mixed:hall)
    }
    private init(site: Circuit,walls: [V],height: Float,mixed: RentalHall?) {
        self.walls = walls
        self.mixed = mixed
        panels = mixed?.solidWalls ?? walls.indices.map { (walls[$0],walls[($0+1)%walls.count]) }
        screen = AcousticScreen(site:site,panels:panels,height:height)
        var twiceArea: Float = 0, perimeter: Float = 0
        for i in walls.indices {
            let a = walls[i], b = walls[(i+1)%walls.count]
            twiceArea += a.x*b.y-a.y*b.x
            perimeter += distance(a,b)
        }
        let floor = abs(twiceArea)*0.5
        // Effective absorption includes the roof blanket, open bays, fittings,
        // occupants and tyre barriers. These are estimates, not room measurements.
        let absorption = floor*(0.06+0.37+0.20)+perimeter*height*0.23
        let seconds = clamp(0.161*floor*height/max(absorption,1),0.6,2.4)
        decaySeconds = seconds
        var coefficients = SIMD4<Float>.zero
        for i in 0..<4 {
            coefficients[i] = pow(0.001,Float(DiffuseReturn.delays[i])/(48000*seconds))
        }
        feedback = coefficients
    }

    func returns(at pose: Pose) -> WallReflections {
        var taps = WallReflections(pose,panels:panels)
        taps.enclosure = mixed?.enclosure(pose.point)
        taps.feedback = feedback
        return taps
    }
}

/// Four incommensurate delays and a normalised Hadamard feedback matrix.
/// Each circulation loses more high frequencies. Fixed storage at 48 kHz.
struct DiffuseReturn {
    static let delays = SIMD4<Int>(1493,1801,2099,2381)
    private var lines = [SIMD4<Float>](repeating:.zero,count:4096)
    private var damped = SIMD4<Float>.zero
    private var cursor = 0
    mutating func sample(_ input: Float, feedback: SIMD4<Float>) -> V {
        let d = Self.delays
        let a = lines[(cursor-d.x)&4095].x, b = lines[(cursor-d.y)&4095].y
        let c = lines[(cursor-d.z)&4095].z, e = lines[(cursor-d.w)&4095].w
        let mixed = SIMD4(a+b+c+e,a-b+c-e,a+b-c-e,a-b-c+e)*0.5
        damped += (mixed-damped)*0.57
        lines[cursor] = damped*feedback + SIMD4(1,-1,-1,1)*Float(0.5*input)
        cursor = (cursor+1)&4095
        return V(a+b-c-e,a-b+c-e)*0.5
    }
}
