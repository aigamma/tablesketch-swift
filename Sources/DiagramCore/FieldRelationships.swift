import Foundation

private struct RelationshipError: LocalizedError {
    var errorDescription: String?

    init(_ message: String) {
        errorDescription = message
    }
}

extension SketchDocument {
    public mutating func linkField(
        fromTable: String, fromField: String, toTable: String, toField: String
    ) throws {
        guard fromTable != toTable else {
            throw RelationshipError("Choose two different tables.")
        }
        guard let sourceIndex = tables.firstIndex(where: { $0.id == fromTable }),
              let targetIndex = tables.firstIndex(where: { $0.id == toTable }) else {
            throw RelationshipError("Choose an existing source and destination table.")
        }
        let source = tables[sourceIndex]
        let target = tables[targetIndex]
        guard let sourceColumn = source.fields.firstIndex(where: { $0.name == fromField }),
              let targetColumn = target.fields.firstIndex(where: { $0.name == toField }) else {
            throw RelationshipError("Choose an existing field from each table.")
        }
        let sourceField = source.fields[sourceColumn]
        let targetField = target.fields[targetColumn]
        guard sourceField.key.isEmpty,
              !links.contains(where: { $0.fromTable == fromTable && $0.fromField == fromField }) else {
            throw RelationshipError("\(source.name).\(fromField) already serves as a key. Choose another source field.")
        }
        if let primaryKey = target.fields.first(where: { $0.key == "PK" }), primaryKey.name != toField {
            throw RelationshipError("Select \(target.name).\(primaryKey.name), the existing primary key.")
        }
        guard targetField.key.isEmpty || targetField.key == "PK" else {
            throw RelationshipError("\(target.name).\(toField) already serves as a foreign key. Choose another destination field.")
        }
        guard sourceField.type == targetField.type else {
            throw RelationshipError("Both fields need the same type. \(fromField) is \(sourceField.type) and \(toField) is \(targetField.type).")
        }

        var keys = Set<String>()
        for row in target.rows {
            guard row.indices.contains(targetColumn), !row[targetColumn].isEmpty,
                  keys.insert(row[targetColumn]).inserted else {
                throw RelationshipError("Each row in \(target.name).\(toField) needs a unique, nonempty value.")
            }
        }
        for (index, row) in source.rows.enumerated() {
            guard row.indices.contains(sourceColumn) else {
                throw RelationshipError("Row \(index + 1) in \(source.name) is missing the \(fromField) cell.")
            }
            let value = row[sourceColumn]
            guard value.isEmpty || keys.contains(value) else {
                throw RelationshipError("The \(fromField) value in row \(index + 1) of \(source.name) has no match in \(target.name).\(toField).")
            }
        }

        tables[sourceIndex].fields[sourceColumn].key = "FK"
        tables[targetIndex].fields[targetColumn].key = "PK"
        links.append(SketchLink(fromTable: fromTable, fromField: fromField, toTable: toTable, toField: toField))
    }
}
