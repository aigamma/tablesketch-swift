import Foundation

public struct SketchDocument: Codable, Equatable {
    public var tables: [SketchTable]
    public var links: [SketchLink]

    public init(tables: [SketchTable], links: [SketchLink]) {
        self.tables = tables
        self.links = links
    }
}

public struct SketchTable: Identifiable, Codable, Equatable {
    public var id: String
    public var name: String
    public var fields: [SketchField]
    public var rows: [[String]]

    public init(id: String, name: String, fields: [SketchField], rows: [[String]]) {
        self.id = id
        self.name = name
        self.fields = fields
        self.rows = rows
    }
}

public struct SketchField: Codable, Equatable {
    public var name: String
    public var type: String
    public var key: String

    public init(name: String, type: String, key: String = "") {
        self.name = name
        self.type = type
        self.key = key
    }
}

/// A foreign key on the source table points to a primary key on the destination table.
public struct SketchLink: Codable, Equatable {
    public var fromTable: String
    public var fromField: String
    public var toTable: String
    public var toField: String

    public init(fromTable: String, fromField: String, toTable: String, toField: String) {
        self.fromTable = fromTable
        self.fromField = fromField
        self.toTable = toTable
        self.toField = toField
    }
}
