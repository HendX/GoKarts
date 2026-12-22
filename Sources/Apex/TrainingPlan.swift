import SwiftUI
import RacingCore

struct PracticeBlock {
    let task: FormulaTask
    let clean: Int
    let best: Float?
    let spread: Float?
    var passed: Bool { clean >= 3 && (spread ?? 1) <= 0.25 }
    var cue: String {
        if clean < 3 { return "Complete \(3-clean) more clean \(clean == 2 ? "run" : "runs")." }
        return passed ? "Repeatable pace" : "Bring the last three clean times within 0.25 s."
    }
}

extension FormulaLab {
    func programme(keyboard: Bool) -> [PracticeBlock] {
        FormulaTask.allCases.map { task in
            var spec = setup
            spec.task = task
            let times = history.filter { $0.setup == spec && $0.keyboard == keyboard && $0.slow == slow && $0.result.clean }.map { $0.result.time }
            let recent = times.suffix(3)
            let spread = recent.count == 3 ? recent.max()! - recent.min()! : nil
            return PracticeBlock(task:task,clean:times.count,best:times.min(),spread:spread)
        }
    }
}

struct TrainingPlan: View {
    let s: Session
    let lab: FormulaLab
    var body: some View {
        let blocks = lab.programme(keyboard:s.source == .keyboard)
        let next = blocks.first { !$0.passed }
        VStack(alignment:.leading,spacing:18) {
            Caption("\(lab.setup.shape.name)   /   \(lab.setup.year)   /   \(lab.setup.entry) km/h   /   "+(lab.slow ? "Half speed" : "Real time"))
            Text(next.map { "Next up   ·   "+$0.task.title } ?? "Ready for a new corner").font(.title.bold().italic())
            Text("You drive every exercise. Aim for three clean runs within 0.25 s of each other at each stage. The last 300 attempts count, grouped by setup, pace and keyboard or analogue input.").foregroundStyle(Color.muted)
            ForEach(blocks,id:\.task) { block in
                Button {
                    lab.configure { $0.task = block.task }
                } label: {
                    HStack(spacing:18) {
                        Image(systemName:block.passed ? "checkmark.circle.fill" : "circle").foregroundStyle(Color.acid)
                        VStack(alignment:.leading,spacing:6) {
                            Text(block.task.title).font(.headline)
                            Text(block.cue).foregroundStyle(Color.muted)
                        }
                        Spacer()
                        stat("Clean",String(block.clean))
                        stat("Spread",block.spread.map { String(format:"%.3f s",$0) } ?? "—")
                        stat("Best",block.best.map(clockText) ?? "—")
                        Image(systemName:"arrow.right").foregroundStyle(Color.ice)
                    }.padding(15).background(next?.task == block.task ? Color.ice.opacity(0.14) : Color.panel,in:RoundedRectangle(cornerRadius:10))
                }
            }
        }.padding(26).frame(maxWidth:1090,maxHeight:.infinity)
    }
    private func stat(_ name:String,_ value:String) -> some View {
        VStack(alignment:.leading,spacing:5) { Caption(name); Text(value).monospacedDigit() }.frame(width:98)
    }
}
