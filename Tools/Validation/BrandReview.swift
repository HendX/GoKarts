import SwiftUI
@testable import Apex

/// Review only. Leaves production artwork, bundle IDs and store records alone.
@main struct BrandReview {
    @MainActor static func main() throws {
        let sheet = VStack(spacing:30) {
            ForEach(0..<3) { i in
                HStack(spacing:28) {
                    Mark(i:i).frame(width:216,height:216).clipShape(RoundedRectangle(cornerRadius:48))
                    Mark(i:i).frame(width:48,height:48).clipShape(RoundedRectangle(cornerRadius:11))
                    ZStack {
                        Mark(i:i,banner:true)
                        HStack {
                            Spacer()
                            Image(nsImage:GridMark.wordmark).resizable().scaledToFit()
                                .frame(width:265).rotationEffect(.degrees(-5)).padding(.trailing,42)
                        }
                    }.frame(width:650,height:216).clipped()
                }
            }
        }.padding(40).background(Color(white:0.075))
        let renderer = ImageRenderer(content:sheet)
        renderer.scale = 2
        guard let image = renderer.cgImage,
              let png = NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try png.write(to:URL(fileURLWithPath:CommandLine.arguments[1]))
    }
}

private struct Mark: View {
    let i: Int
    var banner = false
    var body: some View {
        GeometryReader { g in
            let h = g.size.height
            let w = g.size.width
            ZStack {
                i == 0 ? Color.paddockGreen : Color(white:0.095)
                if i == 0 {
                    Chequer().foregroundStyle(Color.racingCream.opacity(0.18)).rotationEffect(.degrees(-9))
                } else if i == 1 {
                    RacePlate().fill(Color(red:0.89,green:0.4,blue:0.085))
                        .frame(width:h*1.3,height:h*1.5).position(x:h*0.4,y:h*0.5)
                } else {
                    Circle().fill(Color.racingCream).frame(width:h*0.86).position(x:h*(banner ? 0.62 : 0.5),y:h*0.5)
                    Circle().fill(Color.paddockGreen).frame(width:h*0.805).position(x:h*(banner ? 0.62 : 0.5),y:h*0.5)
                }
                HStack(spacing:h*0.018) {
                    ForEach(0..<3) { index in
                        RacePlate().fill([Color.racingOrange,.racingCream,.teal][index])
                            .frame(width:h*0.09,height:h*1.6)
                    }
                }.rotationEffect(.degrees(i == 2 ? 68 : 24))
                    .position(x:banner ? w*(i == 2 ? 0.28 : 0.39) : h*0.21,y:h*0.65)
                let side = h * [1.14,0.96,0.77][i]
                Image(nsImage:GridMark.emu).resizable().scaledToFit()
                    .frame(width:side,height:side).clipShape(Circle())
                    .rotationEffect(.degrees(i == 1 ? -12 : 0))
                    .position(x:h*(banner ? 0.62 : 0.5),y:h*0.5)
            }.frame(width:w,height:h).clipped()
        }
    }
}
