import SwiftUI
import RacingCore

extension Session {
    func pasteRoom(_ content: String? = nil) {
        let text = (content ?? NSPasteboard.general.string(forType:.string) ?? "").trimmingCharacters(in:.whitespacesAndNewlines)
        if let url = URL(string:text), let invite = RaceInvite(url:url) {
            offerRaceInvite(invite)
        } else if let code = RoomCode(text) {
            online.acceptCode(code)
        } else {
            online.status = "Copy a race invite or a 12-character code from the host."
        }
    }
}

struct OnlineLobby: View {
    @Bindable var s: Session
    let compact: Bool
    let preview: Bool
    @AppStorage("apex.roomServer") private var server = ""
    @State private var draft = ""
    @State private var draftKey = ""
    @State private var copied = ""
    private var m: OnlineRace { s.online }
    private var address: String { preview ? "" : server }
    private var hasServer: Bool { RoomCode.server(address) != nil }
    private var ready: Bool { RoomCode(m.entry) != nil }
    private var gap: CGFloat { compact ? 9 : 12 }
    private var row: CGFloat { compact ? 47 : 54 }

    var body: some View {
        VStack(alignment:.leading,spacing:gap) {
            if !m.status.isEmpty {
                Label(m.status,systemImage:"info.circle").font(.system(size:16,weight:.medium))
                    .lineLimit(2).foregroundStyle(Color.ice)
            }
            switch m.phase {
            case .idle:
                switch m.panel {
                case .main: home
                case .join: keypad
                case .server,.codeServer: serverSetup(joining:m.panel == .codeServer)
                case .invite(let invite): invitation(invite)
                }
            case .lobby: lobby
            default:
                action(m.phase == .connecting ? "Cancel connection" : "Leave room","xmark") { s.menuBack() }
                    .frame(maxWidth:370).padPreferred()
            }
        }
    }

    private func action(_ label: String,_ icon: String,_ detail: String? = nil,
                        _ go: @escaping () -> Void) -> some View {
        Button(action:go) {
            HStack(spacing:14) {
                Image(systemName:icon).font(.system(size:19,weight:.medium)).frame(width:24)
                VStack(alignment:.leading,spacing:3) {
                    Text(label).font(.system(size:compact ? 17 : 19,weight:.semibold))
                    if let detail { Text(detail).font(.system(size:14)).foregroundStyle(Color.muted) }
                }.lineLimit(1).minimumScaleFactor(0.78)
                Spacer(minLength:4)
                Image(systemName:"chevron.right").font(.system(size:12,weight:.bold)).foregroundStyle(Color.muted)
            }.padding(.horizontal,16).frame(maxWidth:.infinity,minHeight:row+(detail == nil ? 0 : 20))
                .background(Color.panel).contentShape(Rectangle())
        }
    }

    private func callout(_ label: String, _ text: String) -> some View {
        VStack(alignment:.leading,spacing:7) {
            Text(label.uppercased()).tracking(1.2).font(.system(size:14,weight:.bold)).foregroundStyle(Color.acid)
            Text(text).font(.system(size:compact ? 16 : 18,weight:.medium)).lineSpacing(3)
                .foregroundStyle(.white.opacity(0.84)).fixedSize(horizontal:false,vertical:true)
        }.frame(maxWidth:.infinity,alignment:.leading)
    }

    private var home: some View {
        HStack(alignment:.top,spacing:compact ? 34 : 64) {
            VStack(spacing:gap) {
                action("Create room","plus.circle","Host up to eight drivers") {
                    if hasServer { s.connectOnline(host:true,server:server) } else { openServer() }
                }.padPreferred()
                action("Join with room code","circle.grid.3x3","Enter the code with your D-pad or keyboard") { m.beginEntry() }
                action("Paste race invite","doc.on.clipboard","Use the link shared by your host") { s.pasteRoom() }
                action("Room server","network",hasServer ? address : "Set up your relay") { openServer() }
            }
            VStack(alignment:.leading,spacing:compact ? 22 : 30) {
                callout("01   /   Meet in the room","Share one invite. Everyone can join before you choose a circuit.")
                callout("02   /   Set the grid","The host picks the track, kart and race distance once the room is open.")
                callout("03   /   Race again","Stay connected for the next race. Keep the setup or try another circuit.")
            }.padding(.leading,26).overlay(alignment:.leading) { Rectangle().fill(Color.dim).frame(width:1) }
        }.frame(maxWidth:.infinity)
    }

    private var keypad: some View {
        HStack(alignment:.top,spacing:compact ? 32 : 56) {
            VStack(spacing:8) {
                ForEach(0..<4,id:\.self) { line in
                    HStack(spacing:8) {
                        ForEach(0..<8,id:\.self) { column in
                            let index = line*8+column
                            let c = RoomCode.alphabet[index]
                            Button { m.enter(c) } label: {
                                Text(String(c)).font(.system(size:compact ? 22 : 26,weight:.bold,design:.monospaced))
                                    .frame(maxWidth:.infinity,minHeight:compact ? 46 : 56)
                                    .background(Color.panel).contentShape(Rectangle())
                            }.padPreferred(index == 0 && !ready)
                        }
                    }
                }
                HStack(spacing:8) {
                    action("Paste","doc.on.clipboard") { s.pasteRoom() }
                    action("Delete","delete.backward") { m.erase() }
                }
            }
            // Install the primary action and retire the old keypad focus in one layout.
            .id(ready)
            VStack(alignment:.leading,spacing:18) {
                HStack {
                    Caption("Room code")
                    Spacer()
                    Text("\(m.entry.count) / 12").monospacedDigit().foregroundStyle(ready ? Color.acid : Color.muted)
                }
                HStack(spacing:compact ? 10 : 15) {
                    ForEach(0..<3,id:\.self) { group in
                        HStack(spacing:4) {
                            ForEach(0..<4,id:\.self) { slot in
                                let i = group*4+slot
                                let filled = i < m.entry.count
                                Text(m.entry.dropFirst(i).first.map(String.init) ?? " ")
                                    .font(.system(size:compact ? 25 : 33,weight:.heavy,design:.monospaced))
                                    .frame(maxWidth:.infinity,minHeight:compact ? 45 : 58)
                                    .background(Color.panel)
                                    .overlay(alignment:.bottom) {
                                        Rectangle().fill(m.entry.count == i ? Color.acid : filled ? Color.ice : Color.dim).frame(height:3)
                                    }
                            }
                        }
                    }
                }.accessibilityElement(children:.ignore)
                    .accessibilityLabel("Room code").accessibilityValue(m.entry.map(String.init).joined(separator:" "))
                Text(ready ? (hasServer ? "Joining through "+address : "Set the host’s room server on the next screen.") :
                    "Select 12 characters or type your code. You can skip the hyphens.")
                    .font(.system(size:16)).foregroundStyle(Color.muted).lineLimit(3)
                action(hasServer ? "Join room" : "Continue","arrow.right") { join() }
                    .padPrimary().padPreferred(ready).disabled(!ready).opacity(ready ? 1 : 0.44)
            }
        }
    }

    private var clipboard: String {
        NSPasteboard.general.string(forType:.string)?.trimmingCharacters(in:.whitespacesAndNewlines) ?? ""
    }
    private func serverSetup(joining: Bool) -> some View {
        HStack(alignment:.top,spacing:compact ? 32 : 60) {
            VStack(alignment:.leading,spacing:gap) {
                Caption("HTTPS room server")
                if preview {
                    // ImageRenderer cannot draw native AppKit field editors.
                    Text("https://").foregroundStyle(Color.muted).modifier(ServerField())
                } else {
                    TextField("https://",text:$draft).modifier(ServerField())
                        .onChange(of:draft) { draftKey = "" }
                }
                action("Paste server address","doc.on.clipboard") { draft = clipboard }.padPreferred()
                if !joining {
                    Caption("Host key   /   Only if required").padding(.top,4)
                    if preview {
                        Text("Optional").foregroundStyle(Color.muted).modifier(ServerField())
                    } else {
                        SecureField("Optional",text:$draftKey).modifier(ServerField())
                    }
                    HStack(spacing:8) {
                        action("Paste key","doc.on.clipboard") { draftKey = clipboard }
                        action("Clear key","delete.backward") { draftKey = "" }
                    }
                }
                action(joining ? "Join room" : "Save and return","checkmark") {
                    let origin = draft.trimmingCharacters(in:.whitespacesAndNewlines)
                    guard RoomCode.server(origin) != nil else {
                        m.status = "Enter the HTTPS origin of the room server."
                        return
                    }
                    s.roomHostKey = joining ? "" : draftKey
                    server = origin
                    if joining { s.connectOnline(host:false,token:m.entry,server:origin) }
                    else { m.panel = .main; m.status = "" }
                }
            }
            VStack(alignment:.leading,spacing:26) {
                if joining { roomNumber(m.entry) }
                callout("Room relay","Use the same trusted server as your friends. A race invite includes this address.")
                callout("Privacy","The server operator can see connecting IP addresses. The game sends race data through the relay.")
            }
        }
    }

    private struct ServerField: ViewModifier {
        func body(content: Content) -> some View {
            content.textFieldStyle(.plain).font(.system(size:17,design:.monospaced))
                .padding(.horizontal,14).frame(maxWidth:.infinity,minHeight:44,alignment:.leading)
                .background(Color.base).overlay(Rectangle().strokeBorder(Color.muted.opacity(0.75)))
        }
    }

    private func roomNumber(_ text: String) -> some View {
        VStack(alignment:.leading,spacing:6) {
            Caption("Room code")
            Text(RoomCode(text)?.label ?? text).font(.system(size:compact ? 35 : 44,weight:.heavy,design:.monospaced))
                .lineLimit(1).minimumScaleFactor(0.63).fixedSize(horizontal:false,vertical:true).foregroundStyle(Color.acid)
        }
    }

    private func invitation(_ invite: RaceInvite) -> some View {
        HStack(alignment:.top,spacing:42) {
            VStack(alignment:.leading,spacing:22) {
                roomNumber(invite.code.label)
                action("Join room","arrow.right") { s.joinRaceInvite(invite) }.padPreferred()
                action("Decline","xmark") { s.menuBack() }
            }
            VStack(alignment:.leading,spacing:18) {
                Caption("Room server")
                let origin = Text(verbatim:invite.server).font(.system(size:18,design:.monospaced))
                    .frame(maxWidth:.infinity,alignment:.leading).fixedSize(horizontal:false,vertical:true)
                ViewThatFits(in:.vertical) {
                    origin
                    ScrollView { origin }.frame(maxHeight:140)
                }.frame(maxHeight:140,alignment:.top)
                callout("Check the address","Only join if you trust this server. Its operator can see your IP address.")
            }
        }
    }

    private var lobby: some View {
        HStack(alignment:.top,spacing:compact ? 30 : 48) {
            VStack(alignment:.leading,spacing:gap) {
                if let code = m.code {
                    roomNumber(code.label)
                    HStack(spacing:8) {
                        if let invite = m.invite {
                            action(copied == "invite" ? "Copied" : "Copy invite","link") {
                                let board = NSPasteboard.general
                                board.clearContents()
                                board.setString(invite.url.absoluteString,forType:.URL)
                                board.setString(invite.url.absoluteString,forType:.string)
                                copied = "invite"
                            }.padPreferred()
                        }
                        action(copied == "code" ? "Copied" : "Copy code","doc.on.doc") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(code.label,forType:.string)
                            copied = "code"
                        }.padPreferred(m.invite == nil)
                    }
                }
                if m.host {
                    action(m.selection == nil ? "Choose track and kart" : "Change track or kart","steeringwheel") {
                        s.chooseMode(.online)
                    }.disabled(m.starting)
                    let canStart = m.selection != nil && m.seats.count > 1 && !m.starting
                    action(m.seats.count < 2 ? "Waiting for another driver" : m.starting ? "Starting…" : "Start race","flag.checkered") {
                        m.requestStart()
                    }.disabled(!canStart).opacity(canStart ? 1 : 0.55)
                } else if m.selection != nil {
                    Label("Waiting for the host to start",systemImage:"clock").font(.system(size:17,weight:.medium)).foregroundStyle(Color.ice)
                }
                action("Leave room","rectangle.portrait.and.arrow.right") { s.menuBack() }
            }
            VStack(alignment:.leading,spacing:gap) {
                if let selection = m.selection {
                    RoomCircuit(selection:selection,compact:compact)
                } else {
                    callout("Next race",m.host ? "Pick a circuit and kart when you’re ready." : "Waiting for the host to choose a circuit.")
                }
                HStack {
                    Caption("Drivers")
                    Spacer()
                    Text("\(m.seats.count) / 8").monospacedDigit()
                }.padding(.top,7)
                ForEach(0..<4,id:\.self) { index in
                    HStack(spacing:12) { seat(index*2); seat(index*2+1) }
                }
            }
        }
    }

    private func seat(_ id: Int) -> some View {
        let taken = m.seats.contains(id)
        let label = !taken ? "Open" : id == m.seat ? (m.host ? "You · Host" : "You") : id == 0 ? "Host" : "Driver \(id+1)"
        return HStack(spacing:12) {
            let paint = rgb(OnlineRace.paints[id])
            Rectangle().fill(taken ? Color(red:Double(paint.x),green:Double(paint.y),blue:Double(paint.z)) : Color.dim)
                .frame(width:5)
            Text(String(format:"%02d",id+1)).monospacedDigit().foregroundStyle(Color.muted)
            Text(label).foregroundStyle(taken ? Color.white : Color.muted)
        }.font(.system(size:16,weight:.semibold)).frame(maxWidth:.infinity,alignment:.leading)
            .frame(height:compact ? 35 : 42).background(taken ? Color.panel : Color.clear)
            .accessibilityElement(children:.combine)
    }

    private func openServer() {
        draft = address
        draftKey = s.roomHostKey
        m.status = ""
        m.panel = .server
    }
    private func join() {
        guard ready else { m.status = "Enter the 12-character room code from the host."; return }
        guard hasServer else {
            m.status = "Enter the host’s room server to join with a code."
            draft = ""
            draftKey = ""
            m.panel = .codeServer
            return
        }
        s.connectOnline(host:false,token:m.entry,server:server)
    }
}

private struct RoomCircuit: View {
    let selection: OnlineSelection
    let compact: Bool
    @State private var circuit: Circuit?
    var body: some View {
        HStack(spacing:8) {
            VStack(alignment:.leading,spacing:6) {
                Caption("Next race")
                Text(selection.circuit).font(.system(size:compact ? 24 : 28,weight:.bold))
                .lineLimit(1).minimumScaleFactor(0.65)
                Text([selection.kart.rawValue,selection.format.label,selection.reverse ? "Reversed" : nil]
                    .compactMap { $0 }.joined(separator:"   /   "))
                    .font(.system(size:16,weight:.medium)).foregroundStyle(Color.ice)
            }.frame(maxWidth:.infinity,alignment:.leading)
            if let circuit { CircuitDiagram(track:circuit).frame(width:compact ? 164 : 212,height:compact ? 116 : 144) }
        }.frame(maxWidth:.infinity,alignment:.leading)
        .onChange(of:selection.circuit+String(selection.reverse),initial:true) {
            circuit = EventTrack.onlineChoice(selection.circuit,reverse:selection.reverse)?
                .circuit(reverse:selection.reverse,terrain:nil)
        }
    }
}
