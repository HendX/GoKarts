import AppKit
import GameController
import RacingCore
import simd

/// Controller discovery order may change when either pad reconnects.
struct ControllerSeats<ID: Hashable> {
    private(set) var seats: [ID?] = [nil,nil]
    mutating func update(_ connected: [ID]) {
        seats = seats.map { id in id.flatMap { connected.contains($0) ? $0 : nil } }
        for id in connected where !seats.contains(id) {
            guard let slot = seats.firstIndex(of:nil) else { break }
            seats[slot] = id
        }
    }
}

struct LocalDriver {
    var drive: Drive
    var camera: Camera
    let timing: TimeTrial
    var lookingBack = false
    var finish: Float?
    var cooldown: CooldownKart?
    var visiblePose: Pose { cooldown?.pose ?? drive.pose }
    var distance: Float { Float(drive.laps)*drive.lap.track.length+(finish == nil ? drive.distanceRun : 0) }
}

extension Session {
    var padRumbleDrives: (first: Drive?, second: Drive?) {
        guard rumbleStrength != .off, source == .gamepad, menu.isEmpty, !settings, panel == nil else { return (nil,nil) }
        if let lab { return (lab.active && !lab.run.isDemo ? lab.run.drive : nil,nil) }
        guard playing, driving, !(runInRemaining > 0 && drive.awaitingTimingLine), raceEvent?.countdown ?? 0 <= 0 else { return (nil,nil) }
        let first = raceEvent?.playerFinish == nil && !drive.retired ? drive : nil
        let other = second.flatMap { $0.finish == nil && !$0.drive.retired ? $0.drive : nil }
        return (first,other)
    }
    func stopPadRumble() {
        firstRumble.disconnect()
        secondRumble.disconnect()
    }
    var enoughControllers: Bool { padCount == 2 }
    var racingField: [RaceEntry] {
        if eventMode == .online { return online.seats.compactMap { online.peers[$0] }.filter { !$0.disconnected }.compactMap(\.entry) }
        if let second { return [humanEntry(second.drive,number:28,pose:second.visiblePose)] }
        return raceEvent?.visibleEntrants ?? trialField?.entrants ?? []
    }
    func humanEntry(_ car: Drive,number: Int,pose: Pose) -> RaceEntry {
        RaceEntry(number:number,name:"Player "+String(number-26),
                  paint:OnlineRace.paints[number-27],pace:1,lane:0,distance:car.distanceRun,speed:pose.speed,pose:pose,motion:car.motion)
    }
    func secondScene(_ player: LocalDriver, forecast: PedalForecast? = nil) -> Scene {
        var view = Scene(course:course,pose:player.visiblePose,camera:player.finish == nil ? player.camera : .chase,guide:player.finish == nil && !player.drive.inPitLane && guide,compare:false,motion:player.cooldown.map { course.lap.motion(at:$0.pose.station) } ?? player.drive.motion,
              livePedals:forecast,driverNumber:28,driverPaint:rgb(0x47bcec),running:playing || player.finish != nil,
              racers:[humanEntry(drive,number:27,pose:pose)],trackside:player.finish != nil,lookingBack:player.finish == nil && player.lookingBack,timingScreenData:TimingScreenData(player.drive,player.timing),lapElapsed:player.drive.elapsed,weatherTime:weatherElapsed,emission:WheelEmission(player.drive),driverLens:driverLens,startLights:raceEvent?.startLights)
        sampleKarts(&view,local:player.drive,other:drive)
        return view
    }

    // In local races the clock remainder belongs to the field. Both windows
    // must draw each driver at the same instant. Online peers are already
    // sampled on their own network timeline.
    func sampleKarts(_ view: inout Scene, local: Drive, other: Drive?) {
        guard fixedRaceClock, !view.trackside, drill == nil, practice == nil else { return }
        let fraction = raceEvent?.displayFraction ?? local.displayFraction
        guard fraction > 0.0001 else { return }
        (view.pose,view.motion) = local.presentation(at:fraction)
        if view.ghost != nil { view.ghost = trial.ghost(local.elapsed+fraction/120) }
        for i in view.racers.indices where view.racers[i].finish == nil {
            if other != nil {
                let finished = view.racers[i].number == 27 ? raceEvent?.playerFinish : second?.finish
                if finished != nil { continue }
            }
            guard let car = other ?? view.racers[i].dynamics else { continue }
            let sample = car.presentation(at:fraction)
            view.racers[i].pose = sample.pose
            view.racers[i].motion = sample.motion
        }
    }

    func primaryControllerChanged(lostDriver: Bool) {
        guard source == .gamepad, eventMode != .online, second == nil else { return }
        if lostDriver {
            stopPadRumble()
            nextRoundQueued = false
            if playing && menu.isEmpty && eventMode != nil { pauseMenu() }
        }
    }

    // A fresh install has no driving profile. A connected pad must also
    // work if the player used a mouse to launch the race.
    func updateDefaultPad(connected: Bool) {
        guard second == nil, !menu.isEmpty, menu.first == .home,
              source == .keyboard || source == .gamepad,
              trial.storage?.string(forKey:"apex.input") == nil else { return }
        let next: Source = connected ? .gamepad : .keyboard
        if source != next { chooseInput(next,persist:false) }
    }

    func pollControllers(time: Double,dt: Float) {
        let devices = GCController.controllers().filter { $0.extendedGamepad != nil }
        let previousDriver = seats.seats[0]
        seats.update(devices.map(ObjectIdentifier.init))
        if previousDriver != seats.seats[0] {
            primaryControllerChanged(lostDriver:previousDriver != nil)
        }
        func pad(_ i: Int) -> GCExtendedGamepad? {
            devices.first { ObjectIdentifier($0) == seats.seats[i] }?.extendedGamepad
        }
        let first = pad(0), next = pad(1)
        if eventMode == .duel {
            if first?.controller?.playerIndex != .index1 { first?.controller?.playerIndex = .index1 }
            if next?.controller?.playerIndex != .index2 { next?.controller?.playerIndex = .index2 }
        }
        if previousDriver != seats.seats[0] {
            updateDefaultPad(connected:first != nil)
        }
        #if DEBUG
        if lastPadReport != true || previousDriver != seats.seats[0] {
            lastPadReport = true
            NSLog("[Drive] controllers %d · primary %@ · driving input %@",devices.count,
                  first?.controller?.vendorName ?? "none",source.rawValue)
        }
        #endif
        firstPad = first
        secondPad = next
        if padCount != min(2,devices.count) { padCount = min(2,devices.count) }
        let state = next.map { PadState($0) } ?? PadState()
        defer { lastSecondPad = state }
        if second != nil && !enoughControllers && playing { pauseMenu() }
        var primary = first.map { PadState($0,stickNavigation:!(settings && source == .gamepad)) } ?? PadState()
        if previousDriver != seats.seats[0], first != nil {
            // A held while reconnecting must not accept Resume or Retry.
            previousPad = primary
            nav.waitForNewDirection(primary)
        }
        let garageInput = studioCommand != nil && (primary.lt || primary.rt || primary.left || primary.right || primary.downshift || primary.upshift)
        if garageInput || primary.confirm || primary.back || primary.menu || max(abs(primary.x),abs(primary.y)) > 0.55 {
            nav.wheelHints = false
        }
        var fromWheel = false
        if NSApp?.isActive == true && (source == .usb || !menu.isEmpty || settings || panel != nil) {
            let wheel = usb.menuButtons.nextFrame()
            fromWheel = wheel.confirm || (studioCommand != nil && wheel.menu)
            if wheel.x != 0 || wheel.y != 0 || wheel.confirm || wheel.back || wheel.menu {
                nav.wheelHints = true
            }
            if wheel.x != 0 { primary.x = wheel.x }
            if wheel.y != 0 { primary.y = wheel.y }
            primary.confirm = primary.confirm || wheel.confirm
            primary.back = primary.back || wheel.back
            primary.menu = primary.menu || wheel.menu
        } else { usb.menuButtons.discardPending() }
        handlePad(primary,time:time,dt:dt,wheelConfirm:fromWheel)
        guard second != nil else { return }
        secondInput = Self.controls(next)
        if state.menu && !lastSecondPad.menu && first?.buttonMenu.isPressed != true {
            if menu == [.pause] { resumeEvent() } else if menu.isEmpty { pauseMenu() }
        }
        guard second?.finish == nil else { secondInput = Controls(); secondLean = 0; return }
        if state.view && !lastSecondPad.view, menu.isEmpty, let current = second?.camera,
           let index = Camera.allCases.firstIndex(of:current) {
            second?.camera = Camera.allCases[(index+1)%Camera.allCases.count]
        }
        if menu.isEmpty, let speed = second?.drive.pose.speed, vehicle == .formula {
            let step = state.upshift && !lastSecondPad.upshift ? 1 : state.downshift && !lastSecondPad.downshift ? -1 : 0
            if step != 0 { second?.drive.formula?.shift(step,speed:speed) }
        }
        let behind = menu.isEmpty && state.back
        if second?.lookingBack != behind { second?.lookingBack = behind }
        if state.left == state.right { secondLean = 0 }
        else {
            let sign: Float = state.right ? 1 : -1
            secondLean = sign*min(1,max(0,sign*secondLean)+dt/0.7)
        }
    }
    static func pedalTravel(_ raw: Float) -> Float {
        let deadZone: Float = 0.02
        return clamp((raw-deadZone)/(1-deadZone))
    }
    static func controls(_ pad: GCExtendedGamepad?) -> Controls {
        Controls(steering:pad?.leftThumbstick.xAxis.value ?? 0,gas:pedalTravel(pad?.rightTrigger.value ?? 0),brake:pedalTravel(pad?.leftTrigger.value ?? 0))
    }

    func stepRace(_ dt: Float, input: Controls, digital: Bool) {
        guard var race = raceEvent else { return }
        let fixed = fixedRaceClock
        let endTime = fixed ? Float(race.greenTicks)/120 : race.time+dt
        var primary = drive, other = second
        let count = fixed ? Int((dt*120).rounded()) : max(1,Int(ceil(dt*120)))
        let tick: Float = fixed ? 1/120 : dt/Float(count)
        if other != nil {
            other?.drive.stickResponse = stickResponse
            if let driver = second { other?.drive.leanInput = leanCommand(for:driver.drive,manual:secondLean) }
            other?.drive.realisticDamage = formulaDamage
        }
        for i in 0..<count {
            if fixed { race.time = Float(race.greenTicks-count+i)/120 }
            race.advance(tick,player:race.playerFinish == nil && !primary.inPitLane ? primary.pose : nil,playerVelocity:primary.velocity,pitPlayer:primary.inPitLane ? primary.pose : nil)
            if fixed { race.time = Float(race.greenTicks-count+i+1)/120 }
            let previous = primary.laps
            let priorDistance = Float(previous)*race.lap.track.length + primary.distanceRun
            if race.playerFinish == nil && !primary.retired { race.advancePlayer(&primary,input,dt:tick,digital:digital) }
            if var rival = other {
                let otherLaps = rival.drive.laps
                if rival.finish != nil { rival.cooldown?.advance(tick,lap:race.lap) }
                else if !rival.drive.retired { rival.drive.advance(tick,secondInput,digital:false) }
                if race.playerFinish == nil, rival.finish == nil, let c = CarContact(primary.pose,velocity:primary.velocity,rival.drive.pose,velocity:rival.drive.velocity,vehicle:vehicle,track:primary.lap.track,yawA:primary.yawRate,yawB:rival.drive.yawRate) {
                    primary.carContact(displacement:c.separation,impulse:c.impulse,closing:c.closing,angularImpulse:c.angularImpulseA)
                    rival.drive.carContact(displacement:-c.separation,impulse:-c.impulse,closing:c.closing,angularImpulse:c.angularImpulseB)
                }
                let crossing = race.time-rival.drive.elapsed
                if rival.drive.laps > otherLaps && race.format.takesFlag(laps:rival.drive.laps,crossing:crossing) {
                    rival.finish = crossing
                    rival.cooldown = CooldownKart(rival.drive.pose,lap:race.lap)
                }
                other = rival
            } else { race.resolveContacts(with:&primary,playerActive:race.playerFinish == nil && !primary.retired) }
            race.recordPlayer(from:previous,distance:priorDistance,drive:primary,dt:tick)
        }
        if let rival = other, let before = second, before.finish == nil && !before.drive.retired {
            rival.timing.update(rival.drive,finished:before.drive.laps != rival.drive.laps,field:race,peer:trial.sessionBests)
        }
        race.time = endTime
        drive = primary; raceEvent = race; second = other
    }

    var duelPosition: Int {
        guard let second else { return 1 }
        if drive.retired != second.drive.retired { return drive.retired ? 2 : 1 }
        return SprintRace.ahead(distance:second.distance,finish:second.finish,of:playerDistance,finish:raceEvent?.playerFinish) ? 2 : 1
    }
}
