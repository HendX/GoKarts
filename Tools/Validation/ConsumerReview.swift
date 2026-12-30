import Foundation
import RacingCore
@testable import Apex

/// Exercise the actual shipping session and its saved-event adapter. No
/// controller injection or renderer. A missing venue must fail the run.
@main struct ConsumerReview {
    private struct Catalogue: Decodable {
        struct Item: Decodable { let productID, type: String }
        let products: [Item]
    }
    @MainActor static func main() throws {
        let fixture = URL(fileURLWithPath:#filePath).deletingLastPathComponent().appendingPathComponent("Coast.storekit")
        let catalogue = try JSONDecoder().decode(Catalogue.self, from:Data(contentsOf:fixture))
        precondition(catalogue.products.count == 1 && catalogue.products[0].productID == ClubStore.productID &&
                     catalogue.products[0].type == "NonConsumable", "Local product mismatch")
        let routes = UserDefaults(suiteName:UUID().uuidString)!
        defer { routes.removeObject(forKey:Mastery.key) }
        let library = EventTrack.all.filter { GameFeatures.shipping.admits($0) }
        precondition(Set(library.map(\.name)) == GameFeatures.candidates)
        for route in library + [.deck(.driftCity)] {
            Mastery.record(route.name,store:routes)
            for mode in [GameMode.trial,.race] {
                autoreleasepool {
                    let suite = UUID().uuidString
                    let store = UserDefaults(suiteName:suite)!
                    defer { store.removePersistentDomain(forName:suite) }
                    let s = Session.mainMenu(storage:store,features:.shipping)
                    s.identity = DriverLook(name:"Lou",number:83,body:.blue,helmet:.red)
                    s.chooseMode(mode)
                    precondition(s.trackSites.contains { $0.siteName == route.siteName },route.name)
                    s.pickTrack(route)
                    s.enterGarage()
                    s.startEvent()
                    func check(_ game: Session) {
                        if game === s {
                            precondition(game.drivingScene.appearance == game.identity && game.drivingScene.driverNumber == 83)
                        }
                        precondition(game.menu.isEmpty && game.eventMode == mode,route.name)
                        precondition(EventTrack.model(game.track) == route && game.vehicle == .electric,route.name)
                        precondition((game.raceEvent != nil) == mode.isRace)
                    }
                    check(s)
                    s.pauseMenu()
                    precondition(s.menu == [.pause])
                    s.resumeEvent()
                    check(s)
                    s.restartEvent()
                    check(s)
                    s.leaveEvent()
                    precondition(s.menu == [.home])
                    let restored = Session.mainMenu(storage:store,features:.shipping)
                    if route.admission == .study {
                        precondition(restored.lastKartEvent == nil && !Mastery.routes(routes).contains(route.name))
                        print(route.name,mode.rawValue,"offline only OK")
                        return
                    }
                    restored.driveAgain()
                    check(restored)
                    restored.leaveEvent()
                    print(route.name,mode.rawValue,"OK")
                }
            }
        }
        precondition(Mastery.routes(routes) == GameFeatures.candidates)
        precondition(ClubColour.allCases.allSatisfy { $0.premium || $0.unlocked(Mastery.routes(routes).count,owned:false) })
    }
}
