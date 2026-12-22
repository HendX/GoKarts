import SwiftUI
import RacingCore

struct LabSetup: View {
    let lab: FormulaLab
    let keyboard: Bool
    let fullLap: Bool
    @State private var draft: FormulaSetup
    @State private var spare: FormulaSetup
    @State private var slotB: Bool
    @State private var group: SetupGroup?
    @State private var comparison: [SetupBenchmark] = []
    init(lab: FormulaLab, keyboard: Bool, fullLap: Bool = false, group: SetupGroup? = nil, compare: Bool = false, close: @escaping ()->Void) {
        self.lab = lab
        self.fullLap = fullLap
        self.keyboard = keyboard
        self.close = close
        _draft = State(initialValue:lab.setup)
        _spare = State(initialValue:lab.spare)
        _slotB = State(initialValue:lab.slotB)
        _group = State(initialValue:group)
        if compare {
            var alt = lab.setup
            alt.copyCar(from:lab.spare)
            let pair = lab.slotB ? [alt,lab.setup] : [lab.setup,alt]
            _comparison = State(initialValue:pair.map(SetupBenchmark.init))
        }
    }
    let close: () -> Void

    func choices<T: Hashable>(_ name: String,_ values: [T],_ selected: Binding<T>,label:@escaping (T)->String) -> some View {
        HStack {
            Text(name)
            Spacer()
            ForEach(values,id:\.self) { option in
                let active = option == selected.wrappedValue
                Button { selected.wrappedValue = option } label: {
                    Text(label(option)).bold().padding(.horizontal,12).frame(height:29)
                        .foregroundStyle(active ? Color.base : .white)
                        .background(active ? Color.ice : Color.dim,in:Capsule())
                }.accessibilityAddTraits(active ? .isSelected : [])
            }
        }
    }
    var sessionControls: some View {
        VStack(alignment:.leading,spacing:12) {
            choices("Season",[2025,2026],$draft.year) { String($0) }
            if !fullLap { SetupValue(name:"Approach",value:$draft.entry,range:150...340,step:5,unit:" km/h") }
            SetupValue(name:"Initial charge",value:$draft.charge,range:0...100,step:5,unit:"%")
            SetupValue(name:"Harvest remaining",value:$draft.harvestRoom,range:0...4000,step:100,unit:" kJ")
            choices("Deployment",Deployment.allCases,$draft.deploy) { $0.rawValue }
            Toggle("ABS",isOn:$draft.absOn)
            Toggle("Worn tyres",isOn:$draft.worn)
            if !fullLap { Toggle("Wide approach",isOn:$draft.wide) }
            Toggle("Automatic shifts   ·   Q / E",isOn:$draft.autoShift)
            Toggle(draft.modern ? "Automatic active aero   ·   Hold F" : "Automatic DRS   ·   Hold F",isOn:$draft.autoAero)
            Text("Training estimates. Automatic aero opens in straight zones at full throttle. Hold B to request boost.").font(.caption).foregroundStyle(Color.muted).fixedSize(horizontal:false,vertical:true)
        }.toggleStyle(LabToggle()).controlSize(.small).preferredColorScheme(.dark)
    }
}

private struct LabToggle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack {
                Image(systemName:configuration.isOn ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(configuration.isOn ? Color.acid : Color.muted)
                configuration.label
            }.contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}

private struct SetupBenchmark {
    let result: FormulaResult
    let distance: Int?
    init(_ config: FormulaSetup) {
        let plan = FormulaPlan(config)
        result = plan.replay(.reference).result
        distance = result.brake.map { Int((plan.turnIn-$0).rounded()) }
    }
}

extension LabSetup {
    private var current: String { slotB ? "B" : "A" }
    private var other: String { slotB ? "A" : "B" }
    // Only the mechanical settings differ. Keep the same corner, year,
    // battery, aids, tyre wear and entry speed in both slots.
    private func car(_ b: Bool) -> FormulaSetup {
        var car = draft
        if b != slotB { car.copyCar(from:spare) }
        return car
    }
    private func select(_ b: Bool) {
        if b != slotB {
            let next = car(b)
            spare = draft
            draft = next
            slotB = b
        }
        comparison = []
    }
    var body: some View {
        VStack(spacing:16) {
            HStack(alignment:.top,spacing:22) {
                VStack(alignment:.leading,spacing:5) {
                    Caption("Shared")
                    tab(nil)
                    Caption("Setup "+current).padding(.top,14)
                    ForEach(SetupGroup.allCases,id:\.self) { group in tab(group) }
                }.frame(width:189)
                Divider()
                VStack(alignment:.leading,spacing:13) {
                    HStack {
                        ForEach([false,true],id:\.self) { b in
                            Button { select(b) } label: {
                                Text(b ? "Setup B" : "Setup A").bold().frame(width:94,height:33)
                                    .foregroundStyle(b == slotB ? Color.base : .white)
                                    .background(b == slotB ? Color.ice : Color.dim,in:Capsule())
                            }.accessibilityAddTraits(b == slotB ? .isSelected : [])
                        }
                        Spacer()
                        Button { draft.copyCar(from:spare) } label: {
                            Label("Copy "+other+" to "+current,systemImage:"doc.on.doc")
                        }.disabled(car(false) == car(true))
                    }
                    if comparison.count == 2 {
                        results
                    } else if let group {
                        HStack {
                            Text(group.rawValue).font(.title3.bold())
                            Spacer()
                            Button("Reset group") {
                                for key in Adjustment.allCases where key.spec.group == group {
                                    draft[key] = key.spec.initial
                                }
                            }.foregroundStyle(Color.muted)
                        }
                        ForEach(Adjustment.allCases.filter { $0.spec.group == group },id:\.self) { key in
                            CarControl(key:key,value:Binding(get:{ draft[key] },set:{ draft[key] = $0 }),alternate:spare[key])
                        }
                        Text(group.tip).font(.callout).foregroundStyle(Color.muted).lineSpacing(3)
                            .fixedSize(horizontal:false,vertical:true).padding(.top,5)
                    } else { sessionControls }
                    Spacer(minLength:0)
                }.frame(maxWidth:.infinity)
            }.frame(height:411)
            Divider()
            HStack(spacing:16) {
                Caption(draft.shape.name)
                Text("Clean best").foregroundStyle(Color.muted)
                ForEach([false,true],id:\.self) { b in
                    let best = lab.best(keyboard,car:car(b)).map(clockText) ?? "—"
                    Text((b ? "B  " : "A  ")+best).monospacedDigit().foregroundStyle(slotB == b ? Color.ice : .white)
                }
                Spacer()
                Button {
                    if comparison.isEmpty { comparison = [SetupBenchmark(car(false)),SetupBenchmark(car(true))] }
                    else { comparison = [] }
                } label: { Text(comparison.isEmpty ? "Test A & B" : "Edit setup").labButton(false) }
                Button { lab.applyCar(draft,spare:spare,slotB:slotB); close() } label: {
                    Text(fullLap ? "Apply & restart lap" : "Apply "+current).labButton()
                }
            }
        }.onChange(of:draft) { _,_ in comparison = [] }
    }
    private func tab(_ category: SetupGroup?) -> some View {
        Button { group = category; comparison = [] } label: {
            HStack {
                Text(category?.rawValue ?? "Run & battery").fontWeight(.semibold)
                Spacer()
                if category == group { Image(systemName:"chevron.right").font(.caption) }
            }.padding(.horizontal,11).frame(height:36).contentShape(Rectangle())
                .background(group == category ? Color.dim : .clear,in:RoundedRectangle(cornerRadius:8))
                .foregroundStyle(group == category ? Color.ice : .white)
        }
    }
    private var results: some View {
        VStack(alignment:.leading,spacing:12) {
            Text("Reference runs  ·  "+draft.shape.name).font(.title3.bold())
            Text("Same approach at \(draft.entry) km/h. The reference driver adapts braking to each setup.").foregroundStyle(Color.muted)
            metric("Setup","A","B")
            Divider()
            metric("Brake before turn-in") { $0.distance.map { "\($0) m" } ?? "—" }
            metric("Minimum speed") { "\($0.result.minSpeed) km/h" }
            metric("Exit speed") { $0.result.exit.map { "\($0.speed) km/h" } ?? "—" }
            metric("Finish speed") { $0.result.finish.map { "\($0.speed) km/h" } ?? "—" }
            metric("Section time") { $0.result.clean ? clockText($0.result.time) : "Invalid" }
            Divider()
            let a = comparison[0].result, b = comparison[1].result
            if a.clean && b.clean {
                let delta = a.time-b.time
                Text(abs(delta) < 0.0005 ? "Same time to the nearest millisecond" :
                     "Setup "+(delta > 0 ? "B" : "A")+String(format:" is %.3f s quicker in this simulation.",abs(delta)))
                    .font(.headline).foregroundStyle(Color.acid)
            } else {
                Text("The reference driver went off track. Compare your own clean times.").foregroundStyle(Color.orange)
            }
            let changes = Adjustment.allCases.filter { draft[$0] != spare[$0] }
            if changes.isEmpty {
                Text("Both cars are identical. Edit one setting and test again.").foregroundStyle(Color.muted)
            } else if changes.count == 1, let key = changes.first {
                Text(key.spec.name+"   ·   A  "+key.spec.display(car(false)[key])+"     B  "+key.spec.display(car(true)[key])).foregroundStyle(Color.muted)
            } else {
                Text("\(changes.count) settings differ. Change one at a time to isolate the effect.").foregroundStyle(Color.muted)
            }
        }
    }
    private func metric(_ name:String,_ show:(SetupBenchmark)->String) -> some View {
        metric(name,show(comparison[0]),show(comparison[1]))
    }
    private func metric(_ name:String,_ a:String,_ b:String) -> some View {
        HStack {
            Text(name)
            Spacer()
            Text(a).frame(width:105,alignment:.trailing)
            Text(b).frame(width:105,alignment:.trailing).foregroundStyle(Color.ice)
        }.monospacedDigit()
    }
}

private struct CarControl: View {
    let key: Adjustment
    @Binding var value: Int
    let alternate: Int
    var spec: Adjustment.Spec { key.spec }
    func fraction(_ v:Int) -> CGFloat {
        CGFloat(v-spec.range.lowerBound)/CGFloat(spec.range.upperBound-spec.range.lowerBound)
    }
    func button(_ direction:Int) -> some View {
        let change = spec.step*direction
        let enabled = spec.range.contains(value+change)
        return Button { value += change } label: {
            Image(systemName:direction > 0 ? "plus" : "minus")
                .frame(width:30,height:30).background(Color.dim,in:RoundedRectangle(cornerRadius:8))
        }.disabled(!enabled).opacity(enabled ? 1 : 0.3)
            .accessibilityLabel((direction > 0 ? "Increase " : "Decrease ")+spec.name)
    }
    var body: some View {
        HStack(spacing:10) {
            Text(spec.name).frame(width:145,alignment:.leading)
            button(-1)
            GeometryReader { geometry in
                let width = max(1,geometry.size.width-12)
                ZStack(alignment:.leading) {
                    Capsule().fill(Color.dim).frame(height:5)
                    Capsule().fill(Color.ice).frame(width:6+width*fraction(value),height:5)
                    if value != alternate {
                        Rectangle().fill(.white).frame(width:2,height:14).offset(x:5+width*fraction(alternate))
                    }
                    Circle().fill(.white).frame(width:12,height:12).offset(x:width*fraction(value))
                }.frame(height:30).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance:0).onChanged { drag in
                    let count = (spec.range.upperBound-spec.range.lowerBound)/spec.step
                    let x = min(1,max(0,(drag.location.x-6)/width))
                    value = spec.range.lowerBound+spec.step*Int((x*CGFloat(count)).rounded())
                })
            }.frame(height:30).accessibilityLabel(spec.name).accessibilityValue(spec.display(value))
            button(1)
            Text(spec.display(value)).monospacedDigit().bold().foregroundStyle(Color.ice)
                .frame(width:77,alignment:.trailing)
        }.help("Other setup  ·  "+spec.display(alternate))
    }
}

private extension SetupGroup {
    var tip: String {
        switch self {
        case .aero: "Add front wing to help the nose turn at speed. Rear wing steadies the back. Both add drag. Compare finish speed on the long straight."
        case .differential: "More locking resists rotation. Try less off-throttle lock for turn-in, or more on-throttle lock to put power down on exit."
        case .geometry: "More negative camber trades straight-line grip for cornering. Front toe-out sharpens turn-in. Rear toe-in settles the rear. Both add drag."
        case .suspension: "Stiffer springs sharpen response but cost grip on kerbs. Stiffen the front bar to reduce rotation, or the rear to increase it. Ride height changes floor load and drag."
        case .brakes: "Pressure sets maximum braking effort. Move the bias forward to put more work through the front tyres. Try a small change and compare your turn-in."
        case .tyres: "Higher pressure sharpens response and reduces rolling resistance, with less grip at the limit. In a right turn, changes on the left matter more."
        case .fuel: "More fuel means more mass to accelerate. It also reduces the benefit of downforce per kilogram. Fuel stays fixed for each short run."
        }
    }
}
