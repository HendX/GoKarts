import Foundation
#if canImport(simd) && !PORTABLE_VECTORS
import simd
#endif

/// Top-down premultiplied RGBA, composed over the resolved HDR scene.
final class Overlay {
    struct Sprite { let w,h,advance: Int; let data: [UInt32] }
    var pixels = [UInt32](repeating:0,count:1280*720)
    private var atlas = [Int:Sprite]()
    var map: TrialFrame
    let cream: UInt32 = 0xffd8f2ff, green: UInt32 = 0xff213900, orange: UInt32 = 0xff1663ff
    let lime: UInt32 = 0xff39ffcc, cyan: UInt32 = 0xfff4dd47
    init(_ url: URL,track: Circuit) throws {
        map = TrialFrame(track)
        let bytes = try Data(contentsOf:url)
        let error = CoreSmoke.Failure("Incompatible interface atlas. Rebuild the development kit.")
        guard bytes.prefix(4) == MenuAtlas.signature else { throw error }
        var offset = 4
        func word() -> Int {
            defer { offset += 4 }
            return bytes.withUnsafeBytes { Int($0.loadUnaligned(fromByteOffset:offset,as:UInt32.self)) }
        }
        for id in Array(1...MenuAtlas.lastTile)+Array(32...126) {
            guard offset+16 <= bytes.count, word() == id else { throw error }
            let w = word(), h = word(), advance = word()
            guard (1...4096).contains(w),(1...4096).contains(h),advance <= w,offset+w*h*4 <= bytes.count else { throw error }
            if id == 4 && (w != 1280 || h != 720) { throw error }
            let end = offset+w*h*4
            let data = bytes.withUnsafeBytes { Array($0.bindMemory(to:UInt32.self)[offset/4..<end/4]) }
            atlas[id] = Sprite(w:w,h:h,advance:advance,data:data)
            offset = end
        }
    }
    func box(_ x:Int,_ y:Int,_ w:Int,_ h:Int,_ color:UInt32, cut:Int = 0) {
        guard x>=0,y>=0,w>0,h>0,x+w<=1280,y+h<=720 else { return }
        for j in 0..<h {
            let start = (j+y)*1280+x
            let inset = cut*(h-j)/h
            for i in inset..<(w-cut+inset) { pixels[start+i] = color }
        }
    }
    // Blend two channels at a time with no cross-channel carry.
    static func scale(_ v:UInt32,_ a:UInt32) -> UInt32 {
        let mask:UInt32 = 0x00ff00ff
        return (((v & mask)*a)>>8 & mask) | ((((v>>8) & mask)*a) & 0xff00ff00)
    }
    func sprite(_ id:Int,_ x:Int,_ y:Int,_ size:Int = 40,_ tint:UInt32? = nil) {
        guard let g = atlas[id] else { return }
        let w = g.w*size/40, h = g.h*size/40
        for j in 0..<h where (0..<720).contains(y+j) {
            let row = j*g.h/h*g.w
            for i in 0..<w where (0..<1280).contains(x+i) {
                let v = g.data[row+i*g.w/w], a = v>>24
                if a == 0 { continue }
                let k = (y+j)*1280+x+i
                let src = tint.map { Self.scale($0,a+1) } ?? v
                pixels[k] = src &+ Self.scale(pixels[k],255-a)
            }
        }
    }
    func text(_ str:String,_ x:Int,_ y:Int,_ size:Int = 22,_ color:UInt32 = 0xffffffff,right:Bool = false,center:Bool = false) {
        var pen = x
        let ids = str.unicodeScalars.map { (32...126).contains(Int($0.value)) ? Int($0.value) : 45 }
        func advance(_ id:Int) -> Int { (atlas[id]!.advance*size+20)/40 }
        if right || center { pen -= ids.reduce(0) { $0 + advance($1) } / (center ? 2 : 1) }
        for id in ids {
            sprite(id,pen-size/4,y,size,color)
            pen += advance(id)
        }
    }
    func clock(_ t:Float?) -> String {
        guard let t else { return "-" }
        let m = Int(max(0,t*1000).rounded())
        return String(format:"%d:%02d.%03d",m/60000,m/1000%60,m%1000)
    }
    func route(_ origin:V,_ scale:Float,_ cars:[RaceEntry] = [],_ player:Pose? = nil) {
        func point(_ p:V) -> V { origin+(map.projectMap(p)-map.mapCentre)*V(1,-1)*map.mapScale*scale }
        func dot(_ p:V,_ r:Int,_ color:UInt32) {
            let at = point(p)
            for j in -r...r {
                let width = Int(sqrt(Float(r*r-j*j)))
                box(Int(at.x)-width,Int(at.y)+j,2*width+1,1,color)
            }
        }
        let r = Int(2*scale)
        for pass in [true,false] {
            for i in 1..<map.polyline.count {
                let a = map.polyline[i-1], b = map.polyline[i]
                for j in 0..<4 {
                    dot(a+(b-a)*(Float(j)/4),pass ? r+2 : r,pass ? 0xff090908 : i<129 ? cyan : i<257 ? lime : cream)
                }
            }
        }
        let start = point(map.polyline[0])
        for j in 0..<3 {
            for i in 0..<4 {
                box(Int(start.x)-8+i*4,Int(start.y)-6+j*4,4,4,(i+j)%2 == 0 ? 0xffffffff : 0xff000000)
            }
        }
        for c in cars {
            let rgb = UInt32(truncatingIfNeeded:c.paint)
            let tint = 0xff000000 | ((rgb & 255)<<16) | (rgb & 0xff00) | ((rgb>>16)&255)
            dot(c.pose.point,6,0xff000000)
            dot(c.pose.point,4,tint)
        }
        if let player { dot(player.point,7,0xff000000); dot(player.point,5,lime) }
    }
    var swatches = [[UInt32]]()
    var previews = [String:Routes.Preview]()
    var outlines = [String:[Int]]()
    private func outline(_ id:String,_ x:Int,_ y:Int,_ size:Int,_ color:UInt32) {
        guard let points = outlines[id] else { return }
        let width = size > 150 ? 5 : 2
        let upper = size>150 ? previews[id]?.elevated : nil
        let indices = stride(from:0,to:points.count,by:2)
        let ordered = indices.filter { upper?[$0/2] != true } + indices.filter { upper?[$0/2] == true }
        for i in ordered {
            let tint:UInt32
            if size <= 150 { tint = color }
            else if upper?.contains(true) == true { tint = upper?[i/2] == true ? orange : color }
            else { tint = i<128 ? cream : i<256 ? orange : cyan }
            let j = (i+2)%points.count
            let px = x+points[i]*size/1000, py = y+points[i+1]*size/1000
            let dx = x+points[j]*size/1000-px, dy = y+points[j+1]*size/1000-py
            let steps = max(1,max(abs(dx),abs(dy)))
            for k in 0..<steps {
                box(px+k*dx/steps-width,py+k*dy/steps-width,width*2,width*2,tint)
            }
        }
        if size>150 { box(x+points[0]*size/1000-6,y+points[1]*size/1000-6,12,12,cyan) }
    }
    private var specs = [String:String]()
    private func venues(_ game:Weekend,pad:Bool) {
        let menu = game.browser, rows = menu.visible
        guard let i = rows.firstIndex(where:{$0.key == menu.preview}), let layout = menu.layout else { return }
        let venue = rows[i]
        sprite(1,40,2,max(1,6500/atlas[1]!.w),cream)
        text(game.mode.rawValue.uppercased(),244,45,22,cream)
        for (n,f) in menu.filters.reversed().enumerated() {
            let x = 1032-205*n, active = menu.filter == f
            box(x,36,194,54,active ? cream : 0xc010100e,cut:12)
            let label = menu.choices[f] ?? f.allLabel
            text(label+"  v",x+26,51,18,active ? green : menu.choices[f] == nil ? cream : cyan)
        }
        text(venue.states.joined(separator:" / "),75,172,24,cyan)
        text(venue.title,72,211,50,cream)
        if specs[layout] == nil, let circuit = Routes.circuit(layout) {
            let turns = circuit.worldCircuit == .mooreSprint ? "9 numbered turns" : "\(circuit.corners.count) turns"
            specs[layout] = "\(Int(circuit.length.rounded())) m   /   "+turns
        }
        text((specs[layout] ?? "")+"   /   "+(previews[layout]?.badge ?? ""),74,279,20,cream)
        text(venue.settings.joined(separator:"   /   ")+"   /   "+venue.uses.joined(separator:" / "),74,311,18,cream)
        if venue.layouts.count > 1 {
            let options = menu.layoutOptions
            let stride = 480/options.count
            for (index,option) in options.enumerated() {
                let x = 70+index*stride
                box(x,344,stride-5,54,option.focused ? cream : 0xd5101510,cut:12)
                let ink = option.focused ? green : option.selected ? cyan : cream
                // Fit against the actual atlas advance. The atlas is ASCII,
                // so draw the selection tick separately from the title.
                let advance = option.title.unicodeScalars.reduce(0) {
                    $0 + (atlas[Int($1.value)]?.advance ?? 40)
                }
                let room = stride - (option.selected ? 52 : 30)
                let size = min(20,40*room/max(1,advance))
                text(option.title,x+stride/2+(option.selected ? 9 : 0),370-size/2,size,ink,center:true)
                if option.selected {
                    let tick = x+stride/2-advance*size/80-12
                    for j in 0...5 { box(tick+j,369+j,4,4,ink) }
                    for j in 0...11 { box(tick+5+j,374-j,4,4,ink) }
                    box(x+6,394,stride-20,5,orange)
                }
            }
        }
        outline(layout,918,281,296,cream)
        text("PICK YOUR CIRCUIT",64,452,18,cream)
        text("\(i+1) / \(rows.count)",1214,452,18,cream,right:true)
        let first = max(0,min(rows.count-5,i-2))
        for (slot,row) in rows.dropFirst(first).prefix(5).enumerated() {
            let x = 54+slot*236, selected = row.key == menu.preview
            let on = selected && !menu.choosingLayout && menu.filter == nil
            let ink = on ? green : cream
            box(x,488,231,138,on ? cream : 0xdf0e100a,cut:22)
            if selected { box(x,622,210,5,orange) }
            text(row.states.first ?? "",x+32,504,14,ink)
            outline(selected ? layout : row.layouts[0],x+126,537,68,ink)
            text(row.title,x+22,581,row.title.count > 13 ? 17:20,ink)
        }
        box(44,644,460,46,0xe4111109,cut:10)
        text(pad ? "D-pad   Move     A   Select     B   Back" : "Arrows   Move     Enter   Select     Esc   Back",66,660,16,cream)
        text("Up   Filters / layouts",1203,660,16,cream,right:true)
    }
    private func setupRow(_ game:Weekend,_ item:Weekend.Item,_ y:Int,_ focused:Bool) -> Bool {
        if item == .preset {
            let options = RaceMeeting.Preset.allCases
            text(game.title(item),74,y+17,20,focused ? cream:0xffc9c4be)
            let w = 390/options.count
            for (i,preset) in options.enumerated() {
                let x = 193+i*w, selected = game.preset == preset
                let active = focused && selected
                box(x,y+6,w-4,48,active ? cream:0xd5101510,cut:9)
                text(preset.rawValue,x+w/2-2,y+20,16,active ? green:selected ? cyan:cream,center:true)
                if selected { box(x+3,y+50,w-13,4,orange) }
            }
            return true
        }
        let options:[String]
        switch item {
        case .format: options = [false,true].map(RaceFormat.modeLabel)
        case .ai: options = RaceDifficulty.allCases.map(\.rawValue)
        case .grid: options = QuickGrid.allCases.map(\.label)
        case .traffic: options = TrialTraffic.allCases.map(\.label)
        case .length: options = []
        default:
            guard let field = game.ruleField(item) else { return false }
            options = game.rules.choices(field).titles
        }
        guard let current = game.value(item), options.isEmpty || MenuAtlas.choices.contains(options.count) else { return false }
        text(game.title(item),74,y+17,20,focused ? cream : 0xffc9c4be)
        if options.isEmpty {
            box(193,y+6,MenuAtlas.width,48,focused ? cream : 0xbd15110c,cut:10)
            let ink = focused ? green : cream
            text("-",222,y+12,24,game.length == RaceFormat.lengths.lowerBound ? 0xff898989 : ink)
            text(current,379,y+16,20,ink,center:true)
            text("+",528,y+12,24,game.length == RaceFormat.lengths.upperBound ? 0xff898989 : ink)
        } else {
            let w = MenuAtlas.optionWidth(options.count)
            for (i,label) in options.enumerated() {
                let x = 193+i*(w+MenuAtlas.gap)
                let selected = label == current, active = focused && selected
                sprite(MenuAtlas.tile(options.count,selected:selected,focused:active),x,y+6)
                let ink = active ? green : cream
                if selected {
                    for j in 0..<5 { box(x+14+j,y+29+j,3,3,ink) }
                    for j in 0..<11 { box(x+18+j,y+33-j,3,3,ink) }
                }
                text(label,x+w/2+(selected ? 9 : 0),y+17,options.count == 3 ? 16 : 19,ink,center:true)
            }
        }
        return true
    }
    func draw(_ game:Weekend,pad:Bool) {
        pixels.withUnsafeMutableBufferPointer { $0.update(repeating:0) }
        if game.page == .driving { race(game); return }
        pixels = atlas[4]!.data
        if game.page == .venues { venues(game,pad:pad); return }
        if game.page == .garage {
            for y in 0..<720 {
                let row = y*1280
                for x in 392..<648 { pixels[row+x] = Self.scale(pixels[row+x],UInt32(648-x)) }
                pixels.withUnsafeMutableBufferPointer { buf in
                    buf.baseAddress!.advanced(by:row+648).update(repeating:0,count:632)
                }
            }
        }
        let home = game.page == .home
        sprite(1,56,home ? 82:20,max(1,(home ? 9600:7800)/atlas[1]!.w),cream)
        let results = game.page == .results || game.page == .standings
        if game.pending && game.run.qualifying,
           let grid = game.run.field?.provisionalGrid(game.meeting,best:game.run.drive.best) {
            text("QUALIFYING RESULTS",300,56,26,cream)
            text(game.venueName,72,246,34,cream)
            text(grid.progress,72,314,23,cyan)
            text(ProvisionalGrid.title,632,135,26,cream)
            for (i,row) in grid.report.rows.enumerated() {
                let y = 186+i*53
                let player = row.number == 27
                let colour = player ? green : cream
                box(620,y,580,47,player ? cream : 0xd5101510,cut:10)
                text("P"+String(row.rank),650,y+11,21,colour)
                text(grid.name(row.number),726,y+11,21,colour)
                text(row.time == nil ? "No time" : clock(row.time),1168,y+11,21,colour,right:true)
            }
            if grid.report.pitDrop > 0 {
                text("Missed pit return +"+String(grid.report.pitDrop)+" places",72,370,20,orange)
            }
            return
        }
        let eventSetup = game.page == .setup && game.mode == .event
        if !home { text(game.title.uppercased(),322,62,24,cream) }
        if game.page == .pause && game.mode == .trial {
            let d = game.run.drive
            box(644,134,580,65,0xea1e4732,cut:14)
            text("SESSION",681,152,23,cream)
            text("LAP  "+String(d.laps+1),1181,152,23,cream,right:true)
            if let last = d.lastTime {
                box(644,206,580,144,0xea100c08,cut:18)
                text(d.lastWasClean ? "Last lap" : "Invalid lap",681,225,20,cream)
                text(clock(last),681,260,27,d.lastWasClean ? cream : orange)
                if let best = d.best {
                    text("Session best",1181,225,20,cream,right:true)
                    text(clock(best),1181,260,27,lime,right:true)
                    if d.lastWasClean { text(String(format:"%+.3f",last-best),681,305,18,cyan) }
                }
            }
        }
        if eventSetup || game.page == .rules {
            let plan = game.plan
            let format = RaceFormat.local(timed:game.timed,amount:game.length)
            box(644,134,580,458,0xea100c08,cut:25)
            text(game.venueName,681,163,28,cream)
            text(game.preset.rawValue+"   /   "+QuickGrid.allCases[game.grid].label,682,209,19,cyan)
            route(V(1100,206),0.62)
            text("RACE ORDER",685,240,16,orange)
            for (i,row) in plan.schedule(format).enumerated() {
                let y = 273+i*52
                let ink = row.current ? green:cream
                box(675,y,512,45,row.current ? cream:0xd5101510,cut:10)
                text(row.number,696,y+12,17,row.current ? green:orange)
                text(row.title,746,y+11,19,ink)
                text(row.length,row.doublePoints ? 1110:1160,y+11,19,ink,right:true)
                if row.doublePoints { text("2x",1160,y+11,19,row.current ? green:lime,right:true) }
            }
            if game.preset != .grandPrix {
                text(plan.pointsSummary.replacingOccurrences(of:"·",with:"/").replacingOccurrences(of:"×",with:"x"),685,515,16,lime)
            }
            if game.preset != .custom { text(game.preset.rule,685,551,15,cream) }
            if game.timeLimit { text(RaceFormat.timedHint,685,618,18,cream) }
        } else if game.page == .setup {
            text(game.venueName,762,222,40,cream)
            let detail = game.venue?.settings.first ?? ""
            text([game.venue?.states.first ?? "Australia",detail,"Electric"].filter { !$0.isEmpty }.joined(separator:"   /   ").uppercased(),765,185,18,orange)
            if let venue = game.venue, venue.layouts.count > 1 {
                let variant = WorldCircuit(rawValue:game.layout)?.routeLabel ?? game.layout
                text(variant,765,275,18,cyan)
            }
            // Preserve the orientation and sector colours from the picker.
            if outlines[game.layout] != nil { outline(game.layout,928,443,292,cream) }
            else { route(V(928,439),1.65) }
            if game.timeLimit {
                box(704,615,469,46,0xe4111109,cut:11)
                text(RaceFormat.timedHint,730,626,19,cream)
            }
        }
        if game.page == .garage {
            let head = game.kits[game.draft[2]], suit = game.kits[game.draft[1]]
            let status = game.garageDirty ? "Preview" : "Equipped"
            let item = game.items[game.focus]
            let index = item == .helmet ? 2 : item == .suit ? 1 : 0
            if let choice = game.exitChoice {
                text(GarageExit.title,72,186,30,cream)
                for (i,option) in GarageExit.allCases.enumerated() {
                    let y = 254+i*65
                    box(72,y,456,58,choice == option ? cream : 0xea100c07,cut:12)
                    text(option.rawValue,96,y+14,24,choice == option ? green : cream)
                }
                text(pad ? "B   Keep editing" : "Esc   Keep editing",72,485,19,cyan)
                return
            } else if game.editing, let paint = game.paint {
                func option(_ row:Int,_ name:String,_ value:String?,chip:UInt32? = nil) {
                    let y = 138+row*60, active = game.editorRow == row
                    let ink = active ? green : cream
                    box(72,y,456,54,active ? cream : 0xda11100a,cut:12)
                    text(name,96,y+14,22,ink)
                    if let chip { box(281,y+14,29,26,chip,cut:5) }
                    if let value { text("<   "+value+"   >",503,y+16,19,ink,right:true) }
                    if active { box(72,y+51,444,4,orange) }
                }
                option(0,"Category",game.editorPages[game.editorPage].0)
                for (i,id) in game.editorParts.enumerated() {
                    if let style = Weekend.styles[id] {
                        option(i+1,GarageParts.parts[id],game.value(style))
                    } else if let channel = game.channelForPart(id) {
                        let colour = game.tint(channel)
                        let chip = (channel.palette?.names ?? paint.colours).firstIndex(of:colour).map { (channel.palette?.chips ?? paint.chips)[$0] }
                        option(i+1,GarageParts.parts[id],colour.capitalized,chip:chip)
                    }
                }
                option(game.editorParts.count+1,"Done",nil)
                let bottom = 138+(game.editorParts.count+1)*60+14
                if let channel = game.editorPart.flatMap(game.channelForPart) {
                    let selected = game.tint(channel)
                    let names = channel.palette?.names ?? paint.colours
                    let chips = channel.palette?.chips ?? paint.chips
                    let stride = 440/names.count
                    for (i,colour) in names.enumerated() {
                        let x = 80+i*stride
                        if selected == colour { box(x,bottom+55,stride-8,43,cream,cut:9) }
                        box(x+4,bottom+59,stride-16,35,chips[i],cut:7)
                    }
                }
            } else if item == .details {
                text("Colours, wraps and driver kit",72,524,22,cream)
            } else if item == .number {
                text("Rear plate",72,504,20,cream)
                text(String(game.draftNumber),72,532,65,lime)
            } else if item == .discard {
                text(game.garageDirty ? "Discard changes?" : "Leave Garage",72,502,25,cream)
                let saved = game.savedTints.isEmpty && Set(game.equipped).count == 1 ? game.kits[game.equipped[0]][0] : "Custom"
                text("Keep "+saved+"   #"+String(game.equippedNumber),72,545,19,lime)
            } else if item == .equip {
                text("Save this combination?",72,506,26,cream)
                text(pad ? "A   Equip       B   Back" : "Enter   Equip       Esc   Back",72,554,21,lime)
            } else {
                let field = item == .body ? 1 : item == .helmet ? 3 : item == .suit ? 4 : 0
                for i in game.kits.indices {
                    let x = 72+(i%4)*117, y = 492+(i/4)*70
                    let active = game.draft[index] == i && (item != .kit || game.tints.isEmpty && Set(game.draft).count == 1)
                    let saved = game.equipped[index] == i && (item != .kit || game.savedTints.isEmpty && Set(game.equipped).count == 1)
                    let palette = swatches[i]
                    box(x,y,111,67,active ? cream : 0xea100c07,cut:8)
                    box(x+11,y+6,94,22,palette[0],cut:6)
                    box(x+47,y+6,27,22,palette[1],cut:12)
                    box(x+65,y+6,18,22,palette[2],cut:12)
                    text(game.kits[i][field],x+10,y+29,16,active ? green : cream)
                    if saved { text("Equipped",x+10,y+49,13,active ? green : lime) }
                    else if field != 0 { text(game.kits[i][0],x+10,y+49,13,active ? green : cyan) }
                    if active { box(x,y+64,103,4,orange) }
                }
            }
            box(53,637,485,44,0xed0d0c08,cut:10)
            let navigation = game.editing ? "Up / Down   Row     Left / Right   Change" :
                "Up / Down   Category     Left / Right   Part"
            text(navigation+(pad ? "     B   Back" : "     Esc   Back"),72,649,15,cream)
            box(582,583,617,96,0xe2121109,cut:22)
            text(status+"    /    "+(game.value(.kit) ?? "")+"   #"+String(game.draftNumber),620,594,23,lime)
            text(head[0]+" "+head[2]+" helmet   /   "+suit[0]+" "+suit[4]+" suit   /   "+suit[5]+" gloves",620,634,16,cream)
            text(pad ? "LB / RB   Rotate      Y   Camera" : "Q / E   Rotate      C   Camera",1180,101,18,cream,right:true)
        }
        let rows = game.items
        // Keep the final action inside the safe frame even with Custom rules.
        let setupStride = min(70,540/max(1,rows.count))
        let setupTop = min(240,674-setupStride*rows.count)
        for (i,item) in rows.enumerated() {
            let on = game.focus == i, y = results ? 392+i*72 : game.page == .setup ? setupTop+i*setupStride : 240+i*70
            let x = results ? 768 : 72
            let ink = on ? green : cream
            if game.page == .garage {
                if game.editing { continue }
                let top = 133+i*44
                box(x,top,456,41,on ? cream : 0xd811100a,cut:11)
                text(game.title(item),x+23,top+9,21,ink)
                if let value = game.value(item) {
                    text("<   "+value+"   >",x+431,top+11,18,ink,right:true)
                }
                if on { box(x,top+38,445,4,orange) }
                continue
            }
            if item == .circuit {
                box(x,y+4,489,52,on ? cream : 0xd811100a,cut:11)
                text(game.title(item),x+24,y+17,20,ink)
                text(game.venueName+"   >",x+460,y+18,19,ink,right:true)
                continue
            }
            if (game.page == .setup || game.page == .rules) && setupRow(game,item,y,on) { continue }
            sprite(on ? 3:2,x,y)
            if item == .continueEvent, let saved = game.checkpoint {
                text(game.title(item),x+36,y+6,22,ink)
                let label = RaceFormat.local(timed:saved.save.timed ?? false,amount:saved.save.laps).label
                text(saved.event.rounds[saved.event.index].title+"   /   "+label+"   /   "+saved.save.difficulty.rawValue,x+36,y+34,15,ink)
                if on {
                    text(">>",x+382,y+17,24,ink,right:true)
                    box(590,339,608,113,0xe4111109,cut:14)
                    text(saved.save.circuit,618,358,23,cream)
                    let pos = (saved.event.grid.firstIndex(of:27) ?? 0)+1
                    text(saved.save.preset.rawValue+"    /    Grid    P"+String(pos)+" / "+String(saved.event.drivers.count),618,404,21,lime)
                }
                continue
            }
            let title = game.title(item)
            text(title,x+36,y+17,24,ink)
            if let value = game.value(item) {
                text("<  "+value+"  >",x+397,y+20,20,ink,right:true)
            } else if on { text(">>",x+382,y+17,24,ink) }
        }
        if game.page == .setup || game.page == .rules {
            box(747,28,493,42,0xd9100d09,cut:10)
            text(pad ? "D-pad   Move / adjust     A   Select     B   Back" :
                 "Arrows   Move / adjust     Enter   Select     Esc   Back",1215,40,15,cream,right:true)
            return
        }
        box(747,28,493,42,0xd9100d09,cut:10)
        text(pad ? "D-pad   Move      A   Select      B   Back      Y   Camera" :
             "Arrows   Move      Enter   Select      Esc   Back      C   Camera",1215,40,15,cream,right:true)
        if results, let field = game.run.field {
            let order = RaceOrder(race:field,drive:game.run.drive)
            let standings = game.page == .standings
            let report = standings ? game.meeting?.report : nil
            let ids = report?.rows.map(\.number) ?? order.rows.map(\.number)
            box(72,196,664,40,0xee191109)
            text("Pos      Driver",98,206,16,cyan)
            if let report {
                if !report.qualifying { text("Earned",431,206,16,cyan,right:true) }
                text(report.qualifying ? "Best lap" : "Total",567,206,16,cyan,right:true)
                if report.nextTitle != nil { text("Next grid",708,206,16,cyan,right:true) }
            }
            else {
                text("Laps",395,206,16,cyan,right:true)
                text("Time",557,206,16,cyan,right:true)
                text("Gap",708,206,16,cyan,right:true)
            }
            for (i,id) in ids.enumerated() {
                guard let row = order.rows.first(where:{$0.number == id}) else { continue }
                let y = 237+i*47, ink = id == 27 ? green : cream
                box(72,y,664,45,id == 27 ? cream : 0xe5151010)
                text("P\(i+1)",98,y+11,18,ink)
                text(row.name,171,y+11,18,ink)
                if let report {
                    let score = report.rows[i]
                    if report.qualifying {
                        text(score.time == nil ? "No time" : clock(score.time),567,y+11,18,ink,right:true)
                    } else {
                        text("+"+String(score.earned),431,y+11,18,ink,right:true)
                        text(String(score.total),567,y+11,18,ink,right:true)
                    }
                    if let place = score.next { text("P"+String(place),708,y+11,18,ink,right:true) }
                }
                else {
                    text(String(order.laps(row)),395,y+11,18,ink,right:true)
                    text(row.retired ? "DNF" : clock(row.finish),557,y+11,18,ink,right:true)
                    text(order.gap(row),708,y+11,18,ink,right:true)
                }
            }
            let rank = (ids.firstIndex(of:27) ?? 0)+1
            let headline = order.headline(qualifying:game.run.qualifying,event:game.mode == .event,pending:game.pending)
            let place = standings ? "P"+String(rank) : headline.place
            text(place,77,120,46,cream)
            text(game.venueName,203,128,31,cream)
            let status = standings ? (game.meeting?.complete == true ? "Final standings" : "Next grid") : headline.status
            box(770,121,446,55,headline.won && !standings ? lime : green,cut:13)
            text(status.uppercased(),993,136,21,headline.won && !standings ? green : cream,center:true)
            box(770,196,446,177,0xeb14100f)
            if standings, let event = game.meeting {
                text(game.preset.rawValue+"   /   "+event.rounds[event.index-1].title,799,222,24,cream)
                if let next = report?.nextTitle, let slot = report?.rows.first(where:{ $0.number == 27 })?.next {
                    text(next+"   /   Start P"+String(slot),799,275,26,lime)
                } else if let winner = report?.winner, let row = order.rows.first(where:{ $0.number == winner }) {
                    text(winner == 27 ? "You won the event" : "Winner   "+row.name,799,275,25,lime)
                } else { text("Event complete",799,275,30,lime) }
                if let drop = report?.pitDrop, drop > 0 { text("Missed pits  +"+String(drop)+" grid places",799,306,18,orange) }
                if game.saveFailed { text("Could not save progress",799,337,17,orange) }
                else if !event.complete && game.checkpoint != nil { text("Progress saved",799,332,17,cyan) }
            } else if !game.pending, game.mode == .event, let scores = game.meeting?.report,
                      let mine = scores.rows.first(where:{ $0.number == order.viewerNumber }) {
                text("EVENT   /   P"+String(mine.rank),799,212,18,cyan)
                text(String(mine.total)+" pts   /   +"+String(mine.earned),799,243,30,cream)
                if let slot = mine.next, let next = scores.nextTitle {
                    text(next+"   /   Start P"+String(slot),799,308,24,lime)
                } else { text("Event complete",799,308,24,lime) }
            } else if game.history.indices.contains(game.reviewing) {
                let review = game.history[game.reviewing]
                text("Lap \(game.reviewing+1) / \(game.history.count)",797,210,19,cyan)
                if game.history.count > 1 { text("<      >",1181,208,22,cream,right:true) }
                text(clock(review.time),797,239,35,cream)
                if !review.invalid.isEmpty { text("Invalid lap",1181,254,17,orange,right:true) }
                else if review.time == game.run.drive.best { text("Best lap",1181,254,17,lime,right:true) }
                for (i,v) in review.sectors.enumerated() {
                    text("S\(i+1)",797+131*i,297,15,cyan)
                    text(String(format:"%.3f",Double(v)),797+131*i,320,20,review.invalid.contains(i) ? orange : cream)
                }
            }
        }
    }
    // Chamfered timing panels with a fine rim like the Mac dashboard.
    private func panel(_ x:Int,_ y:Int,_ w:Int,_ h:Int) {
        for j in 0..<h {
            let dx = max(0,10-j)+j*9/h
            box(x+dx,y+j,w-18,1,0xb4807975)
            if j>0 && j<h-1 { box(x+dx+1,y+j,w-20,1,0xe014100f) }
        }
    }
    func race(_ game:Weekend) {
        let run = game.run, d = run.drive, car = d.pose
        if let lights = run.lights {
            box(543,44,194,62,0xec131111,cut:12)
            for i in 0..<3 {
                let count = run.field == nil ? 4-lights : lights
                box(570+i*52,56,36,36,lights == 0 ? lime : i<count ? 0xff2727ff : 0xff312625)
            }
        }
        guard game.hud else { return }
        if let field = run.field {
            if run.qualifying {
                panel(28,28,295,87)
                text("Qualifying",54,39,20,cyan)
                text("Best",54,75,18,cream)
                text(d.best == nil ? "No time" : clock(d.best),293,74,20,lime,right:true)
            } else {
                let metres = Float(d.laps)*field.lap.track.length+d.distanceRun
                let rows = field.tower(playerDistance:metres,playerRetired:d.retired)
                panel(28,28,295,rows.count*31+44)
                text("P\(run.position ?? 1) / \(field.entrants.count+1)",56,36,18,lime)
                text("Interval",292,36,17,right:true)
                for (i,row) in rows.enumerated() {
                    let y = 64+i*31, color:UInt32 = row.id == 27 ? green : cream
                    if row.id == 27 { box(44,y,263,30,lime,cut:7) }
                    text("\(row.rank)   "+row.name,57,y+4,17,color)
                    text(row.interval,293,y+4,17,color,right:true)
                }
            }
            if run.lights == nil && field.returnBy == nil {
                let display = RaceProgress(format:field.format,elapsed:field.time,completed:d.laps,
                    finished:field.playerFinish != nil,retired:d.retired).readout
                panel(524,28,232,display.detail == nil ? 83 : 105)
                if let title = display.caption { text(title.uppercased(),640,38,15,cream,center:true) }
                if display.finalLap {
                    let y = display.caption == nil ? 37 : 64
                    box(567,y,146,26,cream,cut:7)
                    text(RaceProgress.Readout.finalTitle,640,y+3,16,green,center:true)
                }
                if let value = display.value { text(value,640,61,31,lime,center:true) }
                if let detail = display.detail { text(detail,640,101,15,cream,center:true) }
            }
            if let message = field.procedureMessage(d) ?? field.notice(for:d,finished:field.playerFinish != nil)?.label {
                let half = field.returnBy == nil ? 133 : 202
                panel(640-half,142,half*2,44)
                text(message,640,151,20,orange,center:true)
            }
        } else {
            panel(28,28,238,90)
            text("Lap "+String(d.laps+1),54,39,21,lime)
            text("Best",54,72,22,0xffff75de)
            text(clock(d.best),238,72,22,cream,right:true)
        }
        if let field = run.field, field.pits != nil && (field.returnBy != nil || d.awaitingTimingLine) {
            panel(1040,28,212,62)
            text(field.returnBy == nil ? "OUT LAP" : "IN LAP",1146,45,22,cream,center:true)
        } else {
            panel(926,28,326,104)
            for i in 0..<3 {
                let x = 952+i*94
                let current = game.splits.indices.contains(i)
                let times = current ? game.splits : game.previous
                let value = times.indices.contains(i) ? String(format:"%.3f",Double(times[i])) : "-"
                let color:UInt32 = (current ? d.contactSectors : d.lastContactSectors).contains(i) ? orange : current ? lime : 0xffb9aba6
                text("S\(i+1)  "+value,x,40,14,color)
                box(x,64,86,4,color)
            }
            box(952,77,272,1,0x55404040)
            if run.field != nil { text("LAP "+String(d.laps+1),956,94,15,cream) }
            text(clock(d.elapsed),1223,84,29,right:true)
            if !d.contactSectors.isEmpty {
                box(1059,94,25,19,0xffffffff)
                box(1061,96,21,15,0xff000000)
                for i in 0..<15 { box(1061,96+i,21-i*21/15,1,0xffffffff) }
            }
        }
        panel(28,603,304,84)
        text(String(Int((Double(abs(car.kmh))*(game.mph ? 0.62137 : 1)).rounded())),144,611,54,right:true)
        if car.reverseGear { text("R",157,616,19,orange) }
        text(game.mph ? "MPH" : "KM/H",155,644,16,lime)
        for (i,v) in [car.input.gas,car.input.brake].enumerated() {
            for j in 0..<12 { box(222+j*7,629+i*20,5,11,Float(j)<v*12 ? (i == 0 ? lime : orange) : 0xff453d3c) }
        }
        route(V(1145,589),1,run.mapCars,car)
        if !game.chase {
            let traffic = SideTraffic.sense(run.mapCars,from:car,velocity:d.velocity,vehicle:d.lap.vehicle,track:d.lap.track)
            let half = V(608,324)
            for signal in traffic.signals(half:half) {
                let centre = V(640,360)+signal.location(half:half)
                let rgb = signal.colour
                let ink: UInt32 = 0xff140000 | UInt32(rgb.x*255) | (UInt32(rgb.y*255)<<8)
                // The compositor adds premultiplied RGB. Fading just alpha
                // leaves a bright chevron even as its backing disappears.
                let weight = UInt32((256*signal.opacity).rounded())
                let arrow = Self.scale(ink,weight)
                let disc = Self.scale(0xbf000000,weight)
                let axis = V(cos(signal.bearing),sin(signal.bearing))
                // Draw one oriented chevron in the native overlay buffer.
                for y in -21...21 {
                    for x in -21...21 where x*x+y*y <= 441 {
                        let p = V(Float(x),Float(y))
                        let across = abs(dot(p,V(-axis.y,axis.x)))
                        let mark = across < 12 && abs(dot(p,axis)+across-6)<3.6
                        pixels[(Int(centre.y)+y)*1280+Int(centre.x)+x] = mark ? arrow : disc
                    }
                }
            }
        }
    }
}
