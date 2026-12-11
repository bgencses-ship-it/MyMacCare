import SwiftUI
import AppKit

struct LargeFilesView: View {
    @EnvironmentObject var store: AppStore
    @State private var searchText = ""
    @State private var sortByOldest = false
    @Namespace private var filterNamespace

    private static let dateFmt: DateFormatter = {
        let df = DateFormatter()
        df.dateStyle = .medium
        df.timeStyle = .none
        return df
    }()

    private var filteredItems: [LargeFileItem] {
        guard let res = store.largeFilesResult else { return [] }
        let sixMonthsAgo = Calendar.current.date(byAdding: .day, value: -180, to: Date()) ?? Date()
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        let filtered = res.items.filter { item in
            if !q.isEmpty && !item.name.lowercased().contains(q) && !item.path.lowercased().contains(q) {
                return false
            }
            switch store.activeLargeFileFilter {
            case .all: return true
            case .huge: return item.bytes >= 100 * 1024 * 1024
            case .old: return item.modifiedAt < sixMonthsAgo
            case .videos: return item.kind == .video
            case .archives: return item.kind == .archive
            }
        }

        if sortByOldest {
            return filtered.sorted { $0.modifiedAt < $1.modifiedAt }
        }
        return filtered.sorted { $0.bytes > $1.bytes }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(store.t("Büyük ve Eski Dosyalar", "Large & Old Files"))
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text(store.t(
                        "25 MB üzerindeki büyük videoları, arşivleri ve aylardır açılmayan unutulmuş dosyaları bulun.",
                        "Find files over 25 MB including large videos, archives, and forgotten items older than 6 months."
                    ))
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.7))
                }
                Spacer()
                HStack(spacing: 8) {
                    TextField(store.t("Dosya ara...", "Search files..."), text: $searchText)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 170)

                    Button {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            sortByOldest.toggle()
                        }
                    } label: {
                        Label(
                            sortByOldest ? store.t("En Eski", "Oldest") : store.t("En Büyük", "Largest"),
                            systemImage: "arrow.up.arrow.down"
                        )
                    }
                    .buttonStyle(.bordered)

                    Button {
                        Task { await store.scanLargeFiles() }
                    } label: {
                        Label(
                            store.isLargeFilesScanning ? store.t("Taranıyor...", "Scanning...") : store.t("Tara", "Scan"),
                            systemImage: "arrow.clockwise"
                        )
                    }
                    .buttonStyle(.bordered)
                    .disabled(store.isLargeFilesScanning)

                    if !store.selectedLargeFilePaths.isEmpty {
                        Button(role: .destructive) {
                            let paths = Array(store.selectedLargeFilePaths)
                            store.requestMoveToTrash(
                                title: store.t("Seçili Büyük Dosyalar Kalıcı Silinsin mi?", "Permanently Delete Selected Large Files?"),
                                paths: paths,
                                estimatedBytes: store.selectedLargeFileBytes
                            ) {
                                await store.scanLargeFiles()
                            }
                        } label: {
                            Label(
                                store.t("Sil (\(ByteFormat.string(store.selectedLargeFileBytes)))", "Delete (\(ByteFormat.string(store.selectedLargeFileBytes)))"),
                                systemImage: "trash.fill"
                            )
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.pink)
                    }
                }
            }

            // Summary KPI Cards
            if let res = store.largeFilesResult {
                HStack(spacing: 12) {
                    kpiCard(
                        title: store.t("Bulunan Büyük Dosya", "Large Files Found"),
                        value: "\(res.items.count)",
                        subtitle: "\(res.durationMs) ms",
                        color: CareModule.largeFiles.accentColor
                    )
                    kpiCard(
                        title: store.t("Toplam Boyut", "Total Size"),
                        value: ByteFormat.string(res.totalBytes),
                        subtitle: store.t("25 MB üzeri dosyalar", "Files 25 MB and above"),
                        color: .pink
                    )
                    kpiCard(
                        title: store.t("6+ Aydır Değişmeyen", "6+ Months Untouched"),
                        value: "\(res.oldCount)",
                        subtitle: store.t("Temizlik için ideal adaylar", "Great candidates to clean"),
                        color: .cyan
                    )
                }
            }

            // Filter Pills
            HStack(spacing: 8) {
                ForEach(LargeFileFilter.allCases) { filter in
                    AnimatedFilterPill(
                        title: filter.title(lang: store.language),
                        isActive: store.activeLargeFileFilter == filter,
                        accent: CareModule.largeFiles.accentColor,
                        namespace: filterNamespace
                    ) {
                        store.activeLargeFileFilter = filter
                    }
                }
                Spacer()
                if !store.selectedLargeFilePaths.isEmpty {
                    Button(store.t("Seçimi Temizle", "Clear Selection")) {
                        store.selectedLargeFilePaths.removeAll()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }

            // Results Table
            GlassCard {
                if store.isLargeFilesScanning {
                    ScanningRadarView(
                        title: store.t("Ev dizinindeki büyük ve eski dosyalar taranıyor...", "Scanning home directory for large & old files..."),
                        accent: CareModule.largeFiles.accentColor
                    )
                } else if filteredItems.isEmpty {
                    HStack {
                        Spacer()
                        Text(store.t("Bu filtreye uyan büyük dosya bulunamadı.", "No large files match this filter."))
                            .foregroundStyle(.white.opacity(0.65))
                            .padding(28)
                        Spacer()
                    }
                } else {
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(filteredItems) { item in
                                HStack(spacing: 12) {
                                    Toggle("", isOn: Binding(
                                        get: { store.selectedLargeFilePaths.contains(item.path) },
                                        set: { checked in
                                            if checked { store.selectedLargeFilePaths.insert(item.path) }
                                            else { store.selectedLargeFilePaths.remove(item.path) }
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
                                            Text(item.kind.label(lang: store.language))
                                                .font(.system(size: 10, weight: .semibold))
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(CareModule.largeFiles.accentColor.opacity(0.18), in: Capsule())
                                                .foregroundStyle(CareModule.largeFiles.accentColor)
                                        }
                                        Text(item.path)
                                            .font(.system(size: 10.5, design: .monospaced))
                                            .foregroundStyle(.white.opacity(0.52))
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                    }

                                    Spacer()

                                    Text(Self.dateFmt.string(from: item.modifiedAt))
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(.white.opacity(0.6))
                                        .frame(width: 96, alignment: .trailing)

                                    Text(ByteFormat.string(item.bytes))
                                        .font(.system(size: 13, weight: .bold, design: .rounded))
                                        .foregroundStyle(.white)
                                        .frame(width: 82, alignment: .trailing)

                                    HStack(spacing: 6) {
                                        Button(store.t("Göster", "Reveal")) {
                                            SafeFileOps.revealInFinder(item.path)
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)

                                        Button(role: .destructive) {
                                            store.requestMoveToTrash(
                                                title: store.t("\(item.name) Kalıcı Silinsin mi?", "Permanently Delete \(item.name)?"),
                                                paths: [item.path],
                                                estimatedBytes: item.bytes
                                            ) {
                                                await store.scanLargeFiles()
                                            }
                                        } label: {
                                            Image(systemName: "trash")
                                        }
                                        .buttonStyle(.borderedProminent)
                                        .tint(.pink.opacity(0.85))
                                        .controlSize(.small)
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

    private func kpiCard(title: String, value: String, subtitle: String, color: Color) -> some View {
        GlassCard(highlightColor: color) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.65))
                Text(value)
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .contentTransition(.numericText())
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
