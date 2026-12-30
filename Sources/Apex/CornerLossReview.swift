import SwiftUI
import RacingCore

struct CornerLossReview: View {
    let trial: TimeTrial
    let plan: CircuitMapPlan
    let lapNumber: Int

    private func losses(_ splits: [CornerSplit]) -> [CornerSplit] {
        splits.filter { $0.delta >= 0.0005 }.sorted {
            $0.delta == $1.delta ? $0.id < $1.id : $0.delta > $1.delta
        }
    }

    var body: some View {
        let completed = trial.lastCornerLap
        let splits = completed == nil ? trial.cornerSplits : trial.lastCornerSplits
        let ranked = losses(splits)
        VStack(alignment:.leading,spacing:6) {
            Text("Biggest corner losses").font(.headline)
            if !splits.isEmpty {
                Text("Lap "+String(completed ?? lapNumber)+(completed == nil ? " so far" : "")+" · entry to exit vs PB")
                    .font(.caption).foregroundStyle(Color.muted)
                if let worst = ranked.first {
                    HStack(spacing:10) {
                        LossMap(trial:trial,plan:plan,turn:worst.turn)
                        VStack(spacing:4) {
                            ForEach(ranked.prefix(3)) { row in
                                HStack(spacing:6) {
                                    Text(row.label).lineLimit(2)
                                    Spacer(minLength:2)
                                    PersonalDeltaReadout(seconds:row.delta)
                                }.accessibilityElement(children:.combine)
                            }
                        }.font(.subheadline.monospacedDigit())
                    }
                } else {
                    Text("Matched or gained time in every measured corner.").font(.subheadline)
                }
                if completed != nil, let current = losses(trial.cornerSplits).first {
                    HStack {
                        Text("This lap so far · "+current.turn.code)
                        PersonalDeltaReadout(seconds:current.delta)
                    }.font(.caption.monospacedDigit()).accessibilityElement(children:.combine)
                }
            } else {
                Text(trial.personalReference == nil ? "Set a clean personal best to record the corner reference." :
                        "Complete a corner on a clean lap to see the split.")
                    .font(.subheadline).foregroundStyle(Color.muted)
            }
        }.padding(12).frame(maxWidth:.infinity,alignment:.leading)
            .background(Color.glass,in:RoundedRectangle(cornerRadius:12))
    }

}

struct LossMap: View {
    let trial: TimeTrial
    let plan: CircuitMapPlan
    let turn: Corner
    var body: some View {
        Canvas { context,size in
            let transform = plan.transform(size)
            context.stroke(plan.outline.applying(transform),with:.color(.muted),lineWidth:2)
            let apex = trial.lap.track.section(turn.apex).point
            let point = plan.project(apex).applying(transform)
            let marker = Path(ellipseIn:CGRect(x:point.x-9,y:point.y-9,width:18,height:18))
            context.fill(marker,with:.color(.stop))
            context.draw(Text(String(turn.number)).font(.system(size:11,weight:.bold)).foregroundColor(.white),at:point)
        }.frame(width:100,height:66).accessibilityLabel("Largest loss at "+turn.code)
    }
}
