<p align="center">
  <img src="assets/hero.jpg" alt="MyMacCare — Native macOS Maintenance, iCloud Cleanup & Live System Monitor" width="100%" />
</p>

<h1 align="center">MyMacCare</h1>

<p align="center">
  <strong>A fast, free, open-source, 100% native SwiftUI macOS maintenance, iCloud cleanup, and live system monitor suite.</strong><br/>
  Zero subscriptions · Zero telemetry · Zero third-party dependencies.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-14.0%2B-007AFF?style=for-the-badge&logo=apple&logoColor=white" alt="macOS 14+" />
  <img src="https://img.shields.io/badge/SwiftUI-Native-F05138?style=for-the-badge&logo=swift&logoColor=white" alt="SwiftUI" />
  <img src="https://img.shields.io/badge/Dependencies-0-10B981?style=for-the-badge" alt="Zero Dependencies" />
  <img src="https://img.shields.io/badge/Languages-TR%20%7C%20EN-8B5CF6?style=for-the-badge" alt="Turkish and English" />
  <img src="https://img.shields.io/badge/License-MIT-F43F5E?style=for-the-badge" alt="MIT License" />
</p>

---

## Overview

**MyMacCare** is a lightweight, transparent, native macOS maintenance and monitoring application built purely with Apple system frameworks (`SwiftUI`, `AppKit`, `Darwin/Mach`, `IOKit`, `CryptoKit`, `ServiceManagement`, `UserNotifications`).

No Electron bloat, no background tracking, no paid subscriptions — just a fast Liquid Glass macOS utility you can inspect, trust, and compile yourself in seconds.

<p align="center">
  <img src="assets/features.jpg" alt="MyMacCare Feature Showcase: Space Lens, iCloud Drive Cleanup, Performance & RAM, Protection & Auto-Clean" width="100%" />
</p>

---

## Features

| Module | What It Does |
| :--- | :--- |
| **Smart Care** | One-click parallel `TaskGroup` scan across System Junk, Large & Old Files, iCloud Drive, Persistence/Security, and Installed Applications. |
| **System Junk Cleanup** | Scans `~/Library/Caches`, `~/Library/Logs`, `~/Library/Saved Application State`, Xcode `DerivedData`, `~/.npm/_cacache`, `~/.cache`, downloaded `.dmg`/`.pkg` installers, and `~/.Trash` with Dry-Run preview and permanent delete. |
| **iCloud Drive Cleanup** | Inspects `~/Library/Mobile Documents` (iCloud Drive + app containers), distinguishes **On Mac** vs **Cloud-Only** files, and lets you **Unsync** (`evictUbiquitousItem`) to free local SSD space while keeping files safe in iCloud — or delete large files from iCloud. |
| **Large & Old Files** | Finds files `25 MB+` across your home folder (Videos, Archives/DMGs, Media, and items untouched for `6+ months`) with instant search and sort by largest or oldest. |
| **Space Lens** | Interactive proportional Liquid Glass bubble map with folder drill-down, Finder Reveal, multi-select, and per-row Delete controls. |
| **Performance, RAM & Live Monitor** | Native Darwin/Mach & IOKit telemetry: animated circular gauges for **CPU, RAM, Disk, Battery**, live **CPU Sparkline**, live **Network ↓/↑ throughput** (`getifaddrs`), top CPU/RAM processes, plus 1-click **Free Up RAM** and optional **Deep Purge (Admin)**. |
| **Protection & Persistence Audit** | Audits `LaunchAgents`, `LaunchDaemons`, `/Library/PrivilegedHelperTools`, and `crontab` with `codesign` Authority, `TeamIdentifier`, and **Hardened Runtime** verification — plus a static YARA-style regex & `CryptoKit.SHA256` file scanner. |
| **Applications & Leftovers** | Lists installed apps with real native macOS icons, maps associated `~/Library/*` support/cache/preference files, and detects probable orphaned leftovers. |
| **Native Menu Bar Widget** | Translucent dark Menu Bar popover (`MenuBarExtra`) with 2×3 glass monitor cards, 1-click **Free Up RAM**, live network speed, CPU sparkline, and Top Consumers. Closing the main window hides MyMacCare from the Dock while keeping the Menu Bar active. |
| **Background Auto-Clean** | Configurable scheduled cleanup (`6h`, `Daily`, `3 Days`, `Weekly`) for safe caches/logs, optional **Launch at Login** (`SMAppService`), macOS completion notifications, and run history. |
| **Live TR / EN Localization** | Switch seamlessly between **Türkçe** and **English** at runtime from the sidebar — no restart required. |

---

## Installation

### Option 1 — Download Prebuilt `.dmg` (Recommended)

1. Download **`MyMacCare-1.2.0.dmg`** from the [**Releases**](https://github.com/bgencses-ship-it/MyMacCare/releases/latest) page.
2. Open the `.dmg` and drag **MyMacCare.app** into **Applications**.
3. Launch **MyMacCare**.

> **macOS Gatekeeper Note:** Because MyMacCare is a free, community open-source app signed locally without a paid Apple Developer ID notarization certificate, macOS may show *"MyMacCare cannot be verified"* on first launch.
>
> To open it safely:
> - Go to **System Settings → Privacy & Security → Open Anyway**, **or**
> - Run:
>   ```bash
>   xattr -dr com.apple.quarantine /Applications/MyMacCare.app
>   ```
> - Or build directly from source below (takes ~15 seconds).

### Option 2 — Build from Source (Zero External Dependencies)

Requires macOS 14+ and Xcode Command Line Tools (`swift`).

```bash
git clone https://github.com/bgencses-ship-it/MyMacCare.git
cd MyMacCare
./build-app.sh
cp -R dist/MyMacCare.app /Applications/
open /Applications/MyMacCare.app
```

---

## Safety & Permissions

- **Full Disk Access (Optional but Recommended):** macOS requires manual user approval in **System Settings → Privacy & Security → Full Disk Access** to scan protected directories (Trash, Mail, Safari, app containers). MyMacCare includes a built-in detector and one-click settings shortcut.
- **Protected Roots:** System roots (`/`, `/System`, `/Library`, `/usr`, `/Applications/Utilities`, `$HOME`, `~/Desktop`, `~/Documents`, `~/Downloads`, `~/Library`, `~/.ssh`, `~/.gnupg`, and iCloud Drive root containers) are strictly protected from accidental deletion.
- **Explicit Confirmation:** Every permanent delete displays the exact file paths and byte total before removing anything.
- **100% Local & Private:** Zero analytics, zero crash telemetry, zero background network calls.

---

## Project Architecture

```text
MyMacCare/
├── Package.swift                  # Zero-dependency SwiftPM manifest (macOS 14+)
├── build-app.sh                   # Release compiler + Retina .icns bundler
├── scripts/generate-icon.swift    # Procedural CoreGraphics macOS squircle icon generator
└── Sources/MyMacCare/
    ├── MyMacCareApp.swift         # App entry, MenuBarExtra & Dock accessory lifecycle
    ├── Core/
    │   ├── AppStore.swift         # Central @MainActor state & Auto-Clean scheduler
    │   ├── FullDiskAccessHelper.swift
    │   ├── L10n.swift             # Live Turkish / English localization
    │   ├── Models.swift
    │   └── SafeFileOps.swift      # Path guardrails, permanent delete & iCloud eviction
    ├── Engines/
    │   ├── AppUninstallerEngine.swift
    │   ├── CloudCleanupEngine.swift
    │   ├── HealthMonitorEngine.swift  # Darwin/Mach, IOKit & getifaddrs telemetry
    │   ├── JunkScannerEngine.swift
    │   ├── LargeFilesEngine.swift
    │   ├── ProtectionEngine.swift     # Persistence, codesign & SHA-256/regex scanner
    │   ├── RAMOptimizerEngine.swift
    │   └── SpaceLensEngine.swift
    └── UI/
        ├── DesignSystem.swift     # Living aurora canvas, Liquid Glass cards & gauges
        ├── MainWindowView.swift
        ├── MenuBarPopoverView.swift
        ├── SmartCareView.swift
        ├── CleanupView.swift
        ├── CloudCleanupView.swift
        ├── LargeFilesView.swift
        ├── SpaceLensView.swift
        ├── HealthPerformanceView.swift
        ├── ProtectionView.swift
        ├── ApplicationsView.swift
        └── AutoCleanSheet.swift
```

---

## Türkçe Özet

**MyMacCare**, tamamen native **SwiftUI + AppKit** ile geliştirilmiş, **ücretsiz, açık kaynaklı ve sıfır telemetrili** bir macOS bakım, iCloud temizleme ve canlı sistem izleme uygulamasıdır.

- **Akıllı Bakım**, **Sistem Temizliği**, **iCloud Drive Temizliği** (yerel kopyayı silip dosyayı iCloud'da saklama), **Büyük ve Eski Dosyalar**, **Alan Merceği (Space Lens)**, **RAM Boşaltma**, **Güvenlik/İmza Denetimi**, **Uygulama Kaldırıcı**, **Sağ Üst Menü Çubuğu** ve **Zamanlanmış Arka Plan Otomatik Temizliği** tek bir hafif uygulamada birleşir.
- Uygulama içinden tek tıkla **Türkçe / İngilizce** arasında anlık geçiş yapabilirsiniz.

---

## Contributors

| Contributor | Role |
| :--- | :--- |
| **Batuhan** ([@bgencses-ship-it](https://github.com/bgencses-ship-it)) | Creator, Owner &amp; Maintainer |
| **Antigravity (Google DeepMind)** | AI Co-Author &amp; SwiftUI / macOS Architecture |

---

## License

Released under the [MIT License](LICENSE).
