import DiagramCore
import SwiftUI

struct RecordBrowser: View {
    let table: SketchTable

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 9) {
                Image(systemName: "tablecells").font(.system(size: 16)).foregroundStyle(Ink.violet)
                Text(table.name).font(.system(size: 20, weight: .semibold, design: .monospaced))
                    .lineLimit(1).truncationMode(.middle)
                Text(table.rows.count == 1 ? "1 record" : "\(table.rows.count) records")
                    .font(.system(size: 11, weight: .medium)).foregroundStyle(Ink.muted)
                Spacer()
            }
            .padding(.horizontal, 27).padding(.vertical, 13)

            GeometryReader { area in
                let widths = columnWidths(available: area.size.width - 52)
                let total = widths.reduce(0, +)
                ScrollView(.horizontal) {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 0) {
                            ForEach(table.fields.indices, id: \.self) { index in
                                Text(table.fields[index].name)
                                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(Ink.muted)
                                    .lineLimit(1).truncationMode(.middle)
                                    .padding(.horizontal, 9)
                                    .frame(width: widths[index], height: 27, alignment: .leading)
                            }
                        }
                        .background(Ink.board, in: RoundedRectangle(cornerRadius: 4))
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 0) {
                                ForEach(table.rows.indices, id: \.self) { row in
                                    HStack(spacing: 0) {
                                        ForEach(table.fields.indices, id: \.self) { column in
                                            let value = table.rows[row].indices.contains(column) ? table.rows[row][column] : ""
                                            Text(verbatim: value)
                                                .textSelection(.enabled)
                                                .font(.system(size: 12, design: table.fields[column].type == "TEXT" ? .default : .monospaced))
                                                .lineLimit(1).truncationMode(.tail)
                                                .padding(.horizontal, 9)
                                                .frame(width: widths[column], height: 29, alignment: .leading)
                                                .help(value)
                                        }
                                    }
                                    .overlay(alignment: .bottom) {
                                        Rectangle().fill(Ink.line.opacity(0.6)).frame(height: 0.5)
                                    }
                                }
                            }
                        }
                        .frame(maxHeight: .infinity)
                    }
                    .frame(width: total, alignment: .leading)
                    .padding(.horizontal, 26)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Ink.paper)
    }

    private func columnWidths(available: CGFloat) -> [CGFloat] {
        let weights: [CGFloat] = table.fields.map { field in
            if field.type == "TEXT" { return 2.3 }
            if field.name.lowercased() == "id" { return 0.65 }
            return 1
        }
        let total = weights.reduce(0, +)
        return weights.map { max(85, available * $0 / max(1, total)) }
    }
}

struct PasteTableView: View {
    let existingTables: [SketchTable]
    let add: (SketchTable) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var source = ""
    @State private var message: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            Text("Import table").font(.system(size: 29, weight: .medium, design: .serif))
            Text("Paste comma- or tab-separated data. The first row supplies the field names.")
                .font(.system(size: 13)).foregroundStyle(Ink.muted)
            Text("Table name").font(.headline)
            TextField("e.g. labels", text: $name).textFieldStyle(.roundedBorder)
                .accessibilityLabel("Table name")
            Text("Table data").font(.headline)
            TextEditor(text: $source)
                .font(.system(size: 12, design: .monospaced))
                .frame(height: 168)
                .overlay { RoundedRectangle(cornerRadius: 4).strokeBorder(Ink.line) }
                .accessibilityLabel("Comma- or tab-separated data")
            if let message {
                Label(message, systemImage: "exclamationmark.circle")
                    .font(.callout).foregroundStyle(Color(red: 0.60, green: 0.16, blue: 0.18))
            }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Import") { submit() }
                    .buttonStyle(.borderedProminent).tint(Ink.violet)
                    .keyboardShortcut(.defaultAction)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                              source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(26).frame(width: 460)
        .foregroundStyle(Ink.text).background(Ink.paper)
    }

    private func submit() {
        do {
            let table = try TableImporter.parse(source, name: name)
            if existingTables.contains(where: {
                $0.name.caseInsensitiveCompare(table.name) == .orderedSame || $0.id == table.id
            }) {
                message = "A table with that name already exists."
                return
            }
            add(table)
            dismiss()
        } catch {
            message = error.localizedDescription
        }
    }
}
