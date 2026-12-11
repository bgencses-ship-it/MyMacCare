import SwiftUI
import AppKit

struct MenuBarPopoverView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.openWindow) private var openWindow
    @State private var consumerTab = 0 // 0 = CPU, 1 = Memory

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.12, green: 0.08, blue: 0.22),
                    Color(red: 0.07, green: 0.07, blue: 0.14)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [Color(red: 0.92, green: 0.28, blue: 0.60).opacity(0.24), .clear],
                center: .topTrailing,
                startRadius: 10,
                endRadius: 240
            )
            RadialGradient(
                colors: [Color(red: 0.24, green: 0.74, blue: 0.95).opacity(0.14), .clear],
                center: .bottomLeading,
                startRadius: 10,
                endRadius: 220
            )

            VStack(spacing: 12) {
                headerBar

                if let h = store.health {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                        storageCard(h)
                        protectionCard
                        memoryCard(h)
                        cpuCard(h)
                        networkCard(h)
                        batteryCard(h)
                    }

                    topConsumersCard(h)
                    autoCleanBar
                } else {
                    HStack {
                        Spacer()
                        ProgressView(store.t("Sistem verileri okunuyor...", "Reading macOS telemetry..."))
                            .tint(.white)
                            .padding(.vertical, 36)
                        Spacer()
                    }
                }

                footerBar
            }
            .padding(14)
        }
        .frame(width: 374)
        .preferredColorScheme(.dark)
        .onAppear {
            store.refreshHealth()
            MyMyMyMacCareAppDelegate.shared?.openMainWindowHandler = { [openWindow] in
                openWindow(id: "main")
            }
        }
    }

    // MARK: - Header
    private var headerBar: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.96, green: 0.26, blue: 0.60), Color(red: 0.46, green: 0.34, blue: 0.96)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Image(systemName: "sparkles")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
            }
            .frame(width: 32, height: 32)
            .shadow(color: Color.pink.opacity(0.4), radius: 8, y: 2)

            VStack(alignment: .leading, spacing: 1) {
                Text("MyMacCare")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                if let h = store.health {
                    Text(store.t("\(h.hostname) · Çalışma \(h.uptimeHours) sa", "\(h.hostname) · Uptime \(h.uptimeHours)h"))
                        .font(.system(size: 10.5))
                        .foregroundStyle(.white.opacity(0.6))
                        .lineLimit(1)
                }
            }

            Spacer()

            if let h = store.health {
                HStack(spacing: 7) {
                    VStack(alignment: .trailing, spacing: 0) {
                        Text(store.t("Sağlık", "Health"))
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.55))
                        Text(h.healthScore >= 80 ? store.t("İyi", "Good") : store.t("Orta", "Fair"))
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(h.healthScore >= 80 ? Color(red: 0.28, green: 0.90, blue: 0.66) : .orange)
                    }
                    ZStack {
                        Circle()
                            .stroke(.white.opacity(0.12), lineWidth: 3)
                        Circle()
                            .trim(from: 0, to: CGFloat(h.healthScore) / 100.0)
                            .stroke(
                                LinearGradient(
                                    colors: [Color(red: 0.20, green: 0.88, blue: 0.64), Color(red: 0.25, green: 0.78, blue: 0.98)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                style: StrokeStyle(lineWidth: 3, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                        Text("\(h.healthScore)")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                    }
                    .frame(width: 30, height: 30)
                }
            }
        }
    }

    // MARK: - 6 Monitor Cards
    private func storageCard(_ h: HealthSnapshot) -> some View {
        menuTile(
            icon: "internaldrive.fill",
            iconColor: Color(red: 0.25, green: 0.78, blue: 0.98),
            title: "Macintosh HD",
            action: { openModule(.spaceLens) }
        ) {
            VStack(alignment: .leading, spacing: 5) {
                Text(ByteFormat.string(h.diskAvailableBytes))
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text(store.t("Boş / \(ByteFormat.string(h.diskTotalBytes))", "Available of \(ByteFormat.string(h.diskTotalBytes))"))
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.6))
                    .lineLimit(1)
                miniBar(fraction: h.diskUsedPercent / 100.0, colors: [Color(red: 0.22, green: 0.78, blue: 0.98), Color(red: 0.48, green: 0.46, blue: 0.98)])
            }
        }
    }

    private var protectionCard: some View {
        let ok = store.hasFullDiskAccess && (store.persistenceResult?.reviewCount ?? 0) == 0
        let accent: Color = ok ? Color(red: 0.22, green: 0.88, blue: 0.64) : Color(red: 0.98, green: 0.68, blue: 0.24)
        return menuTile(
            icon: ok ? "checkmark.shield.fill" : "exclamationmark.shield.fill",
            iconColor: accent,
            title: store.t("Koruma", "Protection"),
            action: { openModule(.protection) }
        ) {
            VStack(alignment: .leading, spacing: 5) {
                Text(ok ? store.t("Korunuyor", "Protected") : (store.hasFullDiskAccess ? store.t("İncele", "Check Items") : store.t("İzin Gerekli", "Grant FDA")))
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(accent)
                Text(store.hasFullDiskAccess ? store.t("Tam Disk Erişimi aktif", "Full Disk Access active") : store.t("Tam Disk Erişimi gerekli", "Full Disk Access needed"))
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.62))
                    .lineLimit(1)
                Text(store.persistenceResult.map { store.t("\($0.items.count) öğe denetlendi", "\($0.items.count) items audited") } ?? store.t("Denetlemek için tıkla", "Tap to audit macOS"))
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.5))
            }
        }
    }

    // Memory Card with 1-click "Boşalt / Free Up" button
    private func memoryCard(_ h: HealthSnapshot) -> some View {
        let freeBytes = h.ramTotalBytes > h.ramUsedBytes ? h.ramTotalBytes - h.ramUsedBytes : 0
        return VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Image(systemName: "memorychip.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color(red: 0.72, green: 0.46, blue: 0.98))
                Text(store.t("Bellek", "Memory"))
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.8))
                Spacer()
                Button {
                    Task { await store.freeUpRAM(deepAdminPurge: false) }
                } label: {
                    Text(store.isFreeingRAM ? "..." : store.t("Boşalt", "Free Up"))
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(Color(red: 0.66, green: 0.40, blue: 0.98).opacity(0.75), in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(store.isFreeingRAM)
            }

            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(ByteFormat.string(freeBytes))
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .contentTransition(.numericText())
                        .foregroundStyle(.white)
                    Text(store.t("boş", "free"))
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.55))
                }
                Text(store.t("Kullanılan %\(Int(h.ramUsedPercent)) · \(ByteFormat.string(h.ramTotalBytes))", "Used \(Int(h.ramUsedPercent))% · \(ByteFormat.string(h.ramTotalBytes))"))
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.6))
                    .lineLimit(1)
                miniBar(fraction: h.ramUsedPercent / 100.0, colors: [Color(red: 0.66, green: 0.40, blue: 0.98), Color(red: 0.94, green: 0.34, blue: 0.66)])
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity, minHeight: 92, alignment: .topLeading)
        .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .stroke(.white.opacity(0.11), lineWidth: 1)
        )
    }

    private func cpuCard(_ h: HealthSnapshot) -> some View {
        menuTile(
            icon: "cpu.fill",
            iconColor: Color(red: 0.40, green: 0.62, blue: 1.0),
            title: "CPU",
            action: { openModule(.performance) }
        ) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text(String(format: "%.0f%%", h.cpuUsagePercent))
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Spacer()
                    Text(store.t("\(h.cpuCores) çekirdek", "\(h.cpuCores) cores"))
                        .font(.system(size: 9.5))
                        .foregroundStyle(.white.opacity(0.55))
                }
                MiniSparkline(values: store.cpuHistory.isEmpty ? [h.cpuUsagePercent] : store.cpuHistory)
                    .frame(height: 22)
            }
        }
    }

    private func networkCard(_ h: HealthSnapshot) -> some View {
        menuTile(
            icon: "wifi",
            iconColor: Color(red: 0.96, green: 0.40, blue: 0.64),
            title: store.t("Ağ Hızı", "Network"),
            action: { openModule(.performance) }
        ) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.down")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(Color(red: 0.25, green: 0.85, blue: 0.72))
                    Text(ByteFormat.speed(h.downloadBytesPerSec))
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                }
                HStack(spacing: 4) {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(Color(red: 0.96, green: 0.45, blue: 0.66))
                    Text(ByteFormat.speed(h.uploadBytesPerSec))
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.8))
                }
            }
        }
    }

    private func batteryCard(_ h: HealthSnapshot) -> some View {
        let pct = h.batteryPercent ?? 100
        return menuTile(
            icon: h.batteryPresent ? "battery.75percent" : "powerplug.fill",
            iconColor: Color(red: 0.26, green: 0.88, blue: 0.56),
            title: store.t("Pil", "Battery"),
            action: { openModule(.performance) }
        ) {
            VStack(alignment: .leading, spacing: 5) {
                Text(h.batteryPresent ? "\(pct)%" : store.t("Güç Kaynağı", "AC Power"))
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text(h.batteryState)
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.6))
                    .lineLimit(1)
                miniBar(fraction: Double(pct) / 100.0, colors: [Color(red: 0.20, green: 0.86, blue: 0.56), Color(red: 0.48, green: 0.94, blue: 0.44)])
            }
        }
    }

    // MARK: - Top Consumers Card
    private func topConsumersCard(_ h: HealthSnapshot) -> some View {
        let list = consumerTab == 0 ? Array(h.topCPU.prefix(4)) : Array(h.topMemory.prefix(4))
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(store.t("En Çok Kaynak Kullananlar", "Top Consumers"))
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.75))
                Spacer()
                HStack(spacing: 3) {
                    tabPill("CPU", selected: consumerTab == 0) { consumerTab = 0 }
                    tabPill("RAM", selected: consumerTab == 1) { consumerTab = 1 }
                }
                .padding(2)
                .background(.white.opacity(0.08), in: Capsule())
            }

            VStack(spacing: 6) {
                ForEach(list) { proc in
                    HStack(spacing: 8) {
                        Image(nsImage: iconForProcess(proc))
                            .resizable()
                            .frame(width: 16, height: 16)
                        Text(proc.name)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.92))
                            .lineLimit(1)
                        Spacer()
                        Text(consumerTab == 0 ? String(format: "%.1f%%", proc.cpuPercent) : ByteFormat.string(proc.rssBytes))
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(consumerTab == 0 ? Color(red: 0.45, green: 0.72, blue: 1.0) : Color(red: 0.80, green: 0.56, blue: 1.0))
                    }
                }
            }
        }
        .padding(11)
        .background(.white.opacity(0.065), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .stroke(.white.opacity(0.1), lineWidth: 1)
        )
    }

    // MARK: - Auto-Clean Status Strip
    private var autoCleanBar: some View {
        Button {
            openModule(.cleanup)
            store.showAutoCleanSheet = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "clock.arrow.2.circlepath")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(store.autoCleanEnabled ? Color(red: 0.96, green: 0.36, blue: 0.64) : .white.opacity(0.6))
                Text(store.autoCleanEnabled
                     ? store.t("Otomatik Temizlik: \(store.autoCleanInterval.localizedTitle(store.language))", "Auto-Clean: \(store.autoCleanInterval.localizedTitle(store.language))")
                     : store.t("Otomatik Temizlik: Kapalı", "Auto-Clean: Off"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.88))
                Spacer()
                Text(store.autoCleanEnabled ? store.t("Ayarla", "Configure") : store.t("Zamanla", "Set Schedule"))
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.55))
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(store.autoCleanEnabled ? Color.pink.opacity(0.32) : .white.opacity(0.09), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Footer
    private var footerBar: some View {
        HStack(spacing: 8) {
            Button {
                openModule(store.selectedModule)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "macwindow")
                        .font(.system(size: 11.5, weight: .semibold))
                    Text(store.t("MyMacCare'i Aç", "Open MyMacCare"))
                        .font(.system(size: 12.5, weight: .semibold))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(
                    LinearGradient(
                        colors: [Color(red: 0.92, green: 0.28, blue: 0.62), Color(red: 0.46, green: 0.34, blue: 0.95)],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                )
            }
            .buttonStyle(.plain)

            Button {
                openModule(.smartCare)
                Task { await store.runSmartScan() }
            } label: {
                Image(systemName: "sparkles")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 32)
                    .background(.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)
            .help(store.t("Akıllı Tarama Başlat", "Run Smart Scan"))

            Button {
                NSApp.terminate(nil)
            } label: {
                Image(systemName: "power")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.75))
                    .frame(width: 34, height: 32)
                    .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)
            .help(store.t("MyMacCare'den Çık", "Quit MyMacCare"))
        }
    }

    // MARK: - Helpers
    private func menuTile<Content: View>(
        icon: String,
        iconColor: Color,
        title: String,
        action: @escaping () -> Void,
        @ViewBuilder content: () -> Content
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: icon)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(iconColor)
                    Text(title)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.8))
                    Spacer()
                }
                content()
            }
            .padding(11)
            .frame(maxWidth: .infinity, minHeight: 92, alignment: .topLeading)
            .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .stroke(.white.opacity(0.11), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func miniBar(fraction: Double, colors: [Color]) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.12))
                Capsule()
                    .fill(LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(5, geo.size.width * min(1.0, max(0.0, fraction))))
            }
        }
        .frame(height: 5)
    }

    private func tabPill(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(selected ? .white : .white.opacity(0.6))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(selected ? Color.white.opacity(0.18) : .clear, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func iconForProcess(_ proc: ProcessSample) -> NSImage {
        if let appRange = proc.command.range(of: ".app") {
            let appPath = String(proc.command[..<appRange.upperBound])
            if FileManager.default.fileExists(atPath: appPath) {
                return NSWorkspace.shared.icon(forFile: appPath)
            }
        }
        return NSWorkspace.shared.icon(forFile: "/bin/zsh")
    }

    private func openModule(_ module: CareModule) {
        store.selectedModule = module
        MyMyMyMacCareAppDelegate.shared?.showInDockAndActivate()
        openWindow(id: "main")
        DispatchQueue.main.async {
            NSApp.activate(ignoringOtherApps: true)
            if let win = NSApp.windows.first(where: { $0.canBecomeMain && !($0 is NSPanel) }) {
                win.makeKeyAndOrderFront(nil)
            }
        }
    }
}

struct MiniSparkline: View {
    let values: [Double]

    var body: some View {
        GeometryReader { geo in
            let pts = values.count == 1 ? [values[0], values[0]] : values
            let maxVal = max(25.0, pts.max() ?? 100.0)
            let stepX = geo.size.width / CGFloat(max(1, pts.count - 1))

            ZStack {
                Path { path in
                    for (idx, val) in pts.enumerated() {
                        let x = CGFloat(idx) * stepX
                        let y = geo.size.height * (1.0 - CGFloat(min(1.0, max(0.0, val / maxVal))))
                        if idx == 0 { path.move(to: CGPoint(x: x, y: y)) }
                        else { path.addLine(to: CGPoint(x: x, y: y)) }
                    }
                    path.addLine(to: CGPoint(x: geo.size.width, y: geo.size.height))
                    path.addLine(to: CGPoint(x: 0, y: geo.size.height))
                    path.closeSubpath()
                }
                .fill(
                    LinearGradient(
                        colors: [Color(red: 0.35, green: 0.65, blue: 1.0).opacity(0.35), .clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                Path { path in
                    for (idx, val) in pts.enumerated() {
                        let x = CGFloat(idx) * stepX
                        let y = geo.size.height * (1.0 - CGFloat(min(1.0, max(0.0, val / maxVal))))
                        if idx == 0 { path.move(to: CGPoint(x: x, y: y)) }
                        else { path.addLine(to: CGPoint(x: x, y: y)) }
                    }
                }
                .stroke(
                    LinearGradient(
                        colors: [Color(red: 0.30, green: 0.78, blue: 1.0), Color(red: 0.65, green: 0.50, blue: 1.0)],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round)
                )
            }
        }
    }
}
