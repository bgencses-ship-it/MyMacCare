import SwiftUI

struct AutoCleanSheet: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss

    private static let dateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateStyle = .medium
        df.timeStyle = .short
        return df
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(red: 0.96, green: 0.34, blue: 0.62), Color(red: 0.44, green: 0.36, blue: 0.96)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    Image(systemName: "clock.arrow.2.circlepath")
                        .font(.system(size: 23, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .frame(width: 48, height: 48)

                VStack(alignment: .leading, spacing: 2) {
                    Text(store.t("Otomatik Arka Plan Temizliği", "Background Auto-Clean"))
                        .font(.title3.bold())
                    Text(store.t(
                        "Seçtiğiniz aralıkta güvenli önbellek ve günlük dosyalarını arka planda otomatik temizler.",
                        "Automatically clean safe caches and logs in the background on your chosen schedule."
                    ))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }
                Spacer()
            }

            VStack(alignment: .leading, spacing: 12) {
                Toggle(isOn: $store.autoCleanEnabled) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(store.t("Zamanlanmış Arka Plan Temizliğini Aç", "Enable Scheduled Background Cleanup"))
                            .font(.system(size: 13.5, weight: .semibold))
                        if store.autoCleanEnabled, let next = store.nextAutoCleanDate {
                            Text(store.t("Sonraki temizlik: \(Self.dateFormatter.string(from: next))", "Next run: \(Self.dateFormatter.string(from: next))"))
                                .font(.caption)
                                .foregroundStyle(.green)
                        } else {
                            Text(store.t("Şu an duraklatıldı", "Currently paused"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .toggleStyle(.switch)

                VStack(alignment: .leading, spacing: 6) {
                    Text(store.t("Temizlik Aralığı", "Cleanup Interval"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Picker(store.t("Temizlik Aralığı", "Cleanup Interval"), selection: $store.autoCleanInterval) {
                        ForEach(AutoCleanInterval.allCases) { interval in
                            Text(interval.localizedTitle(store.language)).tag(interval)
                        }
                    }
                    .pickerStyle(.segmented)
                    .disabled(!store.autoCleanEnabled)
                }
            }
            .padding(14)
            .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 8) {
                Text(store.t("Otomatik Temizliğe Dahil Kategoriler", "Categories Included in Background Cleanup"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                Toggle(store.t("Uygulama Önbellekleri (~/Library/Caches — güvenli)", "User App Caches (~/Library/Caches — safe, auto-rebuilt)"), isOn: $store.autoCleanUserCaches)
                Toggle(store.t("Uygulama Günlükleri (~/Library/Logs)", "User App Logs (~/Library/Logs)"), isOn: $store.autoCleanUserLogs)
                Toggle(store.t("Geliştirici Önbellekleri (Xcode DerivedData, npm, ~/.cache)", "Developer & Package Caches (Xcode DerivedData, npm, ~/.cache)"), isOn: $store.autoCleanDevCaches)
                Toggle(store.t("macOS Çöp Kutusunu Boşalt (~/.Trash)", "Empty macOS Trash (~/.Trash)"), isOn: $store.autoCleanTrash)
            }
            .font(.system(size: 12.5))
            .padding(14)
            .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            Toggle(isOn: Binding(
                get: { store.launchAtLoginEnabled },
                set: { store.setLaunchAtLogin($0) }
            )) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(store.t("Oturum Açıldığında MyMacCare'i Başlat", "Launch MyMacCare at Login"))
                        .font(.system(size: 13, weight: .semibold))
                    Text(store.t(
                        "Bilgisayar yeniden başladığında menü çubuğu ve otomatik temizleyici aktif kalır.",
                        "Keeps the Menu Bar monitor and Auto-Clean scheduler active after restart."
                    ))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            }
            .toggleStyle(.switch)
            .padding(.horizontal, 4)

            if !store.autoCleanHistory.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text(store.t("Son Otomatik Temizlikler", "Recent Auto-Clean Runs"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    ScrollView {
                        VStack(spacing: 4) {
                            ForEach(store.autoCleanHistory.prefix(5)) { entry in
                                HStack {
                                    Image(systemName: entry.manual ? "hand.tap.fill" : "clock.fill")
                                        .font(.caption2)
                                        .foregroundStyle(.pink)
                                    Text(Self.dateFormatter.string(from: entry.date))
                                        .font(.caption)
                                    Spacer()
                                    Text(store.t("\(entry.itemsDeleted) öğe · \(ByteFormat.string(entry.freedBytes))", "\(entry.itemsDeleted) items · \(ByteFormat.string(entry.freedBytes))"))
                                        .font(.caption.monospacedDigit().weight(.semibold))
                                        .foregroundStyle(.green)
                                }
                            }
                        }
                    }
                    .frame(maxHeight: 84)
                }
                .padding(12)
                .background(.black.opacity(0.22), in: RoundedRectangle(cornerRadius: 10))
            }

            Divider().opacity(0.2)

            HStack {
                Button {
                    Task { await store.runAutoClean(manual: true) }
                } label: {
                    Label(
                        store.isAutoCleaning ? store.t("Temizleniyor...", "Cleaning...") : store.t("Şimdi Temizle", "Run Auto-Clean Now"),
                        systemImage: "play.fill"
                    )
                }
                .buttonStyle(.bordered)
                .disabled(store.isAutoCleaning)

                Spacer()

                Button(store.t("Tamam", "Done")) {
                    store.showAutoCleanSheet = false
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .tint(.pink)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .frame(width: 540)
    }
}
