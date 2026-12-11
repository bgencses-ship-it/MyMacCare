import SwiftUI
import AppKit

struct ApplicationsView: View {
    @EnvironmentObject var store: AppStore
    @State private var searchText = ""
    @State private var tab = 0 // 0 = Installed Apps, 1 = Orphaned Leftovers
    @State private var expandedAppIds: Set<String> = []

    private var filteredApps: [InstalledAppInfo] {
        guard let res = store.appResult else { return [] }
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return res.apps }
        return res.apps.filter {
            $0.name.lowercased().contains(q) || $0.bundleId.lowercased().contains(q)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(store.t("Uygulamalar ve Artıklar", "Applications & Leftovers"))
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text(store.t(
                        "Kurulu macOS uygulamalarını, ~/Library verilerini ve sahipsiz kalıntıları yönetin.",
                        "Inspect installed macOS apps, associated ~/Library data, and probable orphaned leftovers."
                    ))
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.7))
                }
                Spacer()
                HStack(spacing: 8) {
                    TextField(store.t("Uygulama ara...", "Search apps..."), text: $searchText)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 200)
                    Button {
                        Task { await store.scanApps() }
                    } label: {
                        Label(store.isAppsScanning ? store.t("Taranıyor...", "Scanning...") : store.t("Uygulamaları Tara", "Scan Apps"), systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(CareModule.applications.accentColor)
                    .disabled(store.isAppsScanning)
                }
            }

            Picker(store.t("Bölüm", "Section"), selection: $tab) {
                Text(store.t("Kurulu Uygulamalar (\(store.appResult?.apps.count ?? 0))", "Installed Apps (\(store.appResult?.apps.count ?? 0))")).tag(0)
                Text(store.t("Sahipsiz Artıklar (\(store.appResult?.leftovers.count ?? 0))", "Orphaned Leftovers (\(store.appResult?.leftovers.count ?? 0))")).tag(1)
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 420)

            GlassCard {
                if store.isAppsScanning {
                    ScanningRadarView(title: "Scanning /Applications and matching ~/Library...", accent: CareModule.applications.accentColor)
                } else if tab == 0 {
                    installedAppsList
                } else {
                    leftoversList
                }
            }
        }
        .padding(24)
    }

    private var installedAppsList: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(filteredApps) { app in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 12) {
                            Image(nsImage: NSWorkspace.shared.icon(forFile: app.path))
                                .resizable()
                                .frame(width: 34, height: 34)

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(app.name)
                                        .font(.system(size: 13.5, weight: .semibold))
                                        .foregroundStyle(.white)
                                    Text("v\(app.version)")
                                        .font(.system(size: 11))
                                        .foregroundStyle(.white.opacity(0.55))
                                }
                                Text(app.bundleId)
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.6))
                            }

                            Spacer()

                            VStack(alignment: .trailing, spacing: 2) {
                                Text(ByteFormat.string(app.totalBytes))
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(.white)
                                Text("Data: \(ByteFormat.string(app.relatedBytes)) (\(app.relatedFiles.count))")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.white.opacity(0.6))
                            }

                            HStack(spacing: 6) {
                                if !app.relatedFiles.isEmpty {
                                    Button(expandedAppIds.contains(app.id) ? "Hide" : "Files") {
                                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                            if expandedAppIds.contains(app.id) { expandedAppIds.remove(app.id) }
                                            else { expandedAppIds.insert(app.id) }
                                        }
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                }

                                Button("Reveal") {
                                    SafeFileOps.revealInFinder(app.path)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)

                                if !app.relatedFiles.isEmpty {
                                    Button("Clean Data") {
                                        let paths = app.relatedFiles.map(\.path)
                                        store.requestMoveToTrash(
                                            title: "Clean \(app.name) Related Data?",
                                            paths: paths,
                                            estimatedBytes: app.relatedBytes
                                        ) {
                                            await store.scanApps()
                                        }
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                }

                                if !app.isApple {
                                    Button("Uninstall", role: .destructive) {
                                        let all = [app.path] + app.relatedFiles.map(\.path)
                                        store.requestMoveToTrash(
                                            title: "Uninstall \(app.name)?",
                                            paths: all,
                                            estimatedBytes: app.totalBytes
                                        ) {
                                            await store.scanApps()
                                        }
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                }
                            }
                        }

                        if expandedAppIds.contains(app.id) {
                            VStack(alignment: .leading, spacing: 4) {
                                ForEach(app.relatedFiles) { rf in
                                    HStack {
                                        Text(rf.category)
                                            .font(.system(size: 10.5, weight: .semibold))
                                            .foregroundStyle(CareModule.applications.accentColor)
                                            .frame(width: 120, alignment: .leading)
                                        Text(rf.path)
                                            .font(.system(size: 10.5, design: .monospaced))
                                            .foregroundStyle(.white.opacity(0.65))
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                        Spacer()
                                        Text(ByteFormat.string(rf.bytes))
                                            .font(.system(size: 11, design: .monospaced))
                                            .foregroundStyle(.white.opacity(0.8))
                                    }
                                }
                            }
                            .padding(10)
                            .background(.black.opacity(0.22), in: RoundedRectangle(cornerRadius: 10))
                            .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }
                    .padding(.vertical, 7)
                    .hoverRow()
                }
            }
        }
    }

    private var leftoversList: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                let items = store.appResult?.leftovers ?? []
                if items.isEmpty {
                    Text("No probable orphaned leftovers detected.")
                        .foregroundStyle(.white.opacity(0.65))
                        .padding(24)
                } else {
                    ForEach(items) { item in
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.name)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(.white)
                                Text("\(item.category) · \(item.path)")
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.55))
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            Spacer()
                            Text(ByteFormat.string(item.bytes))
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 80, alignment: .trailing)
                            Button("Reveal") { SafeFileOps.revealInFinder(item.path) }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            Button("Delete", role: .destructive) {
                                store.requestMoveToTrash(
                                    title: "Permanently Delete Leftover?",
                                    paths: [item.path],
                                    estimatedBytes: item.bytes
                                ) {
                                    await store.scanApps()
                                }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                        .padding(.vertical, 8)
                        Divider().opacity(0.12)
                    }
                }
            }
        }
    }
}
