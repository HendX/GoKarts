import SwiftUI

private struct ClubRecord: Identifiable {
    let id, qualifying, race: String
    init(_ name: String,_ qualifying: String,_ race: String) {
        id = name; self.qualifying = qualifying; self.race = race
    }
    static let rows = [
        Self("Cadet 9","26.638 · Jett Herring · 11/05/2024","26.728 · Max King · 01/03/2025"),
        Self("Cadet 12","26.055 · Kurtis Polkinghorne · 11/05/2024","25.934 · Dominic Mercuri · 20/02/2022"),
        Self("KA4 Junior Light","24.656 · Ethan Bray · 07/04/2018","24.617 · Giuseppe (Joe) Imbrogno · 20/02/2022"),
        Self("KA4 Junior Heavy","27.220 · Charlize Brown · 20/02/2022","26.551 · Charlize Brown · 20/02/2022"),
        Self("KA3 Junior Light","24.114 · Noah Enright · 11/05/2024","24.038 · Noah Enright · 01/03/2025"),
        Self("KA3 Junior Heavy","24.416 · Levi Jones · 11/05/2024","24.267 · Noah Enright · 01/03/2025"),
        Self("KA3 Senior Light","23.806 · Max Wucsko · 11/05/2024","23.916 · Mitch Burgemeister · 01/03/2025"),
        Self("KA3 Senior Medium","25.554 · Harry Muller · 28/01/2023","26.039 · Harry Muller · 28/01/2023"),
        Self("KA3 Senior Heavy","25.311 · Sparky Marquis · 28/05/2016","TBA"),
        Self("KA3 Masters","24.963 · David Rinaldi · 29/04/2017","24.960 · David Rinaldi · 29/04/2017"),
        Self("TaG 125 Restricted Light","23.911 · Shane Moreland · 11/05/2024","24.038 · Shane Moreland · 11/05/2024"),
        Self("TaG 125 Restricted Medium","24.231 · Paul Pittam · 11/05/2024","24.389 · Paul Pittam · 11/05/2024"),
        Self("TaG 125 Restricted Heavy","TBA","26.014 · Jeff Redjepi · 09/11/2019"),
        Self("TaG 125 Restricted Masters","25.385 · John Ellis · 20/02/2016","25.367 · John Ellis · 20/02/2016"),
        Self("TaG 125 Light","23.139 · Jacob Dowson · 28/01/2023","23.244 · Ryan Morgan · 01/03/2025"),
        Self("TaG 125 Heavy","23.864 · Luke Bergens · 29/04/2017","23.975 · Luke Bergens · 29/04/2017"),
        Self("TaG 125 Masters","24.174 · Steven Clarke · 11/05/2024","24.218 · Phil Smith (29/04/2017) and James Cuevas (11/05/2024)"),
        Self("Open Performance","TBA","23.817 · Brandon Stillwell · 12/05/2018"),
        Self("4SS Cadet","26.794 · Alexandros Velanas · 02/09/2023","26.590 · Alexandros Velanas · 02/09/2023"),
        Self("4SS Junior","26.891 · Levi Ross · 02/09/2023","26.836 · Levi Ross · 02/09/2023"),
        Self("4SS Senior Light","26.260 · Wesley Bowden · 28/01/2023","26.579 · Antoni Ormsby · 02/09/2023"),
        Self("4SS Senior Medium","26.626 · Leigh Harrison · 28/01/2023","26.665 · Leigh Harrison · 28/01/2023"),
        Self("4SS Senior Heavy","27.214 · James Place · 28/01/2023","27.215 · Daniel Bowden · 11/05/2024"),
        Self("4SS Supermaxx Heavy","26.868 · James Place · 20/02/2022","26.804 · Tim Murphy · 20/02/2022")
    ]
}

struct RobinsonRecordsView: View {
    let done: () -> Void
    var body: some View {
        VStack(alignment:.leading,spacing:14) {
            Table(ClubRecord.rows) {
                TableColumn("Class",value:\.id).width(min:150,ideal:170)
                TableColumn("Qualifying",value:\.qualifying)
                TableColumn("Race") { row in Text(row.race).help(row.race) }
            }.monospacedDigit()
            Button("Back to circuit",action:done).padPreferred()
        }.frame(maxWidth:.infinity,minHeight:250,maxHeight:470)
    }
}
