import XCTest
import DiagramCore

final class TableImporterTests: XCTestCase {
    func testSpreadsheetPastePreservesCellsAndInfersTypes() throws {
        let input = "\u{FEFF}count\tcost\tin_stock\tnotes\r\n2\t3.50\ttrue\tSpace, please\r\n0\t4\tFALSE\t\r\n"
        let table = try TableImporter.parse(input, name: "  inventory  ")

        XCTAssertEqual(table.name, "inventory")
        XCTAssertEqual(table.fields.map(\.name), ["count", "cost", "in_stock", "notes"])
        XCTAssertEqual(table.fields.map(\.type), ["INTEGER", "REAL", "BOOLEAN", "TEXT"])
        XCTAssertEqual(table.rows, [["2", "3.50", "true", "Space, please"], ["0", "4", "FALSE", ""]])
    }

    func testCSVHonorsQuotedFields() throws {
        let input = "\"name\t(alias)\",note\n\"Vale, Jo\",\"a \"\"quote\"\"\nand a newline\"\n"
        let table = try TableImporter.parse(input, name: "people")

        XCTAssertEqual(table.fields.map(\.name), ["name\t(alias)", "note"])
        XCTAssertEqual(table.rows, [["Vale, Jo", "a \"quote\"\nand a newline"]])
    }

    func testBlankPhysicalLinesAndExplicitEmptyRecords() throws {
        let table = try TableImporter.parse("\nname\n\n\"\"\n", name: "people")
        XCTAssertEqual(table.rows, [[""]])
        XCTAssertEqual(table.fields.map(\.type), ["TEXT"])
    }

    func testRejectsInvalidInputs() {
        let invalidInputs = [
            ("", "people"),
            ("name", "   "),
            ("name,\nJo,5", "people"),
            ("name, Name \nJo,Jo", "people"),
            ("name,number\nJo", "people"),
            ("name\n\"open", "people"),
            ("name\n\"done\"x", "people"),
            ("name\nJo\"e", "people")
        ]
        for (input, name) in invalidInputs {
            XCTAssertThrowsError(try TableImporter.parse(input, name: name)) { error in
                XCTAssertTrue(error is TableImportError)
            }
        }
    }

    func testHeaderOnlyMakesAnEmptyTableAndImportsHaveIndependentIDs() throws {
        let first = try TableImporter.parse("a,b,c", name: "empty")
        let second = try TableImporter.parse("a,b,c", name: "empty")
        XCTAssertNotEqual(first.id, second.id)
        XCTAssertEqual(first.rows, [])
        XCTAssertEqual(first.fields.map(\.type), ["TEXT", "TEXT", "TEXT"])
        XCTAssertEqual(first.fields.map(\.key), ["", "", ""])
    }
}
