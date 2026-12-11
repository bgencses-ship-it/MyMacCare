import Foundation

enum LargeFileFilter: String, CaseIterable, Identifiable {
    case all
    case huge       // >= 100 MB
    case old        // > 6 months
    case videos
    case archives

    var id: String { rawValue }

    func title(lang: AppLanguage) -> String {
        switch self {
        case .all: return L10n.t("Tümü", "All", lang: lang)
        case .huge: return L10n.t("100 MB+", "100 MB+", lang: lang)
        case .old: return L10n.t("6+ Ay Eski", "6+ Mo Old", lang: lang)
        case .videos: return L10n.t("Videolar", "Videos", lang: lang)
        case .archives: return L10n.t("Arşiv / DMG", "Archives / DMG", lang: lang)
        }
    }
}

enum LargeFileKind: String {
    case video
    case archive
    case media
    case other

    func label(lang: AppLanguage) -> String {
        switch self {
        case .video: return L10n.t("Video", "Video", lang: lang)
        case .archive: return L10n.t("Arşiv / İmaj", "Archive / Image", lang: lang)
        case .media: return L10n.t("Medya / Belge", "Media / Doc", lang: lang)
        case .other: return L10n.t("Diğer", "Other", lang: lang)
        }
    }
}

struct LargeFileItem: Identifiable, Hashable {
    let id: String
    let name: String
    let path: String
    let bytes: UInt64
    let modifiedAt: Date
    let lastAccessedAt: Date?
    let kind: LargeFileKind
}

struct LargeFilesScanResult {
    let scannedAt: Date
    let durationMs: Int
    let items: [LargeFileItem]
    let totalBytes: UInt64
    let oldCount: Int
}

enum LargeFilesEngine {
    private static let videoExts: Set<String> = ["mp4", "mov", "mkv", "avi", "m4v", "webm", "wmv", "flv"]
    private static let archiveExts: Set<String> = ["zip", "dmg", "iso", "pkg", "rar", "7z", "tar", "gz", "xz", "bz2"]
    private static let mediaExts: Set<String> = ["pdf", "psd", "ai", "wav", "flac", "aiff", "mp3", "m4a", "png", "jpg", "jpeg", "heic", "raw", "cr2", "nef", "dng"]

    private static let skippedTopFolders: Set<String> = [
        "Library", ".Trash", ".git", ".npm", ".cache", ".gemini", ".cargo", ".rustup", "Applications"
    ]

    static func scan(minBytes: UInt64 = 25 * 1024 * 1024) -> LargeFilesScanResult {
        let start = Date()
        let fm = FileManager.default
        let home = SafeFileOps.homePath
        let sixMonthsAgo = Calendar.current.date(byAdding: .day, value: -180, to: Date()) ?? Date()

        let keys: [URLResourceKey] = [
            .isRegularFileKey,
            .isSymbolicLinkKey,
            .isDirectoryKey,
            .fileSizeKey,
            .contentModificationDateKey,
            .contentAccessDateKey
        ]

        var items: [LargeFileItem] = []
        var visited = 0
        let maxVisited = 25000

        let topEntries = (try? fm.contentsOfDirectory(atPath: home)) ?? []
        for topName in topEntries {
            if visited >= maxVisited { break }
            if topName.hasPrefix(".") || skippedTopFolders.contains(topName) { continue }
            let topPath = "\(home)/\(topName)"
            let topURL = URL(fileURLWithPath: topPath)
            guard let topRV = try? topURL.resourceValues(forKeys: [.isSymbolicLinkKey, .isDirectoryKey, .isRegularFileKey, .fileSizeKey, .contentModificationDateKey, .contentAccessDateKey]),
                  topRV.isSymbolicLink != true else { continue }

            if topRV.isRegularFile == true {
                let sz = UInt64(max(0, topRV.fileSize ?? 0))
                if sz >= minBytes {
                    items.append(makeItem(url: topURL, size: sz, rv: topRV))
                }
                continue
            }

            guard topRV.isDirectory == true,
                  let enumerator = fm.enumerator(
                    at: topURL,
                    includingPropertiesForKeys: keys,
                    options: [.skipsHiddenFiles, .skipsPackageDescendants]
                  ) else { continue }

            for case let fileURL as URL in enumerator {
                if visited >= maxVisited { break }
                let fname = fileURL.lastPathComponent
                if fname == "node_modules" || fname == ".git" || fname == ".build" || fname == "DerivedData" {
                    enumerator.skipDescendants()
                    continue
                }
                visited += 1
                guard let rv = try? fileURL.resourceValues(forKeys: Set(keys)) else { continue }
                if rv.isSymbolicLink == true {
                    enumerator.skipDescendants()
                    continue
                }
                guard rv.isRegularFile == true else { continue }
                let sz = UInt64(max(0, rv.fileSize ?? 0))
                if sz >= minBytes {
                    items.append(makeItem(url: fileURL, size: sz, rv: rv))
                }
            }
        }

        items.sort { $0.bytes > $1.bytes }
        let capped = Array(items.prefix(300))
        let totalBytes = capped.reduce(0) { $0 + $1.bytes }
        let oldCount = capped.filter { $0.modifiedAt < sixMonthsAgo }.count

        return LargeFilesScanResult(
            scannedAt: Date(),
            durationMs: Int(Date().timeIntervalSince(start) * 1000),
            items: capped,
            totalBytes: totalBytes,
            oldCount: oldCount
        )
    }

    private static func makeItem(url: URL, size: UInt64, rv: URLResourceValues) -> LargeFileItem {
        let ext = url.pathExtension.lowercased()
        let kind: LargeFileKind
        if videoExts.contains(ext) { kind = .video }
        else if archiveExts.contains(ext) { kind = .archive }
        else if mediaExts.contains(ext) { kind = .media }
        else { kind = .other }

        return LargeFileItem(
            id: url.path,
            name: url.lastPathComponent,
            path: url.path,
            bytes: size,
            modifiedAt: rv.contentModificationDate ?? Date(),
            lastAccessedAt: rv.contentAccessDate,
            kind: kind
        )
    }
}
