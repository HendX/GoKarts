import Foundation
#if !BAKED_SCENE
import RacingCore
#endif

enum EventMenuAction: String {
    case sessionInfo = "Session details", resume = "Resume", settings = "Settings", assists = "Assists", tools = "Practice tools", drills = "Formula drills"
    case nextRound = "Next race"
    case garage = "Race setup"
    case ghosts = "Choose ghost"
    case restart = "Restart", lobby = "Return to lobby", exit = "Main Menu"

    static let pauseRows: [Self] = [.resume,.settings,.restart,.exit]

    static let quickFinish: [Self] = [.restart,.garage,.exit]

    static func finishRows(quick: Bool, hasNext: Bool) -> [Self] {
        if hasNext { return [.nextRound,.restart,.exit] }
        return quick ? quickFinish : [.restart,.exit]
    }

    var quickTitle: String { self == .restart ? "Race again" : rawValue }

    func moving(_ delta: Int, in rows: [Self]) -> Self {
        guard let i = rows.firstIndex(of:self) else { return rows.first ?? self }
        return rows[min(rows.count-1,max(0,i+delta))]
    }

    func title(in meeting: RaceMeeting?) -> String {
        if let meeting {
            if self == .restart { return "Retry "+meeting.rounds[meeting.index].title.lowercased() }
            if self == .nextRound, let next = meeting.rounds.dropFirst(meeting.index+1).first {
                return "Start "+next.title.lowercased()
            }
        }
        return rawValue
    }

    var icon: String {
        switch self {
        case .resume: return "play.fill"
        case .assists: return "steeringwheel"
        case .settings: return "slider.horizontal.3"
        case .sessionInfo: return "chart.bar.xaxis"
        case .ghosts: return "timer"
        case .tools: return "steeringwheel"
        case .drills: return "flag.2.crossed"
        case .nextRound: return "flag.checkered"
        case .garage: return "steeringwheel"
        case .restart: return "arrow.counterclockwise"
        case .exit: return "rectangle.portrait.and.arrow.right"
        case .lobby: return "person.3"
        }
    }
}

enum SettingsCategory: String, CaseIterable {
    case controls = "Controls", audio = "Audio", assists = "Assists", display = "Display"
    var icon: String {
        switch self {
        case .controls: "gamecontroller.fill"
        case .audio: "speaker.wave.2.fill"
        case .assists: "steeringwheel"
        case .display: "display"
        }
    }
}
