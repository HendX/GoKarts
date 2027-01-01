import SwiftUI

/// Work in macOS points, independent of Metal drawable scale. Preserve a wide
/// scene beyond the reading area on ultrawides, and reserve space for TV edges.
struct MenuLayout {
    let scale, width, height, viewportWidth: CGFloat
    var compact: Bool { width < 1160 || height < 735 }
    var inset: CGFloat { compact ? 30 : 52 }
    init(_ size: CGSize) {
        let factor = max(0.1,min(size.width/1000,size.height/700))
        let zoom = max(1,min(size.width/1320,size.height/782))
        let scale = min(factor,zoom)
        self.scale = scale
        viewportWidth = size.width/scale
        width = min(1570,viewportWidth)
        height = min(930,size.height/scale)
    }
}

struct ConsoleLayer<Content: View>: View {
    @ViewBuilder let content: (MenuLayout) -> Content
    var body: some View {
        GeometryReader { g in
            let layout = MenuLayout(g.size)
            content(layout)
                .frame(width:layout.width,height:layout.height)
                .scaleEffect(layout.scale)
                .position(x:g.size.width/2,y:g.size.height/2)
        }
    }
}

struct CircuitLabBadge: View {
    var body: some View {
        Text("CIRCUIT LAB   /   FICTIONAL ROUTE")
            .font(.system(size:13,weight:.heavy)).tracking(1.1)
            .lineLimit(1).fixedSize()
            .foregroundStyle(.black).padding(.horizontal,12).padding(.vertical,6)
            .background(Color.orange).allowsHitTesting(false)
    }
}

struct GridMark: View {
    var height: CGFloat = 42
    private static func asset(_ name: String) -> NSImage {
        let bundle = Bundle.main.bundleURL.pathExtension == "app" ? Bundle.main : Bundle.module
        return bundle.url(forResource:name,withExtension:"png",subdirectory:"Brand").flatMap { NSImage(contentsOf:$0) }
            ?? NSImage(contentsOfFile:"Sources/Apex/Brand/"+name+".png") ?? NSImage()
    }
    static let emu = asset("Emu"), wordmark = asset("Wordmark")
    var body: some View {
        HStack(spacing:height*0.13) {
            Image(nsImage:Self.emu).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius:height*0.2))
            Image(nsImage:Self.wordmark).resizable().scaledToFit()
        }.frame(height:height).fixedSize(horizontal:true,vertical:false)
            .accessibilityElement(children:.ignore).accessibilityLabel("Emu Karts")
    }
}

/// Animate only paint on the new surface. An outgoing preference tree that
/// survives the pop can leave a quickly reopened page without input targets.
struct MenuEntrance: ViewModifier {
    let enabled: Bool
    @State private var appeared = false
    func body(content: Content) -> some View {
        content.opacity(!enabled || appeared ? 1 : 0.58)
            .onAppear {
                if enabled { withAnimation(RaceMotion.reveal) { appeared = true } }
            }
    }
}
