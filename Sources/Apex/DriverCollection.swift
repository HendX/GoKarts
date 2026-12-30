import ImageIO
import SwiftUI
import StoreKit
import RacingCore

private enum AppleCatalogue {
    static let coast = "apex.cosmetics.coast.v1"
}

enum ClubColour: String, CaseIterable, Codable {
    case lime, blue, red, white, graphite, orange, mint, orchid, gold, lagoon
    var paint: P {
        switch self {
        case .lime: rgb(0xc5ef19)
        case .blue: rgb(0x218cf0)
        case .red: rgb(0xe93638)
        case .white: rgb(0xf4f6fc)
        case .graphite: rgb(0x27314a)
        case .orange: rgb(0xff712c)
        case .mint: rgb(0x36e9ae)
        case .orchid: rgb(0xb470fa)
        case .gold: rgb(0xeeb74a)
        case .lagoon: rgb(0x088e91)
        }
    }
    var target: Int {
        switch self { case .orange: 1; case .mint: 2; case .orchid: 3; default: 0 }
    }
    var premium: Bool { self == .gold || self == .lagoon }
    func unlocked(_ count: Int, owned: Bool) -> Bool { premium ? owned : count >= target }
}

enum KartWrap: String, CaseIterable, Codable {
    case classic, stealth, chequer, sunset

    var accent: P {
        switch self {
        case .classic: rgb(0xeeeae4)
        case .stealth: rgb(0x111822)
        case .chequer: rgb(0xfbf5e9)
        case .sunset: rgb(0xff5726)
        }
    }

    func panel(_ paint: P, _ original: P, band: Int, row: Int) -> P {
        switch self {
        case .classic: original
        case .stealth: band.isMultiple(of:4) ? paint : accent
        case .chequer: (band/2+row).isMultiple(of:2) ? paint : rgb(0x141821)
        case .sunset: [paint,accent,rgb(0xffbe42),rgb(0x64235f)][(band+row)%4]
        }
    }
}

enum KartGlow: String, CaseIterable, Codable {
    case amber, ice, mint, violet, pink, blue, lime, off
    var light: P {
        switch self {
        case .amber: P(1,0.64,0.21)
        case .ice: P(0.06,0.86,1)
        case .mint: P(0.04,1,0.45)
        case .violet: P(0.57,0.07,1)
        case .pink: P(1,0.05,0.4)
        case .blue: P(0.04,0.23,1)
        case .lime: P(0.65,1,0.04)
        case .off: .zero
        }
    }
}

enum KartDecal: String, CaseIterable, Codable {
    case retro, graffiti, rally, comic, sundown, sprint, electric, surf
    var index: Int { Self.allCases.firstIndex(of:self)! }
    static func standard(_ number: Int) -> Self {
        [.retro,.rally,.comic,.sundown,.electric][Int(number.magnitude % 5)]
    }
}

struct DriverLook: Codable, Equatable {
    static let key = "apex.driver.v1"
    var name = "Driver"
    var number = 27
    var body = ClubColour.lime
    var helmet = ClubColour.white
    var stripe = ClubColour.lime
    var suit = ClubColour.graphite
    // Older profiles used kart trim. Preserve that until explicitly changed.
    var gloveOverride: ClubColour?
    // Optional additions keep existing profiles and their number-based art.
    var wrap: KartWrap?
    var decal: KartDecal?
    var glow: KartGlow?
    var gloves: ClubColour {
        get { gloveOverride ?? body }
        set { gloveOverride = newValue }
    }
    static func read(_ store: UserDefaults) -> Self {
        guard let data = store.data(forKey:key), let value = try? JSONDecoder().decode(Self.self,from:data) else { return Self() }
        return value
    }
    func validated(count: Int, owned: Bool) -> Self {
        var result = self
        result.number = min(99,max(1,number))
        result.name = String(name.filter { !$0.isNewline }.trimmingCharacters(in:.whitespacesAndNewlines).prefix(18))
        if result.name.isEmpty { result.name = "Driver" }
        for path in [\Self.body,\.helmet,\.stripe,\.suit] where !self[keyPath:path].unlocked(count,owned:owned) {
            result[keyPath:path] = Self()[keyPath:path]
        }
        if let gloves = result.gloveOverride, !gloves.unlocked(count,owned:owned) {
            result.gloveOverride = nil
        }
        return result
    }
    var badge: String { "#\(number)  \(name)" }
}

enum Mastery {
    static let key = "apex.cleanRoutes.v1"
    static func routes(_ store: UserDefaults) -> Set<String> {
        Set(store.stringArray(forKey:key) ?? []).intersection(GameFeatures.candidates.union(GameFeatures.legacyRoutes))
    }
    static func record(_ name: String, store: UserDefaults) {
        guard GameFeatures.candidates.contains(name) else { return }
        var list = routes(store)
        if list.insert(name).inserted { store.set(list.sorted(),forKey:key) }
    }
}

@MainActor final class ClubStore: ObservableObject {
    static let shared = ClubStore()
    static let productID = AppleCatalogue.coast
    private var grants: Set<ContentGrant> = [] {
        didSet { owned = grants.contains(.coast) }
    }
    @Published private(set) var owned = false
    @Published private(set) var item: Product?
    @Published private(set) var busy = false
    @Published private(set) var message = ""
    @Published var saved = DriverLook.read(.standard)
    private var listener: Task<Void,Never>?
    private var generation = 0
    var equipped: DriverLook { saved.validated(count:Mastery.routes(.standard).count,owned:owned) }

    func activate() async {
        if listener == nil {
            listener = Task { [weak self] in
                for await result in StoreKit.Transaction.updates {
                    guard let self else { break }
                    await self.process(result)
                }
            }
        }
        await refresh()
    }
    deinit { listener?.cancel() }

    private func refresh() async {
        generation += 1
        let token = generation
        var entitled = false
        for await result in StoreKit.Transaction.currentEntitlements {
            if case .verified(let tx) = result, tx.productID == Self.productID,
               tx.productType == .nonConsumable, tx.revocationDate == nil { entitled = true }
        }
        if token == generation { grants = entitled ? [.coast] : [] }
    }
    private func process(_ result: VerificationResult<StoreKit.Transaction>) async {
        guard case .verified(let tx) = result else {
            message = "Purchase could not be verified. Try restoring purchases."
            return
        }
        guard tx.productID == Self.productID, tx.productType == .nonConsumable else { return }
        generation += 1
        grants = tx.revocationDate == nil ? [.coast] : []
        message = owned ? "Coast colours unlocked." : "Coast purchase revoked."
        await tx.finish()
        await refresh()
    }
    func discover() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        item = try? await Product.products(for:[Self.productID]).first { $0.id == Self.productID && $0.type == .nonConsumable }
        message = item == nil && !owned ? "Store unavailable. Free colours are always available." : ""
    }
    func buy() async {
        guard !busy, !owned, let item else { return }
        busy = true
        defer { busy = false }
        do {
            switch try await item.purchase() {
            case .success(let result): await process(result)
            case .pending: message = "Awaiting approval. You can keep driving."
            case .userCancelled: message = ""
            @unknown default: message = "Purchase incomplete."
            }
        } catch { message = "Purchase interrupted. Check purchases before retrying." }
    }
    func restore() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        do {
            try await AppStore.sync()
            await refresh()
            message = owned ? "Coast colours restored." : "No eligible purchase found."
        } catch { message = "Could not restore. Check your App Store connection." }
    }
}

extension Scene {
    mutating func wear(_ identity: DriverLook) {
        driverNumber = identity.number
        driverPaint = identity.body.paint
        appearance = identity
    }
}

enum StudioCommand {
    case part(Int), colour(Int), number(Int), rotate, cancel, equip, unlocks
}

struct DriverStudio: View {
    #if os(macOS)
    private var close: (() -> Void)?
    private var session: Session?
    init(store: ClubStore, session: Session, close: @escaping () -> Void) {
        self.init(store:store)
        self.session = session
        self.close = close
    }
    #endif
    @ObservedObject var store: ClubStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft: DriverLook
    @State private var part = 0
    private let vehicle = Vehicle.electric
    @State private var course: Course?
    @State private var rear = false
    private var review = false
    private let stamps = Mastery.routes(.standard)
    init(store: ClubStore, reviewCourse: Course? = nil, reviewPart: Int = 0) {
        _part = State(initialValue:reviewPart)
        review = reviewCourse != nil
        _course = State(initialValue:reviewCourse)
        self.store = store
        _draft = State(initialValue:store.equipped)
    }
    private static let parts = ["Paint","Wrap","Decals","Underglow","Helmet","Stripe","Suit","Gloves"]
    private var channel: WritableKeyPath<DriverLook,ClubColour> {
        [\DriverLook.body,\.helmet,\.stripe,\.suit,\.gloves][max(0,part-3)]
    }
    private var available: Bool { draft == draft.validated(count:stamps.count,owned:store.owned) }
    private func preview(_ c: Course) -> Scene {
        var scene = Scene(course:c,pose:c.lap.pose(at:0),camera:.chase,guide:false,compare:false,motion:Motion())
        scene.showroom = true
        scene.studioRear = rear
        scene.nightLighting = part == 3
        scene.showroomVehicle = vehicle
        scene.wear(draft)
        return scene
    }
    private func leave() {
        #if os(macOS)
        close?()
        #else
        dismiss()
        #endif
    }
    private func command(_ action: StudioCommand) {
        if collection {
            switch action {
            case .cancel, .equip, .unlocks: collection = false
            default: break
            }
            return
        }
        naming = false
        switch action {
        case .part(let step): part = (part + Self.parts.count + step) % Self.parts.count
        case .number(let step): draft.number = min(99,max(1,draft.number + step))
        case .colour(let step):
            func cycle<T: Equatable>(_ current: T, _ list: [T]) -> T {
                list[((list.firstIndex(of:current) ?? 0)+list.count+step)%list.count]
            }
            switch part {
            case 1: draft.wrap = cycle(draft.wrap ?? .classic,KartWrap.allCases)
            case 2: draft.decal = cycle(draft.decal ?? .standard(draft.number),KartDecal.allCases)
            case 3: draft.glow = cycle(draft.glow ?? .amber,KartGlow.allCases)
            default: draft[keyPath:channel] = cycle(draft[keyPath:channel],ClubColour.allCases)
            }
        case .unlocks: collection = true
        case .rotate: rear.toggle()
        case .cancel: leave()
        case .equip:
            guard available, let data = try? JSONEncoder().encode(draft) else { return }
            UserDefaults.standard.set(data,forKey:DriverLook.key)
            store.saved = draft
            leave()
        }
    }
    @State private var collection = false
    @State private var naming = false
    @FocusState private var nameFocus: Bool

    private var wordmark: Image {
        #if os(macOS)
        Image(nsImage:GridMark.wordmark)
        #else
        Image("Wordmark")
        #endif
    }

    private func arrow(_ direction: Int, number: Bool) -> some View {
        Button {
            command(number ? .number(direction) : .part(direction))
        } label: {
            Image(systemName:direction < 0 ? "chevron.left" : "chevron.right")
                .frame(width:44,height:44).contentShape(Rectangle())
        }.accessibilityLabel((direction < 0 ? "Previous " : "Next ") + (number ? "number" : "part"))
    }

    private func swatch(_ c: ClubColour, height: CGFloat) -> some View {
        let p = c.paint
        let selected = draft[keyPath:channel] == c
        let locked = !c.unlocked(stamps.count,owned:store.owned)
        return Button { draft[keyPath:channel] = c } label: {
            ZStack {
                RacePlate().fill(Color(red:Double(p.x),green:Double(p.y),blue:Double(p.z))).padding(3)
                if selected { RacePlate().stroke(Color.racingCream,lineWidth:3).padding(2) }
                if locked || selected {
                    Image(systemName:locked ? "lock.fill" : "checkmark")
                        .font(.system(size:13,weight:.black)).padding(5).background(.black.opacity(0.75),in:Circle())
                }
            }.frame(maxWidth:.infinity).frame(height:height).contentShape(Rectangle())
        }.accessibilityLabel(c.rawValue + (locked ? ", locked preview" : ""))
            .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var chosen: String {
        switch part {
        case 1: (draft.wrap ?? .classic).rawValue
        case 2: (draft.decal ?? .standard(draft.number)).rawValue
        case 3: (draft.glow ?? .amber).rawValue
        default: draft[keyPath:channel].rawValue
        }
    }

    private static let artwork: [CGImage] = {
        let bundle = Bundle.main.bundleURL.pathExtension == "app" ? Bundle.main : Bundle.module
        guard let url = bundle.url(forResource:"Murals",withExtension:"png",subdirectory:"Brand")
                ?? bundle.url(forResource:"Murals",withExtension:"png"),
              let source = CGImageSourceCreateWithURL(url as CFURL,nil),
              let image = CGImageSourceCreateImageAtIndex(source,0,nil) else { return [] }
        let rows = [0,222,443,665,887]
        return (0..<8).compactMap { i in
            image.cropping(to:CGRect(x:i%2*887+2,y:rows[i/2]+2,width:883,height:rows[i/2+1]-rows[i/2]-4))
        }
    }()

    private func shade(_ p: P) -> Color {
        Color(red:Double(p.x),green:Double(p.y),blue:Double(p.z))
    }

    private func options<T: RawRepresentable & Hashable>(_ list: [T], row: CGFloat,
            select: @escaping (T)->Void, @ViewBuilder label: @escaping (T)->some View) -> some View where T.RawValue == String {
        Grid(horizontalSpacing:3,verticalSpacing:0) {
            ForEach(0..<2,id:\.self) { i in
                GridRow {
                    ForEach(list.dropFirst(i*list.count/2).prefix(list.count/2),id:\.self) { option in
                        let on = option.rawValue == chosen
                        Button { select(option) } label: {
                            label(option).frame(maxWidth:.infinity).frame(height:row-9)
                                .background(.black.opacity(0.8)).clipShape(RacePlate())
                                .overlay(RacePlate().stroke(on ? Color.racingCream : .clear,lineWidth:3))
                                .padding(3).frame(height:row).contentShape(Rectangle())
                        }.accessibilityLabel(option.rawValue).accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
            }
        }
    }

    @ViewBuilder private func choices(_ row: CGFloat) -> some View {
        switch part {
        case 1:
            options(KartWrap.allCases,row:row,select:{ draft.wrap = $0 }) { style in
                HStack(spacing:0) {
                    ForEach(0..<8,id:\.self) { i in
                        let paint = draft.body.paint
                        shade(style.panel(paint,i == 2 ? style.accent : paint,band:i,row:0))
                    }
                }.overlay { Text(style.rawValue.capitalized).italic().padding(4).background(.black.opacity(0.78)) }
            }
        case 2:
            options(KartDecal.allCases,row:row,select:{ draft.decal = $0 }) { decal in
                if Self.artwork.count == 8 {
                    Image(decorative:Self.artwork[decal.index],scale:1).resizable().scaledToFit()
                } else { Text(decal.rawValue.capitalized) }
            }
        case 3:
            options(KartGlow.allCases,row:row,select:{ draft.glow = $0 }) { glow in
                if glow == .off { Image(systemName:"lightbulb.slash") }
                else {
                    Capsule().fill(shade(glow.light)).frame(height:8).padding(.horizontal,12)
                        .shadow(color:shade(glow.light),radius:7)
                }
            }
        default:
            Grid(horizontalSpacing:1,verticalSpacing:0) {
                ForEach(0..<2,id:\.self) { i in
                    GridRow {
                        ForEach(ClubColour.allCases.dropFirst(i*5).prefix(5),id:\.self) { colour in
                            swatch(colour,height:row)
                        }
                    }
                }
            }
        }
    }

    #if !os(tvOS)
    private func paintShop(_ row: CGFloat) -> some View {
        VStack(spacing:3) {
            HStack(spacing:3) {
                Group {
                    if naming {
                        TextField("Driver name",text:$draft.name).textFieldStyle(.plain)
                            .focused($nameFocus).onAppear { nameFocus = true }
                            .onSubmit { naming = false }
                            .onChange(of:nameFocus) { _,focused in if !focused { naming = false } }
                    } else {
                        Button { naming = true } label: {
                            HStack {
                                Text(draft.name.isEmpty ? "Driver" : draft.name)
                                Spacer()
                                Image(systemName:"pencil")
                            }.frame(minHeight:44).contentShape(Rectangle())
                        }
                    }
                }
                    .accessibilityLabel("Driver name")
                    .onChange(of:draft.name) { _,v in draft.name = String(v.prefix(18)) }
                    .padding(.horizontal,16).frame(height:row).background(.black.opacity(0.72),in:RacePlate())
                HStack(spacing:0) {
                    arrow(-1,number:true)
                    Text("#\(draft.number)").monospacedDigit().accessibilityLabel("Race number \(draft.number)")
                    arrow(1,number:true)
                }.frame(height:row).background(Color.paddockGreen,in:RacePlate())
            }
            HStack(spacing:0) {
                arrow(-1,number:false)
                Spacer()
                Text(Self.parts[part]).italic()
                Text("  /  "+chosen.capitalized).foregroundStyle(Color.racingOrange)
                Spacer()
                arrow(1,number:false)
            }.padding(.horizontal,6).frame(height:row).background(.black.opacity(0.8),in:RacePlate())
            choices(row)
            HStack(spacing:5) {
                Button { collection = true } label: {
                    Label("Unlocks",systemImage:"flag.checkered").frame(maxWidth:.infinity).frame(height:row)
                        .background(Color.paddockGreen,in:RacePlate())
                }
                Button { if available { command(.equip) } else { draft = store.equipped } } label: {
                    Text(available ? "Equip" : "Reset preview").italic().frame(maxWidth:.infinity)
                        .frame(height:row).foregroundStyle(Color.paddockGreen)
                        .background(Color.racingCream,in:RacePlate())
                        .background(RacePlate().fill(Color.racingOrange).offset(y:3))
                }
            }
        }.lineLimit(1).minimumScaleFactor(0.65)
    }

    private var rewards: some View {
        VStack(alignment:.leading,spacing:8) {
            Button { collection = false } label: {
                Label("Paint shop",systemImage:"chevron.left").frame(maxWidth:.infinity,minHeight:44)
                    .background(Color.paddockGreen,in:RacePlate())
            }
            ScrollView {
                VStack(alignment:.leading,spacing:12) {
                    Text("Clean layouts   \(stamps.intersection(GameFeatures.candidates).count) / \(GameFeatures.candidates.count)").font(.headline)
                    Text("Set a clean lap on different layouts. Earn Orange at 1, Mint at 3 and Orchid at 7.").font(.callout)
                    ForEach(GameFeatures.candidates.sorted(),id:\.self) { name in
                        Label(EventTrack.publicLabel(name),systemImage:stamps.contains(name) ? "checkmark.circle.fill" : "circle").font(.caption)
                    }
                    Divider()
                    Text("Coast collection").font(.headline)
                    Text("Gold and Lagoon for all five colour slots. One permanent cosmetic purchase.").font(.callout)
                    if store.owned { Label("Owned",systemImage:"checkmark.circle") }
                    else if let product = store.item {
                        Button("Buy Coast · "+product.displayPrice) { Task { await store.buy() } }.disabled(store.busy)
                    }
                    Button("Restore purchases") { Task { await store.restore() } }.disabled(store.busy)
                    if store.busy { ProgressView() }
                    if !store.message.isEmpty { Text(store.message).font(.caption) }
                }.frame(maxWidth:.infinity,alignment:.leading).padding()
            }.background(.black.opacity(0.82))
        }
    }

    #endif
    @ViewBuilder private var studioContent: some View {
        #if os(tvOS)
        televisionStudio
        #else
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            let row = max(44,min(76,h*0.129))
            let width = min(w*0.59,max(292,min(w*0.44,560)))
            ZStack {
                Color.base.ignoresSafeArea()
                if let course {
                    #if os(macOS)
                    CameraView(scene:preview(course),preview:review)
                    #else
                    StudioDisplay(scene:preview(course))
                    #endif
                } else { ProgressView() }
            }.frame(width:w-width*0.99,height:h).position(x:w/2+width*0.495,y:h/2)
                .allowsHitTesting(false)
            CircuitLivery().ignoresSafeArea().allowsHitTesting(false)
            HStack(spacing:0) {
                VStack(spacing:6) {
                    HStack {
                        wordmark.resizable().scaledToFit().frame(height:min(76,row*0.97)).accessibilityLabel("Emu Karts")
                        Spacer()
                        Text("DRIVER STUDIO").italic().tracking(1)
                    }.padding(.horizontal,8)
                    if collection { rewards } else { paintShop(row) }
                }.frame(width:width)
                Spacer()
                VStack(alignment:.trailing) {
                    Button { command(.cancel) } label: {
                        Label("Cancel",systemImage:"xmark").padding(.horizontal,18).frame(minHeight:44)
                            .background(.black.opacity(0.7),in:RacePlate())
                    }
                    Spacer()
                    if !available { Text("Preview only").padding(6).background(.black.opacity(0.8)) }
                    Button { command(.rotate) } label: {
                        Label(rear ? "Front" : "Rear",systemImage:"rotate.3d").padding(.horizontal,18)
                            .frame(minHeight:44).background(.black.opacity(0.7),in:RacePlate())
                    }
                }
            }.padding(.horizontal,w*0.03).padding(.vertical,max(5,h*0.045))
                .font(.system(size:row*0.31,weight:.heavy)).foregroundStyle(Color.racingCream)
        }.background(Color.base.ignoresSafeArea()).buttonStyle(.plain).environment(\.colorScheme,.dark).tint(Color.racingOrange)
        #if os(macOS)
        .onAppear { session?.studioCommand = command }
        .onDisappear { session?.studioCommand = nil }
        #else
        .modifier(PadMenu(editingLook:true) { key in
            switch key {
            case .previous: command(.part(-1))
            case .next: command(.part(1))
            case .shorter: command(.number(-1))
            case .longer: command(.number(1))
            case .colourLeft: command(.colour(-1))
            case .colourRight: command(.colour(1))
            case .difficulty: command(.rotate)
            case .studio: command(.unlocks)
            case .accept: command(.equip)
            case .back: command(.cancel)
            default: break
            }
        })
        #endif
        #endif
    }
    var body: some View {
        studioContent.task {
            guard !review else { return }
            course = await Task.detached { Course(track:Circuit(.hindmarsh),.electric,versus:.electric,previewOnly:true) }.value
            await store.discover()
        }
    }
}

#if os(iOS) || os(tvOS)
import MetalKit
private struct StudioDisplay: UIViewRepresentable {
    let scene: Scene
    final class Display: MTKView {
        var renderer: MetalRenderer?
        var scene: Scene?
        override func draw(_ rect: CGRect) {
            guard let renderer, let scene, let target = currentDrawable else { return }
            _ = renderer.render(scene,to:target.texture,drawable:target,quality:.performance)
        }
    }
    func makeUIView(context: Context) -> Display {
        let gpu = MTLCreateSystemDefaultDevice()
        let view = Display(frame:.zero,device:gpu)
        if let gpu { view.renderer = try? MetalRenderer(gpu) }
        view.isPaused = true
        view.enableSetNeedsDisplay = true
        return view
    }
    func updateUIView(_ view: Display,context: Context) {
        view.scene = scene
        view.renderer?.resetHistory()
        view.setNeedsDisplay()
    }
}
#endif

#if os(tvOS)
extension DriverStudio {
    private var televisionStudio: some View {
        HStack(spacing:48) {
            VStack(spacing:16) {
                Text("DRIVER STUDIO").font(.title.bold().italic())
                TextField("Driver name",text:$draft.name)
                    .onChange(of:draft.name) { _,name in draft.name = String(name.prefix(18)) }
                HStack {
                    TVAction(title:"−") { command(.number(-1)) }
                    Text("#\(draft.number)").monospacedDigit()
                    TVAction(title:"+") { command(.number(1)) }
                }
                TVAction(title:"Part",value:Self.parts[part]) { command(.part(1)) }
                HStack {
                    TVAction(title:"‹") { command(.colour(-1)) }
                    Text(chosen.capitalized).frame(width:245)
                    TVAction(title:"›") { command(.colour(1)) }
                }
                TVAction(title:rear ? "Front view" : "Rear view") { command(.rotate) }
                TVAction(title:available ? "Equip" : "Preview only") { command(.equip) }.disabled(!available)
                TVAction(title:"Cancel") { leave() }
            }.frame(width:560)
            VStack {
                if let course { StudioDisplay(scene:preview(course)) } else { ProgressView() }
                Text("Clean circuits   \(stamps.count)   /   \(GameFeatures.candidates.count)").bold()
                TVAction(title:"Restore purchases") { Task { await store.restore() } }.disabled(store.busy)
                if !store.message.isEmpty { Text(store.message).font(.caption) }
            }
        }.padding(36).foregroundStyle(Color.racingCream).background(Color.base.ignoresSafeArea())
            .onExitCommand { leave() }
    }
}
#endif
