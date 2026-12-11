import SwiftUI

struct SpaceLensView: View {
    @EnvironmentObject var store: AppStore

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(store.t("Alan Merceği (Space Lens)", "Space Lens"))
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text(store.t(
                        "Klasörlerinizi görsel baloncuk haritasıyla inceleyin; içine girin veya gereksizleri kalıcı olarak silin.",
                        "Interactive glass bubble map. Select items to delete permanently or click any folder to drill down."
                    ))
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.7))
                }
                Spacer()
                HStack(spacing: 8) {
                    Button {
                        if let parent = store.spaceResult?.parentPath {
                            Task { await store.scanSpace(path: parent) }
                        }
                    } label: {
                        Label(store.t("Yukarı", "Up"), systemImage: "arrow.up")
                    }
                    .buttonStyle(.bordered)
                    .disabled(store.spaceResult?.parentPath == nil || store.isSpaceScanning)

                    Button {
                        Task { await store.scanSpace(path: nil) }
                    } label: {
                        Label(store.t("Ana Klasör (~)", "Home (~)"), systemImage: "house")
                    }
                    .buttonStyle(.bordered)
                    .disabled(store.isSpaceScanning)

                    if !store.selectedSpacePaths.isEmpty {
                        Button(store.t("Temizle", "Clear")) {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                store.selectedSpacePaths.removeAll()
                            }
                        }
                        .buttonStyle(.bordered)

                        Button(role: .destructive) {
                            let paths = Array(store.selectedSpacePaths)
                            let current = store.spaceResult?.path
                            store.requestMoveToTrash(
                                title: store.t("Seçili Öğeler Kalıcı Silinsin mi?", "Permanently Delete Selected Items?"),
                                paths: paths,
                                estimatedBytes: store.selectedSpaceBytes
                            ) {
                                await store.scanSpace(path: current)
                            }
                        } label: {
                            Label(store.t("Seçilileri Sil (\(ByteFormat.string(store.selectedSpaceBytes)))", "Delete Selected (\(ByteFormat.string(store.selectedSpaceBytes)))"), systemImage: "trash.fill")
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.pink)
                        .transition(.scale.combined(with: .opacity))
                    }
                }
            }

            if store.isSpaceScanning {
                GlassCard {
                    ScanningRadarView(title: "Mapping directory sizes...", accent: CareModule.spaceLens.accentColor)
                }
            } else if let res = store.spaceResult {
                // Glossy Bubble Stage
                GlassCard(highlightColor: CareModule.spaceLens.accentColor) {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Label(res.path, systemImage: "folder.fill")
                                .font(.system(size: 12.5, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.88))
                            Spacer()
                            Text("\(ByteFormat.string(res.totalBytes)) · \(res.durationMs) ms")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .contentTransition(.numericText())
                                .foregroundStyle(CareModule.spaceLens.accentColor)
                        }

                        let top = Array(res.items.filter { $0.bytes > 0 }.prefix(8))
                        let maxB = max(1, top.first?.bytes ?? 1)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 16) {
                                ForEach(Array(top.enumerated()), id: \.element.id) { index, item in
                                    let ratio = sqrt(Double(item.bytes) / Double(maxB))
                                    let size = CGFloat(82 + ratio * 78)
                                    SpaceBubbleView(
                                        item: item,
                                        size: size,
                                        isSelected: store.selectedSpacePaths.contains(item.path),
                                        delay: Double(index) * 0.04,
                                        onTap: {
                                            if item.isDirectory {
                                                Task { await store.scanSpace(path: item.path) }
                                            } else {
                                                SafeFileOps.revealInFinder(item.path)
                                            }
                                        },
                                        onDelete: {
                                            store.requestMoveToTrash(
                                                title: "Permanently Delete \(item.name)?",
                                                paths: [item.path],
                                                estimatedBytes: item.bytes
                                            ) {
                                                await store.scanSpace(path: res.path)
                                            }
                                        }
                                    )
                                }
                            }
                            .padding(.vertical, 8)
                            .padding(.horizontal, 4)
                        }
                    }
                }

                // Detailed Breakdown Table
                GlassCard {
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(res.items) { item in
                                HStack(spacing: 12) {
                                    Toggle("", isOn: Binding(
                                        get: { store.selectedSpacePaths.contains(item.path) },
                                        set: { checked in
                                            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                                if checked { store.selectedSpacePaths.insert(item.path) }
                                                else { store.selectedSpacePaths.remove(item.path) }
                                            }
                                        }
                                    ))
                                    .labelsHidden()
                                    .disabled(!item.removable)

                                    Image(systemName: item.isDirectory ? "folder.fill" : "doc.fill")
                                        .foregroundStyle(item.isDirectory ? CareModule.spaceLens.accentColor : .white.opacity(0.65))

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.name)
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(.white)
                                        Text(item.isDirectory ? "\(item.fileCount)\(item.truncated ? "+" : "") files" : "File")
                                            .font(.system(size: 11))
                                            .foregroundStyle(.white.opacity(0.55))
                                    }

                                    Spacer()

                                    Text(String(format: "%.1f%%", item.sharePercent))
                                        .font(.system(size: 12, design: .monospaced))
                                        .foregroundStyle(.white.opacity(0.65))
                                        .frame(width: 52, alignment: .trailing)

                                    Text(ByteFormat.string(item.bytes))
                                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                                        .foregroundStyle(.white)
                                        .frame(width: 82, alignment: .trailing)

                                    HStack(spacing: 6) {
                                        if item.isDirectory {
                                            Button("Open") {
                                                Task { await store.scanSpace(path: item.path) }
                                            }
                                            .buttonStyle(.bordered)
                                            .controlSize(.small)
                                        }

                                        Button("Reveal") {
                                            SafeFileOps.revealInFinder(item.path)
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)

                                        if item.removable {
                                            Button(role: .destructive) {
                                                let current = res.path
                                                store.requestMoveToTrash(
                                                    title: "Permanently Delete \(item.name)?",
                                                    paths: [item.path],
                                                    estimatedBytes: item.bytes
                                                ) {
                                                    await store.scanSpace(path: current)
                                                }
                                            } label: {
                                                Label("Delete", systemImage: "trash")
                                            }
                                            .buttonStyle(.borderedProminent)
                                            .tint(.pink.opacity(0.85))
                                            .controlSize(.small)
                                        } else {
                                            Label("Protected", systemImage: "lock.fill")
                                                .font(.system(size: 11))
                                                .foregroundStyle(.white.opacity(0.45))
                                                .help("Protected top-level macOS folder. Click Open to delete files inside it.")
                                                .frame(width: 78)
                                        }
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
}

private struct SpaceBubbleView: View {
    let item: SpaceEntry
    let size: CGFloat
    let isSelected: Bool
    let delay: Double
    let onTap: () -> Void
    let onDelete: () -> Void

    @State private var hovering = false
    @State private var shown = false

    var body: some View {
        let tint = isSelected ? Color.pink : CareModule.spaceLens.accentColor
        Button(action: onTap) {
            VStack(spacing: 4) {
                Image(systemName: item.isDirectory ? "folder.fill" : "doc.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(tint)
                Text(item.name)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .padding(.horizontal, 10)
                Text(ByteFormat.string(item.bytes))
                    .font(.system(size: 10.5, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.78))
            }
            .frame(width: size, height: size)
            .background(
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [tint.opacity(hovering ? 0.36 : 0.22), tint.opacity(0.06)],
                                center: .topLeading,
                                startRadius: 4,
                                endRadius: size * 0.72
                            )
                        )
                    Circle()
                        .stroke(
                            LinearGradient(
                                colors: [.white.opacity(0.42), tint.opacity(0.55)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: isSelected ? 2.5 : 1.4
                        )
                }
            )
            .shadow(color: tint.opacity(hovering ? 0.42 : 0.16), radius: hovering ? 18 : 8, y: 4)
            .scaleEffect(shown ? (hovering ? 1.07 : 1.0) : 0.65)
            .opacity(shown ? 1.0 : 0.0)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: hovering)
        .onAppear {
            withAnimation(.spring(response: 0.48, dampingFraction: 0.74).delay(delay)) {
                shown = true
            }
        }
        .contextMenu {
            if item.isDirectory {
                Button("Open Folder", action: onTap)
            }
            Button("Reveal in Finder") {
                SafeFileOps.revealInFinder(item.path)
            }
            if item.removable {
                Divider()
                Button("Delete Permanently", role: .destructive, action: onDelete)
            }
        }
    }
}
