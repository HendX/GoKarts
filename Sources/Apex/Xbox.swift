import SwiftUI
import Network
import RacingCore
import Darwin

@Observable final class XboxCapture {
    private var listener: NWListener?
    private var peer: NWConnection?
    private let storage: UserDefaults?
    private let key = "apex.console.1"
    @ObservationIgnored private var recorder = ConsoleRecorder()
    private(set) var laps: [ConsoleLap] = []
    private(set) var message = "Listening is off"
    private(set) var sample: ConsoleSample?
    private(set) var localPort: NWEndpoint.Port?
    var listening: Bool { listener != nil }
    init(_ storage: UserDefaults?) {
        self.storage = storage
        if let data = storage?.data(forKey:key), let list = try? PropertyListDecoder().decode([ConsoleLap].self,from:data) { laps = list }
    }
    var addresses: String {
        var first: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&first) == 0, let first else { return "Check Wi-Fi details" }
        defer { freeifaddrs(first) }
        var result = [String]()
        for node in sequence(first:first,next:{ $0.pointee.ifa_next }) {
            let a = node.pointee
            guard String(cString:a.ifa_name).hasPrefix("en"), let sa = a.ifa_addr, sa.pointee.sa_family == AF_INET else { continue }
            var buffer = [CChar](repeating:0,count:128)
            if getnameinfo(sa,socklen_t(sa.pointee.sa_len),&buffer,socklen_t(buffer.count),nil,0,NI_NUMERICHOST) == 0 {
                result.append(String(cString:buffer))
            }
        }
        return result.isEmpty ? "Check network settings" : result.joined(separator:"  /  ")
    }
    func stop() {
        peer?.cancel()
        listener?.cancel()
        listener = nil
        localPort = nil
        peer = nil
        sample = nil
        message = "Listening is off"
    }
    func start(localTest: Bool = false) {
        stop()
        recorder = ConsoleRecorder()
        do {
            let params = NWParameters.udp
            if localTest { params.requiredLocalEndpoint = .hostPort(host:"127.0.0.1",port:.any) }
            let socket = try NWListener(using:params,on:localTest ? .any : 20777)
            listener = socket
            message = "Opening UDP 20777…"
            socket.stateUpdateHandler = { [weak self,weak socket] state in
                guard let self, let socket, listener === socket else { return }
                switch state {
                case .ready: localPort = socket.port; message = "Waiting for your first lap"
                case .waiting(let error): message = error.localizedDescription
                case .failed(let error): stop(); message = error.localizedDescription
                default: break
                }
            }
            socket.newConnectionHandler = { [weak self,weak socket] connection in
                guard let self, let socket, listener === socket, peer == nil else { connection.cancel(); return }
                peer = connection
                connection.start(queue:.main)
                read(connection)
            }
            socket.start(queue:.main)
        } catch { message = error.localizedDescription }
    }
    private func read(_ connection: NWConnection) {
        connection.receiveMessage { [weak self,weak connection] data,_,_,error in
            guard let self, let connection, connection === peer else { return }
            if error != nil {
                connection.cancel()
                peer = nil
                message = "Waiting for console"
                return
            }
            if let data { consume(data) }
            read(connection)
        }
    }
    func consume(_ data: Data) {
        if let lap = recorder.receive(data) {
            laps.insert(lap,at:0)
            laps = Array(laps.prefix(6))
            if let encoded = try? PropertyListEncoder().encode(laps) { storage?.set(encoded,forKey:key) }
        }
        if recorder.received % 12 == 0 && recorder.received > 0 {
            message = "UDP \(recorder.format)   ·   Lap \(recorder.lapNumber)"
            sample = recorder.live
        }
    }
    func clear() { laps = []; storage?.removeObject(forKey:key) }
}

extension FormulaLab {
    func importZone(_ z: ConsoleLap.Zone, lap: ConsoleLap, task: FormulaTask) {
        let pre = lap.at(max(0,z.start.distance-210)) ?? z.start
        configure {
            $0 = FormulaSetup()
            $0.year = lap.year
            $0.shape = z.shape
            $0.task = task
            $0.entry = max(150,min(340,pre.speed))
            if let charge = pre.charge { $0.charge = Int(clamp((charge/40).rounded(),0,100)) }
            if let remaining = pre.remaining { $0.harvestRoom = Int(clamp(remaining,0,4000)) }
        }
        imported = z
        sourceNote = "Xbox lap \(lap.number) at \(Int(z.start.distance)) m   ·   \(z.start.speed) → \(z.low.speed) km/h. Similar \(z.shape.name) bend with your approach speed and available battery data."
    }
}

struct XboxPanel: View {
    let s: Session
    let lab: FormulaLab
    var preview = false
    private var feed: XboxCapture { s.xbox }
    @State private var selection: UUID?
    @State private var clear = false
    private var chosen: ConsoleLap? { feed.laps.first { $0.id == selection } ?? feed.laps.first }
    var body: some View {
        HStack(alignment:.top,spacing:24) {
            VStack(alignment:.leading,spacing:20) {
                Label("Xbox laps",systemImage:"antenna.radiowaves.left.and.right").font(.title.bold())
                Text("On the same network, open the game's telemetry settings. Enable UDP, disable broadcast and select the matching 2025 or 2026 format.").lineSpacing(4).fixedSize(horizontal:false,vertical:true)
                VStack(alignment:.leading,spacing:7) {
                    Caption("Mac IP address for UDP")
                    Text(preview ? "Your local IP appears here" : feed.addresses).font(.headline.monospacedDigit()).textSelection(.enabled)
                    Caption("Port   /   20777")
                }.padding(14).frame(maxWidth:.infinity,alignment:.leading).background(Color.dim,in:RoundedRectangle(cornerRadius:10))
                Button { if feed.listening { feed.stop() } else if s.features.network { feed.start() } } label: {
                    Label(feed.listening ? "Stop listening" : "Start listening",systemImage:feed.listening ? "stop.fill" : "play.fill").labButton()
                }
                Text(feed.message).foregroundStyle(Color.ice)
                if let p = feed.sample {
                    Text("\(p.speed) km/h   ·   G\(p.gear)   ·   \(Int(p.distance)) m")
                    Meter(title:"Throttle",value:p.throttle,color:.acid)
                    Meter(title:"Brake",value:p.brake,color:.stop)
                    if let charge = p.charge { Text("\(Int(charge)) kJ stored") }
                }
                Spacer()
                Text("Apex listens until you stop it or quit. Only the six latest valid flying laps are kept on this Mac.").font(.callout).foregroundStyle(Color.muted).fixedSize(horizontal:false,vertical:true)
                if !feed.laps.isEmpty {
                    Button(clear ? "Confirm removal" : "Clear saved laps") {
                        if clear { feed.clear() }
                        clear.toggle()
                    }.foregroundStyle(Color.stop)
                }
            }.padding(22).frame(width:300).background(Color.panel)
            if let lap = chosen {
                VStack(alignment:.leading,spacing:18) {
                    ChoiceMenu {
                        ForEach(feed.laps) { item in
                            Button("Track \(item.track)  ·  \(item.year)  ·  Lap \(item.number)  ·  "+clockText(item.time)) { selection = item.id }
                        }
                    } label: { Label("Track \(lap.track)  /  Lap \(lap.number)   ·   "+clockText(lap.time),systemImage:"chevron.down").font(.title2.bold()) }
                    Text("Largest time losses first. Δ compares the same section with your fastest saved lap on this track in this season and session type.").foregroundStyle(Color.muted).fixedSize(horizontal:false,vertical:true)
                    let best = feed.laps.filter { $0.track == lap.track && $0.year == lap.year && $0.sessionType == lap.sessionType }.min { $0.time < $1.time }
                    ScrollView {
                        VStack(spacing:10) {
                            if lap.zones.isEmpty { Text("No large braking events found on this lap.") }
                            ForEach(lap.prioritised(versus:best)) { zone in
                                row(zone,lap,best)
                            }
                        }
                    }
                }.padding(.vertical,24).padding(.trailing,24)
            } else {
                VStack(spacing:18) {
                    Image(systemName:"point.topleft.down.curvedto.point.bottomright.up").font(.system(size:46)).foregroundStyle(Color.ice)
                    Text("Your next session starts here").font(.title.bold())
                    Text("Cross the line, drive a clean flying lap and cross again. Apex finds heavy braking zones and uses your speed and battery readings to set up a similar practice bend.").multilineTextAlignment(.center).lineSpacing(4).foregroundStyle(Color.muted).frame(maxWidth:425)
                    Button { lab.reset() } label: { Text("Practise offline").labButton(false) }
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
            }
        }
    }
    func row(_ zone: ConsoleLap.Zone,_ lap: ConsoleLap,_ best: ConsoleLap?) -> some View {
        let a = zone.start, b = zone.end
        return VStack(alignment:.leading,spacing:12) {
            HStack {
                Text("\(Int(a.distance)) m   /   \(a.speed) → \(zone.low.speed) km/h").font(.headline)
                Spacer()
                if let start = best?.elapsed(a.distance), let end = best?.elapsed(b.distance) {
                    Text(String(format:"Δ %+.3f s",b.seconds-a.seconds-end+start)).foregroundStyle(Color.ice)
                }
            }
            Text("\(zone.shape.name)   ·   "+zone.shape.description+"   ·   "+(zone.recovered.map { "\($0) kJ recovered" } ?? "No ERS reading")).foregroundStyle(Color.muted)
            HStack(spacing:18) {
                ForEach([FormulaTask.brake,.release,.energy,.exit],id:\.self) { task in
                    Button(task.title) { lab.importZone(zone,lap:lap,task:task) }.foregroundStyle(Color.acid)
                }
            }
        }.padding(16).background(Color.panel,in:RoundedRectangle(cornerRadius:12))
    }
}
