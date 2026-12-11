import SwiftUI

struct ProtectionView: View {
    @EnvironmentObject var store: AppStore
    @State private var ruleTargetPath = "~/Downloads"
    @State private var customPattern = ""
    @State private var customSHA256 = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(store.t("Koruma ve Kalıcılık Denetimi", "Protection & Persistence Audit"))
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text(store.t(
                            "LaunchAgents, LaunchDaemons, root yardımcı araçları, cron görevleri, kod imzaları ve YARA tarzı statik kuralları denetler.",
                            "Audits LaunchAgents, LaunchDaemons, root Privileged Helpers, cronjobs, and code signatures (TeamID & Hardened Runtime), plus YARA-style static rules."
                        ))
                        .font(.system(size: 13))
                        .foregroundStyle(.white.opacity(0.7))
                    }
                    Spacer()
                    Button {
                        Task { await store.auditPersistence() }
                    } label: {
                        Label(store.isPersistenceScanning ? store.t("Denetleniyor...", "Auditing...") : store.t("Sistemi Denetle", "Audit Persistence"), systemImage: "shield.lefthalf.filled")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(CareModule.protection.accentColor)
                    .disabled(store.isPersistenceScanning)
                }

                // Static YARA-style Rule & SHA-256 Scanner
                GlassCard {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(store.t("Statik Kural & SHA-256 Tarayıcı", "Static Rule & SHA-256 Scanner"))
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(.white)
                            Spacer()
                            Text(store.t("5 yerleşik savunma kuralı", "5 built-in defensive rules"))
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.65))
                        }

                        HStack(spacing: 10) {
                            TextField(store.t("Hedef klasör (ör. ~/Downloads)", "Target folder (e.g. ~/Downloads)"), text: $ruleTargetPath)
                                .textFieldStyle(.roundedBorder)
                            TextField(store.t("Özel regex (isteğe bağlı)", "Custom regex (optional)"), text: $customPattern)
                                .textFieldStyle(.roundedBorder)
                            TextField(store.t("Özel SHA-256 (isteğe bağlı)", "Custom SHA-256 (optional)"), text: $customSHA256)
                                .textFieldStyle(.roundedBorder)
                            Button(store.isRuleScanning ? store.t("Taranıyor...", "Scanning...") : store.t("Dosyaları Tara", "Scan Files")) {
                                Task {
                                    await store.runRuleScan(
                                        targetPath: ruleTargetPath,
                                        customPattern: customPattern,
                                        customSHA256: customSHA256
                                    )
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(CareModule.protection.accentColor)
                            .disabled(store.isRuleScanning)
                        }

                        if let r = store.ruleResult {
                            Divider().opacity(0.15)
                            if r.findings.isEmpty {
                                Label("Clean: 0 matches across \(r.filesScanned) file(s) in \(r.targetPath) (\(r.durationMs) ms).", systemImage: "checkmark.shield.fill")
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundStyle(.green)
                            } else {
                                VStack(alignment: .leading, spacing: 8) {
                                    Label("Found \(r.findings.count) matching file(s) across \(r.filesScanned) scanned:", systemImage: "exclamationmark.triangle.fill")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(.orange)
                                    ForEach(r.findings) { f in
                                        HStack(alignment: .top) {
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text("\(f.name) · \(f.matchedRules.joined(separator: ", "))")
                                                    .font(.system(size: 12.5, weight: .semibold))
                                                    .foregroundStyle(.white)
                                                Text("\(f.path) · SHA-256: \(f.sha256)")
                                                    .font(.system(size: 10.5, design: .monospaced))
                                                    .foregroundStyle(.white.opacity(0.6))
                                                    .lineLimit(1)
                                                    .truncationMode(.middle)
                                            }
                                            Spacer()
                                            Button("Reveal") { SafeFileOps.revealInFinder(f.path) }
                                                .buttonStyle(.bordered)
                                                .controlSize(.small)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Persistence & Code Signing Audit Table
                GlassCard {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("LaunchAgents, LaunchDaemons & Root Helpers")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(.white)
                            Spacer()
                            if let p = store.persistenceResult {
                                Text("\(p.items.count) items · \(p.reviewCount) flagged (\(p.durationMs) ms)")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(p.reviewCount > 0 ? .orange : .green)
                            }
                        }

                        if let p = store.persistenceResult, !p.cronjobs.isEmpty {
                            Text("User Cronjobs: \(p.cronjobs.joined(separator: " | "))")
                                .font(.system(size: 11.5, design: .monospaced))
                                .padding(8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
                        }

                        if store.isPersistenceScanning {
                            ScanningRadarView(title: "Verifying code signatures & startup items...", accent: CareModule.protection.accentColor)
                        } else if let p = store.persistenceResult {
                            if p.items.isEmpty {
                                Text("No third-party LaunchAgents, LaunchDaemons, or Privileged Helpers found.")
                                    .foregroundStyle(.white.opacity(0.65))
                                    .padding(.vertical, 12)
                            } else {
                                ForEach(p.items) { item in
                                    HStack(alignment: .top, spacing: 12) {
                                        Image(systemName: item.needsReview ? "exclamationmark.shield.fill" : "checkmark.shield.fill")
                                            .font(.system(size: 18))
                                            .foregroundStyle(item.needsReview ? .orange : .green)

                                        VStack(alignment: .leading, spacing: 3) {
                                            HStack(spacing: 6) {
                                                Text(item.label)
                                                    .font(.system(size: 13, weight: .semibold))
                                                    .foregroundStyle(.white)
                                                Text(item.scope)
                                                    .font(.system(size: 10.5, weight: .semibold))
                                                    .padding(.horizontal, 7)
                                                    .padding(.vertical, 2)
                                                    .background(.white.opacity(0.1), in: Capsule())
                                                    .foregroundStyle(.white.opacity(0.8))
                                            }
                                            Text(item.program)
                                                .font(.system(size: 11, design: .monospaced))
                                                .foregroundStyle(.white.opacity(0.6))
                                                .lineLimit(1)
                                                .truncationMode(.middle)
                                            Text(signatureSummary(item.signature))
                                                .font(.system(size: 11.5))
                                                .foregroundStyle(item.needsReview ? .orange : .white.opacity(0.75))
                                            if !item.notes.isEmpty {
                                                Text(item.notes.joined(separator: " · "))
                                                    .font(.system(size: 11, weight: .semibold))
                                                    .foregroundStyle(.orange)
                                            }
                                        }

                                        Spacer()

                                        Button("Reveal") {
                                            SafeFileOps.revealInFinder(item.plistPath)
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

    private func signatureSummary(_ sig: CodeSignatureInfo) -> String {
        if let auth = sig.authority {
            let team = sig.teamIdentifier ?? "none"
            let rt = sig.hardenedRuntime ? "Hardened Runtime" : "NO Hardened Runtime"
            return "Signed by \(auth) · TeamID: \(team) · \(rt)"
        }
        return "Signature status: \(sig.status)"
    }
}
