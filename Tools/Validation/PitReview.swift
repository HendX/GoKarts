import SwiftUI
@testable import struct Apex.Scene
import simd
@testable import RacingCore
@testable import Apex

/// Host-only views with a staged rolling opponent or scripted pit approach.
/// These exercise the production overlays and CPU shader without a GPU.
@main enum PitReview {
    // Sweep a kart through the merge at 12 m/s while the player holds
    // throttle. A held button must neither creep into traffic nor select reverse.
    static func exerciseMerge(_ lap: Lap) {
        for axis: Float in [-0.3,0,0.3] {
            var race = SprintRace(lap,grid:[27,1],qualifying:true)
            let pits = race.pits!
            var d = Drive(lap)
            race.preparePlayer(&d)
            d.thumbstickSteering = true
            var held = false, resumed = false
            var largestStep: Float = 0
            for tick in 0..<1200 {
                let offset = -22+Float(tick)*0.1
                let section = lap.track.section(pits.exit+offset)
                race.entrants[0].dynamics = nil
                race.entrants[0].pose.point = section.point
                race.entrants[0].pose.station = wrap(pits.exit+offset,lap.track.length)
                race.entrants[0].pose.speed = 12
                race.time = Float(tick)/120
                let previous = d.pose.input.steering
                race.advancePlayer(&d,Controls(steering:axis,gas:1),dt:1/120,digital:false)
                if race.waitingForTraffic { held = true }
                if offset < 5 { precondition(d.inPitLane && !d.inReverse) }
                if !d.inPitLane {
                    largestStep = max(largestStep,abs(previous-d.pose.input.steering))
                    if lap.track.delta(pits.exit,d.pose.station) > 6 { resumed = true; break }
                }
            }
            print("Merge",lap.track.length,axis,held,resumed,d.impactCount,largestStep)
            precondition(held && resumed && d.impactCount == 0 && d.thumbstickSteering)
        }
    }

    static func session(_ course: Course) {
        let meeting = RaceMeeting.make(.grandPrix,opponents:7)
        let run = SoloRun(course:course,racing:true,laps:2,difficulty:.club,storage:nil,
                          grid:meeting.grid,timed:false,qualifying:true)
        // The pilot outputs rack angles. The moving merge check covers sticks separately.
        run.drive.thumbstickSteering = false
        for _ in 0..<32400 {
            guard let field = run.field, field.playerFinish == nil else { break }
            let d = run.drive
            let turn = field.returnBy != nil ? field.pits?.approach(d) : nil
            let command = d.inPitLane && d.awaitingTimingLine ? Controls(gas:1) :
                turn ?? ReviewPilot.command(d,field,traffic:false,pace:0.70)
            run.advance(1/60,input:command)
        }
        for _ in 0..<130 { if run.resolveMeeting(meeting) != nil { break } }
        let field = run.field!
        print("Session",course.lap.track.length,field.playerFinish as Any,field.missedReturn,
              run.drive.best as Any,field.entrants.filter { $0.returned }.count)
        precondition(field.playerFinish != nil && !field.missedReturn && run.drive.best != nil)
        precondition(field.entrants.allSatisfy { $0.returned && $0.dynamics?.laps == 2 })
    }

    @MainActor static func main() throws {
        let output = URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        try FileManager.default.createDirectory(at:output,withIntermediateDirectories:true)
        func save(_ scene: Scene,_ key: String,_ overlay: some View) throws {
            let frame = Image(decorative:scene.preview(1000,700),scale:1)
                .overlay { overlay }.foregroundStyle(Color.white).preferredColorScheme(.dark)
            let image = NSBitmapImageRep(cgImage:ImageRenderer(content:frame).cgImage!)
            try image.representation(using:.png,properties:[:])!.write(to:output.appendingPathComponent(key+".png"))
        }
        let hall = Course(track:Circuit(.hindmarsh),.electric,versus:.electric,previewOnly:true)
        var car = hall.lap.pose(at:0)
        car.point = hall.lap.track.section(0).point
        car.forward = hall.lap.track.section(0).forward
        var scene = Scene(course:hall,pose:car,camera:.driver,guide:false,compare:false,motion:Motion(),running:true)
        var peer = SprintRace(hall.lap).entrants[0]
        peer.dynamics = nil
        peer.pose = car
        for (name,along,side) in [("side",Float(0),Float(-1.7)),("quarter",-2,-1.7),("following",-5,0)] {
            peer.pose.point += car.forward*along+left(car.forward)*side
            scene.racers = [peer]
            try save(scene,name,SideWarnings(scene:scene,velocity:.zero,scale:1))
            if name == "quarter" {
                var rear = scene
                rear.lookingBack = true
                rear.rearTurn = 1
                try save(rear,"straight",EmptyView())
                rear.rearAim = SideTraffic.checkTarget([peer],from:car,track:hall.lap.track,retain:nil)!.angle
                try save(rear,"targeted",EmptyView())
            }
            peer.pose = car
        }
        scene.racers = []
        scene = Scene(course:hall,pose:car,camera:.chase,guide:false,compare:false,motion:Motion(),running:true)
        scene.appearance = DriverLook(glow:.ice)
        try save(scene,"day",EmptyView())
        scene.nightLighting = true
        try save(scene,"night",EmptyView())

        for (name,track,vehicle) in [("port",Circuit(world:.portElliot),WorldCircuit.portElliot.kart),
                                     ("grid",Circuit(world:.nuriootpa),.two),
                                     ("monarto",Circuit(kartLayout:.monartoA),.two)] {
            let c = Course(track:track,vehicle,versus:vehicle,previewOnly:true)
            exerciseMerge(c.lap)
            if CommandLine.arguments.contains("--sessions") { session(c) }
            var race = SprintRace(c.lap,format:.laps(1),grid:[27,1],qualifying:true)
            race.countdown = 0
            let pits = race.pits!
            var d = Drive(c.lap)
            race.preparePlayer(&d)
            d.thumbstickSteering = true
            let trial = TimeTrial(d,pace:.solo,race:true)
            func shot(_ step: String) throws {
                let view = Scene(course:c,pose:d.pose,camera:.driver,guide:false,compare:false,motion:d.motion,running:true,racers:race.entrants)
                let header = RaceHeader(race:race,drive:d,trial:trial,driver:"You",position:1,fieldSize:2,finished:false,qualifying:true)
                try save(view,name+step,header.padding(20).frame(maxHeight:.infinity,alignment:.top))
            }
            race.entrants[0].sync(Drive(rolling:c.lap,at:pits.exit-8))
            for _ in 0..<30 { race.advancePlayer(&d,Controls(gas:1),dt:1/120,digital:false) }
            precondition(race.waitingForTraffic)
            try shot("hold")
            race.entrants[0].sync(Drive(rolling:c.lap,at:pits.exit+14))
            for _ in 0..<900 {
                race.advancePlayer(&d,Controls(gas:1),dt:1/120,digital:false)
                if !d.inPitLane { break }
            }
            precondition(!d.inPitLane && d.impactCount == 0)
            try shot("merge")
            d = Drive(trialApproach:c.lap,at:pits.entry-14,speed:7)
            for _ in 0..<900 {
                guard let input = pits.approach(d) else { break }
                d.advance(1/120,input,digital:false)
                if pits.returned(d) { break }
            }
            precondition(pits.returned(d) && d.impactCount == 0)
            try save(Scene(course:c,pose:d.pose,camera:.driver,guide:false,compare:false,motion:d.motion),name+"return",EmptyView())
        }
    }
}
