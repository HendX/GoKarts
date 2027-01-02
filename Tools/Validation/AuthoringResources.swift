// Link this in place of SwiftPM's generated resource accessor in the local
// Mac kit. Never look in a developer checkout if the kit is incomplete.
import Foundation

extension Bundle {
    static nonisolated let module: Bundle = {
        let url = Bundle.main.executableURL!.deletingLastPathComponent().appendingPathComponent("Resources.bundle")
        guard let assets = Bundle(url:url) else { fatalError("Missing SDK Resources.bundle") }
        return assets
    }()
}
