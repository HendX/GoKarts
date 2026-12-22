import XCTest
import Darwin
import Network
import RacingCore
@testable import Apex

final class ConsoleTests: XCTestCase {
    private func packet(_ type: Int, _ version: Int,_ index: Int,invalid: Bool = false) -> Data {
        let modern = version == 2026
        let size = [1:128,2:modern ? 1399 : 1285,6:modern ? 1448 : 1352,7:modern ? 1445 : 1239][type]!
        var d = Data(repeating:0,count:size)
        func put(_ pos:Int,_ value:UInt32) {
            for i in 0..<4 { d[pos+i] = UInt8(truncatingIfNeeded:value >> (i*8)) }
        }
        put(0,UInt32(version))
        d[5] = 1
        d[6] = UInt8(type)
        d[27] = 3
        put(15,(Float(index)*0.12).bitPattern)
        switch type {
        case 1:
            put(33,1000)
            d[35] = 18; d[36] = 4; d[37] = modern ? 13 : 0
        case 6:
            let start = 29+3*(modern ? 59 : 60)
            put(start,index >= 40 && index < 55 ? 107 : 265)
            put(start+2,Float(0.25).bitPattern)
            put(start+6,Float(0.16).bitPattern)
            put(start+10,Float((35...44).contains(index) ? 0.8 : 0).bitPattern)
            d[start+15] = 6
        case 7:
            let start = 29+3*(modern ? 59 : 55)
            put(start+37,Float(1800000).bitPattern)
            put(start+42,Float(index*13000).bitPattern)
            if modern { put(start+50,Float(4000000).bitPattern) }
            put(start+(modern ? 54 : 50),Float(300000).bitPattern)
        default:
            let start = 29+3*57
            put(start,12000)
            put(start+4,UInt32(index%100*120))
            put(start+20,Float(index%100*10).bitPattern)
            d[start+33] = index == 100 ? 2 : 1
            if invalid { d[start+37] = 1 }
        }
        return d
    }
    func testBothFormatsAndTrainingLink() throws {
        for year in [2025,2026] {
            let capture = XboxCapture(nil)
            capture.consume(packet(1,year,0))
            for i in 0...100 {
                for type in [6,7,2] { capture.consume(packet(type,year,i)) }
            }
            let lap = try XCTUnwrap(capture.laps.first)
            XCTAssertEqual(lap.year,year)
            XCTAssertEqual(lap.time,12)
            XCTAssertEqual(lap.samples[0].gear,6)
            XCTAssertEqual(lap.samples[0].spent,300)
            let turn = try XCTUnwrap(lap.zones.first)
            XCTAssertEqual(turn.start.distance,350)
            XCTAssertEqual(turn.low.speed,107)
            XCTAssertEqual(turn.recovered,169)
            XCTAssertEqual(lap.elapsed(555) ?? 0,6.66,accuracy:0.001)
            let lab = FormulaLab(store:nil)
            lab.importZone(turn,lap:lap,task:.energy)
            XCTAssertEqual(lab.setup.entry,265)
            XCTAssertEqual(lab.setup.charge,45)
            XCTAssertEqual(lab.setup.year,year)
            XCTAssertEqual(lab.setup.shape,.hairpin)
            XCTAssertEqual(lab.setup.task,.energy)
            XCTAssertEqual(lab.setup.harvestRoom,year == 2026 ? 3818 : 1000)
        }
    }
    func testTruncationAndInvalidLap() {
        var recorder = ConsoleRecorder()
        for kind in [1,2,6,7] {
            let bytes = packet(kind,2026,0)
            for n in [0,5,22,28,29,37] { XCTAssertNil(recorder.receive(Data(bytes.prefix(n)))) }
        }
        _ = recorder.receive(packet(1,2026,0))
        for i in 0...100 {
            _ = recorder.receive(packet(6,2026,i))
            XCTAssertNil(recorder.receive(packet(2,2026,i,invalid:i == 35)))
        }
    }
}

extension ConsoleTests {
    @MainActor func testLocalUDPDelivery() async throws {
        // A restricted build worker can deny even loopback. Skip only
        // explicit policy denials, never packet loss or a listener error.
        let fd = socket(AF_INET,SOCK_DGRAM,0)
        if fd >= 0 {
            var addr = sockaddr_in()
            addr.sin_family = sa_family_t(AF_INET)
            addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
            addr.sin_addr.s_addr = inet_addr("127.0.0.1")
            let status = withUnsafePointer(to:&addr) {
                $0.withMemoryRebound(to:sockaddr.self,capacity:1) { Darwin.bind(fd,$0,socklen_t(MemoryLayout<sockaddr_in>.size)) }
            }
            let failure = errno
            close(fd)
            if status != 0 && (failure == EPERM || failure == EACCES) {
                throw XCTSkip("Loopback bind denied by the test sandbox")
            }
        }
        let capture = XboxCapture(nil)
        capture.start(localTest:true)
        defer { capture.stop() }
        for _ in 0..<60 where capture.localPort == nil && capture.listening {
            try await Task.sleep(nanoseconds:10_000_000)
        }
        let port = try XCTUnwrap(capture.localPort,capture.message)
        let sender = NWConnection(host:"127.0.0.1",port:port,using:.udp)
        sender.start(queue:.main)
        defer { sender.cancel() }
        for i in 0..<8 {
            for type in [6,7,2] {
                sender.send(content:packet(type,2026,i),completion:.contentProcessed { _ in })
            }
            try await Task.sleep(nanoseconds:15_000_000)
        }
        for _ in 0..<50 where capture.sample == nil { try await Task.sleep(nanoseconds:10_000_000) }
        XCTAssertEqual(capture.sample?.speed,265)
        XCTAssertEqual(capture.sample?.charge,1800)
    }
}
