import Foundation
import AppKit

enum SafeFileOps {
    static let homePath: String = NSHomeDirectory()

    static let allowedTrashRoots: [String] = [
        "\(homePath)/Library/Caches",
        "\(homePath)/Library/Logs",
        "\(homePath)/Library/Application Support",
        "\(homePath)/Library/Preferences",
        "\(homePath)/Library/Saved Application State",
        "\(homePath)/Library/HTTPStorages",
        "\(homePath)/Library/WebKit",
        "\(homePath)/Library/Containers",
        "\(homePath)/Library/Group Containers",
        "\(homePath)/Library/Developer/Xcode/DerivedData",
        "\(homePath)/Downloads",
        "\(homePath)/.npm",
        "\(homePath)/.cache",
        "\(homePath)/Applications",
        "/Applications"
    ]

    static let protectedHomeSubfolders: Set<String> = Set([
        "\(homePath)/Desktop",
        "\(homePath)/Documents",
        "\(homePath)/Downloads",
        "\(homePath)/Library",
        "\(homePath)/Applications",
        "\(homePath)/Movies",
        "\(homePath)/Music",
        "\(homePath)/Pictures",
        "\(homePath)/Public",
        "\(homePath)/.Trash",
        "\(homePath)/.ssh",
        "\(homePath)/.gnupg",
        "\(homePath)/Library/Mobile Documents",
        "\(homePath)/Library/Mobile Documents/com~apple~CloudDocs"
    ])

    static let forbiddenExact: Set<String> = Set([
        "/",
        homePath,
        "/Applications",
        "/Library",
        "/System",
        "/Users"
    ] + allowedTrashRoots + Array(protectedHomeSubfolders))

    static func validateTrashTarget(_ rawPath: String) -> (ok: Bool, resolved: String, reason: String?) {
        let resolved = URL(fileURLWithPath: rawPath).standardizedFileURL.path
        if forbiddenExact.contains(resolved) {
            return (false, resolved, "Protected root directory cannot be removed.")
        }
        if resolved.hasPrefix("/Applications/Utilities") {
            return (false, resolved, "macOS Utilities are protected.")
        }
        if resolved.hasPrefix("\(homePath)/.ssh/") || resolved.hasPrefix("\(homePath)/.gnupg/") {
            return (false, resolved, "Protected macOS folder cannot be removed from here.")
        }
        // Allow user-owned files/folders anywhere under $HOME (including items inside ~/.Trash, except protected exact roots) or /Applications/*.app
        let underHome = resolved.hasPrefix(homePath + "/")
        let underApps = resolved.hasPrefix("/Applications/")
        if !underHome && !underApps {
            return (false, resolved, "Path is outside safe user directories.")
        }
        return (true, resolved, nil)
    }

    static func measurePath(_ targetPath: String, maxEntries: Int = 8000, maxDepth: Int = 8) -> (bytes: UInt64, fileCount: Int, truncated: Bool) {
        let fm = FileManager.default
        let url = URL(fileURLWithPath: targetPath)
        guard let values = try? url.resourceValues(forKeys: [.isSymbolicLinkKey, .isDirectoryKey, .isRegularFileKey, .fileSizeKey]) else {
            return (0, 0, false)
        }
        if values.isSymbolicLink == true {
            return (0, 0, false)
        }
        if values.isRegularFile == true {
            return (UInt64(max(0, values.fileSize ?? 0)), 1, false)
        }
        guard values.isDirectory == true else {
            return (0, 0, false)
        }

        var totalBytes: UInt64 = 0
        var count = 0
        var truncated = false
        let baseDepth = url.pathComponents.count

        let keys: [URLResourceKey] = [.isSymbolicLinkKey, .isRegularFileKey, .isDirectoryKey, .fileSizeKey]
        guard let enumerator = fm.enumerator(at: url, includingPropertiesForKeys: keys, options: [.skipsPackageDescendants]) else {
            return (0, 0, false)
        }

        for case let itemURL as URL in enumerator {
            if count >= maxEntries {
                truncated = true
                break
            }
            if itemURL.pathComponents.count - baseDepth > maxDepth {
                enumerator.skipDescendants()
                truncated = true
                continue
            }
            guard let rv = try? itemURL.resourceValues(forKeys: Set(keys)) else { continue }
            if rv.isSymbolicLink == true {
                enumerator.skipDescendants()
                continue
            }
            if rv.isRegularFile == true {
                totalBytes &+= UInt64(max(0, rv.fileSize ?? 0))
                count += 1
            }
        }

        // For .app bundles (packages), walk inside without skipping package descendants
        if targetPath.hasSuffix(".app") {
            totalBytes = 0
            count = 0
            truncated = false
            if let pkgEnum = fm.enumerator(at: url, includingPropertiesForKeys: keys, options: []) {
                for case let itemURL as URL in pkgEnum {
                    if count >= maxEntries {
                        truncated = true
                        break
                    }
                    guard let rv = try? itemURL.resourceValues(forKeys: Set(keys)) else { continue }
                    if rv.isSymbolicLink == true { continue }
                    if rv.isRegularFile == true {
                        totalBytes &+= UInt64(max(0, rv.fileSize ?? 0))
                        count += 1
                    }
                }
            }
        }

        return (totalBytes, count, truncated)
    }

    /// Permanently deletes validated user paths using FileManager.removeItem (bypasses ~/.Trash).
    /// Falls back to a single native macOS administrator authorization prompt (Touch ID / password)
    /// when deleting root-owned bundles such as Mac App Store apps in /Applications.
    static func permanentlyDeleteItems(_ paths: [String], dryRun: Bool) -> TrashOperationReport {
        let fm = FileManager.default
        var succeeded = 0
        var failed = 0
        var freed: UInt64 = 0
        var messages: [String] = []
        var adminRetryTargets: [(path: String, bytes: UInt64, name: String)] = []

        for raw in paths {
            let check = validateTrashTarget(raw)
            guard check.ok else {
                failed += 1
                messages.append("Blocked \(raw): \(check.reason ?? "Unsafe path")")
                continue
            }
            let url = URL(fileURLWithPath: check.resolved)
            guard fm.fileExists(atPath: check.resolved) else {
                continue
            }
            let measured = measurePath(check.resolved, maxEntries: 6000, maxDepth: 6)
            if dryRun {
                succeeded += 1
                freed &+= measured.bytes
                continue
            }
            do {
                // Clear user immutable lock bit if set before removing
                try? fm.setAttributes([.immutable: false], ofItemAtPath: check.resolved)
                try fm.removeItem(at: url)
                succeeded += 1
                freed &+= measured.bytes
            } catch {
                if isPermissionError(error) {
                    adminRetryTargets.append((check.resolved, measured.bytes, url.lastPathComponent))
                } else {
                    failed += 1
                    messages.append("\(url.lastPathComponent): \(error.localizedDescription)")
                }
            }
        }

        if !adminRetryTargets.isEmpty {
            let adminResult = deleteWithAdministratorPrivileges(adminRetryTargets.map(\.path))
            for target in adminRetryTargets {
                if !fm.fileExists(atPath: target.path) {
                    succeeded += 1
                    freed &+= target.bytes
                } else {
                    failed += 1
                    let detail = adminResult.errorMessage ?? "Administrator permission required"
                    messages.append("\(target.name): \(detail)")
                }
            }
        }

        return TrashOperationReport(
            dryRun: dryRun,
            succeeded: succeeded,
            failed: failed,
            freedBytes: freed,
            messages: messages
        )
    }

    private static func isPermissionError(_ error: Error) -> Bool {
        let nsError = error as NSError
        if nsError.domain == NSCocoaErrorDomain {
            let codes: Set<Int> = [
                NSFileWriteNoPermissionError,
                NSFileReadNoPermissionError
            ]
            if codes.contains(nsError.code) {
                return true
            }
        }
        if nsError.domain == NSPOSIXErrorDomain,
           nsError.code == Int(EACCES) || nsError.code == Int(EPERM) {
            return true
        }
        if let underlying = nsError.userInfo[NSUnderlyingErrorKey] as? NSError {
            return isPermissionError(underlying)
        }
        return false
    }

    /// Prompts the user once via macOS native Touch ID / admin password dialog to remove
    /// already-validated root-owned targets (e.g. Mac App Store apps in /Applications).
    private static func deleteWithAdministratorPrivileges(_ validatedPaths: [String]) -> (ok: Bool, errorMessage: String?) {
        let safePaths = validatedPaths.filter {
            !$0.isEmpty && !$0.contains("\0") && !$0.contains("\n") && validateTrashTarget($0).ok
        }
        guard !safePaths.isEmpty else { return (false, "No valid targets") }

        let escapedArgs = safePaths.map { path -> String in
            "'" + path.replacingOccurrences(of: "'", with: "'\\''") + "'"
        }.joined(separator: " ")

        let shellCmd = "/bin/rm -rf -- \(escapedArgs)"
        let appleScriptEscaped = shellCmd
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")

        let script = "do shell script \"\(appleScriptEscaped)\" with administrator privileges"

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", script]

        let stderrPipe = Pipe()
        process.standardError = stderrPipe
        process.standardOutput = Pipe()

        do {
            try process.run()
            process.waitUntilExit()
            if process.terminationStatus == 0 {
                return (true, nil)
            }
            let errData = stderrPipe.fileHandleForReading.readDataToEndOfFile()
            let errText = String(data: errData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
            return (false, errText?.isEmpty == false ? errText : "Authorization cancelled or failed")
        } catch {
            return (false, error.localizedDescription)
        }
    }

    /// Removes ONLY the local downloaded copy of iCloud Drive files (keeps the file safely in iCloud).
    static func evictCloudItems(_ paths: [String]) -> TrashOperationReport {
        let fm = FileManager.default
        var succeeded = 0
        var failed = 0
        var freed: UInt64 = 0
        var messages: [String] = []

        for raw in paths {
            let resolved = URL(fileURLWithPath: raw).standardizedFileURL.path
            guard resolved.hasPrefix("\(homePath)/Library/Mobile Documents/") else {
                failed += 1
                messages.append("Skipped non-iCloud path: \(raw)")
                continue
            }
            let url = URL(fileURLWithPath: resolved)
            let localSize = (try? url.resourceValues(forKeys: [.fileAllocatedSizeKey]).fileAllocatedSize) ?? 0
            do {
                try fm.evictUbiquitousItem(at: url)
                succeeded += 1
                freed &+= UInt64(max(0, localSize))
            } catch {
                failed += 1
                messages.append("\(url.lastPathComponent): \(error.localizedDescription)")
            }
        }

        return TrashOperationReport(
            dryRun: false,
            succeeded: succeeded,
            failed: failed,
            freedBytes: freed,
            messages: messages
        )
    }

    @MainActor
    static func revealInFinder(_ path: String) {
        let url = URL(fileURLWithPath: path)
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    static func runCommand(_ executable: String, arguments: [String]) -> (exitCode: Int32, stdout: String, stderr: String) {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: executable)
        proc.arguments = arguments

        let outPipe = Pipe()
        let errPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = errPipe

        do {
            try proc.run()
            let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
            let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()
            return (
                proc.terminationStatus,
                String(data: outData, encoding: .utf8) ?? "",
                String(data: errData, encoding: .utf8) ?? ""
            )
        } catch {
            return (-1, "", error.localizedDescription)
        }
    }
}
