import Foundation

public enum PedalAction: String {
    case accelerate = "Accelerate", coast = "Coast", brake = "Brake"

    public init(_ pedals: Controls) {
        if pedals.brake > 0.03 { self = .brake }
        else if pedals.gas > 0.08 { self = .accelerate }
        else { self = .coast }
    }
}

public struct PedalForecast {
    public let firstSegment: Int
    public let pedals: Controls
    public let actions: [PedalAction]
    public private(set) var paintDemand: [Float]
    public let brakeAhead: Int?

    public mutating func blendPaint(from previous: Self, segments: Int, dt: Float) {
        guard dt > 0 && dt < 0.25 else { return }
        let offset = (firstSegment-previous.firstSegment+segments)%segments
        let braking = 1-exp(-dt/0.045), release = 1-exp(-dt/0.12)
        for i in paintDemand.indices {
            let j = (i+offset)%segments
            guard j < previous.paintDemand.count else { continue }
            let old = previous.paintDemand[j], new = paintDemand[i]
            paintDemand[i] = lerp(old,new,new < old ? braking : release)
        }
    }
}

/// A speed ceiling imposed by this path and the bends ahead. Acceleration out
/// of the previous corner is deliberately excluded: a quicker exit is usable.
public struct PedalGuide {
    private let track: Circuit
    private let vehicle: Vehicle
    private let pace: FormulaPace?
    private let curvature, distances, gravity, grips, ceilingSquared: [Float]
    private let brakingCeilingSquared: [Float]?
    private let speedLimit: Float

    init(track: Circuit, vehicle: Vehicle, pace: FormulaPace?, curvature: [Float],
         distances: [Float], gravity: [Float], grips: [Float], cornerLimits: [Float], liftOnly: [Bool]) {
        self.track = track
        self.vehicle = vehicle
        self.pace = pace
        self.curvature = curvature
        self.distances = distances
        self.gravity = gravity
        self.grips = grips
        speedLimit = pace == nil ? track.speedLimit(vehicle) : 98
        if liftOnly.contains(true) {
            // A comfort margin in the lift plan needn't trigger a dab of
            // brake if the entry still fits within the tyres' working range.
            var brakingLimits = cornerLimits
            for i in distances.indices where liftOnly[i] {
                let lateral = track.loadGrip(vehicle)*vehicle.lateral(cornerLimits[i])*grips[i]
                brakingLimits[i] = min(speedLimit,sqrt(lateral*0.92/max(0.0001,abs(curvature[i]))))
            }
            brakingCeilingSquared = Self.ceiling(brakingLimits, track:track, vehicle:vehicle, grips:grips, pace:pace,
                                                 curvature:curvature, distances:distances, gravity:gravity,
                                                 liftOnly:Array(repeating:false,count:distances.count))
        } else {
            brakingCeilingSquared = nil
        }
        ceilingSquared = Self.ceiling(cornerLimits, track:track, vehicle:vehicle, grips:grips, pace:pace,
                                      curvature:curvature, distances:distances, gravity:gravity, liftOnly:liftOnly)
    }

    private static func ceiling(_ cornerLimits: [Float], track: Circuit, vehicle: Vehicle, grips: [Float], pace: FormulaPace?,
                                curvature: [Float], distances: [Float], gravity: [Float], liftOnly: [Bool]) -> [Float] {
        var speeds = cornerLimits
        // The second sweep carries braking requirements across the timing beam.
        for _ in 0..<2 {
            Self.limitApproach(&speeds, track:track, vehicle:vehicle, grips:grips, pace:pace,
                               curvature:curvature, distances:distances, gravity:gravity, liftOnly:liftOnly)
        }
        return speeds.map { $0*$0 }
    }

    static func limitApproach(_ speeds: inout [Float], track: Circuit, vehicle: Vehicle, grips: [Float], pace: FormulaPace?,
                              curvature: [Float], distances: [Float], gravity: [Float], liftOnly: [Bool]) {
        for i in speeds.indices.reversed() {
            let grip = grips[i]
            let v = speeds[(i+1)%speeds.count], limits = pace?.limits(at:v)
            let lateral = limits?.cornering ?? track.loadGrip(vehicle)*vehicle.lateral(v)*grip
            let usage = clamp(v*v*abs(curvature[i])/lateral)
            let capacity = limits?.braking ?? ((vehicle.braking(v)*grip-vehicle.coast)*track.pedalScale(vehicle))
            let braking = liftOnly[i] ? 0 : capacity*0.94*vehicle.brakeBudget(turning:usage)
            let decel = (limits?.coasting ?? vehicle.coast)+braking
            speeds[i] = min(speeds[i],sqrt(max(0.01,v*v+2*(decel+gravity[i])*distances[i])))
        }
    }

    private func location(_ station: Float) -> (index: Int, fraction: Float) {
        let u = wrap(station,track.length)/track.step, whole = floor(u)
        return (Int(whole)%distances.count,u-whole)
    }

    private func demand(_ i: Int, fraction: Float, speed: Float, tread: Float = 1) -> (pedals: Controls, acceleration: Float) {
        let next = (i+1)%distances.count, ds = max(0.001,distances[i])
        let squared = speed*speed
        let limits = pace?.limits(at:speed), grip = grips[i]
        let coast = limits?.coasting ?? vehicle.coast
        let brake = tread*(limits?.braking ?? ((vehicle.braking(speed)*grip-coast)*track.pedalScale(vehicle)))
        let power = limits?.acceleration ?? track.power(vehicle,at:speed)
        let lateral = tread*(limits?.cornering ?? track.loadGrip(vehicle)*vehicle.lateral(speed)*grip)
        let turning = clamp(squared*abs(curvature[i])/lateral)
        let available = min(power,lateral*sqrt(1-turning*turning))
        // Follow the slope when on pace. Correct excess or missing kinetic
        // energy over a short response interval rather than one tiny mesh cell.
        func acceleration(to envelope: [Float]) -> Float {
            let top = speedLimit*speedLimit
            let a = envelope[i] >= top ? top : envelope[i]*tread
            let b = envelope[next] >= top ? top : envelope[next]*tread
            let ceiling = lerp(a,b,fraction)
            let slope = (b-a)/(2*ds)
            // A slow approach can keep accelerating up to the braking point.
            // Use a shorter prediction interval until the falling limit is reached.
            let interval: Float = slope < -coast && squared < ceiling ? 0.12 : 0.30
            return slope+(ceiling-squared)/(2*max(ds,speed*interval))+gravity[i]
        }
        var requested = acceleration(to:ceilingSquared)
        if let brakingCeilingSquared, requested < -coast {
            // In a planned lift zone keep coasting while there is still room
            // to brake later. An entry too fast for that margin earns a brake cue.
            requested = max(requested,min(-coast,acceleration(to:brakingCeilingSquared)))
        }
        if ceilingSquared[i] == speedLimit*speedLimit && ceilingSquared[next] == ceilingSquared[i] && speed <= speedLimit {
            requested = power
        }
        // During an overspeed entry trade a little lateral grip for slowing.
        // Keep the indicated pressure consistent with the projected deceleration.
        let brakeRoom = brake*max(0.18,vehicle.brakeBudget(turning:turning))
        let fullPedal = limits?.fullPedalBraking ?? ((vehicle.braking(speed)*track.venue.grip-coast)*track.pedalScale(vehicle))
        let pressure = clamp(min(-requested-coast,brakeRoom)/max(fullPedal,0.01))
        let throttle = clamp((min(available,requested)+coast)/max(power+coast,0.01))
        let pedals = Controls(gas:throttle > 0.08 ? throttle : 0,brake:pressure > 0.03 ? pressure : 0)
        let decel = pedals.brake*fullPedal
        return (pedals, min(available,pedals.gas*(power+coast)-coast)-decel-gravity[i])
    }

    public func pedals(at station: Float, speed: Float) -> Controls {
        let (i,f) = location(station)
        return demand(i,fraction:f,speed:max(0,speed)).pedals
    }

    /// Forecast the next few seconds assuming the indicated pedals are followed.
    /// Start partway through the occupied segment, using the driver's actual speed.
    public func forecast(at station: Float, speed: Float, tyreGrip: Float = 1) -> PedalForecast {
        let (first,fraction) = location(station)
        let count = min(track.count,512,Int(ceil(max(65,speed*5+12)/track.step)))
        var actions = [PedalAction]()
        actions.reserveCapacity(count)
        var paint = [Float](), lengths = [Float]()
        paint.reserveCapacity(count)
        lengths.reserveCapacity(count)
        let lead = clamp(speed*0.17+2,3,10)
        var ahead: Int?, metres: Float = 0
        var v = max(0,speed), now = Controls()
        for offset in 0..<count {
            let i = (first+offset)%track.count
            let f = offset == 0 ? fraction : 0
            let step = demand(i,fraction:f,speed:v,tread:clamp(tyreGrip,0.5,1))
            if offset == 0 { now = step.pedals }
            let action = PedalAction(step.pedals)
            actions.append(action)
            paint.append(step.pedals.gas-step.pedals.brake)
            lengths.append(distances[i]*(1-f))
            if ahead == nil && offset > 0 && metres <= lead+3 && action == .brake && now.brake == 0 {
                ahead = max(1,Int(metres.rounded()))
            }
            metres += lengths[offset]
            v = min(speedLimit,sqrt(max(0,v*v+2*step.acceleration*distances[i]*(1-f))))
        }
        // Ease towards reductions a few real metres upstream. Keep the peak
        // braking demand at its actual marker and bring power back progressively.
        var brakeIn = Float.infinity
        var onset: Float = 0
        for i in (1..<count).reversed() {
            if actions[i] == .brake {
                brakeIn = 0
                onset = paint[i]
            }
            let j = i-1
            brakeIn += lengths[j]
            paint[j] = min(paint[j],paint[i]+lengths[j]/lead)
            if actions[j] != .brake && brakeIn < lead {
                let w = clamp((lead-brakeIn)/(lead*0.7))
                paint[j] = lerp(paint[j],min(paint[j],onset*0.6),w*w*(3-2*w))
            }
        }
        for i in 1..<count {
            paint[i] = min(paint[i],paint[i-1]+lengths[i-1]/max(1,lead*0.55))
        }
        // Preview the first squeeze of throttle out of a coast without
        // washing out a brake request that the driver still needs to see.
        var j = 0, span: Float = 0
        for i in paint.indices {
            while j+1 < count && span < lead*0.65 { span += lengths[j]; j += 1 }
            if paint[i] >= 0 && paint[j] > paint[i] {
                paint[i] = lerp(paint[i],paint[j],0.36)
            }
            span -= lengths[i]
        }
        return PedalForecast(firstSegment:first,pedals:now,actions:actions,paintDemand:paint,brakeAhead:ahead)
    }
}
