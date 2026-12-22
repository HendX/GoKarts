import SwiftUI
import QuartzCore

final class PlayActivity {
    private var token: NSObjectProtocol?
    var active: Bool { token != nil }

    func setActive(_ value: Bool) {
        guard value != active else { return }
        if value {
            token = ProcessInfo.processInfo.beginActivity(options:[.idleDisplaySleepDisabled,.idleSystemSleepDisabled],
                                                          reason:"Playing Apex Kart Lab")
        } else if let token {
            ProcessInfo.processInfo.endActivity(token)
            self.token = nil
        }
    }

    deinit { if let token { ProcessInfo.processInfo.endActivity(token) } }
}

// One display link drives both views of a lesson, so they always sample
// exactly the same track station even if the display misses a refresh.
struct FrameClock: NSViewRepresentable {
    let session: Session
    func makeNSView(context: Context) -> ClockView { ClockView(session) }
    func updateNSView(_ view: ClockView,context: Context) {}
    final class ClockView: NSView {
        let session: Session
        private var display: CADisplayLink?
        init(_ session: Session) {
            self.session = session
            super.init(frame:.zero)
        }
        required init?(coder: NSCoder) { fatalError() }
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            display?.invalidate()
            display = nil
            guard window != nil else { return }
            let link = displayLink(target:self,selector:#selector(frameTick(_:)))
            link.preferredFrameRateRange = CAFrameRateRange(minimum:30,maximum:120,preferred:60)
            link.add(to:.main,forMode:.common)
            display = link
        }
        @objc private func frameTick(_ link: CADisplayLink) { session.tick(link.targetTimestamp,pollPad:NSApp.isActive) }
    }
}
