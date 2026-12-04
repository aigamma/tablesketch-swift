import DiagramCore
import SwiftUI

enum Ink {
    static let text = Color(red: 0.13, green: 0.12, blue: 0.17)
    static let muted = Color(red: 0.37, green: 0.36, blue: 0.40)
    static let sidebar = Color(red: 0.14, green: 0.12, blue: 0.19)
    static let sidebarText = Color(red: 0.80, green: 0.78, blue: 0.84)
    static let violet = Color(red: 0.40, green: 0.25, blue: 0.64)
    static let lilac = Color(red: 0.91, green: 0.87, blue: 0.98)
    static let paper = Color(red: 0.99, green: 0.98, blue: 0.96)
    static let board = Color(red: 0.96, green: 0.95, blue: 0.92)
    static let line = Color(red: 0.84, green: 0.82, blue: 0.80)
}

private enum WorkspaceMode: String, CaseIterable {
    case diagram = "Diagram"
    case records = "Records"

    var symbol: String { self == .diagram ? "point.3.connected.trianglepath.dotted" : "tablecells" }
}

struct WorkspaceView: View {
    @Binding var document: SketchDocument
    @State private var selectedID = "albums"
    @State private var mode = WorkspaceMode.diagram
    @State private var importing = false
    @State private var linking = false

    private var selected: SketchTable? {
        document.tables.first { $0.id == selectedID } ?? document.tables.first
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar.frame(width: 207)
            VStack(spacing: 0) {
                projectHeader
                modeBar
                if mode == .diagram {
                    GeometryReader { area in
                        VStack(spacing: 0) {
                            SchemaCanvas(document: document, selectedID: selected?.id) { selectedID = $0 }
                                .frame(height: max(260, area.size.height * 0.60))
                            recordBrowser
                        }
                    }
                } else {
                    recordBrowser
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Ink.paper)
        }
        .foregroundStyle(Ink.text)
        .preferredColorScheme(.light)
        .sheet(isPresented: $importing) {
            PasteTableView(existingTables: document.tables) { newTable in
                document.tables.append(newTable)
                selectedID = newTable.id
                mode = .records
            }
        }
        .sheet(isPresented: $linking) { LinkFieldsSheet(document: $document) }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9).fill(Color(red: 0.78, green: 0.71, blue: 0.93))
                    Image(systemName: "square.3.layers.3d")
                        .font(.system(size: 20, weight: .semibold)).foregroundStyle(Ink.sidebar)
                }
                .frame(width: 35, height: 35)
                Text("TableSketch").font(.system(size: 21, weight: .semibold))
                    .tracking(-0.7).foregroundStyle(.white)
            }
            .padding(.horizontal, 20).padding(.top, 26).padding(.bottom, 38)

            sidebarLabel("Tables", count: document.tables.count)
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(document.tables) { table in
                        let active = selected?.id == table.id
                        Button {
                            selectedID = table.id
                        } label: {
                            HStack(spacing: 9) {
                                Image(systemName: "tablecells")
                                    .font(.system(size: 14)).frame(width: 20)
                                Text(table.name).font(.system(size: 13, weight: active ? .semibold : .regular, design: .monospaced))
                                    .lineLimit(1).truncationMode(.middle)
                                Spacer(minLength: 3)
                                Text(String(table.rows.count))
                                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                                    .opacity(0.8)
                            }
                            .padding(.horizontal, 11).frame(height: 38)
                            .frame(maxWidth: .infinity)
                            .foregroundStyle(active ? .white : Ink.sidebarText)
                            .background(active ? Color(red: 0.33, green: 0.26, blue: 0.44) : Color.clear,
                                        in: RoundedRectangle(cornerRadius: 7))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help("Show \(table.name) (\(table.rows.count) records)")
                    }
                }
                .padding(.horizontal, 12)
            }
            if !document.links.isEmpty {
                Rectangle().fill(Color.white.opacity(0.13)).frame(height: 1)
                    .padding(.horizontal, 20).padding(.bottom, 19)
                sidebarLabel("Relationships", count: document.links.count)
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(Array(document.links.enumerated()), id: \.offset) { _, link in
                        let parent = document.tables.first { $0.id == link.toTable }?.name ?? link.toTable
                        let child = document.tables.first { $0.id == link.fromTable }?.name ?? link.fromTable
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "arrow.turn.down.right").font(.system(size: 12))
                                .foregroundStyle(Color(red: 0.75, green: 0.66, blue: 0.88))
                            VStack(alignment: .leading, spacing: 3) {
                                Text("\(child).\(link.fromField)")
                                Text("\u{2192} \(parent).\(link.toField)").foregroundStyle(Ink.sidebarText)
                            }
                            .font(.system(size: 11, design: .monospaced)).foregroundStyle(.white)
                            .lineLimit(1).truncationMode(.middle)
                        }
                    }
                }
                .padding(.horizontal, 20).padding(.bottom, 27)
            }
        }
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .background(Ink.sidebar)
    }

    private func sidebarLabel(_ title: String, count: Int) -> some View {
        HStack {
            Text(title.uppercased()).font(.system(size: 10, weight: .bold)).tracking(1.5)
            Spacer()
            Text(String(count)).font(.system(size: 10, weight: .medium, design: .monospaced))
        }
        .foregroundStyle(Ink.sidebarText).padding(.horizontal, 22).padding(.bottom, 10)
    }

    private var projectHeader: some View {
        HStack(spacing: 15) {
            SleeveArt().frame(width: 65, height: 65)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                Text("Record shop").font(.system(size: 39, weight: .medium, design: .serif))
                    .tracking(-1.4)
                let rows = document.tables.reduce(0) { $0 + $1.rows.count }
                Text("\(document.tables.count) tables   /   \(document.links.count) relationships   /   \(rows) records")
                    .font(.system(size: 12, weight: .medium)).foregroundStyle(Ink.muted)
            }
            Spacer()
            Button { linking = true } label: {
                Label("Link fields", systemImage: "link")
                    .font(.system(size: 13, weight: .semibold)).padding(.horizontal, 13)
                    .frame(height: 36).foregroundStyle(Ink.violet)
                    .background(Ink.lilac, in: RoundedRectangle(cornerRadius: 7))
            }
            .buttonStyle(.plain)
            Button { importing = true } label: {
                Label("Import table", systemImage: "plus")
                    .font(.system(size: 13, weight: .semibold)).padding(.horizontal, 15)
                    .frame(height: 36).foregroundStyle(.white)
                    .background(Ink.violet, in: RoundedRectangle(cornerRadius: 7))
            }
            .buttonStyle(.plain)
            .keyboardShortcut("i", modifiers: [.command, .shift])
        }
        .padding(.horizontal, 28).padding(.top, 21).padding(.bottom, 16)
    }

    private var modeBar: some View {
        HStack(spacing: 24) {
            ForEach(WorkspaceMode.allCases, id: \.self) { item in
                Button { mode = item } label: {
                    Label(item.rawValue, systemImage: item.symbol)
                        .font(.system(size: 13, weight: mode == item ? .semibold : .medium))
                        .foregroundStyle(mode == item ? Ink.violet : Ink.muted)
                        .padding(.horizontal, 2).frame(height: 38)
                        .overlay(alignment: .bottom) {
                            if mode == item { Rectangle().fill(Ink.violet).frame(height: 3) }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
        .padding(.horizontal, 28)
        .background(alignment: .bottom) { Rectangle().fill(Ink.line).frame(height: 1) }
    }

    @ViewBuilder private var recordBrowser: some View {
        if let selected {
            RecordBrowser(table: selected).id(selected.id)
        } else {
            ContentUnavailableView("No tables", systemImage: "tablecells", description: Text("Import a table to view its records."))
        }
    }
}

private struct SleeveArt: View {
    var body: some View {
        Canvas { context, size in
            let scale = size.width / 65
            context.scaleBy(x: scale, y: scale)
            let rect = CGRect(x: 0, y: 0, width: 65, height: 65)
            let bounds = Path(roundedRect: rect, cornerRadius: 6)
            context.clip(to: bounds)
            context.fill(bounds, with: .color(Color(red: 0.78, green: 0.69, blue: 0.90)))
            let vinyl = CGRect(x: 12, y: 8, width: 62, height: 62)
            context.fill(Path(ellipseIn: vinyl), with: .color(Ink.sidebar))
            for inset in [3.0, 5.0, 10.0, 12.0, 15.0] {
                context.stroke(Path(ellipseIn: vinyl.insetBy(dx: inset, dy: inset)),
                               with: .color(.white.opacity(0.27)), lineWidth: 0.65)
            }
            context.fill(Path(ellipseIn: vinyl.insetBy(dx: 20, dy: 20)),
                         with: .color(Color(red: 0.92, green: 0.70, blue: 0.44)))
            context.fill(Path(ellipseIn: vinyl.insetBy(dx: 29, dy: 29)), with: .color(Ink.sidebar))
            var sleeve = Path()
            sleeve.move(to: CGPoint(x: 0, y: 24))
            sleeve.addLine(to: CGPoint(x: 36, y: 65))
            sleeve.addLine(to: CGPoint(x: 0, y: 65))
            sleeve.closeSubpath()
            context.fill(sleeve, with: .color(Ink.violet))
        }
    }
}
