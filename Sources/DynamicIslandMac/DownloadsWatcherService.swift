import Foundation

public enum DownloadFileStatus: Equatable {
    case ignored
    case inProgress(displayName: String)
    case completed(fileName: String)
}

public enum DownloadsWatcherHelper {
    public static let inProgressExtensions: Set<String> = ["crdownload", "download", "part", "opdownload"]

    public static func classify(fileName: String) -> DownloadFileStatus {
        if fileName.isEmpty || fileName.hasPrefix(".") || fileName == ".DS_Store" {
            return .ignored
        }
        let ext = (fileName as NSString).pathExtension.lowercased()
        if ext == "tmp" {
            return .ignored
        }
        if inProgressExtensions.contains(ext) {
            let stripped = (fileName as NSString).deletingPathExtension
            return .inProgress(displayName: stripped.isEmpty ? fileName : stripped)
        }
        return .completed(fileName: fileName)
    }

    public static func formatByteCount(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        return formatter.string(fromByteCount: max(0, bytes))
    }

    public static func safariDownloadProgress(bundleURL: URL) -> (progress: Double?, bytesLoaded: Int64)? {
        let plistURL = bundleURL.appendingPathComponent("Info.plist")
        guard let data = try? Data(contentsOf: plistURL),
              let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any] else {
            return nil
        }

        let loadedNum = plist["DownloadEntryProgressBytesSoFar"] as? NSNumber
        let totalNum = plist["DownloadEntryProgressTotalToLoad"] as? NSNumber
        guard let loaded = loadedNum?.int64Value else {
            return nil
        }

        if let total = totalNum?.int64Value, total > 0 {
            let ratio = max(0.0, min(1.0, Double(loaded) / Double(total)))
            return (ratio, loaded)
        }
        return (nil, loaded)
    }
}

public class DownloadsWatcherService {
    public static let shared = DownloadsWatcherService()

    private let watcherQueue = DispatchQueue(label: "com.notchflow.downloads.watcher", qos: .utility)
    private var folderSource: DispatchSourceFileSystemObject?
    private var progressTimer: DispatchSourceTimer?
    private var lastKnownFiles: Set<String> = []
    private var isTrackingActiveTransfer = false
    private var downloadsURL: URL?

    private var onTransferUpdate: ((_ fileName: String, _ progress: Double?, _ bytesText: String?) -> Void)?
    private var onTransferCleared: (() -> Void)?
    private var onFileCompleted: ((_ sourceName: String, _ fileName: String, _ fileURL: URL, _ isAirDrop: Bool) -> Void)?

    private init() {}

    deinit {
        stopMonitoring()
    }

    public func startMonitoring(
        onTransferUpdate: @escaping (_ fileName: String, _ progress: Double?, _ bytesText: String?) -> Void,
        onTransferCleared: @escaping () -> Void,
        onFileCompleted: @escaping (_ sourceName: String, _ fileName: String, _ fileURL: URL, _ isAirDrop: Bool) -> Void
    ) {
        watcherQueue.async { [weak self] in
            guard let self = self, self.folderSource == nil else { return }
            guard let url = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first else { return }
            self.downloadsURL = url
            self.onTransferUpdate = onTransferUpdate
            self.onTransferCleared = onTransferCleared
            self.onFileCompleted = onFileCompleted

            if let initial = try? FileManager.default.contentsOfDirectory(atPath: url.path) {
                self.lastKnownFiles = Set(initial)
            }

            let fd = open(url.path, O_EVTONLY)
            guard fd >= 0 else { return }

            let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: .write, queue: self.watcherQueue)
            source.setEventHandler { [weak self] in
                self?.handleDirectoryWrite()
            }
            source.setCancelHandler {
                close(fd)
            }
            source.resume()
            self.folderSource = source
        }
    }

    public func stopMonitoring() {
        watcherQueue.async { [weak self] in
            self?.stopProgressTimerLocked()
            self?.folderSource?.cancel()
            self?.folderSource = nil
            self?.onTransferUpdate = nil
            self?.onTransferCleared = nil
            self?.onFileCompleted = nil
        }
    }

    private func handleDirectoryWrite() {
        guard let url = downloadsURL,
              let currentFiles = try? FileManager.default.contentsOfDirectory(atPath: url.path) else {
            return
        }

        let currentSet = Set(currentFiles)
        let newFiles = currentSet.subtracting(lastKnownFiles)
        lastKnownFiles = currentSet

        var completedJustFired = false
        for fileName in newFiles.sorted() {
            if case .completed(let finalName) = DownloadsWatcherHelper.classify(fileName: fileName) {
                let fileURL = url.appendingPathComponent(finalName)
                let (isAirDrop, sourceName) = detectFileOrigin(url: fileURL)
                completedJustFired = true
                isTrackingActiveTransfer = false
                stopProgressTimerLocked()
                let callback = onFileCompleted
                DispatchQueue.main.async {
                    callback?(sourceName, finalName, fileURL, isAirDrop)
                }
                break
            }
        }

        evaluateInProgressFiles(in: url, currentFiles: currentFiles, suppressClear: completedJustFired)
    }

    private func evaluateInProgressFiles(in url: URL, currentFiles: [String], suppressClear: Bool) {
        var activeName: String?
        var activeFileName: String?

        for fileName in currentFiles.sorted() {
            if case .inProgress(let displayName) = DownloadsWatcherHelper.classify(fileName: fileName) {
                activeName = displayName
                activeFileName = fileName
                break
            }
        }

        guard let displayName = activeName, let rawName = activeFileName else {
            stopProgressTimerLocked()
            if isTrackingActiveTransfer {
                isTrackingActiveTransfer = false
                if !suppressClear {
                    let clearCallback = onTransferCleared
                    DispatchQueue.main.async {
                        clearCallback?()
                    }
                }
            }
            return
        }

        isTrackingActiveTransfer = true
        emitTransferProgress(displayName: displayName, fileURL: url.appendingPathComponent(rawName))
        ensureProgressTimerLocked()
    }

    private func emitTransferProgress(displayName: String, fileURL: URL) {
        var progress: Double? = nil
        var bytesText: String? = nil

        if fileURL.pathExtension.lowercased() == "download",
           let safariInfo = DownloadsWatcherHelper.safariDownloadProgress(bundleURL: fileURL) {
            progress = safariInfo.progress
            if safariInfo.bytesLoaded > 0 {
                bytesText = DownloadsWatcherHelper.formatByteCount(safariInfo.bytesLoaded)
            }
        } else if let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey]),
                  let size = values.fileSize, size > 0 {
            bytesText = DownloadsWatcherHelper.formatByteCount(Int64(size))
        }

        let updateCallback = onTransferUpdate
        DispatchQueue.main.async {
            updateCallback?(displayName, progress, bytesText)
        }
    }

    private func ensureProgressTimerLocked() {
        guard progressTimer == nil else { return }
        let timer = DispatchSource.makeTimerSource(queue: watcherQueue)
        timer.schedule(deadline: .now() + 0.5, repeating: 0.5)
        timer.setEventHandler { [weak self] in
            guard let self = self,
                  let url = self.downloadsURL,
                  let currentFiles = try? FileManager.default.contentsOfDirectory(atPath: url.path) else {
                return
            }
            self.evaluateInProgressFiles(in: url, currentFiles: currentFiles, suppressClear: false)
        }
        timer.resume()
        progressTimer = timer
    }

    private func stopProgressTimerLocked() {
        progressTimer?.cancel()
        progressTimer = nil
    }

    private func detectFileOrigin(url: URL) -> (isAirDrop: Bool, sourceName: String) {
        var buffer = [CChar](repeating: 0, count: 512)
        let length = getxattr(url.path, "com.apple.quarantine", &buffer, buffer.count, 0, 0)
        if length > 0 {
            let raw = String(cString: buffer)
            let parts = raw.components(separatedBy: ";")
            if parts.count >= 3 && !parts[2].isEmpty {
                let agent = parts[2].trimmingCharacters(in: .whitespacesAndNewlines)
                let lower = agent.lowercased()
                if lower.contains("sharingd") || lower.contains("airdrop") {
                    return (true, "AirDrop")
                }
                return (false, agent)
            }
        }
        return (false, "Download")
    }
}
