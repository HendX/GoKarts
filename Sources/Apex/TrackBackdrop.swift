import SwiftUI
import RacingCore

/// The catalogue uses the drivable surface and its scenery, so the image
/// always follows the selected circuit, variant, elevation and direction.
struct TrackBackdrop: View {
    let s: Session
    let preview: Bool
    @State private var loaded: (String,Course)?
    private func build(_ track: Circuit, _ kart: Vehicle) -> Course {
        Course(track:track,kart,versus:kart,previewOnly:true)
    }
    private func backdrop(_ course: Course) -> Scene {
        let lap = course.lap
        let turn = lap.track.corners.first { $0.radius > lap.track.width } ?? lap.track.corners[0]
        let atGrid = lap.track.venue.isIndoor && lap.track.deckRoute == nil || VenueScenery(lap.track.worldCircuit) != nil || lap.track.worldCircuit == .portElliot
        var station: Float = atGrid ? 0 : turn.apex
        // Use the ground-level approach, never the deck above the same XY.
        if let entrance = lap.track.rentalEntrance {
            station = entrance.station
        }
        var scene = Scene(course:course,pose:lap.pose(at:station),camera:lap.track.deckRoute == nil || lap.track.deckRoute == .driftCity || lap.track.deckRoute?.isPowerPlay == true ? .chase : .high,guide:false,compare:false,motion:Motion())
        scene.circuitPreview = true
        scene.nightLighting = s.nightLighting
        if let identity = s.identity { scene.wear(identity) }
        scene.previewConditions = lap.track.sessionConditions(s.eventConditions)
        return scene
    }
    var body: some View {
        let track = s.previewCircuit, kart = s.features.kart(for:s.eventTrack)
        let key = track.timingLayout
        Group {
            if preview {
                CameraView(scene:backdrop(build(track,kart)),preview:true)
            } else if let loaded {
                CameraView(scene:backdrop(loaded.1),preview:false)
            } else {
                Color.base
            }
        }.allowsHitTesting(false).task(id:key) {
            guard !preview else { return }
            // Let rapid D-pad movement settle before allocating scenery meshes.
            do { try await Task.sleep(nanoseconds:65_000_000) } catch { return }
            let course = await Task.detached(priority:.userInitiated) {
                Course(track:track,kart,versus:kart,previewOnly:true)
            }.value
            if !Task.isCancelled { loaded = (key,course) }
        }
    }
}
