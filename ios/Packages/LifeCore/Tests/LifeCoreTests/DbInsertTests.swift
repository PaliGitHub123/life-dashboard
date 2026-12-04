import XCTest
import GRDB
@testable import LifeCore

final class DbInsertTests: XCTestCase {
    func testScheduleBlockInsert() throws {
        let path = FileManager.default.temporaryDirectory
            .appendingPathComponent("dbtest-\(UUID().uuidString).sqlite").path
        defer { try? FileManager.default.removeItem(atPath: path) }
        let db = try LifeDatabase(path: path)
        let block = ScheduleBlock(id: "b1", createdAt: "", updatedAt: "",
                                  date: "2025-12-04", start: "08:15", end: "11:45", category: .uni)
        do {
            _ = try db.write { try Repo.create(block, in: $0) }
            XCTAssertEqual(try db.allBlocks().count, 1)
        } catch {
            XCTFail("INSERT ERROR: \(error)")
        }
    }
}
