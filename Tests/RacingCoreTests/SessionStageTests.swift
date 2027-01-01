import XCTest
@testable import Apex

final class SessionStageTests: XCTestCase {
    @MainActor func testPrimaryActionMatchesTheSessionState() {
        XCTAssertEqual(FinishTitle.prompt, "Continue")
        XCTAssertEqual(SessionStage.loading.action, "Cancel")
        XCTAssertEqual(SessionStage.interrupted("No device").action, "Main Menu")
        XCTAssertNil(SessionStage.classifying("Final").action)
    }

    func testLayoutAcrossShortAndWideDisplays() {
        for h in stride(from: 300, through: 2160, by: 30) {
            for ratio in [1.0, 4/3.0, 16/9.0, 2.2, 3.5] {
                let size = CGSize(width: Double(h)*ratio, height: Double(h))
                let layout = SessionStageLayout(size)
                let mapSpace = layout.showsMap ? layout.inset + 170 : 0
                XCTAssertLessThanOrEqual(layout.column + 2*layout.inset + mapSpace, size.width + 0.01)
                let fixed = layout.inset + layout.logo + layout.action + layout.footer + 5*layout.gap
                XCTAssertLessThanOrEqual(fixed + layout.heading*1.4 + layout.body*2, size.height)
                XCTAssertGreaterThanOrEqual(layout.action, 44)
            }
        }
    }
}
