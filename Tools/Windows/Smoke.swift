import Foundation

/// Compile alongside RacingCore. No dependency on the app, renderer or devices.
@main enum CoreSmoke {
    static func main() {
        var event = RaceMeeting(drivers:[3,2,1,27],rounds:[.init("Heat",grid:.previous),.init("Final",grid:.reverse(4))])
        precondition(event.record(round:0,finishers:[1,27,2,3]))
        precondition(event.grid == [3,2,27,1])
        precondition(event.record(round:1,finishers:[27,3,2,1]) && event.standings.first == 27)
        var gp = RaceMeeting.make(.grandPrix)
        precondition(gp.recordQualifying(round:0,best:[1:22,3:.nan,27:21]))
        precondition(gp.grid == [27,1,3,2])
        precondition(gp.record(round:1,finishers:[1,27]) && gp.standings == [1,27,3,2])
        var custom = RaceMeeting.make(.custom,rules:.init(qualifier:.off,second:.pair,finale:.double,scoring:.wins))
        precondition(custom.record(round:0,finishers:[27,1,2,3]) && custom.grid == [1,27,2,3])
        precondition(custom.record(round:1,finishers:[2,1,27,3]) && custom.grid == [2,27,1,3])
        precondition(custom.record(round:2,finishers:[1,3,2,27]) && custom.scores[1] == 36 && custom.winner == 1)
        let routes: [Circuit] = [Circuit(.hindmarsh), Circuit(world:.powerKart),
                                Circuit(.auscarts), Circuit(world:.ozEkarts), Circuit(world:.kingston),
                                Circuit(deckRoute:.driftCity), Circuit(kartLayout:.monartoA), Circuit(world:.nuriootpa)]
        for (index,track) in routes.enumerated() {
            let lap = Lap(track,index < 6 ? .electric : .two)
            precondition(track.length > (index == 5 ? 170 : index == 3 ? 180 : 200) && track.length < 1200)
            let gap = track.section(0).point - track.section(track.length).point
            precondition(gap.x*gap.x + gap.y*gap.y < 0.05*0.05)
            for stick in [true,false] {
                var drive = Drive(lap)
                drive.thumbstickSteering = stick
                drive.directWheel = !stick
                var peak: Float = 0
                for tick in 0..<240 {
                    let input = Controls(steering:tick < 120 ? 0.05 : -0.05,
                                         gas:tick < 180 ? 0.85 : 0,brake:tick < 180 ? 0 : 0.5)
                    drive.advance(1/120,input,digital:false)
                    let pose = drive.pose
                    precondition(pose.point.x.isFinite && pose.point.y.isFinite && pose.speed.isFinite)
                    peak = max(peak,pose.speed)
                }
                precondition(peak > 1 && drive.pose.speed < peak)
                print(index,stick,track.length,peak,drive.pose.speed,drive.pose.point.x,drive.pose.point.y)
            }
        }
    }
}
