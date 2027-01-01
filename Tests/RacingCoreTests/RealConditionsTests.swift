import XCTest
import simd
@testable import RacingCore
@testable import Apex

final class RealConditionsTests: XCTestCase {
    func testPublishedCourseDimensionsAndRentalLimits() {
        let p1 = Circuit(.hindmarsh)
        XCTAssertEqual(p1.length,300,accuracy:0.1)
        XCTAssertEqual(p1.width,5.5,accuracy:0.01)
        XCTAssertEqual(p1.corners.count,13)
        XCTAssertEqual(Vehicle.electric.wheelbase,1.070,accuracy:0.001)
        XCTAssertEqual(p1.speedLimit(.electric)*3.6,50,accuracy:0.01)
        let routes: [(KartLayout,Float)] = [(.monartoA,1020),(.monartoB,840),(.monartoC,780),(.monartoD,580),
                                           (.bendSprint,440),(.bendChallenge,680),(.bendGP,1172)]
        for (layout,metres) in routes {
            for reverse in layout.venue == .monarto ? [true,false] : [false] {
                let track = Circuit(kartLayout:layout,anticlockwise:reverse)
                let perimeter = track.road.indices.reduce(Float(0)) {
                    $0+distance(track.road[$1].point,track.road[track.index($1+1)].point)
                }
                XCTAssertEqual(perimeter,metres,accuracy:0.25,track.name)
            }
        }
        XCTAssertEqual(Circuit(kartLayout:.bendGP).speedLimit(.rt8)*3.6,70,accuracy:0.01)
    }

    func testP1ElectricAgainstOnboardTiming() throws {
        let benchmark = P1Benchmark()
        let runs = benchmark.drivenLaps()
        XCTAssertEqual(runs.count,3)
        let flying = try XCTUnwrap(runs.last)
        XCTAssertTrue(runs.allSatisfy(\.clean))
        XCTAssertLessThanOrEqual(flying.maximum,50.01)
        // Calibration target: one second around the filmed session median.
        // The other session's best supplies an independent pace comparison.
        XCTAssertEqual(flying.time,27.396,accuracy:1)
        XCTAssertEqual(benchmark.lap.duration,25.777,accuracy:1)
        XCTAssertGreaterThan(flying.time,20.226)
    }

    func testRT8AccelerationIsWithinTheHondaCrankshaftEnvelope() {
        let kart = Vehicle.rt8, mass: Float = 225, efficiency: Float = 0.88
        let top: Float = 70/3.6
        let radiansPerMetre = 3600*(2*Float.pi/60)/top
        for speed in stride(from:Float(1),through:top-0.7,by:0.25) {
            let resistance = 0.015*9.80665*mass+0.5*1.20*0.55*speed*speed
            let force = mass*kart.power(speed)+resistance
            XCTAssertLessThanOrEqual(force*speed/efficiency,8701)
            XCTAssertLessThanOrEqual(force/(efficiency*radiansPerMetre),26.51)
        }
        XCTAssertGreaterThan(kart.power(1),1.5)
        XCTAssertGreaterThan(kart.power(8),kart.power(18))
        XCTAssertEqual(kart.kartRPM(speed:top,throttle:1) ?? 0,3600,accuracy:1)
        XCTAssertEqual(kart.power(top),0)
    }

    private func stop(_ conditions: TrackConditions, speed: Float = 16, frame: Float = 1/120) -> Drive {
        var track = Circuit(kartLayout:.monartoA)
        track.conditions = conditions
        let lap = Lap(track,.rt8)
        var start = lap.pose(at:0)
        start.point = track.section(0).point
        start.forward = track.section(0).forward
        var drive = Drive(lap,start:start,speed:speed)
        for _ in 0..<Int(12/frame) {
            drive.advance(frame,Controls(brake:1),digital:false)
            if drive.pose.speed < 0.05 { break }
        }
        XCTAssertLessThan(drive.pose.speed,0.05)
        XCTAssertFalse(drive.touchedWall)
        XCTAssertEqual(drive.verge,0)
        return drive
    }

    func testSameKartAndBrakeInputStopDifferentlyOnWaterAndRainTyres() {
        let dry = stop(.init()), damp = stop(.init(.damp)), slick = stop(.init(.wet)), wet = stop(.init(.wet,tyres:.rain))
        let a = dry.motion.wheelTravel, b = damp.motion.wheelTravel, c = slick.motion.wheelTravel, d = wet.motion.wheelTravel
        XCTAssertLessThan(a,b)
        XCTAssertLessThan(b,c)
        XCTAssertGreaterThan(c,d*1.25)
        XCTAssertGreaterThan(d,a)
        XCTAssertLessThan(a,30)
        XCTAssertGreaterThan(a,16*16/(2*9.81))
        XCTAssertGreaterThan(slick.rearTread.wear,slick.frontTread.wear)
        XCTAssertGreaterThan(slick.rearTread.temperature,slick.frontTread.temperature)
        XCTAssertEqual(stop(.init(.wet),frame:1/30).motion.wheelTravel,c,accuracy:0.08)
        let half = stop(.init(),speed:8).motion.wheelTravel
        XCTAssertEqual(a/half,4,accuracy:0.5)
        print(String(format:"RT8 57.6 km/h to rest, flat asphalt. Dry slick %.2f m, damp slick %.2f m, wet slick %.2f m, wet rain %.2f m.",a,b,c,d))
    }

    func testWetCornersLoseSpeedAndWetPaintLosesMoreGripThanAsphalt() {
        var track = Circuit(kartLayout:.bendGP)
        let dry = Lap(track,.rt8)
        track.conditions = .init(.wet)
        let slick = Lap(track,.rt8)
        track.conditions = .init(.wet,tyres:.rain)
        let rain = Lap(track,.rt8)
        XCTAssertGreaterThan(slick.duration,rain.duration)
        XCTAssertGreaterThan(rain.duration,dry.duration)
        let apex = track.corners.min { $0.radius < $1.radius }!.apex
        XCTAssertLessThan(slick.pose(at:apex).speed,rain.pose(at:apex).speed)
        XCTAssertLessThan(rain.pose(at:apex).speed,dry.pose(at:apex).speed)
        let wetPaint = track.conditions.contactGrip(paint:1,grass:0)
        XCTAssertLessThan(wetPaint,TrackConditions().contactGrip(paint:1,grass:0))
        XCTAssertLessThan(wetPaint,track.conditions.contactGrip(paint:0,grass:0))
        XCTAssertGreaterThan(track.conditions.contactGrip(paint:0,grass:0,cleanAsphalt:1),
                             track.conditions.contactGrip(paint:0,grass:0,cleanAsphalt:0))
        XCTAssertEqual(TrackConditions().contactGrip(paint:0,grass:0,cleanAsphalt:1),1)
    }

    func testScrubHeatsAndWearsTyresWhileStationaryTyresCool() {
        let surface = TrackConditions()
        var slick = TreadState(vehicle:.two,conditions:surface,rolling:true,used:false)
        var rolling = slick
        var hard = TreadState(vehicle:.rt8,conditions:surface,rolling:true,used:false)
        let free = TyreState()
        let scrub = TyreState(slip:0.19,load:0.50,stiffness:24,limit:5,request:3,capacity:4,canLock:false)
        for _ in 0..<7200 {
            slick.advance(axle:scrub,speed:18,spin:false,conditions:surface,dt:1/60)
            hard.advance(axle:scrub,speed:18,spin:false,conditions:surface,dt:1/60)
            rolling.advance(axle:free,speed:18,spin:false,conditions:surface,dt:1/60)
        }
        XCTAssertGreaterThan(slick.wear,rolling.wear*3)
        XCTAssertGreaterThan(slick.wear,hard.wear)
        XCTAssertGreaterThan(slick.temperature,rolling.temperature+5)
        let used = slick.wear, hot = slick.temperature
        for _ in 0..<600 { slick.advance(axle:free,speed:0,spin:false,conditions:surface,dt:1) }
        XCTAssertEqual(slick.wear,used)
        XCTAssertLessThan(slick.temperature,hot)
        XCTAssertGreaterThanOrEqual(slick.temperature,surface.weather.pavementC)
    }

    func testWheelRackAndWalkingSpeedTurnRadiusInBothDirections() {
        let vehicle = Vehicle.rt8, track = Circuit(kartLayout:.bendGP)
        let lap = Lap(track,vehicle), halfTrack: Float = 0.54
        for sign: Float in [-1,1] {
            let rack: Float = sign*0.24
            let inside = vehicle.frontWheelAngle(rack:rack,offset:sign*halfTrack)
            let outside = vehicle.frontWheelAngle(rack:rack,offset:-sign*halfTrack)
            XCTAssertGreaterThan(abs(inside),abs(outside))
            XCTAssertEqual(1/abs(tan(outside))-1/abs(tan(inside)),2*halfTrack/vehicle.wheelbase,accuracy:0.0001)
            var d = Drive(lap,start:lap.pose(at:0),speed:1.7)
            d.directWheel = true
            d.advance(1/120,Controls(steering:rack/0.46),digital:false)
            XCTAssertEqual(d.motion.roadAngle,rack,accuracy:0.0001)
            XCTAssertEqual(d.yawRate,-1.7*tan(rack)/vehicle.wheelbase,accuracy:0.006)
            XCTAssertEqual(d.pose.speed/abs(d.yawRate),vehicle.wheelbase/abs(tan(rack)),accuracy:0.06)
        }
    }

    func testUsedTyresReduceAvailableForceAndAbrasionStaysBounded() {
        let wet = TrackConditions(.wet,tyres:.rain)
        let fresh = TreadState(vehicle:.formula,conditions:wet,rolling:true,used:false)
        var used = TreadState(vehicle:.formula,conditions:wet,rolling:true,used:true)
        XCTAssertEqual(fresh.temperature,used.temperature)
        XCTAssertLessThan(used.grip,fresh.grip)
        let locked = TyreState(slip:0.3,load:0.45,stiffness:32,limit:7,request:-18,capacity:9,canLock:true)
        for _ in 0..<24000 {
            used.advance(axle:locked,speed:55,spin:false,conditions:wet,dt:1/60)
        }
        XCTAssertEqual(used.wear,1)
        XCTAssertTrue(used.temperature.isFinite)
        XCTAssertGreaterThan(used.temperature,fresh.temperature)
        XCTAssertLessThan(used.grip,fresh.grip)
        XCTAssertGreaterThan(used.grip,0)
    }

    func testP1AntiGasBrakeCutsMotorAndBrakesRearAxle() {
        let lap = Lap(Circuit(.hindmarsh),.electric)
        var d = Drive(lap,start:lap.pose(at:0),speed:9)
        d.advance(0.1,Controls(gas:1),digital:false)
        XCTAssertGreaterThan(d.pose.input.gas,0.8)
        d.advance(0.1,Controls(gas:1,brake:0.8),digital:false)
        XCTAssertGreaterThan(d.pose.input.gas,0.99)
        XCTAssertEqual(d.pose.input.driveThrottle(for:.electric),0)
        XCTAssertLessThan(d.rearTyres.longitudinal,0)
        XCTAssertEqual(d.frontTyres.longitudinal,0,accuracy:0.0001)
    }

    func testGarageAppliesOutdoorConditionsAndSeparatesTimingRecords() {
        let s = Session.mainMenu(storage:nil)
        s.chooseMode(.trial)
        s.pickTrack(.layout(.bendSprint))
        s.enterGarage()
        s.chooseWeather(.wet)
        XCTAssertEqual(s.eventConditions.tyres,.rain)
        s.eventConditions.tyres = .slick
        s.startEvent()
        XCTAssertEqual(s.drive.lap.track.conditions,.init(.wet))
        let wetKey = s.trial.lap.track.timingLayout
        let initialTread = s.drive.frontTread
        s.advanceDrive(0.75,Controls(),digital:false)
        s.restartEvent()
        XCTAssertEqual(s.drive.frontTread.temperature,initialTread.temperature)
        XCTAssertEqual(s.drive.frontTread.wear,initialTread.wear)
        XCTAssertEqual(s.trial.lap.track.timingLayout,wetKey)
        XCTAssertEqual(s.drive.frontTread.temperature,Drive(rolling:s.course.lap,at:s.drive.pose.station).frontTread.temperature,accuracy:1)
        XCTAssertLessThan(s.drive.frontTread.wear,0.0001)
        var dry = s.track
        dry.conditions = TrackConditions()
        XCTAssertNotEqual(dry.timingLayout,wetKey)
        dry.conditions = .init(.wet,tyres:.rain)
        XCTAssertNotEqual(dry.timingLayout,wetKey)
        s.leaveEvent()
        s.chooseMode(.trial)
        s.pickTrack(.kart(.hindmarsh))
        s.enterGarage()
        s.startEvent()
        XCTAssertEqual(s.track.conditions,TrackConditions())
        XCTAssertEqual(s.drive.frontTread.temperature,Drive(rolling:s.course.lap,at:s.drive.pose.station).frontTread.temperature,accuracy:1)
    }

    func testGarageTimeAndWeatherReachBothPlayersAndResetOnRestart() throws {
        let s = Session.mainMenu(storage:nil)
        s.padCount = 2
        s.chooseMode(.duel)
        s.pickTrack(.world(.pooraka))
        s.enterGarage()
        s.eventConditions.timeOfDay = .dusk
        s.chooseWeather(.showers)
        let expected = TrackConditions(.showers,tyres:.rain,timeOfDay:.dusk)
        XCTAssertEqual(s.eventConditions,expected)
        s.startEvent()
        let p2 = try XCTUnwrap(s.second)
        XCTAssertEqual(p2.drive.lap.track.conditions,expected)
        XCTAssertEqual(s.drive.frontTread.temperature,expected.pavementC,accuracy:0.001)
        s.advanceDrive(0.1,Controls(),digital:false)
        let light = s.drivingScene.frame(1.6).lighting
        XCTAssertEqual(light.tint,s.secondScene(p2).frame(1.6).lighting.tint)
        XCTAssertEqual(light.tint.w,0.1,accuracy:0.001)
        s.pauseMenu()
        s.advanceDrive(0.1,Controls(),digital:false)
        XCTAssertEqual(s.weatherElapsed,0.1,accuracy:0.001)
        s.restartEvent()
        XCTAssertEqual(s.weatherElapsed,0)
        XCTAssertEqual(s.track.conditions,expected)
    }

    func testDaytimeRecordsRetainTheirKeysAndDifferentConditionsStaySeparate() {
        var track = Circuit(.saltpan)
        XCTAssertEqual(track.timingLayout,track.name)
        track.conditions = .init(.wet,tyres:.rain)
        XCTAssertEqual(track.timingLayout,track.name+".Wet.Wets")
        var keys = Set<String>()
        for time in TimeOfDay.allCases {
            for weather in TrackWeather.allCases {
                for tyres in TyreFitment.allCases {
                    track.conditions = .init(weather,tyres:tyres,timeOfDay:time)
                    XCTAssertTrue(keys.insert(track.timingLayout).inserted)
                }
            }
        }
        XCTAssertLessThan(TrackConditions(timeOfDay:.morning).pavementC,TrackConditions().pavementC)
        XCTAssertLessThan(TrackConditions(timeOfDay:.dusk).pavementC,TrackConditions().pavementC)
    }

    func testRainIsVisibleInDrivingViewAndLeavesIndoorAndMapViewsClear() throws {
        let s = Session.mainMenu(storage:nil)
        s.chooseMode(.trial)
        s.pickTrack(.world(.pooraka))
        s.enterGarage()
        s.startEvent()
        s.camera = .driver
        var scene = s.drivingScene
        func pixels(_ view: Scene) throws -> Data {
            try XCTUnwrap(view.preview(240,144).dataProvider?.data) as Data
        }
        scene.previewConditions = .init(.damp)
        XCTAssertTrue(RainField.drops(scene.frame(1.6)).isEmpty)
        scene.previewConditions = .init(.wet,tyres:.rain,timeOfDay:.dusk)
        let wet = scene.frame(1.6)
        XCTAssertEqual(wet.surface.w,1)
        XCTAssertFalse(RainField.drops(wet).isEmpty)
        let before = try pixels(scene)
        scene.weatherTime = 0.15
        XCTAssertNotEqual(try pixels(scene),before)
        s.camera = .map
        var overhead = s.drivingScene
        overhead.previewConditions = scene.previewConditions
        XCTAssertTrue(RainField.drops(overhead.frame(1.6)).isEmpty)
        s.leaveEvent()
        s.chooseMode(.trial)
        s.pickTrack(.kart(.hindmarsh))
        s.enterGarage()
        s.startEvent()
        var indoor = s.drivingScene
        indoor.previewConditions = scene.previewConditions
        XCTAssertEqual(indoor.frame(1.6).surface.w,0)
        XCTAssertTrue(RainField.drops(indoor.frame(1.6)).isEmpty)
        XCTAssertEqual(indoor.frame(1.6).lighting.sun,OutdoorLighting(.init(),seconds:0).sun)
    }

    func testShowersChangeCoverAndRainfallWhileKeepingTheSurfaceWet() {
        let c = TrackConditions(.showers,tyres:.rain,timeOfDay:.morning)
        let clearSpell = OutdoorLighting(c,seconds:0), shower = OutdoorLighting(c,seconds:46)
        XCTAssertEqual(clearSpell.zenith.w,0)
        XCTAssertGreaterThan(shower.zenith.w,0.80)
        XCTAssertGreaterThan(shower.horizon.w,clearSpell.horizon.w)
        XCTAssertLessThan(shower.sun.w,clearSpell.sun.w)
        XCTAssertEqual(TrackWeather.showers.rainfall(at:92),0)
        XCTAssertEqual(c.surfaceGrip,TrackConditions(.wet,tyres:.rain).surfaceGrip)
        XCTAssertLessThan(OutdoorLighting(.init(timeOfDay:.dusk),seconds:0).sun.x,0)
        XCTAssertGreaterThan(clearSpell.sun.x,0)
        // Lighting.h ViewState packs 13 camera/lighting vectors, two rails,
        // eight underbody vectors and eight brake vectors, two optical controls and four emitter pairs.
        XCTAssertEqual(MemoryLayout<Frame>.offset(of:\.railLeft),13*MemoryLayout<Q>.stride)
        XCTAssertEqual(MemoryLayout<Frame>.offset(of:\.glow),15*MemoryLayout<Q>.stride)
        XCTAssertEqual(MemoryLayout<Frame>.offset(of:\.brakes),23*MemoryLayout<Q>.stride)
        XCTAssertEqual(MemoryLayout<Frame>.stride,41*MemoryLayout<Q>.stride)
    }
}

extension RealConditionsTests {
    func testP1SmallSlideThroughTheSameGate() {
        let lap = Lap(Circuit(.hindmarsh),.electric)
        func run(_ index: Int,_ pulse: Float) -> (time:Float, speed:Float, squeak:Float, brush:Bool) {
            let corner = lap.track.corners[index], start = corner.apex-7
            var d = Drive(rolling:lap,at:start), sound: Float = 0
            let dt: Float = 1/120, gate: Float = 14
            for i in 0..<500 {
                let p = d.pose, look = clamp(p.speed*0.29,2.3,5)
                let target = lap.pose(at:p.station+look).point-p.point
                let angle = atan(2*lap.vehicle.wheelbase*dot(target,left(p.forward))/max(1,length_squared(target)))
                let extra = (14..<40).contains(i) ? pulse : 0
                d.advance(dt,Controls(steering:-angle/0.46-extra*corner.sign,gas:0.52),digital:false)
                if (14..<48).contains(i) { sound += d.tyreNoise*dt }
                let a = lap.track.delta(start,p.station), b = lap.track.delta(start,d.pose.station)
                if b >= gate {
                    return ((Float(i)+(gate-a)/(b-a))*dt,d.pose.speed,sound,d.touchedWall)
                }
            }
            XCTFail("Failed to reach exit gate")
            return (.infinity,0,0,true)
        }
        // P1 T5, same rollout and throttle. Add 16% more steering lock
        // for 217 ms, then follow the clean driver's exit target again.
        let clean = run(4,0), slide = run(4,0.16)
        XCTAssertFalse(clean.brush || slide.brush)
        XCTAssertGreaterThan(slide.time-clean.time,0.005)
        XCTAssertGreaterThan(clean.speed-slide.speed,0.04)
        XCTAssertLessThan(clean.speed-slide.speed,0.35)
        XCTAssertGreaterThan(slide.squeak,clean.squeak*1.35)
    }

    func testLightGlanceAndHardStrikeUseDifferentTimingEligibility() {
        let lap = Lap(Circuit(.hindmarsh),.electric), s: Float = 4
        let road = lap.track.section(s), outward = left(road.forward)
        func contact(angle: Float) -> Drive {
            var p = lap.pose(at:s)
            p.point = road.across(lap.track.wallOffset-0.70)
            p.forward = road.forward*cos(angle)+outward*sin(angle)
            var d = Drive(lap,start:p,speed:8)
            d.advance(1/120,Controls(),digital:false)
            return d
        }
        let brush = contact(angle:0.035), hit = contact(angle:0.35)
        XCTAssertTrue(brush.touchedWall)
        XCTAssertTrue(brush.contactSectors.isEmpty)
        XCTAssertTrue(hit.touchedWall)
        XCTAssertFalse(hit.contactSectors.isEmpty)
    }

    func testWetGuideKeepsTheDryGrooveFixedWhenSeekingGrip() {
        var track = Circuit(world:.granja)
        let dry = Lap(track,.two)
        track.conditions = .init(.wet,tyres:.rain)
        let wet = Lap(track,.two), old = wet.dryRouteInCurrentConditions
        XCTAssertEqual(wet.dryGroove,dry.dryGroove)
        XCTAssertLessThan(wet.duration,old.duration-0.01)
        XCTAssertGreaterThan(wet.duration,dry.duration)
        let shift = zip(wet.samples,old.samples).map { distance($0.point,$1.point) }.max() ?? 0
        XCTAssertGreaterThan(shift,0.25)
        for (i,p) in wet.samples.enumerated() {
            XCTAssertLessThanOrEqual(distance(p.point,track.road[i].point),track.width(at:p.station)/2-wet.vehicle.clearance+0.001)
        }
    }
}
