import Foundation

public enum TableImportError: LocalizedError {
    case missingName
    case missingHeader
    case emptyHeader(Int)
    case duplicateHeader(Int)
    case invalidQuote(Int)
    case unclosedQuote(Int)
    case wrongWidth(record: Int, expected: Int, actual: Int)

    public var errorDescription: String? {
        switch self {
        case .missingName:
            return "Enter a name for this table."
        case .missingHeader:
            return "Paste a header row with a name for each column."
        case let .emptyHeader(column):
            return "Column \(column) needs a header."
        case let .duplicateHeader(column):
            return "Column \(column) repeats an earlier header. Give it a unique name."
        case let .invalidQuote(record):
            return "Check the quotation marks in record \(record)."
        case let .unclosedQuote(record):
            return "Close the quoted field in record \(record)."
        case let .wrongWidth(record, expected, actual):
            return "Record \(record) has \(actual) columns. The header has \(expected)."
        }
    }
}

public enum TableImporter {
    public static func parse(_ text: String, name: String) throws -> SketchTable {
        let tableName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !tableName.isEmpty else { throw TableImportError.missingName }
        let input = text.drop(while: { $0 == "\u{FEFF}" || $0.isNewline })
        guard !input.isEmpty else { throw TableImportError.missingHeader }

        let records = try readRecords(input, delimiter: delimiter(in: input))
        guard let header = records.first else { throw TableImportError.missingHeader }
        let rows = Array(records.dropFirst())
        for (index, row) in rows.enumerated() where row.count != header.count {
            throw TableImportError.wrongWidth(record: index + 2, expected: header.count, actual: row.count)
        }

        var names = Set<String>()
        let fields = try header.enumerated().map { column, rawName in
            let fieldName = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !fieldName.isEmpty else { throw TableImportError.emptyHeader(column + 1) }
            guard names.insert(fieldName.lowercased()).inserted else {
                throw TableImportError.duplicateHeader(column + 1)
            }
            return SketchField(name: fieldName, type: inferType(rows.map { $0[column] }))
        }
        return SketchTable(id: UUID().uuidString, name: tableName, fields: fields, rows: rows)
    }

    // A tab inside a quoted header is data. A tab between headers indicates a spreadsheet paste.
    private static func delimiter(in input: Substring) -> Character {
        var quoted = false
        for character in input {
            if character == "\"" { quoted.toggle() }
            if !quoted {
                if character == "\t" { return "\t" }
                if character.isNewline { break }
            }
        }
        return ","
    }

    private enum FieldState { case plain, quoted, afterQuote }

    private static func readRecords(_ input: Substring, delimiter: Character) throws -> [[String]] {
        var records: [[String]] = []
        var record: [String] = []
        var field = ""
        var state = FieldState.plain

        for character in input {
            if state == .quoted {
                if character == "\"" {
                    state = .afterQuote
                } else {
                    field.append(character)
                }
            } else if character == delimiter {
                record.append(field)
                field = ""
                state = .plain
            } else if character.isNewline {
                if !record.isEmpty || !field.isEmpty || state == .afterQuote {
                    record.append(field)
                    records.append(record)
                }
                record = []
                field = ""
                state = .plain
            } else if character == "\"" {
                if state == .afterQuote {
                    field.append(character)
                } else if !field.isEmpty {
                    throw TableImportError.invalidQuote(records.count + 1)
                }
                state = .quoted
            } else {
                guard state == .plain else { throw TableImportError.invalidQuote(records.count + 1) }
                field.append(character)
            }
        }
        guard state != .quoted else { throw TableImportError.unclosedQuote(records.count + 1) }
        if !record.isEmpty || !field.isEmpty || state == .afterQuote {
            record.append(field)
            records.append(record)
        }
        return records
    }

    private static func inferType(_ values: [String]) -> String {
        let populated = values.filter { !$0.isEmpty }
        guard !populated.isEmpty else { return "TEXT" }
        if populated.allSatisfy({ Int64($0) != nil }) { return "INTEGER" }
        if populated.allSatisfy({ Double($0)?.isFinite == true }) { return "REAL" }
        if populated.allSatisfy({ ["true", "false"].contains($0.lowercased()) }) { return "BOOLEAN" }
        return "TEXT"
    }
}
