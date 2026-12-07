import AppKit
import SwiftUI

/// `Flick --screenshots <dir>` renders the README images from the real views:
/// the settings window and the snap preview overlay, in dark mode, in front of a
/// backdrop window so nothing else on screen shows up. Driven by scripts/screenshots.sh.
enum ScreenshotMode {
    static let outputDirectory: URL? = {
        let args = CommandLine.arguments
        guard let index = args.firstIndex(of: "--screenshots"), args.indices.contains(index + 1) else { return nil }
        return URL(fileURLWithPath: args[index + 1], isDirectory: true)
    }()

    static var isActive: Bool { outputDirectory != nil }

    private static let raised = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue + 1)
    private static let menuBarHeight: CGFloat = 30

    static func run(into directory: URL) {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        NSApp.appearance = NSAppearance(named: .darkAqua)
        NSApp.setActivationPolicy(.regular)

        Task { @MainActor in
            guard let screen = NSScreen.main else { NSApp.terminate(nil); return }
            let backdrop = Backdrop(screen: screen)

            // Settings panes
            let settings = SettingsWindowController()
            if let window = settings.window {
                window.level = raised
                window.setContentSize(NSSize(width: 780, height: 560))
                window.center()
                settings.showWindow(nil)
                window.orderFrontRegardless()
                NSApp.activate()
                for pane in [SettingsPane.general, .gestures, .shortcuts, .exclusions] {
                    settings.select(pane)
                    try? await Task.sleep(nanoseconds: 900_000_000)
                    capture(Screens.flip(window.frame).insetBy(dx: -90, dy: -80),
                            to: directory.appendingPathComponent("settings-\(pane.rawValue).png"))
                }
                window.orderOut(nil)
            }

            // Hero scenes: a sample window and the real snap preview overlay.
            let area = Screens.flip(screen.visibleFrame)
            let desktop = CGRect(x: area.minX, y: area.minY + menuBarHeight,
                                 width: area.width, height: area.height - menuBarHeight)
            let sample = SampleWindow()

            backdrop.show(hint: "Two-finger swipe left on the title bar", symbol: "hand.draw.fill", menuBar: true)
            sample.place(CGRect(x: desktop.minX + desktop.width * 0.40, y: desktop.minY + desktop.height * 0.16,
                                width: desktop.width * 0.48, height: desktop.height * 0.62))
            let leftHalf = CGRect(x: desktop.minX, y: desktop.minY, width: desktop.width / 2, height: desktop.height)
            OverlayController.shared.show(ActionPlan(title: WindowAction.leftHalf.title, symbol: WindowAction.leftHalf.symbol,
                                                     preview: leftHalf, isDestructive: false) {})
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            capture(area, to: directory.appendingPathComponent("hero.png"))

            OverlayController.shared.hide()
            backdrop.show(hint: "Pinch in on the title bar", symbol: "arrow.down.right.and.arrow.up.left", menuBar: true)
            let closing = CGRect(x: desktop.midX - desktop.width * 0.26, y: desktop.minY + desktop.height * 0.14,
                                 width: desktop.width * 0.52, height: desktop.height * 0.64)
            sample.place(closing)
            try? await Task.sleep(nanoseconds: 400_000_000)
            OverlayController.shared.show(ActionPlan(title: WindowAction.close.title, symbol: WindowAction.close.symbol,
                                                     preview: closing, isDestructive: true) {})
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            capture(area, to: directory.appendingPathComponent("pinch-close.png"))

            OverlayController.shared.hide()
            backdrop.show(hint: "Two-finger swipe up-right on the title bar", symbol: "arrow.up.right", menuBar: true)
            sample.place(CGRect(x: desktop.minX + desktop.width * 0.12, y: desktop.minY + desktop.height * 0.30,
                                width: desktop.width * 0.46, height: desktop.height * 0.56))
            try? await Task.sleep(nanoseconds: 400_000_000)
            let quarter = CGRect(x: desktop.midX, y: desktop.minY, width: desktop.width / 2, height: desktop.height / 2)
            OverlayController.shared.show(ActionPlan(title: WindowAction.topRightQuarter.title,
                                                     symbol: WindowAction.topRightQuarter.symbol,
                                                     preview: quarter, isDestructive: false) {})
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            capture(area, to: directory.appendingPathComponent("swipe-quarter.png"))

            NSApp.terminate(nil)
        }
    }

    /// Captures a screen region (global, top-left points) with the system tool.
    private static func capture(_ rect: CGRect, to url: URL) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        process.arguments = ["-x", "-t", "png",
                             "-R\(Int(rect.minX)),\(Int(rect.minY)),\(Int(rect.width)),\(Int(rect.height))",
                             url.path]
        try? process.run()
        process.waitUntilExit()
    }

    // MARK: - Backdrop

    /// Full-screen gradient window placed behind the captured windows.
    private final class Backdrop {
        private let window: NSWindow
        private let hosting: NSHostingView<BackdropView>

        init(screen: NSScreen) {
            window = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
            window.level = .floating
            window.ignoresMouseEvents = true
            window.isReleasedWhenClosed = false
            hosting = NSHostingView(rootView: BackdropView(hint: nil, symbol: nil, menuBar: false,
                                                           topInset: 0, bottomInset: 0))
            window.contentView = hosting
            window.setFrame(screen.frame, display: true)
            window.orderFrontRegardless()
        }

        func show(hint: String?, symbol: String?, menuBar: Bool) {
            let screen = window.screen ?? NSScreen.main!
            let top = screen.frame.maxY - screen.visibleFrame.maxY
            let bottom = screen.visibleFrame.minY - screen.frame.minY
            hosting.rootView = BackdropView(hint: hint, symbol: symbol, menuBar: menuBar, topInset: top, bottomInset: bottom)
        }
    }

    private struct BackdropView: View {
        let hint: String?
        let symbol: String?
        let menuBar: Bool
        let topInset: CGFloat
        let bottomInset: CGFloat

        var body: some View {
            ZStack {
                LinearGradient(colors: [Color(red: 0.27, green: 0.13, blue: 0.50),
                                        Color(red: 0.40, green: 0.22, blue: 0.68),
                                        Color(red: 0.23, green: 0.25, blue: 0.70)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                RadialGradient(colors: [Color(red: 0.62, green: 0.28, blue: 0.75).opacity(0.75), .clear],
                               center: UnitPoint(x: 0.25, y: 0.95), startRadius: 0, endRadius: 900)

                VStack(spacing: 0) {
                    Color.clear.frame(height: topInset)
                    if menuBar { FakeMenuBar() }
                    Spacer()
                    if let hint, let symbol {
                        Label(hint, systemImage: symbol)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                            .background(.black.opacity(0.35), in: Capsule())
                            .overlay(Capsule().strokeBorder(.white.opacity(0.15)))
                            .padding(.bottom, 26)
                    }
                    Color.clear.frame(height: bottomInset)
                }
            }
            .ignoresSafeArea()
        }
    }

    private struct FakeMenuBar: View {
        var body: some View {
            HStack(spacing: 20) {
                Image(systemName: "apple.logo")
                Text("Notes").fontWeight(.bold)
                Text("File")
                Text("Edit")
                Text("View")
                Text("Window")
                Spacer()
                Image(systemName: "hand.draw")
                Image(systemName: "wifi")
                Image(systemName: "battery.100percent")
                Text("Mon Dec 7  9:41")
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .frame(height: menuBarHeight)
            .background(.black.opacity(0.18))
        }
    }

    // MARK: - Sample window

    /// A plain document window standing in for "any app".
    private final class SampleWindow {
        private let window: NSWindow

        init() {
            window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 700, height: 460),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                              backing: .buffered, defer: false)
            window.title = "Trip to Lisbon"
            window.toolbar = NSToolbar(identifier: "Sample")
            window.toolbarStyle = .unified
            window.level = raised
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: SampleDocument())
        }

        func place(_ axRect: CGRect) {
            window.setFrame(Screens.flip(axRect), display: true)
            window.orderFrontRegardless()
            window.makeKey()
        }
    }

    private struct SampleDocument: View {
        private let widths: [CGFloat] = [0.92, 0.86, 0.95, 0.6, 0, 0.9, 0.82, 0.88, 0.4, 0, 0.94, 0.7]

        var body: some View {
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(0..<7, id: \.self) { index in
                        RoundedRectangle(cornerRadius: 5)
                            .fill(.white.opacity(index == 1 ? 0.22 : 0.08))
                            .frame(height: 26)
                    }
                    Spacer()
                }
                .padding(.top, 56)
                .padding(12)
                .frame(width: 200)
                .background(.white.opacity(0.04))

                GeometryReader { proxy in
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Trip to Lisbon")
                            .font(.system(size: 26, weight: .bold))
                        Text("Itinerary, bookings and places to eat")
                            .foregroundStyle(.secondary)
                            .padding(.bottom, 8)
                        ForEach(Array(widths.enumerated()), id: \.offset) { _, width in
                            if width == 0 {
                                Spacer().frame(height: 6)
                            } else {
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(.white.opacity(0.13))
                                    .frame(width: proxy.size.width * width, height: 11)
                            }
                        }
                        Spacer()
                    }
                }
                .padding(.top, 64)
                .padding(.horizontal, 32)
            }
            .background(Color(white: 0.13))
            .ignoresSafeArea()
        }
    }
}
