import DiagramCore
import SwiftUI

private struct FieldAddress: Hashable {
    let tableID: String
    let tableName: String
    let fieldName: String

    init(_ table: SketchTable, _ field: SketchField) {
        tableID = table.id
        tableName = table.name
        fieldName = field.name
    }
}

struct LinkFieldsSheet: View {
    @Binding var document: SketchDocument
    @Environment(\.dismiss) private var dismiss
    @State private var source: FieldAddress?
    @State private var target: FieldAddress?
    @State private var message: String?

    init(document: Binding<SketchDocument>) {
        _document = document
        let sketch = document.wrappedValue
        let sources = Self.sourceFields(in: sketch)
        let initial = sources.first(where: { $0.fieldName.hasSuffix("_id") }) ?? sources.first
        _source = State(initialValue: initial)
        _target = State(initialValue: Self.preferredTarget(in: sketch, for: initial))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Link fields").font(.title2.bold())
            Text("Choose the field that holds a reference, then the key it points to.")
                .foregroundStyle(.secondary)

            fieldPicker("Foreign key", fields: Self.sourceFields(in: document), selection: $source)
            fieldPicker("Points to", fields: Self.targetFields(in: document, for: source), selection: $target)

            if let message {
                Label(message, systemImage: "exclamationmark.circle")
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("If the destination table has no primary key, linking will make the selected field its key. Its values must be unique.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Link fields", action: link)
                    .keyboardShortcut(.defaultAction)
                    .disabled(source == nil || target == nil)
            }
        }
        .padding(26)
        .frame(width: 480)
        .onChange(of: source) { _, address in
            target = Self.preferredTarget(in: document, for: address)
            message = nil
        }
        .onChange(of: target) { _, _ in message = nil }
    }

    private func fieldPicker(
        _ label: String, fields: [FieldAddress], selection: Binding<FieldAddress?>
    ) -> some View {
        Picker(label, selection: selection) {
            if fields.isEmpty {
                Text("No available fields").tag(nil as FieldAddress?)
            }
            ForEach(fields, id: \.self) { address in
                Text("\(address.tableName).\(address.fieldName)").tag(Optional(address))
            }
        }
        .disabled(fields.isEmpty)
    }

    private static func sourceFields(in document: SketchDocument) -> [FieldAddress] {
        document.tables.reversed().flatMap { table in
            table.fields.filter { $0.key.isEmpty }.map { FieldAddress(table, $0) }
        }
    }

    private static func targetFields(in document: SketchDocument, for source: FieldAddress?) -> [FieldAddress] {
        guard let source else { return [] }
        return document.tables.filter { $0.id != source.tableID }.flatMap { table in
            let primary = table.fields.filter { $0.key == "PK" }
            let available = primary.isEmpty ? table.fields.filter { $0.key.isEmpty } : primary
            return available.map { FieldAddress(table, $0) }
        }
    }

    private static func preferredTarget(in document: SketchDocument, for source: FieldAddress?) -> FieldAddress? {
        let candidates = targetFields(in: document, for: source)
        if let source, source.fieldName.hasSuffix("_id") {
            let stem = String(source.fieldName.dropLast(3))
            if let named = candidates.first(where: {
                ($0.tableName == stem || $0.tableName == stem + "s") && $0.fieldName == "id"
            }) {
                return named
            }
        }
        return candidates.first
    }

    private func link() {
        guard let source, let target else { return }
        do {
            try document.linkField(
                fromTable: source.tableID, fromField: source.fieldName,
                toTable: target.tableID, toField: target.fieldName
            )
            dismiss()
        } catch {
            message = error.localizedDescription
        }
    }
}
