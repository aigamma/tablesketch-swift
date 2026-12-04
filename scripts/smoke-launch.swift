import CoreGraphics
import Foundation

struct LaunchError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

func verifyLaunch(bundle: URL) throws {
    let app = Process()
    app.executableURL = bundle.appendingPathComponent("Contents/MacOS/TableSketch")
    try app.run()
    defer {
        if app.isRunning {
            app.terminate()
            app.waitUntilExit()
        }
    }

    let deadline = Date().addingTimeInterval(20)
    while Date() < deadline {
        guard app.isRunning else {
            throw LaunchError(message: "TableSketch exited with status \(app.terminationStatus) before showing its window.")
        }
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        let windows = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] ?? []
        for window in windows {
            guard (window[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value == app.processIdentifier,
                  (window[kCGWindowLayer as String] as? NSNumber)?.intValue == 0,
                  let bounds = window[kCGWindowBounds as String] as? [String: NSNumber],
                  let width = bounds["Width"]?.intValue, width >= 800,
                  let height = bounds["Height"]?.intValue, height >= 500 else { continue }
            print("TableSketch opened a visible \(width) x \(height) window.")
            return
        }
        Thread.sleep(forTimeInterval: 0.2)
    }
    throw LaunchError(message: "TableSketch did not show a workspace-sized window within 20 seconds.")
}

guard CommandLine.arguments.count == 2 else {
    fputs("Usage: swift scripts/smoke-launch.swift /path/to/TableSketch.app\n", stderr)
    exit(2)
}
do {
    try verifyLaunch(bundle: URL(fileURLWithPath: CommandLine.arguments[1]))
} catch {
    fputs("\(error.localizedDescription)\n", stderr)
    exit(1)
}
