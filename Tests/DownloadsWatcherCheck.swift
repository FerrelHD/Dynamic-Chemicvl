import Foundation

// Self-contained runnable check for DownloadsWatcherHelper file classification & Safari progress parsing.

@main
struct DownloadsWatcherCheck {
    private static func expect(_ condition: @autoclosure () -> Bool, _ message: String) {
        precondition(condition(), "FAIL: \(message)")
    }

    static func main() {
        // 1. Filename classification
        expect(DownloadsWatcherHelper.classify(fileName: ".DS_Store") == .ignored,
               ".DS_Store should be ignored")
        expect(DownloadsWatcherHelper.classify(fileName: ".hidden.zip") == .ignored,
               "Dotfiles should be ignored")
        expect(DownloadsWatcherHelper.classify(fileName: "temp_123.tmp") == .ignored,
               ".tmp files should be ignored")

        expect(DownloadsWatcherHelper.classify(fileName: "archive.zip.crdownload") == .inProgress(displayName: "archive.zip"),
               ".crdownload should classify as inProgress with stripped name")
        expect(DownloadsWatcherHelper.classify(fileName: "Movie.mp4.download") == .inProgress(displayName: "Movie.mp4"),
               ".download should classify as inProgress with stripped name")
        expect(DownloadsWatcherHelper.classify(fileName: "installer.iso.part") == .inProgress(displayName: "installer.iso"),
               ".part should classify as inProgress with stripped name")

        expect(DownloadsWatcherHelper.classify(fileName: "NotchFlow-1.0.0.dmg") == .completed(fileName: "NotchFlow-1.0.0.dmg"),
               "Regular file should classify as completed")

        // 2. Safari .download Info.plist progress parsing
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("NotchFlowSafariCheck_\(UUID().uuidString).download", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        do {
            try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
            let plist: [String: Any] = [
                "DownloadEntryProgressBytesSoFar": Int64(500),
                "DownloadEntryProgressTotalToLoad": Int64(1000)
            ]
            let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
            try data.write(to: tempDir.appendingPathComponent("Info.plist"))

            if let parsed = DownloadsWatcherHelper.safariDownloadProgress(bundleURL: tempDir),
               let progress = parsed.progress {
                expect(abs(progress - 0.5) < 0.001 && parsed.bytesLoaded == 500,
                       "Expected Safari progress 0.5 and 500 bytes, got \(progress), \(parsed.bytesLoaded)")
            } else {
                expect(false, "Safari Info.plist should parse valid progress")
            }
        } catch {
            expect(false, "Temp Safari .download setup failed: \(error)")
        }

        print("DownloadsWatcherCheck: all assertions passed!")
    }
}
