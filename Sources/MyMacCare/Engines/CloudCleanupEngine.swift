import Foundation

enum CloudCleanupEngine {
    private static let mobileDocsRoot = "\(SafeFileOps.homePath)/Library/Mobile Documents"
    private static let cloudDocsRoot = "\(SafeFileOps.homePath)/Library/Mobile Documents/com~apple~CloudDocs"

    private static let skippedContainerSubstrings = [
        "com~apple~mail",
        "com~apple~SafariShared",
        "com~apple~TextInput",
        "com~apple~VoiceOver",
        "com~apple~iBooks~cloudData",
        "com~apple~CloudDocs"
    ]

    static func scan() -> CloudScanResult {
        let start = Date()
        let fm = FileManager.default
        guard fm.fileExists(atPath: mobileDocsRoot) else {
            return CloudScanResult(
                scannedAt: Date(),
                durationMs: 0,
                iCloudAvailable: false,
                items: [],
                totalLogicalBytes: 0,
                totalLocalBytes: 0,
                downloadedCount: 0,
                cloudOnlyCount: 0
            )
        }

        var items: [CloudItem] = []
        var totalLogical: UInt64 = 0
        var totalLocal: UInt64 = 0
        var downloadedCount = 0
        var cloudOnlyCount = 0
        let maxFiles = 2500

        let keys: [URLResourceKey] = [
            .isRegularFileKey,
            .isSymbolicLinkKey,
            .isDirectoryKey,
            .fileSizeKey,
            .fileAllocatedSizeKey,
            .contentModificationDateKey,
            .ubiquitousItemDownloadingStatusKey
        ]

        func scanTree(root: String, containerLabel: String, isAppContainer: Bool) {
            guard items.count < maxFiles else { return }
            let rootURL = URL(fileURLWithPath: root)
            guard fm.fileExists(atPath: root),
                  let enumerator = fm.enumerator(
                    at: rootURL,
                    includingPropertiesForKeys: keys,
                    options: [.skipsPackageDescendants]
                  ) else { return }

            for case let fileURL as URL in enumerator {
                if items.count >= maxFiles { break }
                let name = fileURL.lastPathComponent
                if name == ".DS_Store" || name == ".Trash" {
                    if name == ".Trash" { enumerator.skipDescendants() }
                    continue
                }

                guard let rv = try? fileURL.resourceValues(forKeys: Set(keys)) else { continue }
                if rv.isSymbolicLink == true { continue }

                // Treat .icloud placeholder stubs as cloud-only files with friendly display name
                let isPlaceholderStub = name.hasPrefix(".") && name.hasSuffix(".icloud")
                if name.hasPrefix(".") && !isPlaceholderStub {
                    if rv.isDirectory == true { enumerator.skipDescendants() }
                    continue
                }

                guard rv.isRegularFile == true || isPlaceholderStub else { continue }

                let logical = UInt64(max(0, rv.fileSize ?? 0))
                let allocated = UInt64(max(0, rv.fileAllocatedSize ?? 0))
                let dlStatus = rv.ubiquitousItemDownloadingStatus

                let isDownloaded: Bool
                let localBytes: UInt64
                if isPlaceholderStub || dlStatus == .notDownloaded {
                    isDownloaded = false
                    localBytes = 0
                } else {
                    isDownloaded = allocated > 0
                    localBytes = allocated
                }

                let displayName: String
                if isPlaceholderStub {
                    let stripped = String(name.dropFirst().dropLast(".icloud".count))
                    displayName = stripped.isEmpty ? name : stripped
                } else {
                    displayName = name
                }

                let displayBytes = max(logical, localBytes)
                guard displayBytes > 0 || isPlaceholderStub else { continue }

                totalLogical &+= displayBytes
                totalLocal &+= localBytes
                if isDownloaded { downloadedCount += 1 } else { cloudOnlyCount += 1 }

                items.append(CloudItem(
                    id: fileURL.path,
                    name: displayName,
                    path: fileURL.path,
                    containerLabel: containerLabel,
                    isAppContainer: isAppContainer,
                    logicalBytes: displayBytes,
                    localBytes: localBytes,
                    isDownloaded: isDownloaded,
                    modifiedAt: rv.contentModificationDate
                ))
            }
        }

        // 1. Primary iCloud Drive user files (~/Library/Mobile Documents/com~apple~CloudDocs)
        scanTree(root: cloudDocsRoot, containerLabel: "iCloud Drive", isAppContainer: false)

        // 2. App-specific iCloud Documents folders (Pages, Numbers, Keynote, iMovie, Preview, etc.)
        if let containers = try? fm.contentsOfDirectory(atPath: mobileDocsRoot) {
            for folder in containers.sorted() {
                if folder.hasPrefix(".") { continue }
                if skippedContainerSubstrings.contains(where: { folder.contains($0) }) { continue }
                let docsPath = "\(mobileDocsRoot)/\(folder)/Documents"
                guard fm.fileExists(atPath: docsPath) else { continue }
                let friendly = folder.split(separator: "~").last.map(String.init) ?? folder
                scanTree(root: docsPath, containerLabel: friendly, isAppContainer: true)
            }
        }

        items.sort {
            if $0.logicalBytes != $1.logicalBytes { return $0.logicalBytes > $1.logicalBytes }
            return $0.localBytes > $1.localBytes
        }

        return CloudScanResult(
            scannedAt: Date(),
            durationMs: Int(Date().timeIntervalSince(start) * 1000),
            iCloudAvailable: true,
            items: Array(items.prefix(400)),
            totalLogicalBytes: totalLogical,
            totalLocalBytes: totalLocal,
            downloadedCount: downloadedCount,
            cloudOnlyCount: cloudOnlyCount
        )
    }
}
