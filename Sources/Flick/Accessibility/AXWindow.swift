import AppKit
import ApplicationServices

/// A window of another app, driven through the Accessibility API.
/// All frames are in global coordinates with a top-left origin (same as CGEvent / AX).
final class AXWindow {
    let element: AXUIElement
    let pid: pid_t

    init(_ element: AXUIElement) {
        self.element = element
        self.pid = AX.pid(element)
    }

    var windowID: CGWindowID? { AX.windowID(element) }
    var role: String? { AX.string(element, kAXRoleAttribute) }
    var subrole: String? { AX.string(element, kAXSubroleAttribute) }
    var app: NSRunningApplication? { NSRunningApplication(processIdentifier: pid) }

    var isStandardWindow: Bool { subrole == kAXStandardWindowSubrole }

    // MARK: Geometry

    var position: CGPoint? {
        guard let value = AX.copy(element, kAXPositionAttribute), CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var point = CGPoint.zero
        return AXValueGetValue(value as! AXValue, .cgPoint, &point) ? point : nil
    }

    var size: CGSize? {
        guard let value = AX.copy(element, kAXSizeAttribute), CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var size = CGSize.zero
        return AXValueGetValue(value as! AXValue, .cgSize, &size) ? size : nil
    }

    var frame: CGRect? {
        guard let position, let size else { return nil }
        return CGRect(origin: position, size: size)
    }

    func setFrame(_ rect: CGRect) {
        // Apps with "enhanced UI" (VoiceOver-style) animate every AX change, which breaks
        // size+position sequences. Turn it off for the duration of the move.
        let appElement = AXUIElementCreateApplication(pid)
        let enhanced = AX.bool(appElement, "AXEnhancedUserInterface") ?? false
        if enhanced { AX.set(appElement, "AXEnhancedUserInterface", AX.cfBool(false)) }

        // size → position → size: lets the window shrink before moving to a smaller display,
        // then grow back to the requested size once it is there.
        setSize(rect.size)
        setPosition(rect.origin)
        setSize(rect.size)

        if enhanced { AX.set(appElement, "AXEnhancedUserInterface", AX.cfBool(true)) }
    }

    private func setPosition(_ point: CGPoint) {
        var point = point
        guard let value = AXValueCreate(.cgPoint, &point) else { return }
        AX.set(element, kAXPositionAttribute, value)
    }

    private func setSize(_ size: CGSize) {
        var size = size
        guard let value = AXValueCreate(.cgSize, &size) else { return }
        AX.set(element, kAXSizeAttribute, value)
    }

    // MARK: State

    var isMinimized: Bool {
        get { AX.bool(element, kAXMinimizedAttribute) ?? false }
        set { AX.set(element, kAXMinimizedAttribute, AX.cfBool(newValue)) }
    }

    var isFullScreen: Bool {
        AX.bool(element, "AXFullScreen") ?? false
    }

    func toggleFullScreen() {
        let target = !isFullScreen
        if !AX.set(element, "AXFullScreen", AX.cfBool(target)),
           let button = AX.element(element, kAXFullScreenButtonAttribute) {
            AX.press(button)
        }
    }

    func close() {
        if let button = AX.element(element, kAXCloseButtonAttribute) {
            AX.press(button)
        }
    }

    func raise() {
        AXUIElementPerformAction(element, kAXRaiseAction as CFString)
        app?.activate()
    }

    // MARK: Lookup

    /// Walks up from any element (button, toolbar, text…) to the window that contains it.
    static func containing(_ element: AXUIElement) -> AXWindow? {
        var current: AXUIElement? = element
        for _ in 0..<32 {
            guard let node = current else { return nil }
            if AX.string(node, kAXRoleAttribute) == kAXWindowRole { return AXWindow(node) }
            if let window = AX.element(node, kAXWindowAttribute) { return AXWindow(window) }
            current = AX.element(node, kAXParentAttribute)
        }
        return nil
    }

    /// The focused window of the frontmost app.
    static func focused() -> AXWindow? {
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        return AX.element(appElement, kAXFocusedWindowAttribute).map(AXWindow.init)
    }
}

/// Resolves a Dock icon under the cursor to the running app it represents.
enum DockItem {
    static var dockPID: pid_t? {
        NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first?.processIdentifier
    }

    static func runningApp(for element: AXUIElement) -> NSRunningApplication? {
        var current: AXUIElement? = element
        for _ in 0..<3 {
            guard let node = current else { return nil }
            if AX.string(node, kAXSubroleAttribute) == "AXApplicationDockItem" {
                return match(node)
            }
            current = AX.element(node, kAXParentAttribute)
        }
        return nil
    }

    private static func match(_ item: AXUIElement) -> NSRunningApplication? {
        let apps = NSWorkspace.shared.runningApplications
        if let url = AX.url(item, kAXURLAttribute)?.standardizedFileURL,
           let app = apps.first(where: { $0.bundleURL?.standardizedFileURL == url }) {
            return app
        }
        if let title = AX.string(item, kAXTitleAttribute) {
            return apps.first(where: { $0.localizedName == title })
        }
        return nil
    }
}
