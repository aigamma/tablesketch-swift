# TableSketch

TableSketch is a small Swift app for exploring how tables fit together. It opens on a fictional record shop. An album has one artist, a track belongs to one album, and a line on the diagram shows which fields connect them.

![TableSketch showing the artists, albums, and tracks tables connected by their keys, with the six album records below.](docs/images/record-shop.png)

## Try it on Windows

1. Open the [release page](https://github.com/aigamma/tablesketch-swift/releases/latest). Under **Assets**, download `TableSketch-Windows-x64.zip` for a 64-bit Intel or AMD PC running Windows 10 or 11.
2. Right-click the ZIP in File Explorer and choose **Extract All**.
3. In the extracted folder, double-click **TableSketch.exe**. Keep the `core` folder next to it. The ZIP includes the Swift engine and runtime.

The Windows interface uses Windows Forms. Both editions run the same Swift code for the sample data, CSV and spreadsheet imports, and field links. Windows saves your workspace in `%LOCALAPPDATA%\TableSketch\workspace.json`. [View the Windows screenshot](https://github.com/aigamma/tablesketch-swift/releases/download/v1.1.0/record-shop-windows.png).

## Try it on a Mac

Open the [release page](https://github.com/aigamma/tablesketch-swift/releases/latest). Under **Assets**, download `TableSketch-macOS.zip`, unzip it, and open **TableSketch.app**. The app runs on Intel and Apple silicon Macs with macOS 14 or later. This demo build is ad hoc signed and has no Apple notarization.

To run it from source, install Xcode 15 or later. From Terminal, run

```sh
git clone https://github.com/aigamma/tablesketch-swift.git
cd tablesketch-swift
swift run TableSketch
```

You can also open `Package.swift` in Xcode, select the **TableSketch** executable and run it on **My Mac**.

## Take it for a spin

1. Select **albums** and find *Signals at Sundown* in the records. Its `artist_id` is `1`.
2. Follow the line to **artists**. The artist with `id` equal to `1` is Juniper Radio. *Cactus Static* points to the same artist.
3. Choose **Import table**, name it `listening_notes`, and paste the following CSV, including the header. The comma in the second note belongs to the note itself, so that cell is quoted.

```csv
album_id,spin_count,note
1,3,Play the opener again
2,2,"Quiet intro, loud finish"
```

Choose **Link fields** and connect `listening_notes.album_id` to `albums.id`. Switch to **Diagram** to see the new line. Your tables and links are saved locally between sessions.

To experiment with the parser, import a second table with `twice` in place of `3`. What happens to the type of `spin_count`? You can also paste tab-separated cells straight from a spreadsheet.

## Where to start in Swift

To see why `spin_count` changed, find `inferType` in the [paste parser](Sources/DiagramCore/TableImporter.swift). Add your two examples to the [parser tests](Tests/DiagramCoreTests/TableImporterTests.swift) and run them with

```sh
swift test
```

To change what appears on first launch, edit the [record shop data](Sources/DiagramCore/RecordShop.swift). The [Mac workspace view](Sources/TableSketch/WorkspaceView.swift) and the [Windows interface](windows) control how the diagram and records appear together.
