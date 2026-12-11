import Foundation

enum SpaceLensEngine {
    private static let allowedRoots: [String] = [
        SafeFileOps.homePath,
        "/Applications",
        "/Library"
    ]

    static func isAllowed(_ targetPath: String) -> Bool {
        let resolved = URL(fileURLWithPath: targetPath).standardizedFileURL.path
        return allowedRoots.contains { resolved == $0 || resolved.hasPrefix($0 + "/") }
    }

    static func scan(path requestedPath: String? = nil) -> SpaceLensResult {
        let start = Date()
        let raw = (requestedPath?.isEmpty == false) ? requestedPath! : SafeFileOps.homePath
        let target = URL(fileURLWithPath: raw).standardizedFileURL.path
        guard isAllowed(target) else {
            return SpaceLensResult(path: SafeFileOps.homePath, parentPath: nil, totalBytes: 0, durationMs: 0, items: [])
        }

        let fm = FileManager.default
        let skipHeavy: Set<String> = ["CloudStorage", ".Trash"]
        let names = (try? fm.contentsOfDirectory(atPath: target)) ?? []
        var rawItems: [(name: String, path: String, isDir: Bool, bytes: UInt64, count: Int, truncated: Bool, removable: Bool)] = []
        var totalBytes: UInt64 = 0

        for name in names.prefix(80) {
            let full = target == "/" ? "/\(name)" : "\(target)/\(name)"
            let url = URL(fileURLWithPath: full)
            guard let rv = try? url.resourceValues(forKeys: [.isSymbolicLinkKey, .isDirectoryKey, .isRegularFileKey, .fileSizeKey]),
                  rv.isSymbolicLink != true else { continue }

            if target == "\(SafeFileOps.homePath)/Library" && skipHeavy.contains(name) {
                continue
            }

            if rv.isRegularFile == true {
                let sz = UInt64(max(0, rv.fileSize ?? 0))
                totalBytes &+= sz
                rawItems.append((name, full, false, sz, 1, false, SafeFileOps.validateTrashTarget(full).ok))
            } else if rv.isDirectory == true {
                let m = SafeFileOps.measurePath(full, maxEntries: 5000, maxDepth: 6)
                totalBytes &+= m.bytes
                rawItems.append((name, full, true, m.bytes, m.fileCount, m.truncated, SafeFileOps.validateTrashTarget(full).ok))
            }
        }

        rawItems.sort { $0.bytes > $1.bytes }
        let entries = rawItems.map { item in
            let share = totalBytes > 0 ? (Double(item.bytes) / Double(totalBytes)) * 100.0 : 0
            return SpaceEntry(
                id: item.path,
                name: item.name,
                path: item.path,
                isDirectory: item.isDir,
                bytes: item.bytes,
                fileCount: item.count,
                truncated: item.truncated,
                removable: item.removable,
                sharePercent: share
            )
        }

        let parent = URL(fileURLWithPath: target).deletingLastPathComponent().path
        let parentPath = (parent != target && isAllowed(parent)) ? parent : nil

        return SpaceLensResult(
            path: target,
            parentPath: parentPath,
            totalBytes: totalBytes,
            durationMs: Int(Date().timeIntervalSince(start) * 1000),
            items: entries
        )
    }
}
