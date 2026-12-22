import SwiftUI

struct OnlineLobby: View {
    @Bindable var s: Session
    @AppStorage("apex.roomServer") private var server = ""
    @State private var entry = ""
    @State private var copied = ""

    var body: some View {
        let m = s.online
        VStack(alignment:.leading,spacing:8) {
            if !m.status.isEmpty { Text(m.status).font(.headline).foregroundStyle(Color.acid) }
            switch m.phase {
            case .idle:
                switch m.panel {
                case .main:
                    action("Create room") {
                        if hasServer { s.connectOnline(host:true,server:server) } else { openServer() }
                    }.padPreferred()
                    action("Join with room code") {
                        entry = ""; m.status = ""; m.panel = .join
                    }
                    action("Paste race invite") { pasteInvite() }
                    action("Room server") { openServer() }
                case .join:
                    TextField("12-character room code",text:$entry).textFieldStyle(.roundedBorder)
                        .onSubmit { join() }
                    HStack {
                        action("Paste code") {
                            if let invite = clipboardInvite { s.offerRaceInvite(invite) }
                            else { entry = clipboard }
                        }
                        action("Delete") { if !entry.isEmpty { entry.removeLast() } }
                    }
                    let alphabet = RoomCode.alphabet
                    ForEach(0..<4,id:\.self) { row in
                        HStack(spacing:5) {
                            ForEach(0..<8,id:\.self) { col in
                                let letter = String(alphabet[row*8+col])
                                action(letter) {
                                    let compact = entry.replacingOccurrences(of:"-",with:"")
                                    entry = compact.count < 12 ? compact+letter : compact
                                }.padPreferred(row == 0 && col == 0)
                            }
                        }
                    }
                    action("Join room") { join() }.disabled(RoomCode(entry) == nil)
                case .invite(let invite):
                    Text("Room "+invite.code.label).font(.title2.monospaced().bold())
                    Text(verbatim:invite.server).font(.callout).foregroundStyle(Color.muted)
                    action("Join room") { s.joinRaceInvite(invite) }.padPreferred()
                case .server,.codeServer:
                    let joining = m.panel == .codeServer
                    Text("Use the same trusted room server on every Mac. Its operator can see connecting IP addresses.")
                        .font(.callout).foregroundStyle(Color.muted)
                    TextField("HTTPS room server",text:$server).textFieldStyle(.roundedBorder)
                    action("Paste server address") { server = clipboard }.padPreferred()
                    if !joining {
                        SecureField("Host key, if required",text:$s.roomHostKey).textFieldStyle(.roundedBorder)
                        HStack {
                            action("Paste host key") { s.roomHostKey = clipboard }
                            action("Clear key") { s.roomHostKey = "" }
                        }
                    }
                    action(joining ? "Join room" : "Done") {
                        guard hasServer else { m.status = "Enter the HTTPS origin of the room server."; return }
                        if joining { join() } else { m.panel = .main; m.status = "" }
                    }
                }
            case .lobby:
                if let code = m.code {
                    Text("Room  "+code.label).font(.title2.monospaced().bold())
                    HStack {
                        if let invite = m.invite {
                            action(copied == "invite" ? "Invite copied" : "Copy race invite") {
                                let board = NSPasteboard.general
                                board.clearContents()
                                board.setString(invite.url.absoluteString,forType:.URL)
                                board.setString(invite.url.absoluteString,forType:.string)
                                copied = "invite"
                            }.padPreferred()
                        }
                        action(copied == "code" ? "Code copied" : "Copy room code") {
                            NSPasteboard.general.clearContents(); NSPasteboard.general.setString(code.label,forType:.string)
                            copied = "code"
                        }.padPreferred(m.invite == nil)
                    }
                }
                Text("\(m.seats.count) of 8 drivers · You are driver \(m.seat+1)").font(.headline)
                if let selection = m.selection { Text(selection.label).foregroundStyle(Color.muted) }
                if m.host {
                    action(m.selection == nil ? "Choose track and kart" : "Change track or kart") { s.chooseMode(.online) }
                        .disabled(m.starting)
                    action("Start race") { m.requestStart() }.disabled(m.selection == nil || m.seats.count < 2 || m.starting)
                } else { Text(m.selection == nil ? "Waiting for the host to choose a track." : "Waiting for the host to start.").foregroundStyle(Color.muted) }
            default: ProgressView().controlSize(.small)
            }
            action(m.phase == .idle ? "Back" : "Leave room") { s.menuBack() }
        }.padding(16).frame(maxWidth:450,alignment:.leading)
            .background(Color.glass,in:RoundedRectangle(cornerRadius:12))
    }

    private func action(_ label: String,_ go: @escaping ()->Void) -> some View {
        Button(action:go) {
            Text(label).font(.headline).frame(maxWidth:.infinity,minHeight:30)
                .padding(.vertical,2).background(Color.panel,in:RoundedRectangle(cornerRadius:7))
                .contentShape(Rectangle())
        }
    }
    private var hasServer: Bool { RoomCode.server(server) != nil }
    private var clipboard: String { NSPasteboard.general.string(forType:.string)?.trimmingCharacters(in:.whitespacesAndNewlines) ?? "" }
    private var clipboardInvite: RaceInvite? {
        guard let url = URL(string:clipboard) else { return nil }
        return RaceInvite(url:url)
    }
    private func pasteInvite() {
        if let invite = clipboardInvite { s.offerRaceInvite(invite) }
        else { s.online.status = "Copy the race invite link from the host, then paste it here." }
    }
    private func openServer() { s.online.status = ""; s.online.panel = .server }
    private func join() {
        guard RoomCode(entry) != nil else { s.online.status = "Enter the 12-character room code from the host."; return }
        guard hasServer else {
            s.online.status = "Enter the host’s room server to join with a code."; s.online.panel = .codeServer
            return
        }
        s.connectOnline(host:false,token:entry,server:server)
    }
}
