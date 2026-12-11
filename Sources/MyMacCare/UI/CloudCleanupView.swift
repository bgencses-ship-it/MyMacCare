import SwiftUI
import AppKit

struct CloudCleanupView: View {
    @EnvironmentObject var store: AppStore
    @State private var searchText = ""
    @Namespace private var filterNamespace

    private var filteredItems: [CloudItem] {
        guard let result = store.cloudResult else { return [] }
        let sixMonthsAgo = Calendar.current.date(byAdding: .day, value: -180, to: Date()) ?? Date()
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        return result.items.filter { item in
            if !q.isEmpty && !item.name.lowercased().contains(q) && !item.containerLabel.lowercased().contains(q) {
                return false
            }
            switch store.activeCloudFilter {
            case .all:
                return true
            case .downloaded:
                return item.isDownloaded
            case .large:
                return item.logicalBytes >= 20 * 1024 * 1024
            case .old:
                if let m = item.modifiedAt { return m < sixMonthsAgo }
                return false
            case .appContainers:
                return item.isAppContainer
            }
        }
    }

    private var selectedDownloadedPaths: [String] {
        guard let result = store.cloudResult else { return [] }
        return result.items
            .filter { store.selectedCloudPaths.contains($0.path) && $0.isDownloaded }
            .map(\.path)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(store.t("iCloud Drive Temizliği", "iCloud Drive Cleanup"))
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text(store.t(
                        "Dosyaları iCloud'da güvenle tutup Mac SSD alanını boşaltmak için yerel kopyayı kaldırın veya büyük bulut dosyalarını silin.",
                        "Unsync downloaded copies to free Mac SSD space while keeping files in iCloud, or delete large files from iCloud."
                    ))
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.7))
                }
                Spacer()
                HStack(spacing: 8) {
                    TextField(store.t("iCloud'da ara...", "Search iCloud..."), text: $searchText)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 170)

                    Button {
                        Task { await store.scanCloud() }
                    } label: {
                        Label(store.isCloudScanning ? store.t("Taranıyor...", "Scanning...") : store.t("Yeniden Tara", "Rescan"), systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(.bordered)
                    .disabled(store.isCloudScanning)

                    if !selectedDownloadedPaths.isEmpty {
                        Button {
                            let paths = selectedDownloadedPaths
                            Task { await store.evictCloudPaths(paths) }
                        } label: {
                            Label(store.t("Yereli Kaldır (\(ByteFormat.string(store.selectedCloudLocalBytes)))", "Unsync (\(ByteFormat.string(store.selectedCloudLocalBytes)))"), systemImage: "icloud.and.arrow.up")
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(CareModule.cloudCleanup.accentColor)
                    }

                    if !store.selectedCloudPaths.isEmpty {
                        Button(role: .destructive) {
                            let paths = Array(store.selectedCloudPaths)
                            store.requestMoveToTrash(
                                title: store.t("Seçili iCloud Dosyaları Kalıcı Silinsin mi?", "Permanently Delete Selected iCloud Files?"),
                                paths: paths,
                                estimatedBytes: store.selectedCloudLogicalBytes
                            ) {
                                await store.scanCloud()
                            }
                        } label: {
                            Label(store.t("Sil (\(ByteFormat.string(store.selectedCloudLogicalBytes)))", "Delete (\(ByteFormat.string(store.selectedCloudLogicalBytes)))"), systemImage: "trash.fill")
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.pink)
                    }
                }
            }

            // Summary KPI Cards
            if let res = store.cloudResult {
                HStack(spacing: 12) {
                    summaryCard(
                        title: store.t("Taranan iCloud Drive", "iCloud Drive Scanned"),
                        value: ByteFormat.string(res.totalLogicalBytes),
                        subtitle: store.t("\(res.items.count) dosya · \(res.durationMs) ms", "\(res.items.count) files · \(res.durationMs) ms"),
                        color: CareModule.cloudCleanup.accentColor
                    )
                    summaryCard(
                        title: store.t("Mac SSD'de İndirilen", "Downloaded on Mac SSD"),
                        value: ByteFormat.string(res.totalLocalBytes),
                        subtitle: store.t("\(res.downloadedCount) yerel dosya kaldırılabilir", "\(res.downloadedCount) local file(s) can be unsynced"),
                        color: .green
                    )
                    summaryCard(
                        title: store.t("Yalnızca Bulutta", "Cloud-Only (Dataless)"),
                        value: store.t("\(res.cloudOnlyCount) dosya", "\(res.cloudOnlyCount) files"),
                        subtitle: store.t("Mac diskinde 0 B kaplar", "0 B used on Mac disk"),
                        color: .purple
                    )
                }
            }

            if let msg = store.cloudActionMessage {
                GlassCard {
                    HStack {
                        Image(systemName: "checkmark.icloud.fill")
                            .foregroundStyle(CareModule.cloudCleanup.accentColor)
                        Text(msg)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.white)
                        Spacer()
                        Button("Dismiss") { store.cloudActionMessage = nil }
                            .buttonStyle(.plain)
                            .foregroundStyle(.white.opacity(0.6))
                    }
                }
            }

            // Filter Pills
            HStack(spacing: 8) {
                ForEach(CloudFilter.allCases) { filter in
                    AnimatedFilterPill(
                        title: filter.rawValue,
                        isActive: store.activeCloudFilter == filter,
                        accent: CareModule.cloudCleanup.accentColor,
                        namespace: filterNamespace
                    ) {
                        store.activeCloudFilter = filter
                    }
                }
                Spacer()
                if !store.selectedCloudPaths.isEmpty {
                    Button("Clear Selection") {
                        store.selectedCloudPaths.removeAll()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }

            // Items List
            GlassCard {
                if store.isCloudScanning {
                    ScanningRadarView(title: "Scanning iCloud Drive & app containers...", accent: CareModule.cloudCleanup.accentColor)
                } else if let res = store.cloudResult, !res.iCloudAvailable {
                    VStack(spacing: 8) {
                        Image(systemName: "icloud.slash")
                            .font(.system(size: 30))
                            .foregroundStyle(.white.opacity(0.5))
                        Text("iCloud Drive folder not found on this Mac.")
                            .foregroundStyle(.white.opacity(0.75))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(32)
                } else if filteredItems.isEmpty {
                    HStack {
                        Spacer()
                        Text("No iCloud files match this filter.")
                            .foregroundStyle(.white.opacity(0.65))
                            .padding(28)
                        Spacer()
                    }
                } else {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(filteredItems) { item in
                                HStack(spacing: 12) {
                                    Toggle("", isOn: Binding(
                                        get: { store.selectedCloudPaths.contains(item.path) },
                                        set: { checked in
                                            if checked { store.selectedCloudPaths.insert(item.path) }
                                            else { store.selectedCloudPaths.remove(item.path) }
                                        }
                                    ))
                                    .labelsHidden()

                                    Image(nsImage: NSWorkspace.shared.icon(forFile: item.path))
                                        .resizable()
                                        .frame(width: 24, height: 24)

                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 6) {
                                            Text(item.name)
                                                .font(.system(size: 13, weight: .semibold))
                                                .foregroundStyle(.white)
                                                .lineLimit(1)
                                            Text(item.containerLabel)
                                                .font(.system(size: 10, weight: .semibold))
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(.white.opacity(0.1), in: Capsule())
                                                .foregroundStyle(.white.opacity(0.8))
                                            Text(item.isDownloaded ? "On Mac" : "Cloud Only")
                                                .font(.system(size: 10, weight: .semibold))
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(
                                                    (item.isDownloaded ? Color.green : CareModule.cloudCleanup.accentColor).opacity(0.18),
                                                    in: Capsule()
                                                )
                                                .foregroundStyle(item.isDownloaded ? .green : CareModule.cloudCleanup.accentColor)
                                        }
                                        Text(item.path)
                                            .font(.system(size: 10.5, design: .monospaced))
                                            .foregroundStyle(.white.opacity(0.5))
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                    }

                                    Spacer()

                                    VStack(alignment: .trailing, spacing: 1) {
                                        Text(ByteFormat.string(item.logicalBytes))
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(.white)
                                        if item.isDownloaded {
                                            Text("SSD: \(ByteFormat.string(item.localBytes))")
                                                .font(.system(size: 10.5))
                                                .foregroundStyle(.green.opacity(0.85))
                                        }
                                    }
                                    .frame(width: 90, alignment: .trailing)

                                    HStack(spacing: 6) {
                                        if item.isDownloaded {
                                            Button("Unsync") {
                                                Task { await store.evictCloudPaths([item.path]) }
                                            }
                                            .buttonStyle(.bordered)
                                            .controlSize(.small)
                                            .help("Remove local download from Mac SSD while keeping the file in iCloud")
                                        }

                                        Button("Reveal") {
                                            SafeFileOps.revealInFinder(item.path)
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)

                                        Button(role: .destructive) {
                                            store.requestMoveToTrash(
                                                title: "Permanently Delete \(item.name) from iCloud?",
                                                paths: [item.path],
                                                estimatedBytes: item.logicalBytes
                                            ) {
                                                await store.scanCloud()
                                            }
                                        } label: {
                                            Image(systemName: "trash")
                                        }
                                        .buttonStyle(.borderedProminent)
                                        .tint(.pink.opacity(0.85))
                                        .controlSize(.small)
                                        .help("Permanently delete from iCloud Drive")
                                    }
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

    private func summaryCard(title: String, value: String, subtitle: String, color: Color) -> some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.65))
                Text(value)
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(color)
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.58))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
