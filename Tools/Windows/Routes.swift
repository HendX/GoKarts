import Foundation
#if AUTHOR_PACK
import RacingCore
#endif

// Resolve the same stable layout IDs in the author and the portable runtime.
enum Routes {
    struct Preview: Codable {
        var north: V
        var badge: String
        var elevated: [Bool]
    }
    static func circuit(_ id:String) -> Circuit? {
        CircuitID.all.first { $0.name == id }?.makeCircuit()
    }
    static func file(_ key:String) -> String {
        key.utf8.map { String(format:"%02x",$0) }.joined()+".ekw"
    }
    static func entries(_ url:URL) throws -> [VenueEntry] {
        let entries = try JSONDecoder().decode([VenueEntry].self,from:Data(contentsOf:url))
        let keys = entries.flatMap(\.layouts)
        guard !keys.isEmpty, Set(keys).count == keys.count,
              entries.allSatisfy({ !$0.layouts.isEmpty }), keys.allSatisfy({ circuit($0) != nil }) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return entries
    }
}

/// Layout of the portable atlas, shared between the author and the UI adapter.
enum MenuAtlas {
    static let signature = Data("EKU2".utf8)
    static let choices = 2...3
    static let variants = 3
    static let width = 372
    static let gap = 6
    static let height = 48
    static func optionWidth(_ count:Int) -> Int { (width+gap)/count-gap }
    static func tile(_ count:Int,selected:Bool,focused:Bool) -> Int {
        5+(count-choices.lowerBound)*variants+(focused ? 2 : selected ? 1 : 0)
    }
    static var lastTile:Int { tile(choices.upperBound,selected:true,focused:true) }
}
