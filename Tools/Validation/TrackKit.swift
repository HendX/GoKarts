// Local authoring only. A package carries one bounded document, never files,
// executable instructions, asset URLs or paths to resolve during import.
import CryptoKit
import Foundation
@testable import RacingCore

enum TrackKit {
    static let version = "0.2.0"
    static let profile = "indoor.fillet.v1"
    static let packageVersion = 1
    static let resources: URL = {
        let adjacent = Bundle.main.executableURL!.deletingLastPathComponent().appendingPathComponent("Tracks")
        #if AUTHORING_KIT
        return adjacent
        #else
        return URL(fileURLWithPath:"Tracks",isDirectory:true)
        #endif
    }()

    static func requireDraft(_ doc: TrackDocument) throws {
        guard doc.schemaVersion == 1, doc.profile == profile, doc.provenance == "fictional" else {
            throw TrackDocument.Issue("Only fictional indoor.fillet.v1 drafts can be packaged")
        }
        for layout in doc.layouts { _ = try doc.compile(layout:layout.id) }
    }

    static func package(_ doc: TrackDocument, producer: String = version) throws -> Data {
        try requireDraft(doc)
        let bytes = try doc.encoded()
        let hash = SHA256.hash(data:bytes).map { String(format:"%02x",$0) }.joined()
        let manifest: [String:Any] = ["packageVersion":packageVersion,"sdk":producer,"profile":profile,
            "venue":doc.id,"layouts":doc.layouts.map(\.id),"contentVersion":doc.contentVersion,
            "sha256":hash,"provenance":doc.provenance,"licence":"private review only"]
        return try JSONSerialization.data(withJSONObject:["manifest":manifest,
            "track":JSONSerialization.jsonObject(with:bytes)],options:[.sortedKeys,.withoutEscapingSlashes])
    }

    static func unpack(_ data: Data) throws -> TrackDocument {
        guard let root = try JSONSerialization.jsonObject(with:data) as? [String:Any],
              let raw = root["track"] as? [String:Any] else { throw TrackDocument.Issue("Missing /track") }
        let doc = try TrackDocument.load(JSONSerialization.data(withJSONObject:raw))
        // Exact canonical envelope rejects extra fields and conflicting IDs.
        guard let manifest = root["manifest"] as? [String:Any],
              let producer = manifest["sdk"] as? String, [version,"0.1.0"].contains(producer),
              try package(doc,producer:producer) == data else {
            throw TrackDocument.Issue("Incompatible or altered package. Repackage the source with SDK "+version)
        }
        return doc
    }

    static func read(_ url: URL) throws -> TrackDocument {
        let file = try FileHandle(forReadingFrom:url)
        defer { try? file.close() }
        let packaged = url.pathExtension == "emutrack"
        #if AUTHORING_KIT
        let limit = packaged ? 262144 : 131072
        #else
        let limit = packaged ? 262144 : TrackDocument.maximumBytes
        #endif
        let data = try file.read(upToCount:limit+1) ?? Data()
        guard data.count <= limit else { throw TrackDocument.Issue("File exceeds \(limit) bytes") }
        if packaged { return try unpack(data) }
        let doc = try TrackDocument.load(data)
        #if AUTHORING_KIT
        try requireDraft(doc)
        #endif
        return doc
    }

    static func command(_ args: [String]) {
        do {
            var result: [String:Any] = ["ok":true,"sdk":version,"profile":profile,"packageVersion":packageVersion]
            switch (args.first,args.count) {
            case ("--version",1): break
            case ("--catalogue",1):
                result["catalogue"] = try JSONSerialization.jsonObject(with:Data(contentsOf:resources.appendingPathComponent("authoring.json")))
            case ("--init",2), ("--package",3), ("--extract",3):
                let packing = args[0] == "--package"
                let input = args[0] == "--init" ? resources.appendingPathComponent("Examples/shed-four.json") : URL(fileURLWithPath:args[1])
                let output = URL(fileURLWithPath:args.last!)
                guard output.pathExtension == (packing ? "emutrack" : "json"),
                      (args[0] == "--extract") == (input.pathExtension == "emutrack") else {
                    throw TrackDocument.Issue("Use .json for drafts and .emutrack for packages")
                }
                let doc = try read(input)
                try requireDraft(doc)
                let bytes = try packing ? package(doc) : doc.encoded()
                try bytes.write(to:output,options:.withoutOverwriting)
                result["file"] = output.path
                result["id"] = doc.id
            default: throw TrackDocument.Issue("Check command and argument count with --help")
            }
            let data = try JSONSerialization.data(withJSONObject:result,options:[.sortedKeys,.withoutEscapingSlashes])
            print(String(decoding:data,as:UTF8.self))
        } catch {
            let report: [String:Any] = ["ok":false,"error":String(describing:error),"hint":"Check input, file extension and unused output path"]
            if let data = try? JSONSerialization.data(withJSONObject:report) { print(String(decoding:data,as:UTF8.self)) }
            exit(1)
        }
    }
}
