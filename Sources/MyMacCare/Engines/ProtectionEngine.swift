import Foundation
import CryptoKit

enum ProtectionEngine {
    private static let persistenceDirs: [(scope: String, dir: String)] = [
        ("User LaunchAgent", "\(SafeFileOps.homePath)/Library/LaunchAgents"),
        ("System LaunchAgent", "/Library/LaunchAgents"),
        ("System LaunchDaemon", "/Library/LaunchDaemons")
    ]

    private static let builtinRules: [(id: String, pattern: String)] = [
        ("EICAR_TEST_FILE", #"X5O!P%@AP\[4\\PZX54\(P\^\)7CC\)7\}\$EICAR-STANDARD-ANTIVIRUS-TEST-FILE!\$H\+H\*"#),
        ("SUSPICIOUS_CURL_PIPE_SHELL", #"\b(curl|wget)\b[^\n]{0,160}\|\s*(sh|bash|zsh)\b"#),
        ("ENCODED_SHELL_EXEC", #"base64\s+(-d|-D|--decode)[^\n]{0,120}\|\s*(sh|bash|zsh|python)"#),
        ("QUARANTINE_BYPASS_CMD", #"xattr\s+[^\n]{0,60}com\.apple\.quarantine"#),
        ("PERSISTENCE_LAUNCHAGENT_DROP", #"/Library/Launch(Agents|Daemons)/[^\s'"]+\.plist"#)
    ]

    static func auditPersistence() -> PersistenceAuditResult {
        let start = Date()
        var items: [PersistenceEntry] = []

        // 1. Privileged Helpers (/Library/PrivilegedHelperTools)
        let helperDir = "/Library/PrivilegedHelperTools"
        if let helperNames = try? FileManager.default.contentsOfDirectory(atPath: helperDir) {
            for name in helperNames where !name.hasPrefix(".") {
                let full = "\(helperDir)/\(name)"
                let sig = inspectCodeSignature(full)
                var notes: [String] = []
                if sig.status == "unsigned" || sig.status == "adhoc" { notes.append("Unsigned root helper") }
                if sig.status == "warning" { notes.append("Missing TeamID or Hardened Runtime") }
                items.append(PersistenceEntry(
                    id: full,
                    scope: "Privileged Helper (Root)",
                    label: name,
                    plistPath: full,
                    program: full,
                    signature: sig,
                    needsReview: !notes.isEmpty,
                    notes: notes
                ))
            }
        }

        // 2. LaunchAgents & LaunchDaemons
        for (scope, dir) in persistenceDirs {
            guard let files = try? FileManager.default.contentsOfDirectory(atPath: dir) else { continue }
            for file in files where file.hasSuffix(".plist") {
                let plistPath = "\(dir)/\(file)"
                let dict = readPlist(plistPath)
                let label = (dict?["Label"] as? String) ?? file.replacingOccurrences(of: ".plist", with: "")
                let progArgs = dict?["ProgramArguments"] as? [String]
                let program = (dict?["Program"] as? String) ?? progArgs?.first ?? ""
                let argLine = progArgs?.joined(separator: " ") ?? program

                let sig = program.isEmpty
                    ? CodeSignatureInfo(status: "unknown", authority: nil, teamIdentifier: nil, hardenedRuntime: false)
                    : inspectCodeSignature(program)

                var notes: [String] = []
                if !program.isEmpty && sig.status == "not-found" { notes.append("Broken target executable") }
                if sig.status == "unsigned" || sig.status == "adhoc" { notes.append("Unsigned / ad-hoc binary") }
                if sig.status == "warning" { notes.append("No TeamID or Hardened Runtime") }
                if argLine.range(of: #"\b(curl|wget|osascript|python|bash|sh)\b"#, options: .regularExpression) != nil &&
                   argLine.range(of: #"(http|base64|\|\s*sh)"#, options: [.regularExpression, .caseInsensitive]) != nil {
                    notes.append("Scripted network/encoded launch")
                }

                items.append(PersistenceEntry(
                    id: plistPath,
                    scope: scope,
                    label: label,
                    plistPath: plistPath,
                    program: program.isEmpty ? "(none)" : program,
                    signature: sig,
                    needsReview: !notes.isEmpty,
                    notes: notes
                ))
            }
        }

        // 3. User Cronjobs
        let cronRes = SafeFileOps.runCommand("/usr/bin/crontab", arguments: ["-l"])
        let cronjobs: [String] = cronRes.exitCode == 0
            ? cronRes.stdout.split(separator: "\n")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty && !$0.hasPrefix("#") }
            : []

        return PersistenceAuditResult(
            scannedAt: Date(),
            durationMs: Int(Date().timeIntervalSince(start) * 1000),
            items: items,
            cronjobs: cronjobs
        )
    }

    static func runRuleScan(targetPath: String, customPattern: String, customSHA256: String) -> RuleScanResult {
        let start = Date()
        let rawRoot = targetPath.trimmingCharacters(in: .whitespacesAndNewlines)
        let expanded = rawRoot.isEmpty
            ? "\(SafeFileOps.homePath)/Downloads"
            : NSString(string: rawRoot).expandingTildeInPath
        let rootURL = URL(fileURLWithPath: expanded).standardizedFileURL

        let compiledBuiltin: [(String, NSRegularExpression)] = builtinRules.compactMap { rule in
            guard let rx = try? NSRegularExpression(pattern: rule.pattern, options: [.caseInsensitive]) else { return nil }
            return (rule.id, rx)
        }
        let customRx: NSRegularExpression? = customPattern.trimmingCharacters(in: .whitespaces).isEmpty
            ? nil
            : try? NSRegularExpression(pattern: customPattern.trimmingCharacters(in: .whitespaces), options: [.caseInsensitive])
        let needleHash = customSHA256.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        let fm = FileManager.default
        let textExts: Set<String> = ["sh", "zsh", "bash", "command", "plist", "py", "rb", "js", "mjs", "scpt", "txt", "json", "xml"]
        var findings: [RuleFinding] = []
        var scanned = 0
        let maxFiles = 600
        let maxBytes = 2 * 1024 * 1024

        guard let enumerator = fm.enumerator(
            at: rootURL,
            includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else {
            return RuleScanResult(targetPath: rootURL.path, filesScanned: 0, durationMs: 0, findings: [])
        }

        for case let fileURL as URL in enumerator {
            if scanned >= maxFiles { break }
            let name = fileURL.lastPathComponent
            if name == "node_modules" || name == ".git" {
                enumerator.skipDescendants()
                continue
            }
            guard let rv = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]),
                  rv.isRegularFile == true,
                  rv.isSymbolicLink != true,
                  let sz = rv.fileSize, sz > 0, sz <= maxBytes else { continue }

            scanned += 1
            guard let data = try? Data(contentsOf: fileURL) else { continue }
            let digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
            var matched: [String] = []

            if !needleHash.isEmpty && digest == needleHash {
                matched.append("CUSTOM_SHA256_MATCH")
            }

            if data.count >= 4 {
                let b0 = data[data.startIndex]
                let b1 = data[data.startIndex + 1]
                let b2 = data[data.startIndex + 2]
                let b3 = data[data.startIndex + 3]
                let isMachO = (b0 == 0xcf && b1 == 0xfa && b2 == 0xed && b3 == 0xfe) ||
                              (b0 == 0xca && b1 == 0xfe && b2 == 0xba && b3 == 0xbe)
                if isMachO && rootURL.path.hasPrefix("\(SafeFileOps.homePath)/Downloads") {
                    let sig = inspectCodeSignature(fileURL.path)
                    if sig.status == "unsigned" || sig.status == "adhoc" {
                        matched.append("UNSIGNED_MACHO_IN_DOWNLOADS")
                    }
                }
            }

            let isLikelyText = textExts.contains(fileURL.pathExtension.lowercased()) || !data.prefix(512).contains(0)
            if isLikelyText, let text = String(data: data, encoding: .utf8) {
                let range = NSRange(text.startIndex..<text.endIndex, in: text)
                for (id, rx) in compiledBuiltin {
                    if rx.firstMatch(in: text, options: [], range: range) != nil {
                        matched.append(id)
                    }
                }
                if let crx = customRx, crx.firstMatch(in: text, options: [], range: range) != nil {
                    matched.append("CUSTOM_PATTERN_MATCH")
                }
            }

            if !matched.isEmpty {
                findings.append(RuleFinding(
                    id: fileURL.path,
                    name: name,
                    path: fileURL.path,
                    bytes: UInt64(sz),
                    sha256: digest,
                    matchedRules: matched
                ))
            }
        }

        return RuleScanResult(
            targetPath: rootURL.path,
            filesScanned: scanned,
            durationMs: Int(Date().timeIntervalSince(start) * 1000),
            findings: findings
        )
    }

    private static func readPlist(_ path: String) -> [String: Any]? {
        guard let data = FileManager.default.contents(atPath: path) else { return nil }
        return (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [String: Any]
    }

    private static func inspectCodeSignature(_ targetPath: String) -> CodeSignatureInfo {
        guard FileManager.default.fileExists(atPath: targetPath) else {
            return CodeSignatureInfo(status: "not-found", authority: nil, teamIdentifier: nil, hardenedRuntime: false)
        }
        let res = SafeFileOps.runCommand("/usr/bin/codesign", arguments: ["-dvv", targetPath])
        let out = res.stderr
        if res.exitCode != 0 {
            if out.contains("not signed at all") {
                return CodeSignatureInfo(status: "unsigned", authority: nil, teamIdentifier: nil, hardenedRuntime: false)
            }
            return CodeSignatureInfo(status: "unverified", authority: nil, teamIdentifier: nil, hardenedRuntime: false)
        }

        let authority = extractLineValue(prefix: "Authority=", from: out)
        let teamId = extractLineValue(prefix: "TeamIdentifier=", from: out)
        let hardened = out.contains("(runtime)")
        let isAdhoc = out.contains("Signature=adhoc")

        let status: String
        if isAdhoc { status = "adhoc" }
        else if authority == nil { status = "unsigned" }
        else if teamId == "not set" || !hardened { status = "warning" }
        else { status = "signed" }

        return CodeSignatureInfo(status: status, authority: authority, teamIdentifier: teamId, hardenedRuntime: hardened)
    }

    private static func extractLineValue(prefix: String, from text: String) -> String? {
        for line in text.split(separator: "\n") {
            if line.hasPrefix(prefix) {
                return String(line.dropFirst(prefix.count)).trimmingCharacters(in: .whitespaces)
            }
        }
        return nil
    }
}
