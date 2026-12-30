import SwiftUI
import simd
import XCTest
@testable import RacingCore
@testable import Apex

final class OnlineRaceTests: XCTestCase {
    func testEightDriversRaceThroughLossDelayAndADisconnect() throws {
        let ids = Array(0..<8), drivers = ids.map { _ in Session.mainMenu(storage:nil) }
        let host = drivers[0], departed = 4
        let code = RoomCode()
        var round = 0, connected = ids
        struct Packet { let target: Int, frame: RoomFrame, delivery: Int }
        var queue = [Packet](), tick = 0, motionPackets = 0
        let clocks = ids.map { Double(1001*$0+25) }
        for (i,s) in drivers.enumerated() {
            s.openOnlineMenu(); s.source = .wheel
            let m = s.online
            m.host = i == 0; m.phase = .connecting
            m.code = code
            m.write = { message in
                func schedule(_ targets: [Int],_ frame: RoomFrame,_ delay: Int) {
                    for to in targets where to != i { queue.append(Packet(target:to,frame:frame,delivery:tick+delay)) }
                }
                switch message {
                case .data(let value):
                    motionPackets += 1
                    if motionPackets % 5 != 0 { schedule(ids,.motion(i,value),motionPackets % 9 == 0 ? 13 : 5) }
                case .string("!"):
                    XCTAssertEqual(i,0)
                    round += 1
                    for seat in connected { queue.append(Packet(target:seat,frame:.lock(connected,round),delivery:tick+1)) }
                case .string("^"):
                    for seat in connected { queue.append(Packet(target:seat,frame:.reopened(connected),delivery:tick+1)) }
                case .string(let data):
                    guard let target = data.first else { return }
                    let all = target == "*" ? ids : Int(String(target)).map { [$0] } ?? []
                    schedule(all,.control(i,String(data.dropFirst())),5)
                @unknown default: break
                }
            }
            s.onlineEvent(.seat(i),now:clocks[i]); s.onlineEvent(.roster(ids),now:clocks[i])
            XCTAssertEqual(m.phase,.lobby)
        }
        host.online.requestStart()
        XCTAssertFalse(host.online.starting)
        func choose(_ circuit: EventTrack) {
            host.chooseMode(.online); host.pickTrack(circuit); host.enterGarage()
            host.selectedVehicle = .two; host.raceFormat = .laps(1); host.saveOnlineGrid()
            XCTAssertEqual(host.menu,[.home,.online]); XCTAssertEqual(host.online.code,code)
        }
        choose(.world(.nuriootpa))
        host.online.requestStart()
        var maxSlip = 0.0, sawAll = false
        for frame in 1...11000 {
            tick = frame
            let time = Double(frame)/60
            if frame == 600 {
                connected.removeAll { $0 == departed }
                drivers[departed].onlineEvent(.error("Left room"),now:time+clocks[departed])
                for i in ids where i != departed { drivers[i].onlineEvent(.departed(departed),now:time+clocks[i]) }
            }
            let arrived = queue.filter { $0.delivery == frame }
            queue.removeAll { $0.delivery == frame }
            for p in arrived where frame < 600 || p.target != departed {
                drivers[p.target].onlineEvent(p.frame,now:time+clocks[p.target])
            }
            for (i,s) in drivers.enumerated() where frame < 600 || i != departed {
                let lap = s.course.lap, car = s.drive, p = car.pose
                let aim = lap.pose(at:p.station+clamp(p.speed*0.32,2.3,7)).point-p.point
                let f = unit(atan2(p.forward.y,p.forward.x)+car.sideslip)
                let angle = atan(2*lap.vehicle.wheelbase*dot(aim,left(f))/max(1,length_squared(aim)))
                let front = atan2(p.speed*sin(car.sideslip)+0.59*car.yawRate,max(2,p.speed*cos(car.sideslip)))
                let error = lap.pose(at:p.station+p.speed*0.28).speed*(0.94-Float(i)*0.035)-p.speed
                let input = Controls(steering:-clamp(angle,front-0.05,front+0.05)/0.46,
                                     gas:clamp(0.23+error*1.2),brake:clamp((-error-0.25)*0.75))
                s.onlineFrame(time+clocks[i],dt:1/60,input:input)
            }
            if frame == 400 {
                sawAll = drivers.allSatisfy { $0.racingField.count == 7 && $0.racingField.allSatisfy { $0.speed > 1 } }
            }
            if frame > 245 && frame < 600 {
                maxSlip = max(maxSlip,Double(abs((host.raceEvent?.time ?? 0)-(drivers[2].raceEvent?.time ?? 0))))
            }
            if connected.allSatisfy({ drivers[$0].online.phase == .complete }) {
                let standings = host.onlineStandings.map(\.seat)
                if round == 1 { XCTAssertEqual(standings.last,departed) }
                for id in connected {
                    let s = drivers[id]
                    XCTAssertEqual(s.menu,[.finish]); XCTAssertEqual(s.online.results.count,round == 1 ? 8 : 7)
                    XCTAssertEqual(s.onlineStandings.map(\.seat),standings)
                    XCTAssertEqual(s.onlinePosition,standings.firstIndex(of:id).map { $0+1 })
                    XCTAssertNotNil(s.online.results[id]?.time)
                    XCTAssertEqual(s.racingField.count,6)
                    XCTAssertEqual(s.online.code,code)
                    XCTAssertEqual(s.eventTrack,round == 1 ? .world(.nuriootpa) : .world(.pooraka))
                }
                if round == 2 { break }
                drivers[1].menuBack()
                host.performEventAction(.lobby)
            } else if round == 1 && host.online.phase == .lobby {
                XCTAssertEqual(host.online.seats,connected)
                XCTAssertEqual(host.online.selection?.circuit,EventTrack.world(.nuriootpa).name)
                XCTAssertTrue(connected.allSatisfy { drivers[$0].online.results.isEmpty })
                choose(.world(.pooraka))
                host.online.requestStart()
            }
        }
        XCTAssertEqual(round,2); XCTAssertEqual(host.online.phase,.complete)
        XCTAssertTrue(sawAll); XCTAssertLessThan(maxSlip,0.02); XCTAssertGreaterThan(motionPackets,500)
    }

    func testSnapshotBoundsJitterAndExtrapolation() throws {
        let lap = Lap(Circuit(.outdoor),.four)
        let p = lap.pose(at:0)
        var a = OnlineSnapshot(stamp:1,pose:p,velocity:V(10,0),distance:1)
        a.point = .zero; a.heading = .pi-0.02; a.station = lap.track.length-0.25
        var b = a; b.point.x = 1; b.stamp = 1.1; b.heading = -.pi+0.02; b.station = 0.75
        var buffer = OnlineMotion()
        for snapshot in [a,b,a] {
            XCTAssertEqual(snapshot.data.count,36)
            buffer.insert(try XCTUnwrap(OnlineSnapshot(data:snapshot.data,trackLength:lap.track.length)))
        }
        let mid = try XCTUnwrap(buffer.pose(at:1.05,track:lap.track,template:p))
        XCTAssertEqual(mid.point.x,0.5,accuracy:0.001)
        XCTAssertEqual(mid.station,0.25,accuracy:0.002); XCTAssertLessThan(mid.forward.x,-0.99)
        XCTAssertEqual(buffer.pose(at:3,track:lap.track,template:p)?.point.x,2)
        XCTAssertNil(OnlineSnapshot(data:Data(repeating:255,count:36),trackLength:lap.track.length))
        XCTAssertNil(OnlineSnapshot(data:Data(),trackLength:lap.track.length))
    }

    func testLostPeerReturnsToLobbyAndCanHostAgain() {
        let s = Session.mainMenu(storage:nil)
        s.openOnlineMenu(); s.online.phase = .connecting; s.online.lastSeen = 10
        s.onlineFrame(26,dt:0.01,input:Controls())
        XCTAssertEqual(s.menu,[.home,.online]); XCTAssertEqual(s.online.phase,.idle)
        XCTAssertTrue(s.online.status.contains("Connection lost"))
        s.chooseMode(.online); XCTAssertEqual(s.menu.last,.tracks)
    }
}

extension OnlineRaceTests {
    func testVenueElevationFitsControlChannelAndRoundTripsExactly() throws {
        let session = Session.mainMenu(storage:nil)
        for item in [EventTrack.world(.nuriootpa),.layout(.monartoA),.layout(.bendGP)] {
            session.pickTrack(item)
            let terrain = try XCTUnwrap(session.terrainStore.grid)
            let grid = OnlineGrid(circuit:item.name,reverse:false,kart:.two,format:.laps(3),setup:KartSetup(),
                                  conditions:TrackConditions(),power:.full,elevation:OnlineElevation(terrain))
            let data = try JSONEncoder().encode(RaceMessage.grid(grid))
            XCTAssertLessThan(data.count+1,8192)
            guard case .grid(let copy) = try JSONDecoder().decode(RaceMessage.self,from:data) else { return XCTFail() }
            let decoded = try XCTUnwrap(copy.elevation?.grid)
            XCTAssertEqual(terrain.heights,decoded.heights)
        }
    }

    func testNuriootpaTracePassesThroughAerialLandmarks() throws {
        let track = Circuit(world:.nuriootpa)
        let frame = try XCTUnwrap(track.siteFrame)
        XCTAssertLessThan(distance(track.road[0].point,frame.point(V(1128,1504))),0.3)
        for point in [V(400,1180),V(616,903),V(1420,1180),V(1806,1020),
                      V(1516,839),V(994,731),V(1627,375),V(2119,851),V(2498,1066)] {
            let gap = track.road.map { distance($0.point,frame.point(point)) }.min()!
            XCTAssertLessThan(gap,2.1,"Aerial centreline at "+String(describing:point))
        }
        let pit = try XCTUnwrap(CircuitPitLane(track))
        // The old shared mouth anchors are on the racing surface.
        // Retain both landmarks independently of the two access links.
        for pixel in [V(447,1415),V(695,1518)] {
            let point = frame.point(pixel)
            let gap = zip(track.road,track.road.dropFirst()).map { a,b -> Float in
                let d = b.point-a.point
                return distance(point,a.point+d*clamp(dot(point-a.point,d)/length_squared(d)))
            }.min()
            XCTAssertLessThan(try XCTUnwrap(gap),0.08) // one-pixel picks plus resampling
        }
        XCTAssertEqual(pit.branches.count,2)
        XCTAssertLessThan(distance(pit.path.first!.point,frame.point(V(584,904))),0.05)
        XCTAssertLessThan(distance(pit.path.last!.point,frame.point(V(135,1016))),0.05)
        XCTAssertLessThan(distance(pit.departure.first!.point,frame.point(V(133,1447))),0.05)
        XCTAssertLessThan(distance(pit.departure.last!.point,frame.point(V(678,1518))),0.05)
    }
}

extension OnlineRaceTests {
    @MainActor func testRaceInviteOpensOnFreshInstallAndPreservesAnActiveSessionUntilAccepted() throws {
        let code = try XCTUnwrap(RoomCode("ABCD-EFGH-2345"))
        let invite = try XCTUnwrap(RaceInvite(code:code,server:"https://Rooms.Example:8443/"))
        XCTAssertEqual(invite.url.absoluteString,"apexkart://rooms.example:8443/join/ABCD-EFGH-2345")
        XCTAssertEqual(RaceInvite(url:invite.url),invite)
        for invalid in [
            "https://rooms.example/join/ABCD-EFGH-2345", "apexkart://rooms.example/join/ABC",
            "apexkart://rooms.example/host/ABCD-EFGH-2345", "apexkart://user@rooms.example/join/ABCD-EFGH-2345",
            "apexkart://rooms.example/join/ABCD-EFGH-2345?key=secret", "apexkart://rooms.example/join/ABCD-EFGH-2345#extra"
        ] {
            XCTAssertNil(RaceInvite(url:try XCTUnwrap(URL(string:invalid))),invalid)
        }
        let s = Session.mainMenu(storage:nil)
        s.offerRaceInvite(invite)
        XCTAssertEqual(s.menu,[.home,.online])
        XCTAssertEqual(s.online.panel,.invite(invite))
        XCTAssertEqual(s.online.phase,.idle)
        s.menuBack()
        XCTAssertEqual(s.online.panel,.main)
        s.online.panel = .codeServer
        s.menuBack()
        XCTAssertEqual(s.online.panel,.join)
        s.leaveEvent()
        s.chooseMode(.race); s.enterGarage(); s.startEvent()
        let race = try XCTUnwrap(s.raceEvent)
        s.offerRaceInvite(invite)
        XCTAssertEqual(s.switchRoomInvite,invite)
        XCTAssertEqual(s.raceEvent?.time,race.time)
        XCTAssertEqual(s.eventMode,.race)
        s.switchRoomInvite = nil
        s.roomHostKey = "local-host-key"
        s.joinRaceInvite(invite)
        XCTAssertEqual(s.online.phase,.connecting)
        XCTAssertFalse(s.online.host)
        XCTAssertEqual(s.online.invite,invite)
        s.offerRaceInvite(invite)
        XCTAssertNil(s.switchRoomInvite)
        XCTAssertEqual(s.online.phase,.connecting)
        s.leaveEvent()
    }

    func testRoomCodeContainsNoConnectionDetailsAndUsesOnlyConfiguredOrigin() throws {
        let code = RoomCode()
        XCTAssertEqual(RoomCode(code.label.lowercased()),code)
        XCTAssertEqual(code.raw.count,12)
        XCTAssertNil(RoomCode("APEX1-O.ZmFrZQ=="))
        XCTAssertNil(RoomCode("https://someone.example"))
        XCTAssertEqual(code.endpoint(on:"https://rooms.example/",host:false)?.absoluteString,"wss://rooms.example/v2/"+code.raw+"/guest")
        for origin in ["", "http://rooms.example", "https://user@rooms.example", "https://rooms.example/?redirect=1"] {
            XCTAssertNil(code.endpoint(on:origin,host:true))
        }
        let binary = Data([3])+Data(repeating:0,count:36)
        guard case .motion(3,let bytes)? = RoomFrame(.data(binary)) else { return XCTFail() }
        XCTAssertEqual(bytes.count,36)
        XCTAssertNil(RoomFrame(.data(Data([9])+bytes)))
        XCTAssertNil(RoomFrame(.string("+001")))
        XCTAssertNil(RoomFrame(.string("+081")))
    }

    func testPadMovesThroughBothHomeRowsAndOpensOnlineLobby() {
        let s = Session.mainMenu(storage:nil)
        func tile(_ x: Int,_ y: Int,_ width: Int,_ preferred: Bool = false,_ action: @escaping ()->Void = {}) -> PadTarget {
            PadTarget(id:UUID(),rect:CGRect(x:x,y:y,width:width,height:70),preferred:preferred,press:action)
        }
        let again = tile(0,0,440,true), trial = tile(0,80,215), race = tile(225,80,215)
        let duel = tile(0,160,215), practice = tile(225,160,215), online = tile(0,240,440) { s.openOnlineMenu() }
        s.nav.install([again,trial,race,duel,practice,online])
        var now = 0.0
        func press(_ x: Float,_ y: Float) {
            var pad = PadState(); pad.x = x; pad.y = y
            now += 1; s.handlePad(pad,time:now,dt:1/60)
        }
        for next in [trial,duel,online] { press(0,-1); XCTAssertEqual(s.nav.focus,next.id) }
        press(0,1); XCTAssertEqual(s.nav.focus,duel.id)
        press(1,0); XCTAssertEqual(s.nav.focus,practice.id)
        press(0,1); XCTAssertEqual(s.nav.focus,race.id)
        press(0,-1); press(0,-1)
        var pad = PadState(); pad.confirm = true; s.handlePad(pad,time:now+1,dt:1/60)
        XCTAssertEqual(s.menu,[.home,.online])
        s.online.panel = .join
        s.menuBack(); XCTAssertEqual(s.online.panel,.main); XCTAssertEqual(s.menu.last,.online)
    }
}

extension OnlineRaceTests {
    @MainActor func testHostedLobbyAcceptsGamepadFromHomeThroughSetupAndStart() throws {
        _ = NSApplication.shared
        let s = Session.mainMenu(storage:nil)
        s.chooseMode(.race); s.enterGarage(); s.startEvent(); s.leaveEvent()
        XCTAssertNotNil(s.lastKartEvent)
        let defaults = try XCTUnwrap(UserDefaults(suiteName:UUID().uuidString))
        defaults.register(defaults:["apex.roomServer":"https://rooms.example"])
        let hostView = NSHostingView(rootView:Dashboard(session:s,preview:false).defaultAppStorage(defaults).frame(width:1000,height:700))
        hostView.frame = CGRect(x:0,y:0,width:1000,height:700)
        func layout() {
            hostView.layoutSubtreeIfNeeded()
            RunLoop.main.run(until:Date(timeIntervalSinceNow:0.035))
            hostView.layoutSubtreeIfNeeded()
        }
        var now = 0.0
        func press(_ change: (inout PadState)->Void) {
            now += 1
            var pad = PadState()
            s.handlePad(pad,time:now,dt:1/60)
            change(&pad); s.handlePad(pad,time:now+0.05,dt:1/60)
            layout()
        }
        layout()
        let again = try XCTUnwrap(s.nav.focusedFrame)
        // Trial, quick race, race event, split screen, practice, online, settings.
        var rows = [again]
        for _ in 0..<6 {
            press { $0.y = -1 }
            let row = try XCTUnwrap(s.nav.focusedFrame)
            XCTAssertGreaterThan(row.midY,rows.last!.midY)
            XCTAssertEqual(row.minX,again.minX,accuracy:0.1)
            rows.append(row)
        }
        press { $0.y = 1 }; XCTAssertEqual(s.nav.focusedFrame,rows[5])
        press { $0.y = 1 }; XCTAssertEqual(s.nav.focusedFrame,rows[4])
        press { $0.y = -1 }; press { $0.confirm = true }; XCTAssertEqual(s.menu.last,.online)
        press { $0.y = -1 }; press { $0.confirm = true }; XCTAssertEqual(s.online.panel,.join)
        press { $0.x = 1 }; press { $0.confirm = true }
        press { $0.back = true }; XCTAssertEqual(s.online.panel,.main)
        let room = RoomCode()
        s.online.host = true; s.online.code = room
        s.online.invite = try XCTUnwrap(RaceInvite(code:room,server:"https://rooms.example"))
        s.online.phase = .connecting
        s.onlineEvent(.seat(0),now:now); s.onlineEvent(.roster([0,1,2]),now:now)
        var requests = 0
        s.online.write = { if case .string("!") = $0 { requests += 1 } }
        layout()
        press { $0.y = -1 }; press { $0.confirm = true }
        XCTAssertEqual(s.menu.last,.tracks)
        press { $0.confirm = true }; XCTAssertEqual(s.menu.last,.vehicles)
        press { $0.confirm = true }; XCTAssertEqual(s.menu.last,.online)
        XCTAssertNotNil(s.online.selection)
        press { $0.y = -1 }; press { $0.y = -1 }; press { $0.confirm = true }
        XCTAssertEqual(requests,1)
    }
}
