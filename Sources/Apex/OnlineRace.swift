import AppKit
import Observation
import QuartzCore
import simd
import RacingCore

/// Send the host's elevation once. Nuriootpa can use a cached DEM on one
/// machine while another has never loaded the venue.
struct OnlineElevation: Codable {
    let side: Int
    let spacing: Float
    let heights: Data

    init(_ grid: TerrainGrid) {
        side = grid.side; spacing = grid.spacing
        var data = Data(capacity:grid.heights.count*4)
        for h in grid.heights {
            var bits = h.bitPattern.littleEndian
            withUnsafeBytes(of:&bits) { data.append(contentsOf:$0) }
        }
        heights = data
    }
    var grid: TerrainGrid? {
        guard (3...33).contains(side), heights.count == side*side*4, spacing <= 1000 else { return nil }
        let values = heights.withUnsafeBytes { bytes in
            (0..<side*side).map { Float(bitPattern:UInt32(littleEndian:bytes.loadUnaligned(fromByteOffset:$0*4,as:UInt32.self))) }
        }
        return TerrainGrid(side:side,spacing:spacing,heights:values)
    }
}

struct OnlineGrid: Codable {
    let circuit: String, reverse: Bool, kart: Vehicle, format: RaceFormat
    let setup: KartSetup, conditions: TrackConditions, power: ElectricPower, elevation: OnlineElevation?
}

struct OnlineFinish: Codable {
    let distance: Float
    let time: Float?
}

struct OnlineSelection: Codable {
    let circuit: String, kart: Vehicle, format: RaceFormat, reverse: Bool
    init(_ grid: OnlineGrid) {
        circuit = grid.circuit; kart = grid.kart; format = grid.format; reverse = grid.reverse
    }
    var label: String { circuit+(reverse ? " · Reverse" : "")+" · "+kart.rawValue+" · "+format.label }
}

struct OnlineContact: Codable {
    let stamp: Float
    let separation, impulse: V
    let closing, yaw: Float

    var valid: Bool {
        length_squared(separation) <= 2 && length_squared(impulse) <= 120*120 &&
            (0...160).contains(closing) && abs(yaw) <= 240
    }
}

enum RaceMessage: Codable {
    case selection(OnlineSelection), grid(OnlineGrid), ping(Double), pong(Double,Double), ready, green(Double)
    case contact(Int,OnlineContact), finish(OnlineFinish), scored(Int,OnlineFinish)
}

@Observable final class OnlineDriver {
    var entry: RaceEntry?
    var ready = false
    var disconnected = false
    @ObservationIgnored var lastSeen = 0.0
    @ObservationIgnored var motion = OnlineMotion()
    @ObservationIgnored var delay = 0.05
    @ObservationIgnored var jitter = 0.0
}

@Observable final class OnlineRace {
    static let paints = [0xbbe442,0x47bcec,0xef7846,0xcd6cc5,0xf0c346,0x8c86ef,0x42cd9c,0xe36083]
    enum Phase { case idle, connecting, lobby, synchronizing, racing, complete }
    enum Panel: Equatable { case main, join, server, codeServer, invite(RaceInvite) }
    var phase = Phase.idle
    var panel = Panel.main
    private(set) var entry = ""

    func beginEntry() {
        status = ""
        entry = ""
        panel = .join
    }
    func enter(_ value: Character) {
        guard entry.count < 12 else { return }
        guard RoomCode.alphabet.contains(value) else {
            status = "Use the letters and numbers on the keypad."
            return
        }
        entry.append(value)
        status = ""
    }
    func erase() {
        if !entry.isEmpty { entry.removeLast() }
        status = ""
    }
    func acceptCode(_ code: RoomCode) {
        entry = code.raw
        status = ""
        panel = .join
    }
    var host = false
    var status = ""
    var code: RoomCode?
    var invite: RaceInvite?
    var seat = 0
    var seats = [Int]()
    var peers = [Int:OnlineDriver]()
    var results = [Int:OnlineFinish]()
    var starting = false
    var selection: OnlineSelection?
    var roundTripMS: Int?
    @ObservationIgnored var green = 0.0
    @ObservationIgnored var lastSeen = 0.0
    @ObservationIgnored var nextSend = 0.0
    @ObservationIgnored var pingSent = 0.0
    @ObservationIgnored var samples = 0
    @ObservationIgnored var offset = 0.0
    @ObservationIgnored var bestRTT = Double.infinity
    @ObservationIgnored var lastContact = [Int:Float]()
    var sentFinish = false
    @ObservationIgnored var grid: OnlineGrid?
    @ObservationIgnored var write: ((URLSessionWebSocketTask.Message)->Void)?
    @ObservationIgnored var shutdown: (()->Void)?

    func requestStart() {
        guard host, phase == .lobby, grid != nil, seats.count >= 2, !starting else { return }
        starting = true; write?(.string("!"))
    }
    func send(_ message: RaceMessage, to id: Int? = nil) {
        guard let data = try? JSONEncoder().encode(message), data.count < 8192,
              let string = String(data:data,encoding:.utf8) else { return }
        write?(.string((id.map(String.init) ?? (host ? "*" : "0"))+string))
    }
    func close() {
        shutdown?(); shutdown = nil; write = nil
    }
}

extension Session {
    func openOnlineMenu(_ message: String = "") {
        guard features.network else { return }
        online.close()
        online = OnlineRace()
        online.status = message
        eventMode = .online
        if !permitsTrack(eventTrack) { pickTrack(.kart(.hindmarsh)) }
        menu = [.home,.online]
    }

    func offerRaceInvite(_ invite: RaceInvite) {
        guard features.network else { return }
        if online.phase != .idle && online.invite == invite { return }
        if menu.first == .home && (eventMode == nil || eventMode == .online && online.phase == .idle) {
            openOnlineMenu()
            online.panel = .invite(invite)
        } else {
            switchRoomInvite = invite
        }
    }

    @MainActor func joinRaceInvite(_ invite: RaceInvite) {
        guard features.network else { return }
        leaveEvent()
        openOnlineMenu()
        connectOnline(host:false,token:invite.code.raw,server:invite.server)
    }

    func cancelOnline(_ message: String = "") {
        leaveEvent()
        openOnlineMenu(message)
    }

    @MainActor func connectOnline(host: Bool, token: String = "", server: String) {
        guard features.network else { return }
        let m = online
        guard m.phase == .idle else { return }
        menu = [.home,.online]
        guard let code = host ? RoomCode() : RoomCode(token) else {
            m.status = "Enter the 12-character room code from the host."; return
        }
        guard let endpoint = code.endpoint(on:server,host:host) else {
            m.status = "Set your trusted HTTPS room server before connecting."; return
        }
        if host {
            guard roomHostKey.isEmpty || roomHostKey.range(of:"^[A-Za-z0-9_-]{16,128}$",options:.regularExpression) != nil else {
                m.status = "Check the host key supplied by the room server owner."; return
            }
        }
        m.host = host; m.code = code; m.invite = RaceInvite(code:code,server:server)
        m.phase = .connecting; m.lastSeen = CACurrentMediaTime()
        m.status = "Connecting to the room server…"
        let connection = OnlineConnection(endpoint:endpoint,key:host ? roomHostKey : "") { [weak self,weak m] frame in
            guard let self, online === m else { return }
            onlineEvent(frame,now:CACurrentMediaTime())
        }
        m.write = { connection.send($0) }; m.shutdown = { connection.close() }
        connection.start()
    }

    func saveOnlineGrid() {
        let m = online
        guard m.host, m.phase == .lobby, EventTrack.onlineChoice(eventTrack.name,reverse:reverseGrid) != nil, selectedVehicle != .formula else { return }
        prepareVehicle(selectedVehicle)
        let grid = OnlineGrid(circuit:eventTrack.name,reverse:reverseGrid,kart:selectedVehicle,format:raceFormat,
                              setup:track.kartSetup,conditions:track.conditions,power:track.electricPower,elevation:track.terrain.map(OnlineElevation.init))
        let selection = OnlineSelection(grid)
        m.grid = grid; m.selection = selection; m.send(.selection(selection))
        menu = [.home,.online]
    }

    func returnToOnlineLobby() {
        let m = online
        guard m.phase == .complete else { return }
        guard m.write != nil else { cancelOnline("The room closed."); return }
        menu = [.home,.online]
        if m.host { m.write?(.string("^")) }
        else { m.status = "Waiting for the host to open the next grid." }
    }

    private func reopenOnline(_ seats: [Int]) {
        let m = online
        pause(); raceEvent = nil; second = nil; panel = nil
        m.peers.removeAll(); m.results.removeAll(); m.lastContact.removeAll()
        m.seats = seats; m.phase = .lobby; m.starting = false; m.sentFinish = false
        m.samples = 0; m.offset = 0; m.bestRTT = .infinity; m.pingSent = 0; m.nextSend = 0; m.roundTripMS = nil
        if !m.host { m.grid = nil }
        m.status = ""; menu = [.home,.online]
    }

    func onlineEvent(_ frame: RoomFrame, now: Double) {
        let m = online
        switch frame {
        case .error(let reason):
            if m.phase == .complete && menu.last == .finish { m.close() } else { cancelOnline(reason) }
        case .seat(let seat) where m.phase == .connecting:
            guard m.host == (seat == 0) else { cancelOnline("Unexpected room assignment."); return }
            m.seat = seat; m.phase = .lobby; m.status = ""
        case .roster(let seats) where m.phase == .lobby:
            guard seats.contains(m.seat) else { return }
            m.seats = seats
            if m.host, let selection = m.selection { m.send(.selection(selection)) }
        case .reopened(let seats) where seats.contains(m.seat):
            reopenOnline(seats)
        case .startDeclined where m.phase == .lobby:
            m.starting = false
        case .lock(let seats,let round) where m.phase == .lobby:
            guard seats.contains(m.seat), seats.count >= 2 else { return }
            m.write?(.string("="+String(round)))
            m.seats = seats; m.phase = .synchronizing; m.status = "Synchronizing the grid…"; m.lastSeen = now
            for id in seats where id != m.seat {
                let peer = OnlineDriver(); peer.lastSeen = now; m.peers[id] = peer
            }
            if m.host {
                guard let grid = m.grid, stageOnline(grid) else { cancelOnline("Could not load the race settings."); return }
                m.send(.grid(grid))
            }
        case .departed(let id) where m.phase == .racing || m.phase == .synchronizing:
            guard let peer = m.peers[id] else { return }
            peer.disconnected = true
            if m.host {
                if m.results[id] == nil { scoreOnline(id,OnlineFinish(distance:peer.motion.latest?.distance ?? 0,time:nil)) }
                if m.phase == .synchronizing { startWhenReady(now) }
            }
        case .control(let id,let value):
            guard let message = try? JSONDecoder().decode(RaceMessage.self,from:Data(value.utf8)) else { return }
            if m.phase == .lobby, id == 0, case .selection(let selection) = message {
                guard EventTrack.onlineChoice(selection.circuit,reverse:selection.reverse) != nil else {
                    m.selection = nil
                    m.status = "Track unavailable in this build. Ask the host to choose another."
                    return
                }
                m.status = ""
                m.selection = selection; return
            }
            guard let peer = m.peers[id], !peer.disconnected else { return }
            peer.lastSeen = now
            if id == 0 { m.lastSeen = now }
            receiveOnline(message,from:id,now:now)
        case .motion(let id,let data) where m.phase == .racing:
            guard let peer = m.peers[id], !peer.disconnected, let sample = OnlineSnapshot(data:data,trackLength:track.length),
                  abs(Double(sample.stamp)-(now-m.green+4)) < 10 else { return }
            peer.lastSeen = now
            if id == 0 { m.lastSeen = now }
            if peer.motion.latest.map({ sample.stamp > $0.stamp }) ?? true {
                let transit = max(0,now-m.green+4-Double(sample.stamp))
                peer.jitter += (abs(transit-peer.delay)-peer.jitter)*0.1
                peer.delay += (transit-peer.delay)*0.1
                peer.motion.insert(sample)
            }
        default: break
        }
    }

    private func receiveOnline(_ message: RaceMessage,from id: Int,now: Double) {
        let m = online
        switch message {
        case .grid(let grid) where id == 0 && m.phase == .synchronizing && m.grid == nil:
            guard stageOnline(grid) else { cancelOnline("This race requires a matching circuit and game version."); return }
            m.grid = grid; m.pingSent = now; m.send(.ping(now))
        case .ping(let sent) where m.phase == .synchronizing || m.phase == .racing:
            m.send(.pong(sent,now),to:id)
        case .pong(let sent,let otherNow) where sent == m.pingSent && now-sent >= 0 && now-sent < 10:
            let rtt = now-sent
            m.roundTripMS = Int((1000*rtt).rounded())
            guard !m.host && id == 0 else { return }
            let estimate = otherNow-(sent+now)/2
            if m.phase == .synchronizing && m.samples < 3 {
                if rtt < m.bestRTT { m.bestRTT = rtt; m.offset = estimate }
                m.samples += 1
                if m.samples == 3 { m.send(.ready) }
                else { m.pingSent = now; m.send(.ping(now)) }
            } else if m.phase == .racing && rtt <= m.bestRTT+0.025 {
                let correction = max(-0.002,min(0.002,estimate-m.offset))
                m.offset += correction; m.green -= correction
            }
        case .ready where m.host && m.phase == .synchronizing:
            m.peers[id]?.ready = true; startWhenReady(now)
        case .green(let time) where id == 0 && m.phase == .synchronizing && m.samples == 3:
            let green = time-m.offset
            guard abs(green-now) < 5 else { cancelOnline("The race start could not be synchronized."); return }
            startOnline(at:green)
        case .contact(let other,let hit) where id == 0 && m.phase == .racing && !m.sentFinish:
            guard m.peers[other] != nil, hit.valid, hit.stamp > (m.lastContact[other] ?? -.infinity),
                  abs(Double(hit.stamp)-(now-m.green+4)) < 0.7, raceEvent?.playerFinish == nil, !drive.retired else { return }
            m.lastContact[other] = hit.stamp
            drive.carContact(displacement:hit.separation,impulse:hit.impulse,closing:hit.closing,angularImpulse:hit.yaw)
        case .finish(let result) where m.host && m.phase == .racing && m.results[id] == nil:
            if result.valid { scoreOnline(id,result) }
        case .scored(let seat,let result) where id == 0 && (m.phase == .synchronizing || m.phase == .racing):
            if m.seats.contains(seat), result.valid {
                m.results[seat] = result; finishOnlineIfReady()
            }
        default: break
        }
    }

    private func startWhenReady(_ now: Double) {
        let m = online
        guard m.host, m.phase == .synchronizing, m.peers.values.allSatisfy({ $0.ready || $0.disconnected }) else { return }
        if m.peers.values.allSatisfy(\.disconnected) { m.write?(.string("^")); return }
        let green = now+3
        startOnline(at:green); m.send(.green(green))
    }

    private func startOnline(at green: Double) {
        online.phase = .racing; online.green = green
        menu = []; playing = true; playSound(.countdown)
    }

    private func stageOnline(_ g: OnlineGrid) -> Bool {
        guard let choice = EventTrack.onlineChoice(g.circuit,reverse:g.reverse), g.kart != .formula,
              (1...99).contains(g.format.amount), g.setup.validated(for:g.kart) == g.setup else { return false }
        eventMode = .online; eventTrack = choice; reverseGrid = g.reverse
        let elevation = g.elevation?.grid
        guard g.elevation == nil || (elevation != nil && choice.hasTerrain) else { return false }
        selectedVehicle = g.kart; garageTrack = nil; raceFormat = g.format
        var circuit = choice.circuit(reverse:g.reverse,terrain:elevation)
        circuit.kartSetup = g.setup; circuit.conditions = g.conditions; circuit.electricPower = g.power
        course = Course(track:circuit,g.kart,versus:.formula)
        lab = nil; drill = nil; study = nil; practice = nil; repeatCorner = nil; second = nil
        showData = false; cornerDetails = false; driving = true; panel = nil
        camera = preferredCamera ?? .chase
        raceEvent = SprintRace(course.lap,withRivals:false,format:g.format)
        resetDrive(gridPosition:online.seats.firstIndex(of:online.seat))
        drive.startClock()
        for (position,seat) in online.seats.enumerated() where seat != online.seat {
            let box = track.gridBox(position)
            var other = Drive(course.lap)
            other.gridLane(box.lane,station:box.station)
            online.peers[seat]?.entry = humanEntry(other,number:27+seat,pose:other.pose)
        }
        return true
    }

    func onlineFrame(_ now: Double, dt: Float, input: Controls) {
        let m = online
        if m.phase == .connecting || (!m.host && [.synchronizing,.racing].contains(m.phase)) {
            if now-m.lastSeen > 15 { cancelOnline("Connection lost. Create or join a new room."); return }
        }
        if m.host && [.synchronizing,.racing].contains(m.phase) {
            for (seat,peer) in m.peers where !peer.disconnected && now-peer.lastSeen > 15 {
                m.write?(.string("~"+String(seat)))
                onlineEvent(.departed(seat),now:now)
            }
        }
        guard m.phase == .racing, var race = raceEvent else { return }
        let age = now-m.green, stamp = Float(max(0,age+4))
        let greenStep = min(dt,Float(max(0,age)))
        let before = race.countdown
        race.countdown = min(3,Float(max(0,-age)))
        race.time = Float(max(0,age))-greenStep
        raceEvent = race
        if ceil(before) > ceil(race.countdown) { playSound(race.countdown == 0 ? .green : .countdown) }
        if greenStep > 0 { advanceDrive(greenStep,menu.isEmpty ? input : Controls(),digital:source == .keyboard) }
        if now-m.pingSent >= 4 { m.pingSent = now; m.send(.ping(now)) }
        for (id,peer) in m.peers where !peer.disconnected {
            let buffer = Float(min(0.24,max(0.05,peer.delay+0.05+2*peer.jitter)))
            if var entry = peer.entry, let pose = peer.motion.pose(at:stamp-buffer,track:track,template:entry.pose) {
                entry.pose = pose; entry.speed = pose.speed; entry.distance = m.results[id]?.distance ?? peer.motion.latest!.distance
                peer.entry = entry
            }
        }
        if m.host && age > 0 { resolveOnlineContacts(stamp) }
        if now >= m.nextSend {
            m.nextSend = m.nextSend > now-0.05 ? m.nextSend+0.05 : now+0.05
            let velocity = raceEvent?.playerCooldown != nil ? pose.forward*pose.speed : drive.velocity
            m.write?(.data(OnlineSnapshot(stamp:stamp,pose:pose,velocity:velocity,distance:playerDistance).data))
        }
        if !m.sentFinish, drive.retired || raceEvent?.playerFinish != nil {
            m.sentFinish = true
            let result = OnlineFinish(distance:playerDistance,time:raceEvent?.playerFinish)
            if m.host { scoreOnline(m.seat,result) } else { m.send(.finish(result)) }
        }
    }

    private func resolveOnlineContacts(_ stamp: Float) {
        let m = online
        var bodies = [(id:Int,pose:Pose,velocity:V,yaw:Float,sampled:Float)]()
        if raceEvent?.playerFinish == nil && !drive.retired { bodies.append((0,drive.pose,drive.velocity,drive.yawRate,stamp)) }
        for id in m.seats where id != 0 && m.results[id] == nil {
            guard let peer = m.peers[id], !peer.disconnected, let last = peer.motion.latest, stamp-last.stamp < 0.15,
                  let entry = peer.entry, let p = peer.motion.pose(at:stamp,track:track,template:entry.pose) else { continue }
            bodies.append((id,p,last.velocity,0,last.stamp))
        }
        func apply(_ id: Int, other: Int, hit: OnlineContact) {
            if id == 0 { drive.carContact(displacement:hit.separation,impulse:hit.impulse,closing:hit.closing,angularImpulse:hit.yaw) }
            else { m.send(.contact(other,hit),to:id) }
        }
        for (i,a) in bodies.enumerated() {
            for b in bodies.dropFirst(i+1) {
                let key = a.id*8+b.id, previous = m.lastContact[key] ?? -.infinity
                guard stamp-previous > 0.15, min(a.sampled,b.sampled) > previous,
                      let hit = CarContact(a.pose,velocity:a.velocity,b.pose,velocity:b.velocity,
                                           vehicle:vehicle,track:track,yawA:a.yaw,yawB:b.yaw) else { continue }
                m.lastContact[key] = stamp
                apply(a.id,other:b.id,hit:OnlineContact(stamp:stamp,separation:hit.separation,impulse:hit.impulse,closing:hit.closing,yaw:hit.angularImpulseA))
                apply(b.id,other:a.id,hit:OnlineContact(stamp:stamp,separation:-hit.separation,impulse:hit.impulseB,closing:hit.closing,yaw:hit.angularImpulseB))
            }
        }
    }

    private func scoreOnline(_ id: Int,_ result: OnlineFinish) {
        online.results[id] = result
        online.send(.scored(id,result))
        finishOnlineIfReady()
    }

    private func finishOnlineIfReady() {
        let m = online
        if m.phase == .racing && m.results.count == m.seats.count {
            m.phase = .complete; pause(); menu = [.finish]; selectedEventAction = .lobby
        }
    }

    var onlineStandings: [OnlineStanding] {
        let m = online
        return m.seats.map { id in
            let local = id == m.seat, result = m.results[id]
            let distance = local ? playerDistance : (m.peers[id]?.entry?.distance ?? 0)
            return OnlineStanding(seat:id,name:local ? "You" : "Driver \(id+1)",distance:result?.distance ?? distance,
                                  finish:result?.time ?? (local ? raceEvent?.playerFinish : nil),
                                  retired:result.map { $0.time == nil } ?? (local && drive.retired))
        }.sorted { a,b in
            if raceEvent?.time == 0 { return a.seat < b.seat }
            if a.retired != b.retired { return b.retired }
            if abs(a.distance-b.distance) <= 0.01 && a.finish == b.finish { return a.seat < b.seat }
            return SprintRace.ahead(distance:a.distance,finish:a.finish,of:b.distance,finish:b.finish)
        }
    }
    var onlinePosition: Int { (onlineStandings.firstIndex { $0.seat == online.seat } ?? 0)+1 }
}

struct OnlineStanding {
    let seat: Int, name: String, distance: Float, finish: Float?, retired: Bool
}

private extension OnlineFinish {
    var valid: Bool { abs(distance) < 10000000 && (time.map { (0...86400).contains($0) } ?? true) }
}
