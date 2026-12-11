import SwiftUI

struct MainWindowView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.openWindow) private var openWindow
    @Namespace private var sidebarNamespace

    var body: some View {
        ZStack {
            LiveAmbientBackground(module: store.selectedModule)
                .ignoresSafeArea()

            HStack(spacing: 0) {
                sidebar
                Rectangle()
                    .fill(.white.opacity(0.08))
                    .frame(width: 1)
                    .ignoresSafeArea()
                detailContent
            }
        }
        .onAppear {
            MyMyMyMacCareAppDelegate.shared?.openMainWindowHandler = { [openWindow] in
                openWindow(id: "main")
            }
        }
        .sheet(item: $store.pendingTrash) { request in
            TrashConfirmSheet(request: request)
                .environmentObject(store)
        }
        .sheet(isPresented: $store.showFDASheet) {
            FullDiskAccessSheet()
                .environmentObject(store)
        }
        .sheet(isPresented: $store.showAutoCleanSheet) {
            AutoCleanSheet()
                .environmentObject(store)
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 11) {
            Spacer().frame(height: 18)

            // Brand Header + TR/EN Language Switcher
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(red: 0.96, green: 0.28, blue: 0.62), Color(red: 0.45, green: 0.34, blue: 0.96)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    Image(systemName: "sparkles")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                }
                .frame(width: 34, height: 34)
                .shadow(color: Color.pink.opacity(0.4), radius: 10, y: 3)

                VStack(alignment: .leading, spacing: 1) {
                    Text("MyMacCare")
                        .font(.system(size: 14.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                    Text(store.t("Native macOS Paketi", "Native macOS Suite"))
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.58))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }

                Spacer(minLength: 4)

                // Sleek TR / EN Toggle
                HStack(spacing: 1) {
                    ForEach(AppLanguage.allCases) { lang in
                        Button {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                store.language = lang
                            }
                        } label: {
                            Text(lang.label)
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(store.language == lang ? .white : .white.opacity(0.55))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 3)
                                .background(store.language == lang ? Color.white.opacity(0.22) : .clear, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .fixedSize()
                .padding(2)
                .background(.white.opacity(0.08), in: Capsule())
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 4)

            // Animated Sidebar Navigation
            VStack(spacing: 3) {
                ForEach(CareModule.allCases) { module in
                    SidebarModuleRow(
                        module: module,
                        title: module.localizedTitle(store.language),
                        isSelected: store.selectedModule == module,
                        namespace: sidebarNamespace
                    ) {
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.80)) {
                            store.selectedModule = module
                        }
                        triggerInitialScanIfNeeded(module)
                    }
                }
            }

            Spacer()

            // Background Auto-Clean Schedule Button
            Button {
                store.showAutoCleanSheet = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "clock.arrow.2.circlepath")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(store.autoCleanEnabled ? Color(red: 0.96, green: 0.36, blue: 0.64) : .white.opacity(0.65))
                    VStack(alignment: .leading, spacing: 1) {
                        Text(store.t("Otomatik Temizlik", "Auto-Clean"))
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.white)
                        Text(store.autoCleanEnabled
                             ? store.t("Aktif · \(store.autoCleanInterval.localizedTitle(store.language))", "Active · \(store.autoCleanInterval.localizedTitle(store.language))")
                             : store.t("Kapalı · Zamanla", "Off · Click to schedule"))
                            .font(.system(size: 10))
                            .foregroundStyle(store.autoCleanEnabled ? Color(red: 0.98, green: 0.56, blue: 0.78) : .white.opacity(0.55))
                    }
                    Spacer()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7.5)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(store.autoCleanEnabled ? Color.pink.opacity(0.14) : Color.white.opacity(0.06))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(store.autoCleanEnabled ? Color.pink.opacity(0.38) : Color.white.opacity(0.10), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)

            // Full Disk Access Pill
            Button {
                if store.hasFullDiskAccess {
                    FullDiskAccessHelper.openFullDiskAccessSettings()
                } else {
                    store.showFDASheet = true
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: store.hasFullDiskAccess ? "checkmark.shield.fill" : "exclamationmark.shield.fill")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(store.hasFullDiskAccess ? .green : .orange)
                        .symbolEffect(.pulse, isActive: !store.hasFullDiskAccess)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(store.t("Tam Disk Erişimi", "Full Disk Access"))
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.white)
                        Text(store.hasFullDiskAccess
                             ? store.t("Aktif ve Doğrulandı", "Active & Verified")
                             : store.t("Tam tarama için gerekli", "Required for full scan"))
                            .font(.system(size: 10))
                            .foregroundStyle(store.hasFullDiskAccess ? .green.opacity(0.9) : .orange.opacity(0.95))
                    }
                    Spacer()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7.5)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(store.hasFullDiskAccess ? Color.green.opacity(0.11) : Color.orange.opacity(0.16))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(store.hasFullDiskAccess ? Color.green.opacity(0.32) : Color.orange.opacity(0.45), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)

            // Live Telemetry Mini Card
            if let h = store.health {
                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Text(store.t("Canlı Sistem", "Live Telemetry"))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.6))
                        Spacer()
                        Text("\(h.healthScore)/100")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .contentTransition(.numericText())
                            .foregroundStyle(h.healthScore >= 80 ? .green : .orange)
                    }
                    miniGauge(label: "CPU", value: String(format: "%.0f%%", h.cpuUsagePercent), fraction: h.cpuUsagePercent / 100.0, color: .blue)
                    miniGauge(label: "RAM", value: String(format: "%.0f%%", h.ramUsedPercent), fraction: h.ramUsedPercent / 100.0, color: .purple)
                    miniGauge(label: "Disk", value: ByteFormat.string(h.diskAvailableBytes) + " " + store.t("boş", "free"), fraction: h.diskUsedPercent / 100.0, color: .cyan)
                }
                .padding(11)
                .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(.white.opacity(0.10), lineWidth: 1)
                )
            }
        }
        .padding(.horizontal, 13)
        .padding(.bottom, 14)
        .frame(width: 248)
        .background(.ultraThinMaterial.opacity(0.48))
    }

    private func miniGauge(label: String, value: String, fraction: Double, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(label).font(.system(size: 10.5)).foregroundStyle(.white.opacity(0.65))
                Spacer()
                Text(value)
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .contentTransition(.numericText())
                    .foregroundStyle(.white.opacity(0.9))
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.10))
                    Capsule()
                        .fill(color)
                        .frame(width: max(4, geo.size.width * min(1, max(0, fraction))))
                        .animation(.spring(response: 0.45, dampingFraction: 0.82), value: fraction)
                }
            }
            .frame(height: 4)
        }
    }

    @ViewBuilder
    private var detailContent: some View {
        ZStack {
            switch store.selectedModule {
            case .smartCare:
                SmartCareView()
                    .id(CareModule.smartCare)
                    .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 8)), removal: .opacity))
            case .cleanup:
                CleanupView()
                    .id(CareModule.cleanup)
                    .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 8)), removal: .opacity))
            case .cloudCleanup:
                CloudCleanupView()
                    .id(CareModule.cloudCleanup)
                    .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 8)), removal: .opacity))
            case .largeFiles:
                LargeFilesView()
                    .id(CareModule.largeFiles)
                    .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 8)), removal: .opacity))
            case .protection:
                ProtectionView()
                    .id(CareModule.protection)
                    .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 8)), removal: .opacity))
            case .performance:
                HealthPerformanceView()
                    .id(CareModule.performance)
                    .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 8)), removal: .opacity))
            case .spaceLens:
                SpaceLensView()
                    .id(CareModule.spaceLens)
                    .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 8)), removal: .opacity))
            case .applications:
                ApplicationsView()
                    .id(CareModule.applications)
                    .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 8)), removal: .opacity))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(.spring(response: 0.34, dampingFraction: 0.84), value: store.selectedModule)
    }

    private func triggerInitialScanIfNeeded(_ module: CareModule) {
        switch module {
        case .cleanup where store.junkResult == nil && !store.isJunkScanning:
            Task { await store.scanJunk() }
        case .cloudCleanup where store.cloudResult == nil && !store.isCloudScanning:
            Task { await store.scanCloud() }
        case .largeFiles where store.largeFilesResult == nil && !store.isLargeFilesScanning:
            Task { await store.scanLargeFiles() }
        case .spaceLens where store.spaceResult == nil && !store.isSpaceScanning:
            Task { await store.scanSpace(path: nil) }
        case .protection where store.persistenceResult == nil && !store.isPersistenceScanning:
            Task { await store.auditPersistence() }
        case .applications where store.appResult == nil && !store.isAppsScanning:
            Task { await store.scanApps() }
        case .performance:
            store.refreshHealth()
        default:
            break
        }
    }
}

private struct SidebarModuleRow: View {
    let module: CareModule
    let title: String
    let isSelected: Bool
    let namespace: Namespace.ID
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: module.symbol)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(isSelected ? module.accentColor : .white.opacity(hovering ? 0.92 : 0.65))
                    .symbolEffect(.bounce, value: isSelected)
                    .frame(width: 22)

                Text(title)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? .white : .white.opacity(hovering ? 0.95 : 0.78))
                    .lineLimit(1)
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7.5)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [module.accentColor.opacity(0.24), .white.opacity(0.08)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .stroke(module.accentColor.opacity(0.42), lineWidth: 1)
                        )
                        .matchedGeometryEffect(id: "activeSidebarPill", in: namespace)
                } else if hovering {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(.white.opacity(0.06))
                }
            }
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

struct TrashConfirmSheet: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let request: PendingTrashRequest

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "trash.circle.fill")
                    .font(.system(size: 28))
                    .foregroundStyle(.pink)
                VStack(alignment: .leading, spacing: 2) {
                    Text(request.title)
                        .font(.headline)
                    Text(store.t(
                        "\(request.paths.count) öğe · \(ByteFormat.string(request.estimatedBytes)) kalıcı olarak silinecek.",
                        "\(request.paths.count) item(s) · \(ByteFormat.string(request.estimatedBytes)) will be permanently deleted."
                    ))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 4) {
                    ForEach(request.paths.prefix(40), id: \.self) { p in
                        Text(p)
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    if request.paths.count > 40 {
                        Text(store.t("... ve \(request.paths.count - 40) öğe daha", "... and \(request.paths.count - 40) more item(s)"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(10)
            }
            .frame(maxHeight: 190)
            .background(.black.opacity(0.25), in: RoundedRectangle(cornerRadius: 10))

            Text(store.t(
                "Uyarı: Dosyalar Çöp Kutusuna taşınmadan doğrudan kalıcı olarak silinir ve geri alınamaz.",
                "Warning: Files are deleted permanently immediately (bypassing Trash) and cannot be undone."
            ))
            .font(.caption.weight(.medium))
            .foregroundStyle(.orange)

            HStack {
                Spacer()
                Button(store.t("Vazgeç", "Cancel")) {
                    store.pendingTrash = nil
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button(store.t("Kalıcı Olarak Sil", "Delete Permanently"), role: .destructive) {
                    Task {
                        await store.executePendingTrash()
                        dismiss()
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
            }
        }
        .padding(20)
        .frame(width: 500)
    }
}

struct FullDiskAccessSheet: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(red: 0.94, green: 0.30, blue: 0.62), Color(red: 0.45, green: 0.36, blue: 0.96)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    Image(systemName: "externaldrive.badge.checkmark")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .frame(width: 52, height: 52)

                VStack(alignment: .leading, spacing: 3) {
                    Text(store.t("Tam Disk Erişimi Gerekli", "Full Disk Access Required"))
                        .font(.title3.bold())
                    Text(store.t(
                        "macOS, Mail, Safari, Çöp Kutusu ve korumalı önbellekleri taramak için manuel onay ister.",
                        "macOS requires manual approval for system cleaners to inspect Mail, Safari, Trash, and protected caches."
                    ))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                stepRow(number: "1", text: store.t("Aşağıdaki \"Tam Disk Erişimi Ayarlarını Aç\" butonuna tıklayın.", "Click \"Open Full Disk Access Settings\" below."))
                stepRow(number: "2", text: store.t("MyMacCare anahtarını açın (listede yoksa \"+\" ile MyMacCare.app'i ekleyin).", "Enable the toggle next to MyMacCare (or click \"+\" and select MyMacCare.app)."))
                stepRow(number: "3", text: store.t("İznin geçerli olması için macOS uygulamayı yeniden başlatmak isteyebilir.", "macOS may ask to Quit & Reopen MyMacCare to apply the permission."))
            }
            .padding(14)
            .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            HStack(spacing: 10) {
                Button {
                    FullDiskAccessHelper.openFullDiskAccessSettings()
                } label: {
                    Label(store.t("Tam Disk Erişimi Ayarlarını Aç", "Open Full Disk Access Settings"), systemImage: "gearshape.fill")
                }
                .buttonStyle(.borderedProminent)
                .tint(.pink)

                Button {
                    FullDiskAccessHelper.revealAppBundleInFinder()
                } label: {
                    Label(store.t("MyMacCare.app'i Göster", "Reveal MyMacCare.app"), systemImage: "folder")
                }
                .buttonStyle(.bordered)
            }

            Divider().opacity(0.2)

            HStack {
                Button(store.t("Durumu Tekrar Kontrol Et", "Re-check Status")) {
                    store.checkFullDiskAccess(promptIfMissing: false)
                    if store.hasFullDiskAccess { dismiss() }
                }
                .buttonStyle(.bordered)

                Spacer()

                Button(store.t("Sonra", "Later")) {
                    store.showFDASheet = false
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
            }
        }
        .padding(22)
        .frame(width: 540)
    }

    private func stepRow(number: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(number)
                .font(.caption.bold())
                .foregroundStyle(.white)
                .frame(width: 20, height: 20)
                .background(Color.pink.opacity(0.85), in: Circle())
            Text(text)
                .font(.system(size: 13))
        }
    }
}
