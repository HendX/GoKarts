import SwiftUI
import AppKit
import RacingCore

/// The main window owns the display clock. This window only renders player two.
@MainActor final class SecondPlayerWindow: NSObject, NSWindowDelegate {
    private(set) var window: NSWindow?
    private weak var session: Session?

    func present(_ s: Session) {
        guard s.second != nil else { dismiss(); return }
        if window?.isVisible == true { return }
        session = s
        let main = NSApp.mainWindow ?? NSApp.windows.first(where: { $0.isVisible })
        let monitor = NSScreen.screens.first { $0 != main?.screen } ?? main?.screen ?? NSScreen.main
        let available = monitor?.visibleFrame ?? NSRect(x:0,y:0,width:1080,height:720)
        let width = min(1080,available.width*0.94), height = min(720,available.height*0.9)
        let rect = NSRect(x:available.midX-width/2,y:available.midY-height/2,width:width,height:height)
        let w = NSWindow(contentRect:rect,styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
        w.title = "Emu Karts — Player 2"
        w.titleVisibility = .visible
        w.isReleasedWhenClosed = false
        w.minSize = NSSize(width:640,height:440)
        w.collectionBehavior = [.fullScreenPrimary]
        w.contentView = NSHostingView(rootView:SecondPlayerView(s:s).preferredColorScheme(.dark))
        w.delegate = self
        window = w
        w.orderFront(nil)
    }
    func dismiss() {
        window?.delegate = nil
        window?.close()
        window = nil
    }
    func windowWillClose(_ notification: Notification) {
        window = nil
        if let session,session.second != nil,session.menu.isEmpty { session.pauseMenu() }
    }
}

struct SecondPlayerView: View {
    let s: Session
    var preview = false
    var body: some View {
        GeometryReader { geometry in
            content(scale:s.hudSize.scale(in:geometry.size))
        }
    }
    @ViewBuilder private func content(scale: CGFloat) -> some View {
        if let player = s.second {
            let car = player.drive
            let forecast = s.guide && !car.inPitLane ? s.course.lap.pedalGuide.forecast(at:car.pose.station,speed:car.pose.speed,tyreGrip:car.tyreGrip) : nil
            let scene = s.secondScene(player,forecast:forecast)
            VStack(spacing:0) {
                if let race = s.raceEvent {
                    RaceHeader(race:race,drive:car,trial:player.timing,driver:"Player 2",position:3-s.duelPosition,
                               fieldSize:2,finished:player.finish != nil,paused:!s.menu.isEmpty && s.menu.last != .finish)
                        .padding(.horizontal).padding(.vertical,6).scaledRaceHUD(scale)
                }
                CameraView(scene:scene,preview:preview).frame(maxWidth:.infinity,maxHeight:.infinity).clipped()
                    .overlay {
                        if s.running && s.menu.isEmpty && !s.settings {
                            SideWarnings(scene:scene,velocity:car.velocity,scale:scale)
                        }
                    }
                    .overlay {
                        if s.hudHeight != .low { instruments(player).scaledRaceHUD(scale).positionedRaceInstruments(s.hudHeight) }
                    }
                    .overlay(alignment:.leading) {
                        VStack(alignment:.leading,spacing:8) {
                            if player.finish != nil || s.menu.last == .finish { RaceClassification(session:s,viewer:2) }
                            if (player.finish != nil || s.menu.last == .pause || s.menu.last == .finish),
                               player.timing.lastCornerLap != nil || !player.timing.cornerSplits.isEmpty {
                                CornerLossReview(trial:player.timing,plan:s.course.mapPlan,lapNumber:car.laps+1)
                                    .frame(width:310)
                            }
                        }.padding(16)
                    }
                if s.hudHeight == .low { instruments(player).scaledRaceHUD(scale) }
            }.background(Color.base)
        }
    }
    private func instruments(_ player: LocalDriver) -> some View {
        ZStack(alignment:.bottom) {
            if player.camera != .map {
                TrackMap(s:s,playerTwo:true).frame(width:126,height:78).frame(maxWidth:.infinity,alignment:.trailing)
            }
            DrivingInstruments(pose:player.visiblePose,vehicle:s.vehicle,formula:player.drive.formula,
                               showBattery:s.vehicle == .formula,compact:true,reverse:player.drive.inReverse,circuit:s.track)
        }.frame(maxWidth:.infinity).padding(.horizontal,12).padding(.vertical,4)
    }
}
