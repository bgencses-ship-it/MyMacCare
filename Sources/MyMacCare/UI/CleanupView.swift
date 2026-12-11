import SwiftUI

struct CleanupView: View {
    @EnvironmentObject var store: AppStore
    @Namespace private var filterNamespace

    private var filteredItems: [JunkItem] {
        guard let result = store.junkResult else { return [] }
        if store.activeJunkCategoryId == "all" { return result.allItems }
        return result.categories.first(where: { $0.id == store.activeJunkCategoryId })?.items ?? []
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(store.t("Sistem Çöpü ve Önbellek Temizliği", "System Junk & Cache Cleanup"))
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text(store.t(
                        "Uygulama önbelleklerini, günlükleri, geliştirici artıklarını ve eski yükleyicileri inceleyip kalıcı olarak temizleyin.",
                        "Inspect user caches, logs, developer artifacts, and old installers before permanently deleting them."
                    ))
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.7))
                }
                Spacer()
                HStack(spacing: 8) {
                    Button {
                        store.showAutoCleanSheet = true
                    } label: {
                        Label(
                            store.autoCleanEnabled
                                ? store.t("Oto: \(store.autoCleanInterval.localizedTitle(store.language))", "Auto: \(store.autoCleanInterval.localizedTitle(store.language))")
                                : store.t("Otomatik: Kapalı", "Auto-Clean: Off"),
                            systemImage: "clock.arrow.2.circlepath"
                        )
                    }
                    .buttonStyle(.bordered)

                    Button {
                        Task { await store.scanJunk() }
                    } label: {
                        Label(store.isJunkScanning ? store.t("Taranıyor...", "Scanning...") : store.t("Yeniden Tara", "Rescan"), systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(.bordered)
                    .disabled(store.isJunkScanning)

                    Button(store.t("Önizleme", "Dry-Run")) {
                        Task { await store.dryRunSelectedJunk() }
                    }
                    .buttonStyle(.bordered)
                    .disabled(store.selectedJunkPaths.isEmpty)

                    Button {
                        let paths = Array(store.selectedJunkPaths)
                        store.requestMoveToTrash(
                            title: store.t("Seçili Gereksiz Dosyalar Kalıcı Silinsin mi?", "Permanently Delete Selected Junk?"),
                            paths: paths,
                            estimatedBytes: store.selectedJunkBytes
                        ) {
                            await store.scanJunk()
                        }
                    } label: {
                        Label(store.t("Sil \(ByteFormat.string(store.selectedJunkBytes))", "Delete \(ByteFormat.string(store.selectedJunkBytes))"), systemImage: "trash")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(CareModule.cleanup.accentColor)
                    .disabled(store.selectedJunkPaths.isEmpty)
                }
            }

            if let report = store.lastTrashReport {
                GlassCard(highlightColor: report.dryRun ? .cyan : .green) {
                    HStack {
                        Image(systemName: report.dryRun ? "eye.circle.fill" : "checkmark.circle.fill")
                            .foregroundStyle(report.dryRun ? .cyan : .green)
                        Text(
                            report.dryRun
                                ? store.t(
                                    "Önizleme: \(report.succeeded) öğe uygun (\(ByteFormat.string(report.freedBytes)) kalıcı olarak silinecek).",
                                    "Dry-Run: \(report.succeeded) item(s) eligible (\(ByteFormat.string(report.freedBytes)) would be permanently deleted)."
                                )
                                : store.t(
                                    "\(report.succeeded) öğe kalıcı olarak silindi, \(ByteFormat.string(report.freedBytes)) yer açıldı.",
                                    "Permanently deleted \(report.succeeded) item(s), freeing \(ByteFormat.string(report.freedBytes))."
                                )
                        )
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white)
                        Spacer()
                        Button(store.t("Kapat", "Dismiss")) {
                            withAnimation { store.lastTrashReport = nil }
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.white.opacity(0.6))
                    }
                }
                .transition(.move(edge: .top).combined(with: .opacity))
            }

            if let result = store.junkResult {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        AnimatedFilterPill(
                            title: store.t("Tümü", "All"),
                            detail: ByteFormat.string(result.reclaimableBytes),
                            isActive: store.activeJunkCategoryId == "all",
                            accent: CareModule.cleanup.accentColor,
                            namespace: filterNamespace
                        ) {
                            store.activeJunkCategoryId = "all"
                        }
                        ForEach(result.categories) { cat in
                            AnimatedFilterPill(
                                title: cat.name,
                                detail: ByteFormat.string(cat.totalBytes),
                                isActive: store.activeJunkCategoryId == cat.id,
                                accent: CareModule.cleanup.accentColor,
                                namespace: filterNamespace
                            ) {
                                store.activeJunkCategoryId = cat.id
                            }
                        }
                    }
                }
            }

            GlassCard {
                if store.isJunkScanning {
                    ScanningRadarView(title: store.t("Önbellekler, günlükler ve derleme artıkları taranıyor...", "Scanning user caches, logs, and build artifacts..."), accent: CareModule.cleanup.accentColor)
                } else if filteredItems.isEmpty {
                    HStack {
                        Spacer()
                        Text(store.t("Bu kategoride öğe bulunamadı.", "No items in this category."))
                            .foregroundStyle(.white.opacity(0.6))
                            .padding(28)
                        Spacer()
                    }
                } else {
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(filteredItems) { item in
                                HStack(spacing: 12) {
                                    Toggle("", isOn: Binding(
                                        get: { store.selectedJunkPaths.contains(item.path) },
                                        set: { checked in
                                            if checked { store.selectedJunkPaths.insert(item.path) }
                                            else { store.selectedJunkPaths.remove(item.path) }
                                        }
                                    ))
                                    .labelsHidden()
                                    .disabled(!item.removable)

                                    Image(systemName: item.isDirectory ? "folder.fill" : "doc.fill")
                                        .foregroundStyle(CareModule.cleanup.accentColor.opacity(0.88))

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.name)
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(.white)
                                        Text(item.path)
                                            .font(.system(size: 11, design: .monospaced))
                                            .foregroundStyle(.white.opacity(0.52))
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                    }

                                    Spacer()

                                    Text(ByteFormat.string(item.bytes))
                                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                                        .foregroundStyle(.white)
                                        .frame(width: 82, alignment: .trailing)

                                    Button("Reveal") {
                                        SafeFileOps.revealInFinder(item.path)
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                }
                                .padding(.vertical, 7)
                                .hoverRow()
                            }
                        }
                    }
                }
            }
        }
        .padding(24)
    }
}
