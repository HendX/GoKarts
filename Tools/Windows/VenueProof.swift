import Foundation

/// Diagnostic vector renderer for the portable build. No Apple frameworks or web runtime.
struct VenueProof {
    let maps: [String:[Int]]

    init(directory: URL, entries: [VenueEntry]) throws {
        maps = try JSONDecoder().decode([String:[Int]].self,from:Data(contentsOf:directory.appendingPathComponent("outlines.json")))
        let keys = entries.flatMap(\.layouts)
        guard Set(keys) == Set(maps.keys), keys.count == maps.count,
              maps.values.allSatisfy({ $0.count == 384 && $0.allSatisfy { (-510...510).contains($0) } }) else {
            throw CoreSmoke.Failure("Preview outlines do not match venue catalogue")
        }
    }

    func draw(_ menu: VenueMenu, width w: Double, height h: Double) -> String {
        let inset = h < 490 ? 10.0 : 30.0
        let m = VenueMetrics(width:w,height:h-48,inset:inset)
        let cream = "#fff2d4", green = "#003729", orange = "#ff620c", ice = "#4adaff"
        var svg = """
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 \(w) \(h)" width="\(w)" height="\(h)">
        <defs><linearGradient id="bg" x2="1" y2="0.5"><stop stop-color="#034332"/><stop offset="1" stop-color="#060b0c"/></linearGradient></defs>
        <rect width="100%" height="100%" fill="url(#bg)"/>
        <g font-family="Arial, sans-serif" font-weight="900" font-style="italic">
        """
        func text(_ s: String,_ x: Double,_ y: Double,_ size: Double,_ color: String,center: Bool = false) {
            let value = s.replacingOccurrences(of:"&",with:"&amp;").replacingOccurrences(of:"<",with:"&lt;")
            svg += "<text x='\(x)' y='\(y)' font-size='\(size)' text-anchor='\(center ? "middle" : "start")' fill='\(color)'>\(value)</text>"
        }
        func outline(_ id: String,_ x: Double,_ y: Double,_ span: Double,_ color: String,_ weight: Double) {
            guard let v = maps[id] else { return }
            let path = Swift.stride(from:0,to:v.count,by:2).map { "\(v[$0]),\(v[$0+1])" }.joined(separator:" ")
            svg += "<polygon transform='translate(\(x) \(y)) scale(\(span/1000))' points='\(path)' fill='none' stroke='\(color)' stroke-linejoin='round' stroke-width='\(weight*1000/span)'/>"
        }
        let y = h-m.cardHeight-6, mid = (y+26)/2
        let rows = menu.visible
        guard let i = rows.firstIndex(where:{ $0.key == menu.preview }), let key = menu.layout else { return svg+"</g></svg>" }
        let selected = rows[i]
        text("TIME TRIAL",inset,30,16*m.scale,cream)
        for (n,f) in menu.filters.reversed().enumerated() {
            let label = menu.choices[f] ?? f.allLabel
            text(label,w-inset-(Double(n)*130+64)*m.scale,30,14*m.scale,menu.filter == f ? orange : cream,center:true)
        }
        text(selected.states.joined(separator:" / "),inset,mid-m.heading,14*m.scale,ice)
        text(selected.title,inset,mid,m.heading,cream)
        text(menu.layouts.count > 1 ? key : selected.settings.joined(separator:" / "),inset,mid+26*m.scale,14*m.scale,menu.choosingLayout ? orange : cream)
        let left = m.summaryWidth+inset
        let span = min(w-left-2*inset,y-90)
        outline(key,(w+left)/2,mid,span,green,13*m.scale)
        outline(key,(w+left)/2,mid,span,cream,8*m.scale)
        if !m.compact { text("PICK YOUR CIRCUIT    \(i+1) / \(rows.count)",inset,y-16,15*m.scale,cream) }
        let stride = m.cardWidth+8
        let first = max(0,i-Int(w/stride/2))
        for n in first..<rows.count {
            let row = rows[n], active = n == i
            let x = inset+Double(n-first)*stride
            if x >= w { break }
            let right = x+m.cardWidth, bottom = y+m.cardHeight-4
            let ink = active ? green : cream
            svg += "<path d='M\(x+14) \(y) H\(right) L\(right-14) \(bottom) H\(x) Z' fill='\(active ? cream : "#020b09")'/>"
            if active { svg += "<path d='M\(x) \(bottom) H\(right-14)' stroke='\(orange)' stroke-width='4'/>" }
            let center = x+m.cardWidth/2
            outline(active ? key : row.layouts[0],m.compact ? x+44 : center,y+m.cardHeight*0.32,m.compact ? 44 : 65*m.scale,ink,3*m.scale)
            text(row.title,m.compact ? x+76 : center,bottom-31*m.scale,16*m.scale,ink,center:!m.compact)
            text(row.states.joined(separator:" / "),m.compact ? x+76 : center,bottom-10*m.scale,12*m.scale,active ? green : ice,center:!m.compact)
        }
        return svg+"</g></svg>"
    }
}
