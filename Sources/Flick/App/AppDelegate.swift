import AppKit
import Combine

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private var permissionTimer: Timer?
    private var settingsWindow: SettingsWindowController?
    private var cancellables = Set<AnyCancellable>()
    private let prefs = Preferences.shared

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let directory = ScreenshotMode.outputDirectory {
            ScreenshotMode.run(into: directory)
            return
        }
        setUpMainMenu()
        setUpStatusItem()
        HotkeyManager.shared.start()

        prefs.$isEnabled
            .sink { [weak self] _ in DispatchQueue.main.async { self?.refreshStatusIcon() } }
            .store(in: &cancellables)
        prefs.$showMenuBarIcon
            .sink { [weak self] visible in self?.statusItem?.isVisible = visible }
            .store(in: &cancellables)

        if Permissions.isTrusted, GestureEngine.shared.start() {
            refreshStatusIcon()
        } else {
            Permissions.prompt()
            showSettings()
            waitForPermission()
        }
    }

    /// Launching Flick again from Finder / Spotlight (or clicking its Dock icon) opens the settings.
    /// This is the way back in when the menu bar icon is hidden.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSettings()
        return true
    }

    /// Closing the settings window keeps Flick running in the background.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    // MARK: Main menu (visible while the settings window is open)

    private func setUpMainMenu() {
        let main = NSMenu()

        let appItem = NSMenuItem()
        let appMenu = NSMenu(title: "Flick")
        appMenu.addItem(withTitle: "About Flick", action: #selector(openAbout), keyEquivalent: "").target = self
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Settings…", action: #selector(openSettings), keyEquivalent: ",").target = self
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Hide Flick", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        let hideOthers = appMenu.addItem(withTitle: "Hide Others", action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit Flick", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        main.addItem(appItem)

        let editItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = editMenu
        main.addItem(editItem)

        let windowItem = NSMenuItem()
        let windowMenu = NSMenu(title: "Window")
        windowMenu.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowMenu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        windowItem.submenu = windowMenu
        main.addItem(windowItem)
        NSApp.windowsMenu = windowMenu

        NSApp.mainMenu = main
    }

    // MARK: Permission

    private func waitForPermission() {
        permissionTimer?.invalidate()
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] timer in
            guard Permissions.isTrusted, GestureEngine.shared.start() else { return }
            timer.invalidate()
            self?.permissionTimer = nil
            self?.refreshStatusIcon()
        }
    }

    // MARK: Status item

    private func setUpStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.isVisible = prefs.showMenuBarIcon
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        refreshStatusIcon()
    }

    private func refreshStatusIcon() {
        let active = prefs.isEnabled && GestureEngine.shared.isRunning
        let image = NSImage(systemSymbolName: active ? "hand.draw" : "hand.raised.slash",
                            accessibilityDescription: "Flick")
        image?.isTemplate = true
        statusItem?.button?.image = image
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let toggle = NSMenuItem(title: "Gestures enabled", action: #selector(toggleEnabled), keyEquivalent: "")
        toggle.target = self
        toggle.state = prefs.isEnabled ? .on : .off
        menu.addItem(toggle)

        if !Permissions.isTrusted {
            let grant = NSMenuItem(title: "Grant Accessibility access…", action: #selector(grantAccess), keyEquivalent: "")
            grant.target = self
            menu.addItem(grant)
        }

        if let window = AXWindow.focused(), window.isStandardWindow, let name = window.app?.localizedName {
            menu.addItem(.separator())
            let header = NSMenuItem(title: "Frontmost window (\(name))", action: nil, keyEquivalent: "")
            header.isEnabled = false
            menu.addItem(header)
            for action in [WindowAction.leftHalf, .rightHalf, .maximize, .center, .restore, .nextDisplay] {
                let item = NSMenuItem(title: action.title, action: #selector(runMenuAction(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = action.rawValue
                item.image = NSImage(systemSymbolName: action.symbol, accessibilityDescription: nil)
                menu.addItem(item)
            }
        }

        menu.addItem(.separator())
        let settings = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Flick", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    @objc private func toggleEnabled() {
        prefs.isEnabled.toggle()
    }

    @objc private func grantAccess() {
        Permissions.prompt()
        Permissions.openSystemSettings()
        waitForPermission()
    }

    @objc private func runMenuAction(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let action = WindowAction(rawValue: raw),
              let window = AXWindow.focused() else { return }
        WindowManager.shared.perform(action, on: .window(window))
    }

    @objc private func openSettings() {
        showSettings()
    }

    @objc private func openAbout() {
        showSettings(pane: .about)
    }

    /// Shows the settings window and the Dock icon. The Dock icon goes away again
    /// when the window closes (see SettingsWindowController.windowWillClose).
    private func showSettings(pane: SettingsPane? = nil) {
        if settingsWindow == nil { settingsWindow = SettingsWindowController() }
        if let pane { settingsWindow?.select(pane) }
        NSApp.setActivationPolicy(.regular)
        // Not always allowed to steal focus on recent macOS:
        // order the window front regardless, then ask for activation.
        settingsWindow?.showWindow(nil)
        settingsWindow?.window?.orderFrontRegardless()
        settingsWindow?.window?.makeKey()
        NSApp.activate()
    }
}
