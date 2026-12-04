import XCTest
import DiagramCore

final class FieldRelationshipsTests: XCTestCase {
    func testImportedTableCanReferenceSamplePrimaryKey() throws {
        var document = SketchDocument.sample
        let inventory = try TableImporter.parse("album_id,stock\n1,3\n1,2\n,0\n6,8", name: "inventory")
        document.tables.append(inventory)
        try document.linkField(fromTable: inventory.id, fromField: "album_id", toTable: "albums", toField: "id")

        XCTAssertEqual(document.tables.last?.fields.first?.key, "FK")
        XCTAssertEqual(document.links.count, SketchDocument.sample.links.count + 1)
        XCTAssertEqual(document.links.last, SketchLink(fromTable: inventory.id, fromField: "album_id", toTable: "albums", toField: "id"))
        XCTAssertEqual(document.tables[1], SketchDocument.sample.tables[1])
    }

    func testLinkingTwoImportsPromotesUniqueDestinationField() throws {
        let labels = try TableImporter.parse("code\nJG\nCL", name: "labels")
        let stock = try TableImporter.parse("label_code\nJG\nCL", name: "stock")
        var document = SketchDocument(tables: [stock, labels], links: [])
        try document.linkField(fromTable: stock.id, fromField: "label_code", toTable: labels.id, toField: "code")

        XCTAssertEqual(document.tables[0].fields[0].key, "FK")
        XCTAssertEqual(document.tables[1].fields[0].key, "PK")
        XCTAssertEqual(document.links.count, 1)

        let linked = document
        XCTAssertThrowsError(try document.linkField(fromTable: stock.id, fromField: "label_code", toTable: labels.id, toField: "code"))
        XCTAssertEqual(document, linked)
    }

    func testInvalidReferencesTypesAndKeyRolesLeaveSampleUnchanged() {
        for (fromTable, fromField, toTable, toField) in [
            ("artists", "name", "absent", "id"),
            ("absent", "name", "albums", "id"),
            ("artists", "missing", "albums", "id"),
            ("artists", "name", "albums", "missing"),
            ("artists", "city", "artists", "id"),
            ("albums", "artist_id", "artists", "id"),
            ("albums", "id", "artists", "id"),
            ("albums", "year", "artists", "name"),
            ("albums", "title", "artists", "id")
        ] {
            var document = SketchDocument.sample
            XCTAssertThrowsError(try document.linkField(fromTable: fromTable, fromField: fromField, toTable: toTable, toField: toField))
            XCTAssertEqual(document, SketchDocument.sample)
        }
    }

    func testInvalidCandidateKeysAndUnmatchedValuesLeaveImportsUnchanged() throws {
        let source = try TableImporter.parse("code\nA\nB", name: "stock")
        for values in ["A\nA", "A\n\"\"", "A\nC"] {
            let target = try TableImporter.parse("code\n" + values, name: "labels")
            var document = SketchDocument(tables: [source, target], links: [])
            let original = document
            XCTAssertThrowsError(try document.linkField(fromTable: source.id, fromField: "code", toTable: target.id, toField: "code"))
            XCTAssertEqual(document, original)
        }
    }

    func testDestinationForeignKeyKeepsItsRole() throws {
        let source = try TableImporter.parse("album_id\n1", name: "stock")
        let other = try TableImporter.parse("album_id\n1", name: "sleeves")
        var document = SketchDocument.sample
        document.tables.append(contentsOf: [source, other])
        try document.linkField(fromTable: source.id, fromField: "album_id", toTable: "albums", toField: "id")
        let original = document

        XCTAssertThrowsError(try document.linkField(fromTable: other.id, fromField: "album_id", toTable: source.id, toField: "album_id"))
        XCTAssertEqual(document, original)
    }
}
