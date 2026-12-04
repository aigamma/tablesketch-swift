import Foundation
import DiagramCore

private struct Request: Decodable {
    let action: String
    let document: SketchDocument?
    let name: String?
    let text: String?
    let fromTable: String?
    let fromField: String?
    let toTable: String?
    let toField: String?
}

private struct Response: Encodable {
    var document: SketchDocument?
    var error: String?
    var selectedId: String?
}

private func handle(_ request: Request) throws -> Response {
    switch request.action {
    case "sample":
        return Response(document: .sample, selectedId: "albums")
    case "import":
        guard var document = request.document else {
            return Response(error: "Open a workspace before importing a table.")
        }
        guard let name = request.name, let text = request.text else {
            return Response(error: "Provide a table name and the text to import.")
        }
        let table = try TableImporter.parse(text, name: name)
        guard !document.tables.contains(where: {
            $0.name.caseInsensitiveCompare(table.name) == .orderedSame || $0.id == table.id
        }) else {
            return Response(error: "A table with that name already exists.")
        }
        document.tables.append(table)
        return Response(document: document, selectedId: table.id)
    case "link":
        guard var document = request.document else {
            return Response(error: "Open a workspace before linking fields.")
        }
        guard let fromTable = request.fromTable, let fromField = request.fromField,
              let toTable = request.toTable, let toField = request.toField,
              ![fromTable, fromField, toTable, toField].contains("") else {
            return Response(error: "Select a source table and field and a destination table and field.")
        }
        try document.linkField(fromTable: fromTable, fromField: fromField, toTable: toTable, toField: toField)
        return Response(document: document, selectedId: fromTable)
    default:
        return Response(error: "Choose a supported action (sample, import, or link).")
    }
}

private func processInput() -> Response {
    let data = FileHandle.standardInput.readDataToEndOfFile()
    guard let request = try? JSONDecoder().decode(Request.self, from: data) else {
        return Response(error: "Provide a JSON request with an action and valid workspace data.")
    }
    do {
        return try handle(request)
    } catch {
        return Response(error: (error as? LocalizedError)?.errorDescription ?? "The workspace could not be updated.")
    }
}

let encoded = (try? JSONEncoder().encode(processInput()))
    ?? Data(#"{"error":"The result could not be encoded."}"#.utf8)
FileHandle.standardOutput.write(encoded)
