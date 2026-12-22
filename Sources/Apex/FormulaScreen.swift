import SwiftUI
import RacingCore

// Optional analysis pages. The ordinary driving path uses DriveScreen.
struct FormulaScreen: View {
    let s: Session
    let lab: FormulaLab
    let preview: Bool
    var body: some View {
        VStack(spacing:0) {
            HStack {
                Button { s.back() } label: { Label("Back",systemImage:"chevron.left").labButton(false) }
                Spacer()
                Caption(lab.setup.shape.name+"   /   Formula "+String(lab.setup.year))
            }.padding(.horizontal,22).frame(height:62)
            Divider()
            switch lab.page {
            case .review: FormulaReview(s:s,lab:lab)
            case .programme: TrainingPlan(s:s,lab:lab)
            case .xbox: XboxPanel(s:s,lab:lab,preview:preview)
            case .comparison:
                VStack(alignment:.leading,spacing:21) {
                    Text("Braking & energy").font(.largeTitle.bold())
                    Text(lab.energyNote).font(.headline)
                    ExperimentTable(lab:lab,player:false)
                    Button {
                        lab.configure { $0.charge = $0.charge == 5 ? 55 : 5 }
                        lab.page = .comparison
                    } label: { Text("Start at \(lab.setup.charge)%   ·   Try \(lab.setup.charge == 5 ? 55 : 5)%").labButton(false) }
                    Button { lab.start() } label: { Text("Drive").labButton() }
                }.padding(32).frame(maxWidth:880,maxHeight:.infinity)
            default: EmptyView()
            }
        }
    }
}

extension View {
    func labButton(_ primary: Bool = true) -> some View {
        self.font(.system(size:13,weight:.bold)).padding(.horizontal,20).frame(height:39)
            .foregroundStyle(primary ? Color.base : .white).background(primary ? Color.acid : Color.dim,in:Capsule()).fixedSize()
    }
}

struct SetupValue: View {
    let name: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    let step: Int
    let unit: String

    var body: some View {
        HStack(spacing:10) {
            Text(name)
            Spacer()
            Text(String(value)+unit).monospacedDigit().foregroundStyle(Color.acid)
            adjust(-step)
            adjust(step)
        }
    }

    func adjust(_ amount: Int) -> some View {
        let valid = range.contains(value+amount)
        return Button { value += amount } label: {
            Image(systemName:amount < 0 ? "minus" : "plus")
                .frame(width:32,height:28).background(Color.dim,in:RoundedRectangle(cornerRadius:7))
        }.disabled(!valid).opacity(valid ? 1 : 0.35)
            .accessibilityLabel((amount < 0 ? "Decrease " : "Increase ")+name)
    }
}

