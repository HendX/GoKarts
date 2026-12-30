import SwiftUI
@main enum Launch {
    @MainActor static func main() {
        let args = CommandLine.arguments
        do {
            if args.count == 3, args[1] == "--forces" {
                try ForceTest.run(URL(fileURLWithPath:args[2]))
            } else if args.count == 3, args[1] == "--suite" {
                try Experiment.suite(URL(fileURLWithPath:args[2]))
            } else if args.count == 3, args[1] == "--crawl" {
                try Crawl.run(URL(fileURLWithPath:args[2]))
            } else if args.count == 3, args[1] == "--recovery" {
                try Recovery.run(URL(fileURLWithPath:args[2]))
            } else if args.count == 3, args[1] == "--brake-sweep" {
                try BrakeSweep.run(URL(fileURLWithPath:args[2]))
            } else if args.count == 3, args[1] == "--handling" {
                try Handling.run(URL(fileURLWithPath:args[2]))
            } else if args.count == 4, ["--replay","--standard"].contains(args[1]) {
                try Experiment.replay(URL(fileURLWithPath:args[2]),to:URL(fileURLWithPath:args[3]),contacts:args[1] == "--replay")
            } else if args.count == 1 { LabApp.main() }
            else if args.count == 3, ["--capture","--capture-standard","--capture-braking","--capture-force"].contains(args[1]) {
                let b = Bench()
                for _ in 0..<96 { b.advance() }
                b.standard = args[1] == "--capture-standard"
                let panel = args[1] == "--capture-force" ? AnyView(ForcePanel {}) : args[1] == "--capture-braking" ? AnyView(BrakePanel {}) : AnyView(LabPanel(bench:b))
                let render = ImageRenderer(content:panel.environment(\.colorScheme,.dark))
                guard let image = render.cgImage,
                      let data = NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:]) else { throw LabError.invalidState }
                try data.write(to:URL(fileURLWithPath:args[2]))
            } else { print("PhysicsLab [--suite folder | --forces trace.csv | --capture-force panel.png | --handling results.csv | --recovery results.csv | --brake-sweep results.csv | --crawl results.csv | --replay tape.json output.csv | --standard tape.json output.csv | --capture panel.png | --capture-standard panel.png | --capture-braking panel.png]") }
        } catch { print(error); exit(1) }
    }
}
