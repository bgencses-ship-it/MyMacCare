import SwiftUI

struct SmartCareView: View {
    @EnvironmentObject var store: AppStore
    @State private var breathe = false
    @State private var spinRadar = false
    @State private var orbHover = false
    @State private var appeared = false

    var body: some View {
        ScrollView {
            VStack(spacing: 26) {
                VStack(spacing: 8) {
                    Text(store.t("Akıllı Bakım", "Smart Care"))
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text(store.junkResult == nil && !store.isSmartScanning
                         ? store.t("Önbellekleri, iCloud'u, büyük dosyaları, güvenliği ve performansı tek tıkla tarayın.", "Scan junk, iCloud, large files, security, and performance in one pass.")
                         : store.smartStatusText)
                        .font(.system(size: 14))
                        .foregroundStyle(.white.opacity(0.75))
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 580)
                }
                .padding(.top, 26)

                // Living Scan Orb
                ZStack {
                    Circle()
                        .stroke(CareModule.smartCare.accentColor.opacity(store.isSmartScanning ? 0.55 : 0.16), lineWidth: 1.5)
                        .frame(width: 222, height: 222)
                        .scaleEffect(breathe ? 1.12 : 0.94)
                        .opacity(breathe ? 0.25 : 0.8)

                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [CareModule.smartCare.accentColor.opacity(0.32), .clear],
                                center: .center,
                                startRadius: 30,
                                endRadius: 118
                            )
                        )
                        .frame(width: 216, height: 216)
                        .scaleEffect(orbHover ? 1.08 : 1.0)

                    Circle()
                        .strokeBorder(
                            AngularGradient(
                                colors: [
                                    Color(red: 0.98, green: 0.42, blue: 0.72),
                                    Color(red: 0.48, green: 0.44, blue: 1.0),
                                    Color(red: 0.25, green: 0.80, blue: 0.98),
                                    Color(red: 0.98, green: 0.42, blue: 0.72)
                                ],
                                center: .center
                            ),
                            lineWidth: store.isSmartScanning ? 3.5 : 2.2
                        )
                        .frame(width: 170, height: 170)
                        .rotationEffect(.degrees(spinRadar ? 360 : 0))

                    Button {
                        Task { await store.runSmartScan() }
                    } label: {
                        VStack(spacing: 7) {
                            Image(systemName: store.isSmartScanning ? "rays" : "sparkles")
                                .font(.system(size: 30, weight: .semibold))
                                .symbolEffect(.pulse, isActive: store.isSmartScanning)
                                .rotationEffect(.degrees(store.isSmartScanning && spinRadar ? 180 : 0))
                            Text(store.isSmartScanning ? store.t("Taranıyor...", "Scanning...") : store.t("Tara", "Scan"))
                                .font(.system(size: 19, weight: .bold, design: .rounded))
                        }
                        .foregroundStyle(.white)
                        .frame(width: 150, height: 150)
                        .background(
                            ZStack {
                                Circle()
                                    .fill(
                                        LinearGradient(
                                            colors: [Color(red: 0.94, green: 0.24, blue: 0.62), Color(red: 0.42, green: 0.30, blue: 0.94)],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                Circle()
                                    .stroke(.white.opacity(0.32), lineWidth: 1)
                            }
                        )
                        .shadow(color: CareModule.smartCare.accentColor.opacity(orbHover ? 0.65 : 0.42), radius: orbHover ? 30 : 20, y: 8)
                        .scaleEffect(orbHover ? 1.045 : 1.0)
                    }
                    .buttonStyle(.plain)
                    .disabled(store.isSmartScanning)
                    .onHover { orbHover = $0 }
                    .animation(.spring(response: 0.28, dampingFraction: 0.7), value: orbHover)
                }
                .onAppear {
                    withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
                        breathe = true
                    }
                    withAnimation(.linear(duration: 6.0).repeatForever(autoreverses: false)) {
                        spinRadar = true
                    }
                    withAnimation(.spring(response: 0.55, dampingFraction: 0.82)) {
                        appeared = true
                    }
                }

                // 4 Animated Summary Tiles
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
                    smartTile(
                        module: .cleanup,
                        title: store.t("Sistem Temizliği", "Cleanup"),
                        metric: store.junkResult.map { ByteFormat.string($0.reclaimableBytes) } ?? store.t("Hazır", "Ready"),
                        detail: store.junkResult.map { store.t("\($0.allItems.count) öğe bulundu", "\($0.allItems.count) items found") } ?? store.t("Önbellek, log ve geliştirici artıkları", "User caches, logs & dev junk"),
                        delay: 0.02
                    )
                    smartTile(
                        module: .largeFiles,
                        title: store.t("Büyük ve Eski Dosyalar", "Large & Old Files"),
                        metric: store.largeFilesResult.map { ByteFormat.string($0.totalBytes) } ?? store.t("Hazır", "Ready"),
                        detail: store.largeFilesResult.map { store.t("\($0.items.count) büyük dosya · \($0.oldCount) eski", "\($0.items.count) large files · \($0.oldCount) old") } ?? store.t("25 MB üzeri video, arşiv ve unutulanlar", "Videos, archives & old files 25 MB+"),
                        delay: 0.07
                    )
                    smartTile(
                        module: .performance,
                        title: store.t("Performans & RAM", "Performance & RAM"),
                        metric: store.health.map { "\($0.healthScore) / 100" } ?? "—",
                        detail: store.health.map {
                            String(format: "CPU %.0f%% · RAM %.0f%%", $0.cpuUsagePercent, $0.ramUsedPercent)
                        } ?? store.t("Canlı CPU, RAM ve Ağ hızı", "Live CPU, RAM & Network"),
                        delay: 0.12
                    )
                    smartTile(
                        module: .cloudCleanup,
                        title: store.t("iCloud Temizliği", "iCloud Drive"),
                        metric: store.cloudResult.map { ByteFormat.string($0.totalLocalBytes) } ?? store.t("İncele", "Inspect"),
                        detail: store.cloudResult.map { store.t("\($0.downloadedCount) yerel · \($0.cloudOnlyCount) bulutta", "\($0.downloadedCount) local · \($0.cloudOnlyCount) cloud-only") } ?? store.t("Yerel kopyaları kaldır veya bulutu temizle", "Unsync local copies or clean iCloud"),
                        delay: 0.17
                    )
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 28)
            }
        }
    }

    private func smartTile(module: CareModule, title: String, metric: String, detail: String, delay: Double) -> some View {
        Button {
            withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                store.selectedModule = module
            }
        } label: {
            GlassCard(highlightColor: module.accentColor) {
                HStack(spacing: 14) {
                    Image(systemName: module.symbol)
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(module.accentColor)
                        .frame(width: 46, height: 46)
                        .background(module.accentColor.opacity(0.16), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .stroke(module.accentColor.opacity(0.32), lineWidth: 1)
                        )

                    VStack(alignment: .leading, spacing: 3) {
                        Text(title)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.68))
                        Text(metric)
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .contentTransition(.numericText())
                            .foregroundStyle(.white)
                        Text(detail)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.white.opacity(0.58))
                            .lineLimit(1)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white.opacity(0.38))
                }
            }
            .hoverLift(accent: module.accentColor)
        }
        .buttonStyle(.plain)
        .opacity(appeared ? 1 : 0)
        .offset(y: appeared ? 0 : 12)
        .animation(.spring(response: 0.5, dampingFraction: 0.8).delay(delay), value: appeared)
    }
}
