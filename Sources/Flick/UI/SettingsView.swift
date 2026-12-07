import AppKit
import ServiceManagement
import SwiftUI

import Combine

/// Settings window: AppKit split view with a real sidebar item (gets the system
/// Liquid Glass sidebar), SwiftUI content on both sides.
final class SettingsWindowController: NSWindowController, NSWindowDelegate {
    private let model = SettingsModel()
    private var cancellable: AnyCancellable?

    convenience init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 780, height: 580),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        self.init(window: window)

        let sidebar = NSHostingController(rootView: SettingsSidebar().environmentObject(model))
        let sidebarItem = NSSplitViewItem(sidebarWithViewController: sidebar)
        sidebarItem.canCollapse = false
        sidebarItem.minimumThickness = 210
        sidebarItem.maximumThickness = 260

        let detail = NSHostingController(
            rootView: SettingsDetail()
                .environmentObject(model)
                .environmentObject(Preferences.shared)
        )
        let detailItem = NSSplitViewItem(viewController: detail)
        detailItem.minimumThickness = 500

        let split = NSSplitViewController()
        split.addSplitViewItem(sidebarItem)
        split.addSplitViewItem(detailItem)

        window.contentViewController = split
        window.delegate = self
        window.toolbar = NSToolbar(identifier: "FlickSettings")
        window.toolbarStyle = .unified
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 780, height: 580))
        window.contentMinSize = NSSize(width: 720, height: 460)
        window.center()
        window.setFrameAutosaveName("FlickSettings")

        cancellable = model.$pane.sink { [weak window] pane in
            window?.title = pane.title
        }
    }
}

extension SettingsWindowController {
    func select(_ pane: SettingsPane) {
        model.pane = pane
    }

    /// Back to a menu bar–only app: the Dock icon disappears, Flick keeps running.
    func windowWillClose(_ notification: Notification) {
        DispatchQueue.main.async {
            NSApp.setActivationPolicy(.accessory)
        }
    }
}

final class SettingsModel: ObservableObject {
    @Published var pane: SettingsPane = .general
}

enum SettingsPane: String, CaseIterable, Identifiable {
    case general, gestures, shortcuts, exclusions, about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: return "General"
        case .gestures: return "Gestures"
        case .shortcuts: return "Shortcuts"
        case .exclusions: return "Excluded Apps"
        case .about: return "About"
        }
    }

    var symbol: String {
        switch self {
        case .general: return "gearshape.fill"
        case .gestures: return "hand.draw.fill"
        case .shortcuts: return "keyboard.fill"
        case .exclusions: return "nosign"
        case .about: return "info"
        }
    }

    var tint: Color {
        switch self {
        case .general: return .gray
        case .gestures: return .blue
        case .shortcuts: return .indigo
        case .exclusions: return .red
        case .about: return .teal
        }
    }
}

private struct SettingsSidebar: View {
    @EnvironmentObject var model: SettingsModel

    var body: some View {
        List(selection: Binding<SettingsPane?>(
            get: { model.pane },
            set: { if let pane = $0 { model.pane = pane } }
        )) {
            ForEach(SettingsPane.allCases) { pane in
                Label {
                    Text(pane.title)
                } icon: {
                    PaneIcon(symbol: pane.symbol, tint: pane.tint)
                }
                .tag(pane)
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom) {
            Button {
                NSApp.terminate(nil)
            } label: {
                Label("Quit Flick", systemImage: "power")
                    .frame(maxWidth: .infinity)
            }
            .controlSize(.large)
            .help("Stop Flick completely. Gestures stop working until you open it again.")
            .padding(12)
        }
    }
}

private struct SettingsDetail: View {
    @EnvironmentObject var model: SettingsModel

    var body: some View {
        Group {
            switch model.pane {
            case .general: GeneralTab()
            case .gestures: GesturesTab()
            case .shortcuts: ShortcutsTab()
            case .exclusions: ExclusionsTab()
            case .about: AboutTab()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// System Settings–style colored rounded-square icon.
private struct PaneIcon: View {
    let symbol: String
    let tint: Color

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 22, height: 22)
            .background(tint.gradient, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
    }
}

// MARK: - General

private struct GeneralTab: View {
    @EnvironmentObject var prefs: Preferences
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        Form {
            Section {
                PermissionRow()
            }

            Section {
                Toggle("Enable gestures", isOn: $prefs.isEnabled)
                Toggle("Launch Flick at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, enabled in
                        do {
                            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                        } catch {
                            NSLog("Flick: launch at login failed: \(error)")
                            launchAtLogin = SMAppService.mainApp.status == .enabled
                        }
                    }
                Toggle("Show snap preview while swiping", isOn: $prefs.showPreview)
            }

            Section {
                Toggle(isOn: $prefs.showMenuBarIcon) {
                    Text("Show icon in menu bar")
                    Text("When hidden, open Flick again from Spotlight or Applications to see this window. Flick keeps running in the background after you close it.")
                }
            }

            Section("Behaviour") {
                Picker("Gesture anywhere on a window while holding", selection: $prefs.anywhereModifier) {
                    ForEach(ModifierKey.allCases) { Text($0.title).tag($0) }
                }
                Toggle("Diagonal swipes snap to quarters", isOn: $prefs.diagonalSwipes)
                Toggle("Swiping again moves the window to the next display", isOn: $prefs.moveAcrossDisplays)
                Toggle("Repeated swipes cycle ½ → ⅔ → ⅓", isOn: $prefs.cycleSizes)
            }

            Section("Sensitivity") {
                LabeledSlider(title: "Title bar height", value: $prefs.titleBarHeight, range: 24...120, format: "%.0f pt")
                LabeledSlider(title: "Swipe distance", value: $prefs.swipeThreshold, range: 10...120, format: "%.0f pt")
                LabeledSlider(title: "Pinch amount", value: $prefs.pinchThreshold, range: 0.05...0.8, format: "%.2f")
            }
        }
        .formStyle(.grouped)
    }
}

private struct PermissionRow: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            let trusted = Permissions.isTrusted
            HStack {
                Image(systemName: trusted ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                    .foregroundStyle(trusted ? .green : .orange)
                VStack(alignment: .leading, spacing: 2) {
                    Text(trusted ? "Accessibility access granted" : "Accessibility access required")
                        .font(.headline)
                    Text(trusted
                         ? "Flick can read and move windows."
                         : "Flick needs it to see trackpad gestures and move windows. Enable Flick in Privacy & Security → Accessibility.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if !trusted {
                    Button("Open Settings") {
                        Permissions.prompt()
                        Permissions.openSystemSettings()
                    }
                }
            }
        }
    }
}

private struct LabeledSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let format: String

    var body: some View {
        HStack {
            Text(title)
            Slider(value: $value, in: range)
            Text(String(format: format, value))
                .monospacedDigit()
                .frame(width: 56, alignment: .trailing)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Gestures

private struct GesturesTab: View {
    @EnvironmentObject var prefs: Preferences

    var body: some View {
        Form {
            ForEach(GestureKind.Group.allCases, id: \.self) { group in
                Section(group.rawValue) {
                    ForEach(GestureKind.allCases.filter { $0.group == group }) { gesture in
                        Picker(selection: binding(for: gesture)) {
                            ForEach(gesture.availableActions) { action in
                                Label(action.title, systemImage: action.symbol).tag(action)
                            }
                        } label: {
                            Label(gesture.title, systemImage: gesture.symbol)
                        }
                    }
                }
            }
            Section {
                HStack {
                    Text("Gestures start on a window's title bar (or anywhere with the modifier key held), or on a Dock icon.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Reset to defaults") { prefs.resetGestures() }
                }
            }
        }
        .formStyle(.grouped)
    }

    private func binding(for gesture: GestureKind) -> Binding<WindowAction> {
        Binding(get: { prefs.action(for: gesture) }, set: { prefs.setAction($0, for: gesture) })
    }
}

// MARK: - Shortcuts

private struct ShortcutsTab: View {
    @EnvironmentObject var prefs: Preferences

    var body: some View {
        Form {
            Section {
                Toggle("Enable keyboard shortcuts", isOn: $prefs.hotkeysEnabled)
            }
            Section("Acts on the focused window") {
                ForEach(Array(HotkeyManager.all.enumerated()), id: \.offset) { _, hotkey in
                    HStack {
                        Label(hotkey.action.title, systemImage: hotkey.action.symbol)
                        Spacer()
                        Text(hotkey.label)
                            .font(.system(.body, design: .rounded).weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .disabled(!prefs.hotkeysEnabled)
        }
        .formStyle(.grouped)
    }
}

// MARK: - Exclusions

private struct ExclusionsTab: View {
    @EnvironmentObject var prefs: Preferences

    private var runningApps: [NSRunningApplication] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0.bundleIdentifier != nil }
            .filter { !prefs.excludedBundleIDs.contains($0.bundleIdentifier!) }
            .sorted { ($0.localizedName ?? "") < ($1.localizedName ?? "") }
    }

    var body: some View {
        Form {
            Section("Flick ignores gestures in these apps") {
                if prefs.excludedBundleIDs.isEmpty {
                    Text("No excluded apps.").foregroundStyle(.secondary)
                }
                ForEach(prefs.excludedBundleIDs, id: \.self) { bundleID in
                    HStack {
                        AppLabel(bundleID: bundleID)
                        Spacer()
                        Button(role: .destructive) {
                            prefs.excludedBundleIDs.removeAll { $0 == bundleID }
                        } label: {
                            Image(systemName: "minus.circle.fill")
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }
            Section {
                Menu("Add a running app…") {
                    ForEach(runningApps, id: \.processIdentifier) { app in
                        Button(app.localizedName ?? app.bundleIdentifier!) {
                            prefs.excludedBundleIDs.append(app.bundleIdentifier!)
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}

private struct AppLabel: View {
    let bundleID: String

    var body: some View {
        let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
        HStack {
            if let url {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                    .resizable()
                    .frame(width: 20, height: 20)
            }
            Text(url.map { FileManager.default.displayName(atPath: $0.path) } ?? bundleID)
        }
    }
}

// MARK: - About

private struct AboutTab: View {
    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
    }

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "hand.draw.fill")
                .font(.system(size: 56))
                .foregroundStyle(.tint)
            Text("Flick").font(.largeTitle.bold())
            Text("Version \(version)").foregroundStyle(.secondary)
            Text("Manage windows with trackpad gestures.\nSwipe a title bar to snap, pinch to go full screen or close.")
                .multilineTextAlignment(.center)
            Text("Free and open source, MIT License.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
