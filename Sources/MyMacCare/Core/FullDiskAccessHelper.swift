import Foundation
import AppKit

enum FullDiskAccessHelper {
    /// Checks whether the current process has Full Disk Access by probing TCC-protected paths.
    static func hasFullDiskAccess() -> Bool {
        let fm = FileManager.default
        let home = SafeFileOps.homePath

        // 1. Primary TCC database check (strictly requires Full Disk Access on macOS)
        let tccPath = "\(home)/Library/Application Support/com.apple.TCC/TCC.db"
        if fm.isReadableFile(atPath: tccPath),
           let fh = FileHandle(forReadingAtPath: tccPath) {
            try? fh.close()
            return true
        }

        // 2. Fallback TCC-protected directories (Safari / Mail / Messages)
        let probeDirs = [
            "\(home)/Library/Safari",
            "\(home)/Library/Mail",
            "\(home)/Library/Messages"
        ]
        for dir in probeDirs {
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: dir, isDirectory: &isDir), isDir.boolValue {
                if (try? fm.contentsOfDirectory(atPath: dir)) != nil {
                    return true
                }
            }
        }
        return false
    }

    /// Touches a TCC-protected folder once (read-only) so macOS registers the app, then opens System Settings -> Privacy & Security -> Full Disk Access.
    @MainActor
    static func openFullDiskAccessSettings() {
        let home = SafeFileOps.homePath
        _ = try? FileManager.default.contentsOfDirectory(atPath: "\(home)/Library/Safari")
        _ = try? FileManager.default.contentsOfDirectory(atPath: "\(home)/Library/Mail")

        let urls = [
            "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles",
            "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_AllFiles"
        ]
        for raw in urls {
            if let url = URL(string: raw), NSWorkspace.shared.open(url) {
                return
            }
        }
    }

    /// Reveals the currently running .app bundle in Finder so the user can drag it into Full Disk Access if needed.
    @MainActor
    static func revealAppBundleInFinder() {
        NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
    }
}
