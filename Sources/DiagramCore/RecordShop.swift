extension SketchDocument {
    public static let sample = SketchDocument(
        tables: [
            SketchTable(
                id: "artists", name: "artists",
                fields: [
                    SketchField(name: "id", type: "INTEGER", key: "PK"),
                    SketchField(name: "name", type: "TEXT"),
                    SketchField(name: "city", type: "TEXT")
                ],
                rows: [
                    ["1", "Juniper Radio", "Tucson"],
                    ["2", "Harbor Choir", "Portland"],
                    ["3", "Polaroid Ferry", "Glasgow"],
                    ["4", "The Cedar Room", "Detroit"]
                ]
            ),
            SketchTable(
                id: "albums", name: "albums",
                fields: [
                    SketchField(name: "id", type: "INTEGER", key: "PK"),
                    SketchField(name: "artist_id", type: "INTEGER", key: "FK"),
                    SketchField(name: "title", type: "TEXT"),
                    SketchField(name: "year", type: "INTEGER")
                ],
                rows: [
                    ["1", "1", "Signals at Sundown", "2024"],
                    ["2", "2", "Low Tide Letters", "2022"],
                    ["3", "3", "Last Ferry Home", "2025"],
                    ["4", "4", "Side Door Sessions", "2023"],
                    ["5", "1", "Cactus Static", "2021"],
                    ["6", "2", "Buoy Lights", "2025"]
                ]
            ),
            SketchTable(
                id: "tracks", name: "tracks",
                fields: [
                    SketchField(name: "id", type: "INTEGER", key: "PK"),
                    SketchField(name: "album_id", type: "INTEGER", key: "FK"),
                    SketchField(name: "title", type: "TEXT"),
                    SketchField(name: "seconds", type: "INTEGER")
                ],
                rows: [
                    ["1", "1", "Warm Receiver", "214"],
                    ["2", "1", "Dusk on AM", "193"],
                    ["3", "2", "Paper Boats", "246"],
                    ["4", "2", "Waterline", "184"],
                    ["5", "3", "Gate Seven", "201"],
                    ["6", "4", "Back Stair Waltz", "172"],
                    ["7", "4", "After Closing", "262"],
                    ["8", "5", "Rain on the Dial", "231"],
                    ["9", "6", "Fog Bell", "209"]
                ]
            )
        ],
        links: [
            SketchLink(fromTable: "albums", fromField: "artist_id", toTable: "artists", toField: "id"),
            SketchLink(fromTable: "tracks", fromField: "album_id", toTable: "albums", toField: "id")
        ]
    )
}
