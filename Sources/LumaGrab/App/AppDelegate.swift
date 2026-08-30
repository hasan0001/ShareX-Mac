import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {

    private var statusItem: NSStatusItem!
    private var mainWindowController: NSWindowController?
    private var settingsWindowController: NSWindowController?
    private let hotkeyManager = HotkeyManager()

    private var coordinator: CaptureCoordinator { .shared }

    // MARK: - Launch

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)          // Dock icon + app switcher
        NotificationManager.requestAuthorization()
        hotkeyManager.setUp(coordinator: coordinator)
        hotkeyManager.registerHotkeys()

        setupStatusItem()
        showMainWindow()
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { showMainWindow() }
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false   // keep running in the menu bar
    }

    func applicationWillTerminate(_ notification: Notification) {
        hotkeyManager.unregisterAll()
    }

    // MARK: - Menu bar status item

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = Self.menuBarImage
            button.image?.isTemplate = true
            button.toolTip = "LumaGrab"
        }
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        rebuildMenu(menu)
    }

    /// Rebuild on each open so toggle states (recording / repeat-region) are current.
    func menuNeedsUpdate(_ menu: NSMenu) { rebuildMenu(menu) }

    private func rebuildMenu(_ menu: NSMenu) {
        menu.removeAllItems()

        menu.addItem(item("Open LumaGrab Window", #selector(showMainWindow)))
        menu.addItem(.separator())

        menu.addItem(sectionHeader("Capture"))
        menu.addItem(item("Capture Full Screen",     #selector(captureFullScreen)))
        menu.addItem(item("Capture Active Window",   #selector(captureActiveWindow)))
        menu.addItem(item("Capture Region",          #selector(captureRegion)))
        menu.addItem(item("Capture Specific Window", #selector(captureWindowPicker)))
        let repeatItem = item("Repeat Last Region",  #selector(captureLastRegion))
        repeatItem.isEnabled = coordinator.hasLastRegion
        menu.addItem(repeatItem)
        menu.addItem(.separator())

        if coordinator.isRecording {
            menu.addItem(item("Stop Screen Recording", #selector(toggleRecording)))
        } else {
            menu.addItem(item("Start Screen Recording", #selector(toggleRecording)))
        }
        menu.addItem(.separator())

        menu.addItem(sectionHeader("Tools"))
        menu.addItem(item("Color Picker…",  #selector(openColorPicker)))
        menu.addItem(item("OCR (Read Text)…", #selector(openOCR)))
        menu.addItem(item("QR Code…",       #selector(openQR)))
        menu.addItem(item("Hash Checker…",  #selector(openHash)))
        menu.addItem(item("Upload from Clipboard", #selector(uploadClipboard)))
        menu.addItem(item("Upload File…",   #selector(uploadFile)))
        menu.addItem(.separator())

        menu.addItem(item("History…",  #selector(openHistory)))
        menu.addItem(item("Settings…", #selector(openSettings)))
        menu.addItem(.separator())
        menu.addItem(item("Quit LumaGrab", #selector(quit)))
    }

    private func item(_ title: String, _ action: Selector) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: "")
        i.target = self
        return i
    }

    private func sectionHeader(_ title: String) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        i.isEnabled = false
        return i
    }

    // MARK: - Main window

    @objc func showMainWindow() {
        if mainWindowController == nil {
            // Host via NSHostingController (not contentView) so NavigationSplitView
            // sizes/renders correctly inside a manually-created window.
            let hosting = NSHostingController(
                rootView: MainWindowView().environmentObject(CaptureCoordinator.shared)
            )
            let window = NSWindow(contentViewController: hosting)
            window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            window.title = "LumaGrab"
            window.setContentSize(NSSize(width: 900, height: 600))
            window.center()
            window.setFrameAutosaveName("LumaGrabMainWindow")
            window.isReleasedWhenClosed = false
            mainWindowController = NSWindowController(window: window)
        }
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        mainWindowController?.showWindow(nil)
        mainWindowController?.window?.makeKeyAndOrderFront(nil)
    }

    @objc func openSettings() {
        if settingsWindowController == nil {
            let hosting = NSHostingController(rootView: SettingsView())
            let window = NSWindow(contentViewController: hosting)
            window.styleMask = [.titled, .closable, .resizable]
            window.title = "LumaGrab Settings"
            window.setContentSize(NSSize(width: 640, height: 520))
            window.center()
            window.isReleasedWhenClosed = false
            settingsWindowController = NSWindowController(window: window)
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindowController?.showWindow(nil)
        settingsWindowController?.window?.makeKeyAndOrderFront(nil)
    }

    // MARK: - Capture actions

    @objc func captureFullScreen()    { coordinator.capture(.fullScreen) }
    @objc func captureActiveWindow()  { coordinator.capture(.activeWindow) }
    @objc func captureRegion()        { coordinator.capture(.region) }
    @objc func captureWindowPicker()  { coordinator.capture(.windowPicker) }
    @objc func captureLastRegion()    { coordinator.capture(.lastRegion) }
    @objc func toggleRecording()      { coordinator.isRecording ? coordinator.stopRecording() : coordinator.startRecording() }

    // MARK: - Tools

    @objc func openColorPicker()  { ColorPickerWindowController.shared.showWindow(nil) }
    @objc func openOCR()          { coordinator.captureForOCR() }
    @objc func openQR()           { QRCodeWindowController.shared.showWindow(nil) }
    @objc func openHash()         { HashCheckerWindowController.shared.showWindow(nil) }
    @objc func openHistory()      { HistoryWindowController.shared.showWindow(nil) }
    @objc func uploadClipboard()  { coordinator.uploadFromClipboard() }
    @objc func uploadFile()       { coordinator.uploadFile() }
    @objc func quit()             { NSApp.terminate(nil) }

    // MARK: - Menu bar icon

    static let menuBarImage: NSImage = {
        let fallback = NSImage(systemSymbolName: "camera.viewfinder", accessibilityDescription: "LumaGrab") ?? NSImage()
        guard let url = Bundle.module.url(forResource: "MenuBarIcon", withExtension: "png"),
              let img = NSImage(contentsOf: url) else {
            fallback.isTemplate = true
            return fallback
        }
        img.size = NSSize(width: 18, height: 18)
        img.isTemplate = true
        return img
    }()
}
