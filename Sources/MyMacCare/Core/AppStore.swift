import Foundation
import SwiftUI
import AppKit
import ServiceManagement
import UserNotifications

struct PendingTrashRequest: Identifiable {
    let id = UUID()
    let title: String
    let paths: [String]
    let estimatedBytes: UInt64
    let onComplete: () async -> Void
}

@MainActor
final class AppStore: ObservableObject {
    @Published var selectedModule: CareModule = .smartCare

    // Language (defaults to Turkish, live toggleable TR <-> EN)
    @Published var language: AppLanguage = .tr {
        didSet {
            UserDefaults.standard.set(language.rawValue, forKey: "mc.language")
        }
    }

    func t(_ tr: String, _ en: String) -> String {
        L10n.t(tr, en, lang: language)
    }

    // Full Disk Access
    @Published var hasFullDiskAccess = false
    @Published var showFDASheet = false
    private var appActiveObserver: NSObjectProtocol?

    // Live Health
    @Published var health: HealthSnapshot?
    @Published var cpuHistory: [Double] = []
    private let healthEngine = HealthMonitorEngine()
    private var healthTimer: Timer?

    // Smart Care
    @Published var isSmartScanning = false
    @Published var smartStatusText = "Click Scan to inspect junk, threats, performance, and app leftovers."

    // Junk Cleanup
    @Published var isJunkScanning = false
    @Published var junkResult: JunkScanResult?
    @Published var selectedJunkPaths: Set<String> = []
    @Published var activeJunkCategoryId: String = "all"
    @Published var lastTrashReport: TrashOperationReport?

    // Space Lens
    @Published var isSpaceScanning = false
    @Published var spaceResult: SpaceLensResult?
    @Published var selectedSpacePaths: Set<String> = []

    // Cloud Cleanup (iCloud Drive)
    @Published var isCloudScanning = false
    @Published var cloudResult: CloudScanResult?
    @Published var selectedCloudPaths: Set<String> = []
    @Published var activeCloudFilter: CloudFilter = .all
    @Published var cloudActionMessage: String?

    // Large & Old Files
    @Published var isLargeFilesScanning = false
    @Published var largeFilesResult: LargeFilesScanResult?
    @Published var selectedLargeFilePaths: Set<String> = []
    @Published var activeLargeFileFilter: LargeFileFilter = .all

    // RAM Optimizer
    @Published var isFreeingRAM = false
    @Published var ramFreeMessage: String?

    // Protection & Rules
    @Published var isPersistenceScanning = false
    @Published var persistenceResult: PersistenceAuditResult?
    @Published var isRuleScanning = false
    @Published var ruleResult: RuleScanResult?

    // Applications
    @Published var isAppsScanning = false
    @Published var appResult: AppScanResult?

    // Native Confirmation Dialog State
    @Published var pendingTrash: PendingTrashRequest?

    // Background Auto-Clean Scheduler
    @Published var showAutoCleanSheet = false
    @Published var autoCleanEnabled: Bool = false {
        didSet {
            UserDefaults.standard.set(autoCleanEnabled, forKey: "mc.autoClean.enabled")
            if autoCleanEnabled {
                requestNotificationPermissionIfNeeded()
                if nextAutoCleanDate == nil {
                    scheduleNextAutoClean(from: Date())
                }
            }
        }
    }
    @Published var autoCleanInterval: AutoCleanInterval = .daily {
        didSet {
            UserDefaults.standard.set(autoCleanInterval.rawValue, forKey: "mc.autoClean.interval")
            if autoCleanEnabled {
                scheduleNextAutoClean(from: lastAutoCleanDate ?? Date())
            }
        }
    }
    @Published var autoCleanUserCaches: Bool = true {
        didSet { UserDefaults.standard.set(autoCleanUserCaches, forKey: "mc.autoClean.userCaches") }
    }
    @Published var autoCleanUserLogs: Bool = true {
        didSet { UserDefaults.standard.set(autoCleanUserLogs, forKey: "mc.autoClean.userLogs") }
    }
    @Published var autoCleanDevCaches: Bool = false {
        didSet { UserDefaults.standard.set(autoCleanDevCaches, forKey: "mc.autoClean.devCaches") }
    }
    @Published var autoCleanTrash: Bool = false {
        didSet { UserDefaults.standard.set(autoCleanTrash, forKey: "mc.autoClean.trash") }
    }
    @Published var isAutoCleaning = false
    @Published var lastAutoCleanDate: Date?
    @Published var nextAutoCleanDate: Date?
    @Published var autoCleanHistory: [AutoCleanLogEntry] = []
    @Published var launchAtLoginEnabled: Bool = false
    private var autoCleanTimer: Timer?

    init() {
        loadAutoCleanSettings()
        checkFullDiskAccess(promptIfMissing: true)
        appActiveObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.checkFullDiskAccess(promptIfMissing: false)
                self?.refreshLaunchAtLoginStatus()
            }
        }
        refreshHealth()
        startHealthPolling()
        startAutoCleanTimer()
    }

    func checkFullDiskAccess(promptIfMissing: Bool) {
        let granted = FullDiskAccessHelper.hasFullDiskAccess()
        self.hasFullDiskAccess = granted
        if granted {
            self.showFDASheet = false
        } else if promptIfMissing {
            self.showFDASheet = true
        }
    }

    var selectedSpaceBytes: UInt64 {
        guard let spaceResult else { return 0 }
        return spaceResult.items
            .filter { selectedSpacePaths.contains($0.path) }
            .reduce(0) { $0 + $1.bytes }
    }

    func startHealthPolling() {
        healthTimer?.invalidate()
        healthTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refreshHealth()
            }
        }
    }

    func refreshHealth() {
        let engine = healthEngine
        Task.detached(priority: .utility) {
            let snap = engine.sampleSnapshot()
            await MainActor.run {
                self.health = snap
                self.cpuHistory.append(snap.cpuUsagePercent)
                if self.cpuHistory.count > 22 {
                    self.cpuHistory.removeFirst(self.cpuHistory.count - 22)
                }
            }
        }
    }

    func runSmartScan() async {
        guard !isSmartScanning else { return }
        isSmartScanning = true
        smartStatusText = t(
            "Önbellekler, iCloud, büyük dosyalar, başlangıç öğeleri ve uygulamalar taranıyor...",
            "Scanning caches, iCloud, large files, startup persistence, and applications..."
        )
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.scanJunk() }
            group.addTask { await self.scanCloud() }
            group.addTask { await self.scanLargeFiles() }
            group.addTask { await self.auditPersistence() }
            group.addTask { await self.scanApps() }
        }
        refreshHealth()
        let junkStr = ByteFormat.string(junkResult?.reclaimableBytes ?? 0)
        let reviewCount = persistenceResult?.reviewCount ?? 0
        let largeCount = largeFilesResult?.items.count ?? 0
        smartStatusText = t(
            "\(junkStr) gereksiz veri, \(largeCount) büyük dosya ve incelenecek \(reviewCount) güvenlik öğesi bulundu.",
            "Found \(junkStr) reclaimable junk, \(largeCount) large file(s), and \(reviewCount) item(s) to review."
        )
        isSmartScanning = false
    }

    func scanJunk() async {
        isJunkScanning = true
        let result = await Task.detached(priority: .userInitiated) {
            JunkScannerEngine.scan()
        }.value
        self.junkResult = result
        var defaults = Set<String>()
        for cat in result.categories where cat.safeDefault {
            for item in cat.items where item.removable {
                defaults.insert(item.path)
            }
        }
        self.selectedJunkPaths = defaults
        self.isJunkScanning = false
    }

    var selectedJunkBytes: UInt64 {
        guard let junkResult else { return 0 }
        return junkResult.allItems
            .filter { selectedJunkPaths.contains($0.path) }
            .reduce(0) { $0 + $1.bytes }
    }

    func dryRunSelectedJunk() async {
        let paths = Array(selectedJunkPaths)
        let report = await Task.detached(priority: .userInitiated) {
            SafeFileOps.permanentlyDeleteItems(paths, dryRun: true)
        }.value
        self.lastTrashReport = report
    }

    func requestMoveToTrash(title: String, paths: [String], estimatedBytes: UInt64, onComplete: @escaping () async -> Void) {
        pendingTrash = PendingTrashRequest(
            title: title,
            paths: paths,
            estimatedBytes: estimatedBytes,
            onComplete: onComplete
        )
    }

    func executePendingTrash() async {
        guard let req = pendingTrash else { return }
        pendingTrash = nil
        let report = await Task.detached(priority: .userInitiated) {
            SafeFileOps.permanentlyDeleteItems(req.paths, dryRun: false)
        }.value
        self.lastTrashReport = report
        await req.onComplete()
    }

    func scanSpace(path: String? = nil) async {
        isSpaceScanning = true
        selectedSpacePaths.removeAll()
        let result = await Task.detached(priority: .userInitiated) {
            SpaceLensEngine.scan(path: path)
        }.value
        self.spaceResult = result
        self.isSpaceScanning = false
    }

    func auditPersistence() async {
        isPersistenceScanning = true
        let result = await Task.detached(priority: .userInitiated) {
            ProtectionEngine.auditPersistence()
        }.value
        self.persistenceResult = result
        self.isPersistenceScanning = false
    }

    func runRuleScan(targetPath: String, customPattern: String, customSHA256: String) async {
        isRuleScanning = true
        let result = await Task.detached(priority: .userInitiated) {
            ProtectionEngine.runRuleScan(
                targetPath: targetPath,
                customPattern: customPattern,
                customSHA256: customSHA256
            )
        }.value
        self.ruleResult = result
        self.isRuleScanning = false
    }

    func scanApps() async {
        isAppsScanning = true
        let result = await Task.detached(priority: .userInitiated) {
            AppUninstallerEngine.scan()
        }.value
        self.appResult = result
        self.isAppsScanning = false
    }

    func scanCloud() async {
        isCloudScanning = true
        selectedCloudPaths.removeAll()
        let result = await Task.detached(priority: .userInitiated) {
            CloudCleanupEngine.scan()
        }.value
        self.cloudResult = result
        self.isCloudScanning = false
    }

    var selectedCloudLogicalBytes: UInt64 {
        guard let cloudResult else { return 0 }
        return cloudResult.items
            .filter { selectedCloudPaths.contains($0.path) }
            .reduce(0) { $0 + $1.logicalBytes }
    }

    var selectedCloudLocalBytes: UInt64 {
        guard let cloudResult else { return 0 }
        return cloudResult.items
            .filter { selectedCloudPaths.contains($0.path) && $0.isDownloaded }
            .reduce(0) { $0 + $1.localBytes }
    }

    func evictCloudPaths(_ paths: [String]) async {
        let report = await Task.detached(priority: .userInitiated) {
            SafeFileOps.evictCloudItems(paths)
        }.value
        self.cloudActionMessage = t(
            "\(report.succeeded) dosya Mac SSD'den kaldırıldı (\(ByteFormat.string(report.freedBytes)) yer açıldı; iCloud'da güvende).",
            "Unsynced \(report.succeeded) file(s) from Mac SSD (freed \(ByteFormat.string(report.freedBytes)); kept safely in iCloud)."
        )
        await scanCloud()
    }

    // MARK: - Large & Old Files
    func scanLargeFiles() async {
        isLargeFilesScanning = true
        selectedLargeFilePaths.removeAll()
        let result = await Task.detached(priority: .userInitiated) {
            LargeFilesEngine.scan()
        }.value
        self.largeFilesResult = result
        self.isLargeFilesScanning = false
    }

    var selectedLargeFileBytes: UInt64 {
        guard let largeFilesResult else { return 0 }
        return largeFilesResult.items
            .filter { selectedLargeFilePaths.contains($0.path) }
            .reduce(0) { $0 + $1.bytes }
    }

    // MARK: - RAM Optimizer
    func freeUpRAM(deepAdminPurge: Bool = false) async {
        guard !isFreeingRAM else { return }
        isFreeingRAM = true
        let engine = healthEngine
        let result = await Task.detached(priority: .userInitiated) {
            RAMOptimizerEngine.freeUpRAM(engine: engine, deepAdminPurge: deepAdminPurge)
        }.value
        refreshHealth()
        if let err = result.errorMessage {
            ramFreeMessage = t("RAM temizliği iptal edildi: \(err)", "RAM purge cancelled: \(err)")
        } else if result.freedBytes > 0 {
            ramFreeMessage = t(
                "RAM optimize edildi: \(ByteFormat.string(result.freedBytes)) bellek boşaltıldı.",
                "RAM optimized: freed \(ByteFormat.string(result.freedBytes))."
            )
        } else {
            ramFreeMessage = t(
                "Bellek önbellekleri yenilendi; RAM şu an optimum durumda.",
                "Memory caches flushed; RAM is already optimal."
            )
        }
        isFreeingRAM = false
    }

    // MARK: - Background Auto-Clean Scheduler
    private func loadAutoCleanSettings() {
        let ud = UserDefaults.standard
        if let rawLang = ud.string(forKey: "mc.language"),
           let parsedLang = AppLanguage(rawValue: rawLang) {
            language = parsedLang
        }
        if ud.object(forKey: "mc.autoClean.enabled") != nil {
            autoCleanEnabled = ud.bool(forKey: "mc.autoClean.enabled")
        }
        if let raw = ud.string(forKey: "mc.autoClean.interval"),
           let parsed = AutoCleanInterval(rawValue: raw) {
            autoCleanInterval = parsed
        }
        if ud.object(forKey: "mc.autoClean.userCaches") != nil {
            autoCleanUserCaches = ud.bool(forKey: "mc.autoClean.userCaches")
        }
        if ud.object(forKey: "mc.autoClean.userLogs") != nil {
            autoCleanUserLogs = ud.bool(forKey: "mc.autoClean.userLogs")
        }
        if ud.object(forKey: "mc.autoClean.devCaches") != nil {
            autoCleanDevCaches = ud.bool(forKey: "mc.autoClean.devCaches")
        }
        if ud.object(forKey: "mc.autoClean.trash") != nil {
            autoCleanTrash = ud.bool(forKey: "mc.autoClean.trash")
        }
        if let last = ud.object(forKey: "mc.autoClean.lastDate") as? Date {
            lastAutoCleanDate = last
        }
        if let histData = ud.data(forKey: "mc.autoClean.history"),
           let decoded = try? JSONDecoder().decode([AutoCleanLogEntry].self, from: histData) {
            autoCleanHistory = decoded
        }
        if autoCleanEnabled {
            scheduleNextAutoClean(from: lastAutoCleanDate ?? Date())
        }
        refreshLaunchAtLoginStatus()
    }

    private func scheduleNextAutoClean(from base: Date) {
        let next = base.addingTimeInterval(autoCleanInterval.seconds)
        nextAutoCleanDate = next
    }

    private func startAutoCleanTimer() {
        autoCleanTimer?.invalidate()
        autoCleanTimer = Timer.scheduledTimer(withTimeInterval: 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                await self?.checkAutoCleanDue()
            }
        }
    }

    private func checkAutoCleanDue() async {
        guard autoCleanEnabled, !isAutoCleaning else { return }
        if let next = nextAutoCleanDate, Date() >= next {
            await runAutoClean(manual: false)
        }
    }

    func runAutoClean(manual: Bool) async {
        guard !isAutoCleaning else { return }
        isAutoCleaning = true

        var enabledIds = Set<String>()
        if autoCleanUserCaches { enabledIds.insert("user-caches") }
        if autoCleanUserLogs { enabledIds.insert("user-logs") }
        if autoCleanDevCaches { enabledIds.insert("dev-caches") }
        if autoCleanTrash { enabledIds.insert("trash-items") }

        let targetIds = enabledIds
        let report: TrashOperationReport = await Task.detached(priority: .utility) {
            guard !targetIds.isEmpty else {
                return TrashOperationReport(dryRun: false, succeeded: 0, failed: 0, freedBytes: 0, messages: [])
            }
            let scan = JunkScannerEngine.scan()
            let paths = scan.categories
                .filter { targetIds.contains($0.id) }
                .flatMap(\.items)
                .filter(\.removable)
                .map(\.path)
            return SafeFileOps.permanentlyDeleteItems(paths, dryRun: false)
        }.value

        let now = Date()
        lastAutoCleanDate = now
        UserDefaults.standard.set(now, forKey: "mc.autoClean.lastDate")
        if autoCleanEnabled {
            scheduleNextAutoClean(from: now)
        }

        let entry = AutoCleanLogEntry(
            id: UUID(),
            date: now,
            itemsDeleted: report.succeeded,
            freedBytes: report.freedBytes,
            manual: manual
        )
        autoCleanHistory.insert(entry, at: 0)
        if autoCleanHistory.count > 10 {
            autoCleanHistory = Array(autoCleanHistory.prefix(10))
        }
        if let data = try? JSONEncoder().encode(autoCleanHistory) {
            UserDefaults.standard.set(data, forKey: "mc.autoClean.history")
        }

        if report.succeeded > 0 {
            lastTrashReport = report
            postAutoCleanNotification(items: report.succeeded, bytes: report.freedBytes)
        }
        isAutoCleaning = false
    }

    func refreshLaunchAtLoginStatus() {
        launchAtLoginEnabled = (SMAppService.mainApp.status == .enabled)
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            // Keep UI synchronized with actual OS state
        }
        refreshLaunchAtLoginStatus()
    }

    private func requestNotificationPermissionIfNeeded() {
        guard Bundle.main.bundleIdentifier != nil else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    private func postAutoCleanNotification(items: Int, bytes: UInt64) {
        guard Bundle.main.bundleIdentifier != nil else { return }
        let content = UNMutableNotificationContent()
        content.title = "MyMacCare Auto-Clean Complete"
        content.body = "Cleaned \(items) item(s) and freed \(ByteFormat.string(bytes))."
        content.sound = .default
        let req = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(req)
    }
}
