import SwiftUI
import AppKit

final class MyMyMyMacCareAppDelegate: NSObject, NSApplicationDelegate {
    static weak var shared: MyMyMyMacCareAppDelegate?
    var openMainWindowHandler: (() -> Void)?

    func applicationDidFinishLaunching(_ notification: Notification) {
        Self.shared = self
        applyAppIcon()
        NSApp.setActivationPolicy(.regular)

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleWindowWillClose(_:)),
            name: NSWindow.willCloseNotification,
            object: nil
        )
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Keep running in the background + Menu Bar Extra when the main window is closed
        return false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showInDockAndActivate()
        if !flag {
            openMainWindowHandler?()
        }
        return true
    }

    @objc private func handleWindowWillClose(_ notification: Notification) {
        guard let closingWindow = notification.object as? NSWindow else { return }
        // Ignore MenuBarExtra popovers, sheets, and panels
        guard closingWindow.canBecomeMain && !(closingWindow is NSPanel) else { return }

        DispatchQueue.main.async {
            let remainingMainWindows = NSApp.windows.filter { win in
                win !== closingWindow &&
                win.isVisible &&
                win.canBecomeMain &&
                !(win is NSPanel)
            }
            if remainingMainWindows.isEmpty {
                // Hide from Dock while keeping the app + MenuBarExtra alive in the background
                NSApp.setActivationPolicy(.accessory)
            }
        }
    }

    func showInDockAndActivate() {
        if NSApp.activationPolicy() != .regular {
            NSApp.setActivationPolicy(.regular)
            applyAppIcon()
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    func applyAppIcon() {
        if let iconURL = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let iconImage = NSImage(contentsOf: iconURL) {
            NSApp.applicationIconImage = iconImage
        }
    }
}

@main
struct MyMyMacCareApp: App {
    @NSApplicationDelegateAdaptor(MyMyMyMacCareAppDelegate.self) private var appDelegate
    @StateObject private var store = AppStore()

    var body: some Scene {
        WindowGroup("MyMacCare", id: "main") {
            MainWindowView()
                .environmentObject(store)
                .frame(minWidth: 960, minHeight: 620)
                .preferredColorScheme(.dark)
                .onAppear {
                    appDelegate.showInDockAndActivate()
                }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1140, height: 740)

        MenuBarExtra {
            MenuBarPopoverView()
                .environmentObject(store)
        } label: {
            Label {
                Text("MyMacCare")
            } icon: {
                Image(systemName: "sparkles")
            }
        }
        .menuBarExtraStyle(.window)
    }
}
