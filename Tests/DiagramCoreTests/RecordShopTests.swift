import Foundation
import XCTest
import DiagramCore

final class RecordShopTests: XCTestCase {
    func testSampleForeignKeysResolveToExistingRecords() throws {
        let document = SketchDocument.sample
        for link in document.links {
            let source = try XCTUnwrap(document.tables.first { $0.id == link.fromTable })
            let target = try XCTUnwrap(document.tables.first { $0.id == link.toTable })
            let foreignKey = try XCTUnwrap(source.fields.firstIndex { $0.name == link.fromField })
            let primaryKey = try XCTUnwrap(target.fields.firstIndex { $0.name == link.toField })
            XCTAssertEqual(source.fields[foreignKey].key, "FK")
            XCTAssertEqual(target.fields[primaryKey].key, "PK")
            let ids = Set(target.rows.map { $0[primaryKey] })
            XCTAssertEqual(ids.count, target.rows.count)
            for row in source.rows {
                XCTAssertTrue(ids.contains(row[foreignKey]))
            }
        }
    }

    func testSampleSurvivesJSONRoundTrip() throws {
        let original = SketchDocument.sample
        let data = try JSONEncoder().encode(original)
        XCTAssertEqual(try JSONDecoder().decode(SketchDocument.self, from: data), original)
    }
}
