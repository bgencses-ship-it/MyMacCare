import Foundation
import SwiftUI

enum CareModule: String, CaseIterable, Identifiable {
    case smartCare = "Smart Care"
    case cleanup = "Cleanup"
    case cloudCleanup = "Cloud Cleanup"
    case largeFiles = "Large & Old Files"
    case protection = "Protection"
    case performance = "Performance"
    case spaceLens = "Space Lens"
    case applications = "Applications"

    var id: String { rawValue }

    func localizedTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .smartCare: return L10n.t("Akıllı Bakım", "Smart Care", lang: lang)
        case .cleanup: return L10n.t("Sistem Temizliği", "Cleanup", lang: lang)
        case .cloudCleanup: return L10n.t("iCloud Temizliği", "Cloud Cleanup", lang: lang)
        case .largeFiles: return L10n.t("Büyük ve Eski Dosyalar", "Large & Old Files", lang: lang)
        case .protection: return L10n.t("Koruma", "Protection", lang: lang)
        case .performance: return L10n.t("Performans & RAM", "Performance & RAM", lang: lang)
        case .spaceLens: return L10n.t("Alan Merceği", "Space Lens", lang: lang)
        case .applications: return L10n.t("Uygulamalar", "Applications", lang: lang)
        }
    }

    var symbol: String {
        switch self {
        case .smartCare: return "sparkles"
        case .cleanup: return "trash.circle.fill"
        case .cloudCleanup: return "icloud.fill"
        case .largeFiles: return "doc.badge.clock.fill"
        case .protection: return "shield.lefthalf.filled"
        case .performance: return "gauge.with.dots.needle.67percent"
        case .spaceLens: return "circle.hexagongrid.fill"
        case .applications: return "square.grid.2x2.fill"
        }
    }

    var accentColor: Color {
        switch self {
        case .smartCare: return Color(red: 0.90, green: 0.30, blue: 0.65)
        case .cleanup: return Color(red: 0.96, green: 0.36, blue: 0.56)
        case .cloudCleanup: return Color(red: 0.28, green: 0.72, blue: 1.0)
        case .largeFiles: return Color(red: 0.98, green: 0.58, blue: 0.24)
        case .protection: return Color(red: 0.16, green: 0.80, blue: 0.60)
        case .performance: return Color(red: 0.38, green: 0.54, blue: 0.98)
        case .spaceLens: return Color(red: 0.22, green: 0.78, blue: 0.95)
        case .applications: return Color(red: 0.68, green: 0.44, blue: 0.98)
        }
    }

    var gradientColors: [Color] {
        switch self {
        case .smartCare:
            return [Color(red: 0.18, green: 0.08, blue: 0.28), Color(red: 0.08, green: 0.07, blue: 0.16)]
        case .cleanup:
            return [Color(red: 0.25, green: 0.08, blue: 0.20), Color(red: 0.09, green: 0.07, blue: 0.14)]
        case .cloudCleanup:
            return [Color(red: 0.07, green: 0.17, blue: 0.32), Color(red: 0.06, green: 0.08, blue: 0.16)]
        case .largeFiles:
            return [Color(red: 0.24, green: 0.14, blue: 0.08), Color(red: 0.09, green: 0.07, blue: 0.12)]
        case .protection:
            return [Color(red: 0.06, green: 0.22, blue: 0.20), Color(red: 0.06, green: 0.09, blue: 0.13)]
        case .performance:
            return [Color(red: 0.08, green: 0.14, blue: 0.30), Color(red: 0.06, green: 0.08, blue: 0.15)]
        case .spaceLens:
            return [Color(red: 0.06, green: 0.18, blue: 0.28), Color(red: 0.07, green: 0.08, blue: 0.16)]
        case .applications:
            return [Color(red: 0.16, green: 0.10, blue: 0.30), Color(red: 0.07, green: 0.07, blue: 0.14)]
        }
    }
}

enum ByteFormat {
    static func string(_ bytes: UInt64) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(min(bytes, UInt64(Int64.max))), countStyle: .file)
    }

    static func speed(_ bytesPerSec: Double) -> String {
        if bytesPerSec < 1024 {
            return String(format: "%.0f B/s", max(0, bytesPerSec))
        } else if bytesPerSec < 1024 * 1024 {
            return String(format: "%.1f KB/s", bytesPerSec / 1024.0)
        } else {
            return String(format: "%.2f MB/s", bytesPerSec / (1024.0 * 1024.0))
        }
    }
}

struct JunkItem: Identifiable, Hashable {
    let id: String
    let name: String
    let path: String
    let categoryId: String
    let categoryName: String
    let bytes: UInt64
    let fileCount: Int
    let removable: Bool
    let isDirectory: Bool
}

struct JunkCategory: Identifiable {
    let id: String
    let name: String
    let description: String
    let safeDefault: Bool
    let items: [JunkItem]
    var totalBytes: UInt64 { items.reduce(0) { $0 + $1.bytes } }
}

struct JunkScanResult {
    let scannedAt: Date
    let durationMs: Int
    let categories: [JunkCategory]
    var reclaimableBytes: UInt64 {
        categories.filter { $0.id != "trash-items" }.reduce(0) { $0 + $1.totalBytes }
    }
    var trashBytes: UInt64 {
        categories.first(where: { $0.id == "trash-items" })?.totalBytes ?? 0
    }
    var allItems: [JunkItem] { categories.flatMap(\.items) }
}

struct ProcessSample: Identifiable {
    let id: Int32
    let pid: Int32
    let name: String
    let command: String
    let cpuPercent: Double
    let rssBytes: UInt64
}

struct HealthSnapshot {
    let timestamp: Date
    let hostname: String
    let osVersion: String
    let uptimeHours: Int
    let healthScore: Int
    let cpuUsagePercent: Double
    let cpuCores: Int
    let ramUsedBytes: UInt64
    let ramTotalBytes: UInt64
    let ramWiredBytes: UInt64
    let ramCompressedBytes: UInt64
    let ramUsedPercent: Double
    let diskUsedBytes: UInt64
    let diskTotalBytes: UInt64
    let diskAvailableBytes: UInt64
    let diskUsedPercent: Double
    let batteryPresent: Bool
    let batteryPercent: Int?
    let batteryState: String
    let downloadBytesPerSec: Double
    let uploadBytesPerSec: Double
    let totalProcesses: Int
    let topCPU: [ProcessSample]
    let topMemory: [ProcessSample]
}

struct SpaceEntry: Identifiable {
    let id: String
    let name: String
    let path: String
    let isDirectory: Bool
    let bytes: UInt64
    let fileCount: Int
    let truncated: Bool
    let removable: Bool
    let sharePercent: Double
}

struct SpaceLensResult {
    let path: String
    let parentPath: String?
    let totalBytes: UInt64
    let durationMs: Int
    let items: [SpaceEntry]
}

struct CodeSignatureInfo {
    let status: String
    let authority: String?
    let teamIdentifier: String?
    let hardenedRuntime: Bool
}

struct PersistenceEntry: Identifiable {
    let id: String
    let scope: String
    let label: String
    let plistPath: String
    let program: String
    let signature: CodeSignatureInfo
    let needsReview: Bool
    let notes: [String]
}

struct PersistenceAuditResult {
    let scannedAt: Date
    let durationMs: Int
    let items: [PersistenceEntry]
    let cronjobs: [String]
    var reviewCount: Int { items.filter(\.needsReview).count }
}

struct RuleFinding: Identifiable {
    let id: String
    let name: String
    let path: String
    let bytes: UInt64
    let sha256: String
    let matchedRules: [String]
}

struct RuleScanResult {
    let targetPath: String
    let filesScanned: Int
    let durationMs: Int
    let findings: [RuleFinding]
}

struct RelatedAppFile: Identifiable {
    let id: String
    let category: String
    let name: String
    let path: String
    let bytes: UInt64
}

struct InstalledAppInfo: Identifiable {
    let id: String
    let name: String
    let bundleId: String
    let version: String
    let path: String
    let appBytes: UInt64
    let relatedFiles: [RelatedAppFile]
    let isApple: Bool
    var relatedBytes: UInt64 { relatedFiles.reduce(0) { $0 + $1.bytes } }
    var totalBytes: UInt64 { appBytes + relatedBytes }
}

struct AppScanResult {
    let scannedAt: Date
    let durationMs: Int
    let apps: [InstalledAppInfo]
    let leftovers: [RelatedAppFile]
    var totalAppBytes: UInt64 { apps.reduce(0) { $0 + $1.totalBytes } }
    var totalLeftoverBytes: UInt64 { leftovers.reduce(0) { $0 + $1.bytes } }
}

struct TrashOperationReport {
    let dryRun: Bool
    let succeeded: Int
    let failed: Int
    let freedBytes: UInt64
    let messages: [String]
}

enum CloudFilter: String, CaseIterable, Identifiable {
    case all = "All Files"
    case downloaded = "Downloaded on Mac"
    case large = "Large (> 20 MB)"
    case old = "Old (> 6 mo)"
    case appContainers = "App Data"

    var id: String { rawValue }
}

struct CloudItem: Identifiable, Hashable {
    let id: String
    let name: String
    let path: String
    let containerLabel: String
    let isAppContainer: Bool
    let logicalBytes: UInt64
    let localBytes: UInt64
    let isDownloaded: Bool
    let modifiedAt: Date?
}

struct CloudScanResult {
    let scannedAt: Date
    let durationMs: Int
    let iCloudAvailable: Bool
    let items: [CloudItem]
    let totalLogicalBytes: UInt64
    let totalLocalBytes: UInt64
    let downloadedCount: Int
    let cloudOnlyCount: Int
}

enum AutoCleanInterval: String, CaseIterable, Identifiable, Codable {
    case every6Hours = "6h"
    case daily = "24h"
    case every3Days = "72h"
    case weekly = "168h"

    var id: String { rawValue }

    func localizedTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .every6Hours: return L10n.t("6 Saatte Bir", "Every 6 Hours", lang: lang)
        case .daily: return L10n.t("Günlük", "Daily", lang: lang)
        case .every3Days: return L10n.t("3 Günde Bir", "Every 3 Days", lang: lang)
        case .weekly: return L10n.t("Haftalık", "Weekly", lang: lang)
        }
    }

    var title: String { localizedTitle(.en) }

    var seconds: TimeInterval {
        switch self {
        case .every6Hours: return 6 * 3600
        case .daily: return 24 * 3600
        case .every3Days: return 72 * 3600
        case .weekly: return 168 * 3600
        }
    }
}

struct AutoCleanLogEntry: Identifiable, Codable {
    let id: UUID
    let date: Date
    let itemsDeleted: Int
    let freedBytes: UInt64
    let manual: Bool
}
