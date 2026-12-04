import DiagramCore
import SwiftUI

struct SchemaCanvas: View {
    let document: SketchDocument
    let selectedID: String?
    let select: (String) -> Void

    var body: some View {
        GeometryReader { viewport in
            let layout = BoardLayout(tables: document.tables, viewport: viewport.size)
            ScrollView([.horizontal, .vertical]) {
                ZStack(alignment: .topLeading) {
                    Canvas { context, _ in
                        for (index, link) in document.links.enumerated() {
                            guard let points = layout.route(link, index: index) else { continue }
                            drawConnection(points, in: context,
                                           highlighted: link.fromTable == selectedID || link.toTable == selectedID)
                        }
                    }
                    ForEach(layout.cards) { card in
                        Button { select(card.id) } label: {
                            TableCard(table: card.table, active: selectedID == card.id)
                        }
                        .buttonStyle(.plain)
                        .frame(width: card.rect.width, height: card.rect.height)
                        .position(x: card.rect.midX, y: card.rect.midY)
                        .accessibilityLabel("Select \(card.table.name)")
                    }
                    HStack(spacing: 14) {
                        legend("PK", "Primary key")
                        legend("FK", "Foreign key")
                    }
                    .padding(.leading, 24).padding(.bottom, 14)
                    .frame(width: layout.size.width, height: layout.size.height, alignment: .bottomLeading)
                    .allowsHitTesting(false)
                }
                .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
            }
        }
        .background {
            Canvas { context, size in
                for y in stride(from: 7.0, to: size.height, by: 15) {
                    for x in stride(from: 7.0, to: size.width, by: 15) {
                        let dot = CGRect(x: x, y: y, width: 1.2, height: 1.2)
                        context.fill(Path(ellipseIn: dot), with: .color(Ink.muted.opacity(0.24)))
                    }
                }
            }
            .background(Ink.board)
        }
        .overlay(alignment: .bottom) { Rectangle().fill(Ink.line).frame(height: 1) }
    }

    private func legend(_ code: String, _ meaning: String) -> some View {
        HStack(spacing: 5) {
            KeyTag(code: code)
            Text(meaning).font(.system(size: 11, weight: .medium)).foregroundStyle(Ink.muted)
        }
    }

    private func drawConnection(_ points: [CGPoint], in context: GraphicsContext, highlighted: Bool) {
        guard let first = points.first, let last = points.last, points.count >= 2 else { return }
        let color = highlighted ? Ink.violet : Ink.muted
        var line = Path()
        line.move(to: first)
        for point in points.dropFirst() { line.addLine(to: point) }
        context.stroke(line, with: .color(color),
                       style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
        let start = CGRect(x: first.x - 3.5, y: first.y - 3.5, width: 7, height: 7)
        context.fill(Path(ellipseIn: start), with: .color(color))
        let direction: CGFloat = last.x < points[points.count - 2].x ? 1 : -1
        var arrow = Path()
        arrow.move(to: CGPoint(x: last.x + 7 * direction, y: last.y - 4))
        arrow.addLine(to: last)
        arrow.addLine(to: CGPoint(x: last.x + 7 * direction, y: last.y + 4))
        context.stroke(arrow, with: .color(color), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
    }
}

private struct CardPlacement: Identifiable {
    let table: SketchTable
    let rect: CGRect
    let row: Int
    let column: Int
    var id: String { table.id }

    func fieldY(_ name: String) -> CGFloat? {
        guard let index = table.fields.firstIndex(where: { $0.name == name }) else { return nil }
        return rect.minY + BoardLayout.header + BoardLayout.rowHeight * (CGFloat(index) + 0.5)
    }
}

private struct BoardLayout {
    static let header: CGFloat = 43
    static let rowHeight: CGFloat = 30
    let cards: [CardPlacement]
    let size: CGSize

    init(tables: [SketchTable], viewport: CGSize) {
        let width = max(784, viewport.width)
        let columns = 3
        let side: CGFloat = 30
        let cardWidth = min(260, (width - side * 2 - 88) / CGFloat(columns))
        let gap = (width - side * 2 - cardWidth * CGFloat(columns)) / 2
        let stagger: [CGFloat] = [0, 39, 78]
        var placements: [CardPlacement] = []
        var y: CGFloat = 32
        for start in stride(from: 0, to: tables.count, by: columns) {
            var bottom = y
            for column in 0..<min(columns, tables.count - start) {
                let table = tables[start + column]
                let height = Self.header + CGFloat(table.fields.count) * Self.rowHeight + 6
                let rect = CGRect(x: side + CGFloat(column) * (cardWidth + gap),
                                  y: y + stagger[column], width: cardWidth, height: height)
                placements.append(CardPlacement(table: table, rect: rect, row: start / columns, column: column))
                bottom = max(bottom, rect.maxY)
            }
            y = bottom + 54
        }
        let height = max(viewport.height, y)
        let offsetY = (height - y) / 2
        cards = placements.map {
            CardPlacement(table: $0.table, rect: $0.rect.offsetBy(dx: 0, dy: offsetY), row: $0.row, column: $0.column)
        }
        size = CGSize(width: width, height: height)
    }

    func route(_ link: SketchLink, index: Int) -> [CGPoint]? {
        guard let from = cards.first(where: { $0.id == link.fromTable }),
              let to = cards.first(where: { $0.id == link.toTable }),
              let y1 = from.fieldY(link.fromField), let y2 = to.fieldY(link.toField) else { return nil }
        let rightward = from.column < to.column
        let a = CGPoint(x: rightward ? from.rect.maxX : from.rect.minX, y: y1)
        let b = CGPoint(x: rightward ? to.rect.minX : to.rect.maxX, y: y2)
        let lane: CGFloat = 13 + CGFloat(index % 3) * 4
        if from.id == to.id {
            let end = CGPoint(x: from.rect.minX, y: y2)
            if y1 == y2 {
                return [a, CGPoint(x: a.x - lane, y: y1), CGPoint(x: a.x - lane, y: y1 - 8),
                        CGPoint(x: a.x - 6, y: y1 - 8), CGPoint(x: a.x - 6, y: y2), end]
            }
            return [a, CGPoint(x: a.x - lane, y: y1), CGPoint(x: a.x - lane, y: y2), end]
        }
        if from.row == to.row && abs(from.column - to.column) == 1 {
            let middle = (a.x + b.x) / 2
            return [a, CGPoint(x: middle, y: y1), CGPoint(x: middle, y: y2), b]
        }
        let ex = a.x + (rightward ? lane : -lane)
        let en = b.x + (rightward ? -lane : lane)
        let rowTop = cards.filter { $0.row == from.row }.map(\.rect.minY).min() ?? from.rect.minY
        let rowBottom = cards.filter { $0.row == from.row }.map(\.rect.maxY).max() ?? from.rect.maxY
        let bridge = from.row < to.row ? rowBottom + lane : rowTop - lane
        return [a, CGPoint(x: ex, y: y1), CGPoint(x: ex, y: bridge),
                CGPoint(x: en, y: bridge), CGPoint(x: en, y: y2), b]
    }
}

private struct TableCard: View {
    let table: SketchTable
    let active: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "tablecells").font(.system(size: 15, weight: .semibold))
                Text(table.name).font(.system(size: 16, weight: .semibold, design: .monospaced))
                    .lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 2)
            }
            .padding(.horizontal, 12).frame(height: BoardLayout.header)
            .foregroundStyle(active ? .white : Ink.text)
            .background(active ? Ink.violet : Color(red: 0.91, green: 0.89, blue: 0.86))
            ForEach(Array(table.fields.enumerated()), id: \.offset) { index, field in
                HStack(spacing: 6) {
                    Text(field.name).font(.system(size: 12, weight: .medium, design: .monospaced))
                        .lineLimit(1).truncationMode(.middle)
                    if !field.key.isEmpty { KeyTag(code: field.key) }
                    Spacer(minLength: 1)
                    Text(field.type.lowercased()).font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(Ink.muted).lineLimit(1)
                }
                .padding(.horizontal, 12).frame(height: BoardLayout.rowHeight)
                .overlay(alignment: .bottom) {
                    if index < table.fields.count - 1 {
                        Rectangle().fill(Ink.line.opacity(0.5)).frame(height: 0.5).padding(.horizontal, 12)
                    }
                }
            }
            Spacer().frame(height: 6)
        }
        .foregroundStyle(Ink.text).background(Ink.paper)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(active ? Ink.violet : Ink.muted.opacity(0.5), lineWidth: active ? 2 : 1) }
        .shadow(color: Ink.sidebar.opacity(0.11), radius: 3, y: 2)
        .contentShape(RoundedRectangle(cornerRadius: 8))
    }
}

private struct KeyTag: View {
    let code: String

    var body: some View {
        Text(code).font(.system(size: 9, weight: .bold, design: .monospaced))
            .foregroundStyle(code == "PK" ? Color(red: 0.35, green: 0.28, blue: 0.12) : Ink.violet)
            .padding(.horizontal, 4).frame(height: 15)
            .background(code == "PK" ? Color(red: 0.95, green: 0.89, blue: 0.71) : Ink.lilac,
                        in: RoundedRectangle(cornerRadius: 3))
    }
}
