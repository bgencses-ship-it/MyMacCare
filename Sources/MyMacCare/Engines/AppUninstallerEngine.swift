import Foundation

enum AppUninstallerEngine {
    private static let libraryDirs: [(label: String, path: String)] = [
        ("Caches", "\(SafeFileOps.homePath)/Library/Caches"),
        ("Preferences", "\(SafeFileOps.homePath)/Library/Preferences"),
        ("Application Support", "\(SafeFileOps.homePath)/Library/Application Support"),
        ("Logs", "\(SafeFileOps.homePath)/Library/Logs"),
        ("Saved State", "\(SafeFileOps.homePath)/Library/Saved Application State"),
        ("HTTP Storages", "\(SafeFileOps.homePath)/Library/HTTPStorages"),
        ("Containers", "\(SafeFileOps.homePath)/Library/Containers")
    ]

    static func scan() -> AppScanResult {
        let start = Date()
        let fm = FileManager.default
        let appDirs = ["/Applications", "\(SafeFileOps.homePath)/Applications"]

        // Index ~/Library entries once
        var libEntries: [(category: String, name: String, lower: String, fullPath: String)] = []
        for (label, dir) in libraryDirs {
            guard let names = try? fm.contentsOfDirectory(atPath: dir) else { continue }
            for name in names where !name.hasPrefix(".") {
                libEntries.append((label, name, name.lowercased(), "\(dir)/\(name)"))
            }
        }

        var apps: [InstalledAppInfo] = []
        var installedIds = Set<String>()

        for dir in appDirs {
            guard let names = try? fm.contentsOfDirectory(atPath: dir) else { continue }
            for entry in names where entry.hasSuffix(".app") {
                let appPath = "\(dir)/\(entry)"
                let bundle = Bundle(path: appPath)
                let info = bundle?.infoDictionary ?? [:]
                let displayName = (info["CFBundleDisplayName"] as? String)
                    ?? (info["CFBundleName"] as? String)
                    ?? entry.replacingOccurrences(of: ".app", with: "")
                let bundleId = (info["CFBundleIdentifier"] as? String) ?? ""
                let version = (info["CFBundleShortVersionString"] as? String)
                    ?? (info["CFBundleVersion"] as? String)
                    ?? "—"

                if !bundleId.isEmpty { installedIds.insert(bundleId.lowercased()) }

                let measuredApp = SafeFileOps.measurePath(appPath, maxEntries: 5000, maxDepth: 6)
                let bLower = bundleId.lowercased()
                let nLower = displayName.lowercased()

                var related: [RelatedAppFile] = []
                for item in libEntries {
                    let matchedById = bLower.count >= 6 && (
                        item.lower == bLower ||
                        item.lower == "\(bLower).plist" ||
                        item.lower == "\(bLower).savedstate" ||
                        item.lower.hasPrefix("\(bLower).")
                    )
                    let matchedByName = nLower.count >= 4 && item.lower == nLower
                    if matchedById || matchedByName {
                        let m = SafeFileOps.measurePath(item.fullPath, maxEntries: 2000, maxDepth: 5)
                        related.append(RelatedAppFile(
                            id: item.fullPath,
                            category: item.category,
                            name: item.name,
                            path: item.fullPath,
                            bytes: m.bytes
                        ))
                    }
                }

                apps.append(InstalledAppInfo(
                    id: appPath,
                    name: displayName,
                    bundleId: bundleId.isEmpty ? "(unknown)" : bundleId,
                    version: version,
                    path: appPath,
                    appBytes: measuredApp.bytes,
                    relatedFiles: related.sorted { $0.bytes > $1.bytes },
                    isApple: bundleId.hasPrefix("com.apple.")
                ))
            }
        }

        apps.sort { $0.totalBytes > $1.totalBytes }

        // Detect probable orphaned leftovers
        let rdnsRegex = try? NSRegularExpression(pattern: #"^(com|org|net|io|app|dev|co)\.[a-z0-9-]+\.[a-z0-9.-]+$"#, options: [.caseInsensitive])
        var leftovers: [RelatedAppFile] = []
        let leftoverCats: Set<String> = ["Caches", "Saved State", "Preferences"]

        for item in libEntries where leftoverCats.contains(item.category) {
            let clean = item.lower
                .replacingOccurrences(of: ".plist", with: "")
                .replacingOccurrences(of: ".savedstate", with: "")
            if clean.hasPrefix("com.apple.") || clean.hasPrefix("apple.") { continue }
            let range = NSRange(clean.startIndex..<clean.endIndex, in: clean)
            guard rdnsRegex?.firstMatch(in: clean, options: [], range: range) != nil else { continue }
            let hasApp = installedIds.contains { id in
                clean == id || clean.hasPrefix("\(id).") || id.hasPrefix("\(clean).")
            }
            if !hasApp {
                let m = SafeFileOps.measurePath(item.fullPath, maxEntries: 1500, maxDepth: 4)
                if m.bytes > 0 {
                    leftovers.append(RelatedAppFile(
                        id: item.fullPath,
                        category: item.category,
                        name: item.name,
                        path: item.fullPath,
                        bytes: m.bytes
                    ))
                }
            }
        }

        leftovers.sort { $0.bytes > $1.bytes }

        return AppScanResult(
            scannedAt: Date(),
            durationMs: Int(Date().timeIntervalSince(start) * 1000),
            apps: apps,
            leftovers: Array(leftovers.prefix(60))
        )
    }
}
