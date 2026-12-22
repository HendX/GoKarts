import Foundation

struct RoomCode: Equatable {
    static let alphabet = Array("0123456789ABCDEFGHJKMNPQRSTVWXYZ")
    let raw: String

    init() { raw = String((0..<12).map { _ in Self.alphabet.randomElement()! }) }
    init?(_ input: String) {
        let value = input.trimmingCharacters(in:.whitespacesAndNewlines).uppercased()
        let parts = value.split(separator:"-",omittingEmptySubsequences:false)
        guard parts.count == 1 || (parts.count == 3 && parts.allSatisfy({ $0.count == 4 })) else { return nil }
        let letters = parts.joined()
        guard letters.count == 12, letters.allSatisfy(Self.alphabet.contains) else { return nil }
        raw = letters
    }
    var label: String { [raw.prefix(4),raw.dropFirst(4).prefix(4),raw.suffix(4)].joined(separator:"-") }

    static func server(_ origin: String) -> URLComponents? {
        guard let c = URLComponents(string:origin.trimmingCharacters(in:.whitespacesAndNewlines)),
              c.scheme?.lowercased() == "https", let name = c.host, !name.isEmpty,
              c.user == nil, c.password == nil, c.query == nil, c.fragment == nil,
              c.path == "" || c.path == "/" else { return nil }
        return c
    }
    func endpoint(on origin: String, host: Bool) -> URL? {
        guard var c = Self.server(origin) else { return nil }
        c.scheme = "wss"; c.path = "/v2/"+raw+(host ? "/host" : "/guest")
        return c.url
    }
}

/// A guest link uses the relay's authority and contains only the room code.
struct RaceInvite: Equatable, Identifiable {
    let code: RoomCode
    let server: String
    let url: URL
    var id: URL { url }

    init?(code: RoomCode, server: String) {
        guard var parts = RoomCode.server(server) else { return nil }
        parts.scheme = "https"
        parts.host = parts.host?.lowercased()
        parts.path = ""
        guard let origin = parts.url else { return nil }
        parts.scheme = "apexkart"
        parts.path = "/join/"+code.label
        guard let link = parts.url else { return nil }
        self.code = code
        self.server = origin.absoluteString
        self.url = link
    }

    init?(url: URL) {
        guard var parts = URLComponents(url:url,resolvingAgainstBaseURL:false),
              parts.scheme?.lowercased() == "apexkart",
              parts.percentEncodedPath.hasPrefix("/join/"),
              let code = RoomCode(String(parts.percentEncodedPath.dropFirst(6))) else { return nil }
        parts.scheme = "https"
        parts.path = ""
        guard let origin = parts.url else { return nil }
        self.init(code:code,server:origin.absoluteString)
    }
}

enum RoomFrame {
    case seat(Int), roster([Int]), lock([Int],Int), reopened([Int]), departed(Int), startDeclined
    case control(Int,String), motion(Int,Data), error(String)

    init?(_ message: URLSessionWebSocketTask.Message) {
        switch message {
        case .data(let bytes):
            guard bytes.count == OnlineSnapshot.byteCount+1, let id = bytes.first, id < 8 else { return nil }
            self = .motion(Int(id),Data(bytes.dropFirst()))
        case .string(let text):
            guard let tag = text.first, text.utf8.count <= 8192 else { return nil }
            let rest = text.dropFirst()
            switch tag {
            case "@","-":
                guard rest.count == 1, let n = Int(rest), (0..<8).contains(n) else { return nil }
                self = tag == "@" ? .seat(n) : .departed(n)
            case "+","=","!":
                let fields = rest.split(separator:":",omittingEmptySubsequences:false)
                guard fields.count == (tag == "!" ? 2 : 1), let list = fields.last else { return nil }
                let ids = list.compactMap(\.wholeNumberValue)
                guard ids.first == 0, ids.count == list.count, ids.count <= 8,
                      ids.allSatisfy({ $0 < 8 }), ids == Array(Set(ids)).sorted() else { return nil }
                if tag == "!" {
                    guard let round = Int(fields[0]), round > 0 else { return nil }
                    self = .lock(ids,round)
                } else { self = tag == "+" ? .roster(ids) : .reopened(ids) }
            case "?" where rest.isEmpty: self = .startDeclined
            default:
                guard let id = tag.wholeNumberValue, id < 8, rest.first == "{" else { return nil }
                self = .control(id,String(rest))
            }
        @unknown default: return nil
        }
    }
}

private final class RoomRedirectPolicy: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

@MainActor final class OnlineConnection {
    private let session: URLSession
    private let socket: URLSessionWebSocketTask
    private let event: (RoomFrame)->Void
    private var closed = false
    private var sending = false
    private var controls = [URLSessionWebSocketTask.Message]()
    private var latestMotion: Data?
    private var heartbeat: Task<Void,Never>?

    init(endpoint: URL, key: String, event: @escaping (RoomFrame)->Void) {
        self.event = event
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpShouldSetCookies = false
        configuration.urlCredentialStorage = nil
        session = URLSession(configuration:configuration,delegate:RoomRedirectPolicy(),delegateQueue:nil)
        var request = URLRequest(url:endpoint)
        if !key.isEmpty { request.setValue("Bearer "+key,forHTTPHeaderField:"Authorization") }
        socket = session.webSocketTask(with:request)
        socket.maximumMessageSize = 8192
    }
    func start() {
        socket.resume()
        heartbeat = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for:.seconds(25)) } catch { return }
                guard let self, !closed else { return }
                socket.sendPing { [weak self] error in
                    if error != nil { Task { @MainActor in self?.fail() } }
                }
            }
        }
        Task {
            do {
                while !closed {
                    let message = try await socket.receive()
                    guard !closed else { return }
                    if let frame = RoomFrame(message) { event(frame) }
                }
            } catch { fail() }
        }
    }
    func send(_ packet: URLSessionWebSocketTask.Message) {
        guard !closed else { return }
        switch packet {
        case .string:
            guard controls.count < 128 else { fail(); return }
            controls.append(packet)
        case .data(let bytes): latestMotion = bytes
        @unknown default: return
        }
        guard !sending else { return }
        sending = true
        Task {
            defer { sending = false }
            do {
                while !closed {
                    let next: URLSessionWebSocketTask.Message
                    if !controls.isEmpty { next = controls.removeFirst() }
                    else if let bytes = latestMotion { next = .data(bytes); latestMotion = nil }
                    else { return }
                    try await socket.send(next)
                }
            } catch { fail() }
        }
    }
    private func fail() {
        guard !closed else { return }
        let message: String
        switch (socket.response as? HTTPURLResponse)?.statusCode {
        case 403: message = "The room server requires a valid host key."
        case 404,409: message = "Room unavailable. Check the code, server and whether the race has started."
        default: message = "Disconnected from the room. Check the server address and connection."
        }
        close(); event(.error(message))
    }
    func close() {
        closed = true
        heartbeat?.cancel()
        socket.cancel(with:.normalClosure,reason:nil)
        session.invalidateAndCancel()
    }
}
