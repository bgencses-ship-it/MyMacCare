import SwiftUI

struct HealthPerformanceView: View {
    @EnvironmentObject var store: AppStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(store.t("Performans, RAM ve Sağlık İzleyici", "Performance, RAM & Health Monitor"))
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        if let h = store.health {
                            Text(store.t(
                                "\(h.hostname) · \(h.osVersion) · \(h.totalProcesses) süreç · Çalışma \(h.uptimeHours) sa",
                                "\(h.hostname) · \(h.osVersion) · \(h.totalProcesses) processes · Uptime \(h.uptimeHours)h"
                            ))
                            .font(.system(size: 13))
                            .foregroundStyle(.white.opacity(0.68))
                        }
                    }
                    Spacer()
                    HStack(spacing: 8) {
                        Button {
                            Task { await store.freeUpRAM(deepAdminPurge: false) }
                        } label: {
                            Label(
                                store.isFreeingRAM ? store.t("Boşaltılıyor...", "Freeing...") : store.t("RAM Boşalt", "Free Up RAM"),
                                systemImage: "memorychip"
                            )
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Color(red: 0.66, green: 0.40, blue: 0.98))
                        .disabled(store.isFreeingRAM)

                        Button {
                            Task { await store.freeUpRAM(deepAdminPurge: true) }
                        } label: {
                            Label(store.t("Derin Purge (Yönetici)", "Deep Purge (Admin)"), systemImage: "bolt.shield.fill")
                        }
                        .buttonStyle(.bordered)
                        .disabled(store.isFreeingRAM)
                        .help(store.t("macOS /usr/sbin/purge ile çekirdek disk önbelleğini temizler (şifre ister)", "Runs macOS /usr/sbin/purge with admin prompt"))

                        Button {
                            store.refreshHealth()
                        } label: {
                            Label(store.t("Yenile", "Refresh"), systemImage: "arrow.clockwise")
                        }
                        .buttonStyle(.bordered)
                    }
                }

                if let msg = store.ramFreeMessage {
                    GlassCard(highlightColor: Color(red: 0.68, green: 0.44, blue: 0.98)) {
                        HStack {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                            Text(msg)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.white)
                            Spacer()
                            Button(store.t("Kapat", "Dismiss")) {
                                withAnimation { store.ramFreeMessage = nil }
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(.white.opacity(0.6))
                        }
                    }
                    .transition(.move(edge: .top).combined(with: .opacity))
                }

                if let h = store.health {
                    LazyVGrid(
                        columns: [
                            GridItem(.flexible(), spacing: 12),
                            GridItem(.flexible(), spacing: 12),
                            GridItem(.flexible(), spacing: 12),
                            GridItem(.flexible(), spacing: 12)
                        ],
                        spacing: 12
                    ) {
                        ringGaugeCard(
                            title: store.t("CPU Yükü", "CPU Load"),
                            centerText: String(format: "%.0f%%", h.cpuUsagePercent),
                            subtitle: store.t("\(h.cpuCores) çekirdek", "\(h.cpuCores) logical cores"),
                            progress: h.cpuUsagePercent / 100.0,
                            colors: [Color(red: 0.30, green: 0.72, blue: 1.0), Color(red: 0.48, green: 0.42, blue: 1.0)]
                        )
                        ringGaugeCard(
                            title: store.t("Bellek (RAM)", "Memory (RAM)"),
                            centerText: String(format: "%.0f%%", h.ramUsedPercent),
                            subtitle: "\(ByteFormat.string(h.ramUsedBytes)) / \(ByteFormat.string(h.ramTotalBytes))",
                            progress: h.ramUsedPercent / 100.0,
                            colors: [Color(red: 0.68, green: 0.42, blue: 0.98), Color(red: 0.96, green: 0.34, blue: 0.66)]
                        )
                        ringGaugeCard(
                            title: "Macintosh HD",
                            centerText: String(format: "%.0f%%", h.diskUsedPercent),
                            subtitle: "\(ByteFormat.string(h.diskAvailableBytes)) \(store.t("boş", "free"))",
                            progress: h.diskUsedPercent / 100.0,
                            colors: [Color(red: 0.22, green: 0.80, blue: 0.96), Color(red: 0.28, green: 0.56, blue: 1.0)]
                        )
                        ringGaugeCard(
                            title: store.t("Pil / Güç", "Battery"),
                            centerText: h.batteryPresent ? "\(h.batteryPercent ?? 0)%" : "AC",
                            subtitle: h.batteryState,
                            progress: Double(h.batteryPercent ?? 100) / 100.0,
                            colors: [Color(red: 0.20, green: 0.88, blue: 0.56), Color(red: 0.48, green: 0.94, blue: 0.44)]
                        )
                    }

                    HStack(spacing: 12) {
                        GlassCard(highlightColor: Color(red: 0.35, green: 0.70, blue: 1.0)) {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Label(store.t("Canlı CPU Aktivitesi", "Live CPU Activity"), systemImage: "waveform.path.ecg")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(.white.opacity(0.85))
                                    Spacer()
                                    Text(String(format: "%.1f%%", h.cpuUsagePercent))
                                        .font(.system(size: 14, weight: .bold, design: .rounded))
                                        .contentTransition(.numericText())
                                        .foregroundStyle(Color(red: 0.40, green: 0.78, blue: 1.0))
                                }
                                MiniSparkline(values: store.cpuHistory.isEmpty ? [h.cpuUsagePercent] : store.cpuHistory)
                                    .frame(height: 52)
                            }
                        }

                        GlassCard(highlightColor: Color(red: 0.96, green: 0.40, blue: 0.64)) {
                            VStack(alignment: .leading, spacing: 10) {
                                Label(store.t("Canlı Ağ Hızı", "Live Network Throughput"), systemImage: "wifi")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(.white.opacity(0.85))
                                HStack(spacing: 22) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Label(store.t("İndirme", "Download"), systemImage: "arrow.down.circle.fill")
                                            .font(.system(size: 11))
                                            .foregroundStyle(Color(red: 0.25, green: 0.88, blue: 0.70))
                                        Text(ByteFormat.speed(h.downloadBytesPerSec))
                                            .font(.system(size: 18, weight: .bold, design: .rounded))
                                            .contentTransition(.numericText())
                                            .foregroundStyle(.white)
                                    }
                                    VStack(alignment: .leading, spacing: 2) {
                                        Label(store.t("Yükleme", "Upload"), systemImage: "arrow.up.circle.fill")
                                            .font(.system(size: 11))
                                            .foregroundStyle(Color(red: 0.96, green: 0.42, blue: 0.66))
                                        Text(ByteFormat.speed(h.uploadBytesPerSec))
                                            .font(.system(size: 18, weight: .bold, design: .rounded))
                                            .contentTransition(.numericText())
                                            .foregroundStyle(.white)
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(maxWidth: 320)
                    }

                    HStack(alignment: .top, spacing: 14) {
                        processCard(title: store.t("En Çok CPU Kullananlar", "Top CPU Consumers"), processes: h.topCPU)
                        processCard(title: store.t("En Çok RAM Kullananlar", "Top Memory Consumers"), processes: h.topMemory)
                    }
                } else {
                    GlassCard {
                        ScanningRadarView(
                            title: store.t("Mach & IOKit sistem verileri okunuyor...", "Sampling native Mach & IOKit telemetry..."),
                            accent: CareModule.performance.accentColor
                        )
                    }
                }
            }
            .padding(24)
        }
    }

    private func ringGaugeCard(title: String, centerText: String, subtitle: String, progress: Double, colors: [Color]) -> some View {
        GlassCard(highlightColor: colors.first ?? .white) {
            VStack(spacing: 10) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.72))

                ZStack {
                    AnimatedRingGauge(progress: progress, lineWidth: 7, colors: colors)
                        .frame(width: 78, height: 78)
                    Text(centerText)
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .contentTransition(.numericText())
                        .foregroundStyle(.white)
                }

                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.62))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
        }
        .hoverLift(accent: colors.first ?? .white)
    }

    private func processCard(title: String, processes: [ProcessSample]) -> some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Divider().opacity(0.15)
                ForEach(processes) { proc in
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(proc.name)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Text("PID \(proc.pid)")
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.48))
                        }
                        Spacer()
                        Text(String(format: "%.1f%%", proc.cpuPercent))
                            .font(.system(size: 12, design: .monospaced))
                            .contentTransition(.numericText())
                            .foregroundStyle(.cyan)
                            .frame(width: 52, alignment: .trailing)
                        Text(ByteFormat.string(proc.rssBytes))
                            .font(.system(size: 12, design: .monospaced))
                            .contentTransition(.numericText())
                            .foregroundStyle(.white.opacity(0.85))
                            .frame(width: 72, alignment: .trailing)
                    }
                    .padding(.vertical, 4)
                    .hoverRow()
                }
            }
        }
    }
}
