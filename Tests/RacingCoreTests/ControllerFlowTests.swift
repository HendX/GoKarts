import XCTest
@testable import Apex

final class ControllerFlowTests: XCTestCase {
    func testGarageOrbitAlwaysTakesOneQuarterTurn() {
        var flow = StudioFlow(overview:true,draft:DriverLook())
        for step in [-1,1] {
            for _ in 0..<10 {
                let previous = flow.angleStep
                flow.send(.group(step),count:0,owned:false)
                XCTAssertEqual(flow.angleStep-previous,step)
                XCTAssertEqual(flow.rear,abs(flow.angleStep%4) == 2)
            }
        }
    }

    func testCustomiseListVisitsEveryPartAndKeepsDraft() {
        var flow = StudioFlow(overview:true,entry:.details,draft:DriverLook())
        func send(_ command: StudioCommand) {
            XCTAssertEqual(flow.send(command,count:0,owned:false),.stay)
        }
        send(.accept)
        var seen = Set<Int>()
        for _ in StudioFlow.pages.indices {
            XCTAssertEqual(flow.detailRow,.category)
            let page = flow.page
            for id in StudioFlow.pages[page].1 {
                send(.move(0,1))
                XCTAssertEqual(flow.activeRow,.part(id))
                seen.insert(id)
                let initial = flow.index, original = flow.draft
                send(.move(1,0))
                XCTAssertTrue(flow.index != initial || flow.draft != original)
                send(.move(-1,0))
                XCTAssertEqual(flow.index,initial)
                XCTAssertEqual(flow.draft,original)
                send(.accept)
                XCTAssertTrue(flow.browsing)
                send(.cancel)
                XCTAssertEqual(flow.activeRow,.part(id))
            }
            send(.group(1))
        }
        XCTAssertEqual(seen,Set(StudioFlow.parts.indices))
        send(.move(0,1))
        send(.move(1,0))
        send(.cancel)
        XCTAssertTrue(flow.overview)
        XCTAssertEqual(flow.draft.body,.blue)
    }

    func testLeavingLockedSwatchRetainsLastOwnedPaint() {
        var flow = StudioFlow(overview:true,entry:.details,draft:DriverLook())
        for action: StudioCommand in [.accept,.move(0,1),.move(-1,0)] {
            flow.send(action,count:0,owned:false)
        }
        XCTAssertEqual(flow.draft.body,.lagoon)
        flow.send(.move(0,1),count:0,owned:false)
        XCTAssertEqual(flow.draft.body,.lime)
        XCTAssertEqual(flow.activeRow,.part(1))
    }

    func testGarageOverviewDraftAndBack() {
        let original = DriverLook(number:99)
        var flow = StudioFlow(overview:true,draft:original)
        @discardableResult func send(_ action: StudioCommand) -> StudioFlow.Effect {
            flow.send(action,count:0,owned:false,dirty:flow.draft != original)
        }
        send(.move(1,0))
        XCTAssertEqual(flow.draft.teamKit,.reef)
        send(.move(-1,0))
        XCTAssertEqual(flow.draft,original)
        for _ in 0..<4 {
            send(.move(0,1))
            send(.accept)
            XCTAssertNotEqual(flow.draft,original)
            send(.move(-1,0))
            XCTAssertEqual(flow.draft,original)
        }
        send(.accept)
        XCTAssertEqual(flow.draft.number,1)
        send(.rotate)
        XCTAssertTrue(flow.cockpit)
        send(.move(0,1))
        send(.accept)
        XCTAssertFalse(flow.overview)
        send(.cancel)
        XCTAssertTrue(flow.overview)
        XCTAssertEqual(flow.entry,.details)
        send(.cancel)
        XCTAssertEqual(flow.focus,.exit)
        send(.cancel)
        send(.move(0,1))
        XCTAssertEqual(send(.accept),.save)
        send(.move(0,1))
        XCTAssertEqual(send(.accept),.stay)
        XCTAssertEqual(flow.exitChoice,.keep)
        let mixed = flow.draft
        send(.accept)
        XCTAssertEqual(flow.draft,mixed)
        XCTAssertEqual(flow.entry,.discard)
        send(.accept)
        send(.move(0,1))
        send(.move(0,1))
        XCTAssertEqual(send(.accept),.leave)
    }

    func testMenuHoldHasConsistentCadence() {
        for hz in [30, 60, 90, 120, 144] {
            var input = PadDirection()
            var times = [Double]()
            for frame in 0...2*hz {
                let t = Double(frame)/Double(hz)
                if let step = input.movement(x:1,y:0,time:t) {
                    XCTAssertEqual(step,SIMD2(1,0))
                    times.append(t)
                }
            }
            XCTAssertEqual(times.count,13)
            for (index,t) in times.enumerated() {
                let expected = index == 0 ? 0 : 0.36 + 0.14 * Double(index-1)
                XCTAssertEqual(t,expected,accuracy:1/Double(hz)+1e-9)
            }
        }
    }

    func testMenuHandoffAndFrameHitch() {
        var input = PadDirection()
        input.requireNeutral()
        XCTAssertNil(input.movement(x:1,y:0,time:0))
        XCTAssertNil(input.movement(x:0,y:1,time:1))
        XCTAssertNil(input.movement(x:0,y:0.45,time:2))
        XCTAssertNil(input.movement(x:0,y:0.1,time:3))
        XCTAssertEqual(input.movement(x:0,y:1,time:4),SIMD2(0,-1))
        XCTAssertNil(input.movement(x:0.8,y:0.75,time:4.1))
        XCTAssertEqual(input.movement(x:0,y:1,time:10),SIMD2(0,-1))
        XCTAssertNil(input.movement(x:0,y:1,time:10.01))
        XCTAssertEqual(input.movement(x:-1,y:0,time:10.02),SIMD2(-1,0))
        input.requireNeutral()
        input.waitForNewDirection(PadState())
        XCTAssertEqual(input.movement(x:1,y:0,time:11),SIMD2(1,0))
    }

    func testBalancedMacRenderingKeepsWindowPixels() {
        XCTAssertEqual(RenderQuality.balanced.macScale(width:2640,height:1730),0.8984,accuracy:0.002)
        XCTAssertEqual(RenderQuality.balanced.macScale(width:2000,height:1400),1)
        XCTAssertEqual(RenderQuality.balanced.macScale(width:3840,height:2160),0.88)
        XCTAssertEqual(RenderQuality.ultra.macScale(width:3840,height:2160),1)
        XCTAssertEqual(RenderQuality.performance.macScale(width:1920,height:1080),0.68)
    }

    @MainActor func testFreshMacPadAndSavedInput() {
        let prefs = UserDefaults(suiteName:UUID().uuidString)!
        let s = Session.mainMenu(storage:prefs,features:.shipping)
        s.updateDefaultPad(connected:true)
        XCTAssertEqual(s.source,.gamepad)
        XCTAssertNil(prefs.string(forKey:"apex.input"))
        s.updateDefaultPad(connected:false)
        XCTAssertEqual(s.source,.keyboard)
        s.chooseInput(.keyboard)
        s.updateDefaultPad(connected:true)
        XCTAssertEqual(s.source,.keyboard)
        s.chooseInput(.gamepad)
        s.updateDefaultPad(connected:false)
        XCTAssertEqual(s.source,.gamepad)
    }

    @MainActor func testIntroRequiresReleaseBetweenCreditTitleAndMenu() {
        let session = Session.mainMenu(storage:nil)
        var advances = 0
        session.introAdvance = { advances += 1 }
        var pad = PadState()
        func tick() { session.handlePad(pad,time:1,dt:1/60) }
        pad.back = true
        tick()
        XCTAssertEqual(advances,0)
        pad.back = false
        pad.menu = true
        tick()
        tick()
        pad.confirm = true
        tick()
        XCTAssertEqual(advances,1)
        pad = PadState()
        tick()
        pad.confirm = true
        tick()
        XCTAssertEqual(advances,2)
        session.introAdvance = nil
        tick()
        XCTAssertEqual(session.menu,[.home])
    }

    func testGarageSectionsMatchVisibleRowsAndRestoreFocus() {
        var flow = StudioFlow(draft:DriverLook())
        for parts in StudioFlow.sections {
            XCTAssertEqual(flow.part,parts[0])
            for i in parts.indices {
                flow.send(.section(parts[i]),count:0,owned:false)
                if i%flow.sectionColumns > 0 {
                    flow.send(.move(-1,0),count:0,owned:false)
                    XCTAssertEqual(flow.part,parts[i-1])
                    flow.send(.move(1,0),count:0,owned:false)
                    XCTAssertEqual(flow.part,parts[i])
                }
                if i >= flow.sectionColumns {
                    flow.send(.move(0,-1),count:0,owned:false)
                    XCTAssertEqual(flow.part,parts[i-flow.sectionColumns])
                    flow.send(.move(0,1),count:0,owned:false)
                    XCTAssertEqual(flow.part,parts[i])
                }
            }
            flow.send(.group(1),count:0,owned:false)
            flow.send(.group(-1),count:0,owned:false)
            XCTAssertEqual(flow.part,parts.last)
            flow.send(.group(1),count:0,owned:false)
        }
    }

    func testCockpitInspectionLeavesOrbitAndEquipmentAlone() {
        var flow = StudioFlow(draft:DriverLook())
        flow.send(.rotate,count:0,owned:false)
        let orbit = flow.angleStep
        for part in [7,20,8] {
            flow.send(.section(part),count:0,owned:false)
            XCTAssertTrue(flow.cockpit)
            for angle: Float in [0.42,0,-0.42,0] {
                flow.send(.rotate,count:0,owned:false)
                XCTAssertEqual(flow.rackPreview,angle)
                XCTAssertEqual(flow.angleStep,orbit)
                XCTAssertEqual(flow.draft,DriverLook())
            }
        }
    }

    func testReturningToImplicitColourKeepsInheritance() {
        var flow = StudioFlow(draft:DriverLook(),part:7)
        for input in [StudioCommand.accept,.move(1,0),.move(-1,0),.accept] {
            flow.send(input,count:0,owned:false)
        }
        XCTAssertEqual(flow.draft,DriverLook())
        flow.draft.body = .red
        XCTAssertEqual(flow.draft.gloves,.red)
    }

    func testShoulderWhileBrowsingRestoresBeforeSwitching() {
        var flow = StudioFlow(draft:DriverLook(),part:21)
        for input in [StudioCommand.accept,.move(1,0),.group(1)] {
            flow.send(input,count:0,owned:false)
        }
        XCTAssertEqual(flow.group,0)
        XCTAssertEqual(flow.draft,DriverLook())
        flow.send(.group(-1),count:0,owned:false)
        XCTAssertEqual(flow.part,21)
        XCTAssertEqual(flow.focus,.category)
    }

    func testEveryStudioCellAndReturnPath() {
        for part in StudioFlow.parts.indices {
            let start = StudioFlow(draft:DriverLook(),part:part)
            var visited = Set<Int>()
            for goal in 0..<(start.rows*start.columns) {
                var flow = start
                flow.send(.accept,count:0,owned:false)
                let dx = goal%flow.columns-flow.index%flow.columns
                for _ in 0..<abs(dx) { flow.send(.move(dx.signum(),0),count:0,owned:false) }
                let dy = goal/flow.columns-flow.index/flow.columns
                for _ in 0..<abs(dy) { flow.send(.move(0,dy.signum()),count:0,owned:false) }
                XCTAssertEqual(flow.index,goal)
                XCTAssertEqual(flow.focus,.items)
                visited.insert(flow.index)
                if goal%flow.columns == 0 {
                    let first = flow
                    flow.send(.move(-1,0),count:0,owned:false)
                    XCTAssertEqual(flow,first)
                }
                var cancel = flow
                cancel.send(.cancel,count:0,owned:false)
                XCTAssertEqual(cancel,start)
                XCTAssertEqual(flow.send(.accept,count:0,owned:false),.stay)
                if start.columns == 5 && part != 2 && goal >= 5 {
                    XCTAssertEqual(flow.focus,.shopBack)
                    flow.send(.cancel,count:0,owned:false)
                    XCTAssertEqual(flow.focus,.items)
                    XCTAssertEqual(flow.index,goal)
                    flow.send(.cancel,count:0,owned:false)
                    XCTAssertEqual(flow,start)
                } else if part == 16 {
                    XCTAssertEqual(flow.focus,.category)
                    XCTAssertEqual(flow.model,InspectionKart.allCases[goal])
                    XCTAssertEqual(flow.draft,start.draft)
                    flow.send(.group(1),count:0,owned:false)
                    XCTAssertEqual(flow.model,InspectionKart.allCases[goal])
                } else {
                    XCTAssertEqual(flow.focus,.category)
                    XCTAssertEqual(flow.send(.equip,count:0,owned:false),.save)
                }
            }
            XCTAssertEqual(visited.count,start.rows*start.columns)
        }
    }

    func testShopDoesNotPurchaseOnEntryAndRestoresLockedPreview() {
        var flow = StudioFlow(draft:DriverLook())
        func input(_ action: StudioCommand,_ busy: Bool = false) -> StudioFlow.Effect {
            flow.send(action,count:0,owned:false,canBuy:true,busy:busy)
        }
        XCTAssertEqual(input(.pick(8)),.stay)
        let preview = flow
        XCTAssertEqual(input(.accept),.stay)
        XCTAssertEqual(flow.focus,.shopBack)
        for _ in 0..<2 { XCTAssertEqual(input(.move(0,1)),.stay) }
        XCTAssertEqual(flow.focus,.buy)
        XCTAssertEqual(input(.accept,true),.stay)
        XCTAssertEqual(input(.accept),.buy)
        flow.repairShop(canBuy:false)
        XCTAssertEqual(flow.focus,.progress)
        XCTAssertEqual(flow.send(.accept,count:0,owned:true),.stay)
        flow.send(.move(0,1),count:0,owned:true)
        XCTAssertEqual(flow.send(.accept,count:0,owned:true),.restore)
        flow.send(.cancel,count:0,owned:true)
        XCTAssertEqual(flow,preview)
        flow.send(.accept,count:0,owned:true)
        XCTAssertEqual(flow.send(.equip,count:0,owned:true),.save)
    }

    func testDPadGarageExitAndPreviewIsolation() {
        var flow = StudioFlow(draft:DriverLook())
        @discardableResult func step(_ command: StudioCommand) -> StudioFlow.Effect {
            flow.send(command,count:0,owned:false,dirty:flow.draft != DriverLook())
        }
        step(.move(0,-1)); step(.move(1,0))
        XCTAssertEqual(flow.focus,.tabs)
        XCTAssertEqual(flow.group,1)
        step(.move(0,1)); step(.accept); step(.move(0,-1))
        XCTAssertEqual(flow.focus,.items)
        step(.move(1,0)); step(.accept)
        XCTAssertEqual(step(.cancel),.stay)
        XCTAssertEqual(flow.focus,.exit)
        XCTAssertEqual(step(.accept),.stay)
        XCTAssertEqual(flow.focus,.category)
        step(.cancel); step(.move(0,1))
        XCTAssertEqual(step(.accept),.leave)
        step(.cancel); step(.cancel); step(.move(0,-1))
        XCTAssertEqual(step(.accept),.save)
    }

    func testProfileAndCategoryTransactions() {
        var flow = StudioFlow(draft:DriverLook())
        func input(_ action: StudioCommand) { flow.send(action,count:0,owned:false) }
        input(.move(0,-1)); input(.move(0,-1)); input(.accept); input(.move(1,0))
        XCTAssertEqual(flow.draft.number,28)
        input(.cancel)
        XCTAssertEqual(flow.draft.number,27)
        input(.move(-1,0)); input(.accept); input(.move(0,-1))
        XCTAssertNotEqual(flow.draft.name,"Driver")
        input(.cancel)
        XCTAssertEqual(flow.draft.name,"Driver")
        input(.move(0,1)); input(.move(0,-1))
        XCTAssertEqual(flow.focus,.name)
        input(.move(0,1)); input(.move(0,1)); input(.accept); input(.move(1,0)); input(.accept)
        input(.part(1)); input(.accept); input(.move(1,0))
        XCTAssertEqual(flow.draft.wrap,.stealth)
        input(.part(-1))
        XCTAssertNil(flow.draft.wrap)
        XCTAssertEqual(flow.draft.body,.blue)
        input(.part(-1)); input(.rotate)
        XCTAssertEqual(flow.part,21)
        XCTAssertFalse(flow.rear)
    }

    @MainActor func testGarageRowsRememberColumnsAndSkipRemovedChoices() {
        let nav = PadNavigator()
        func button(_ name: String,_ panel: Int = 0,_ current: Bool = false) -> PadTarget {
            PadTarget(id:UUID(),rect:.zero,preferred:false,row:name,panel:panel,current:current,press:{})
        }
        let a = button("top"), b = button("top"), c = button("lower"), d = button("lower",0,true)
        let custom = button("custom",1)
        nav.install([a,b,c,d,custom])
        nav.step(.init(1,0)); XCTAssertEqual(nav.focus,b.id)
        nav.step(.init(0,1)); XCTAssertEqual(nav.focus,d.id)
        nav.step(.init(-1,0)); XCTAssertEqual(nav.focus,c.id)
        nav.step(.init(0,-1)); XCTAssertEqual(nav.focus,b.id)
        nav.step(.init(1,0)); XCTAssertEqual(nav.focus,custom.id)
        nav.step(.init(-1,0)); XCTAssertEqual(nav.focus,b.id)
        nav.step(.init(0,1)); XCTAssertEqual(nav.focus,c.id)
        nav.install([a,b,d,custom])
        XCTAssertEqual(nav.focus,d.id)
    }

    @MainActor func testRapidReturnRestoresBeforeMovingAndNeverReplaysConfirm() {
        let nav = PadNavigator()
        var presses = 0
        let rows = (0..<3).map { i in
            PadTarget(id:UUID(),rect:.zero,preferred:false,row:String(i),panel:0,press:{ presses += 1 })
        }
        nav.install(rows)
        nav.step(.init(0,1))
        nav.changePage(from:[.home],to:[.home,.tracks])
        nav.changePage(from:[.home,.tracks],to:[.home])
        nav.step(.init(0,1),now:1)
        nav.activate()
        nav.install([],now:1.01)
        nav.install(rows,now:1.05)
        XCTAssertEqual(nav.focus,rows[2].id)
        nav.step(.init(0,-1))
        nav.install(rows,now:1.06)
        XCTAssertEqual(nav.focus,rows[1].id)
        XCTAssertEqual(presses,0)
        nav.changePage(from:[.home],to:[.home,.tracks])
        nav.step(.init(0,1),now:2)
        nav.install(rows,now:2.3)
        XCTAssertEqual(nav.focus,rows[0].id)
        nav.changePage(from:[.home,.tracks],to:[.home,.tracks,.vehicles])
        nav.step(.init(0,1),now:3)
        nav.changePage(from:[.home,.tracks,.vehicles],to:[.home,.tracks])
        nav.install(rows,now:3.02)
        XCTAssertEqual(nav.focus,rows[0].id)
    }

    @MainActor func testGarageTriggersAndFooter() {
        let s = Session.mainMenu(storage:nil,features:.shipping)
        var flow = StudioFlow(draft:DriverLook())
        var saves = 0
        s.studioCommand = {
            if flow.send($0,count:0,owned:true,dirty:true) == .save { saves += 1 }
        }
        var t = 0.0
        func press(_ change:(inout PadState)->Void) {
            var pad = PadState()
            change(&pad)
            for input in [pad,pad,PadState()] {
                s.handlePad(input,time:t,dt:1/60)
                t += 0.05
            }
        }
        let original = flow.draft
        press { $0.confirm = true }
        press { $0.rt = true }
        XCTAssertEqual(flow.part,1)
        XCTAssertEqual(flow.focus,.items)
        press { $0.y = -1 }
        press { $0.y = -1 }
        let preview = flow.draft
        XCTAssertNotEqual(preview,original)
        press { $0.y = -1 }
        XCTAssertEqual(flow.focus,.undoChoice)
        press { $0.menu = true }
        XCTAssertEqual(saves,0)
        press { $0.x = 1 }
        XCTAssertEqual(flow.focus,.keepChoice)
        press { $0.y = 1 }
        XCTAssertEqual(flow.focus,.items)
        XCTAssertEqual(flow.draft,preview)
        press { $0.lt = true }
        XCTAssertEqual(flow.part,0)
        XCTAssertEqual(flow.draft,original)
        press { $0.back = true }
        press { $0.back = true }
        XCTAssertEqual(flow.focus,.exit)
        press { $0.menu = true }
        XCTAssertEqual(saves,0)
        press { $0.back = true }
        var wheel = PadState()
        wheel.menu = true
        s.handlePad(wheel,time:t,dt:1/60,wheelConfirm:true)
        XCTAssertEqual(flow.focus,.exit)
        XCTAssertEqual(saves,0)
        t += 0.05
        press { $0.back = true }
        press { $0.menu = true }
        XCTAssertEqual(saves,1)
    }

    @MainActor func testHeldPadAndStudioJourney() {
        let s = Session.mainMenu(storage:nil,features:.shipping)
        var flow = StudioFlow(draft:DriverLook())
        var effects = [StudioFlow.Effect]()
        s.studioCommand = { effects.append(flow.send($0,count:0,owned:false)) }
        var pad = PadState()
        func tick(_ t: Double) { s.handlePad(pad,time:t,dt:1/60) }
        pad.confirm = true; tick(0); tick(0.1)
        XCTAssertEqual(flow.focus,.items)
        pad.confirm = false; pad.x = 1; tick(0.2)
        pad.x = 0.51; pad.y = -0.56; tick(0.3)
        XCTAssertEqual(flow.index,1)
        pad.x = 1; pad.y = 0; tick(0.57)
        XCTAssertEqual(flow.index,2)
        pad = PadState(); tick(0.6)
        pad.confirm = true; tick(0.7); tick(1.5)
        XCTAssertEqual(flow.focus,.category)
        XCTAssertFalse(effects.contains(.save))
        pad.confirm = false; tick(1.6)
        pad.y = -1; tick(1.7)
        pad = PadState(); tick(1.8)
        pad.y = -1; tick(1.9)
        pad = PadState(); tick(2)
        pad.x = 1; tick(2.1)
        pad = PadState(); tick(2.2)
        XCTAssertEqual(flow.focus,.apply)
        pad.confirm = true; tick(2.3)
        XCTAssertEqual(effects.last,.save)
        XCTAssertEqual(s.menu,[.home])
    }
}

extension ControllerFlowTests {
    func testGarageShortcutsAndPortablePageOrder() {
        var flow = StudioFlow(overview:true,draft:DriverLook())
        flow.send(.move(0,-1),count:0,owned:false)
        XCTAssertEqual(flow.activeRow,.discard)
        flow.send(.move(0,1),count:0,owned:false)
        XCTAssertEqual(flow.activeRow,.field(.kit))
        flow.select(.details)
        flow.send(.accept,count:0,owned:false)
        flow.send(.move(0,-1),count:0,owned:false)
        XCTAssertEqual(flow.activeRow,.done)
        flow.send(.accept,count:0,owned:false)
        XCTAssertEqual(flow.activeRow,.details)
        let pages = GarageParts.available([15,10,0,4,5,6,7,9])
        XCTAssertEqual(pages.map { $0.0 },["Kart","Helmet","Suit","Gloves"])
        XCTAssertEqual(pages.map { $0.1 },[[0,9,10],[4,5],[6,15],[7]])
    }
}
