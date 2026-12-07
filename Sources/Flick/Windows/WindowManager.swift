import AppKit

/// What a gesture acts on.
enum GestureTarget {
    case window(AXWindow)
    case app(NSRunningApplication)

    var window: AXWindow? {
        if case .window(let window) = self { return window }
        return nil
    }

    var app: NSRunningApplication? {
        switch self {
        case .window(let window): return window.app
        case .app(let app): return app
        }
    }
}

/// A resolved action: what to show in the preview, and what to run when the gesture ends.
struct ActionPlan {
    var title: String
    var symbol: String
    /// Preview rectangle, global top-left coordinates. `nil` shows a centered HUD instead.
    var preview: CGRect?
    var isDestructive: Bool
    var run: () -> Void
}

/// Computes and applies window layouts. Remembers each window's frame before Flick
/// first moved it, so it can be restored later.
final class WindowManager {
    static let shared = WindowManager()

    private let prefs = Preferences.shared
    private var restoreFrames: [CGWindowID: CGRect] = [:]
    private var lastApplied: [CGWindowID: CGRect] = [:]

    func perform(_ action: WindowAction, on target: GestureTarget) {
        plan(action, for: target)?.run()
    }

    func plan(_ action: WindowAction, for target: GestureTarget) -> ActionPlan? {
        switch action {
        case .none:
            return nil

        case .hideApp, .quitApp, .showAllWindows:
            guard let app = target.app else { return nil }
            return ActionPlan(title: action.title, symbol: action.symbol, preview: target.window?.frame,
                              isDestructive: action.isDestructive) {
                switch action {
                case .hideApp: app.hide()
                case .quitApp: app.terminate()
                default:
                    app.unhide()
                    app.activate(options: [.activateAllWindows])
                }
            }

        case .close:
            guard let window = target.window else { return nil }
            return ActionPlan(title: action.title, symbol: action.symbol, preview: window.frame, isDestructive: true) {
                window.close()
            }

        case .minimize:
            guard let window = target.window else { return nil }
            return minimizePlan(window)

        case .toggleFullscreen:
            guard let window = target.window else { return nil }
            let screen = window.frame.flatMap(Screens.screen(for:)) ?? NSScreen.main
            let preview = window.isFullScreen ? window.frame : screen.map(Screens.frame(of:))
            return ActionPlan(title: window.isFullScreen ? "Exit full screen" : "Full screen",
                              symbol: action.symbol, preview: preview, isDestructive: false) {
                window.toggleFullScreen()
            }

        case .minimizeOrRestore:
            guard let window = target.window else { return nil }
            if let restore = pendingRestore(for: window) {
                return framePlan(window, to: restore, title: WindowAction.restore.title, symbol: WindowAction.restore.symbol)
            }
            return minimizePlan(window)

        default:
            guard let window = target.window,
                  let current = window.frame,
                  let screen = Screens.screen(for: current),
                  let rect = frame(for: action, window: window, current: current, screen: screen)
            else { return nil }
            return framePlan(window, to: rect, title: action.title, symbol: action.symbol)
        }
    }

    // MARK: Plans

    private func minimizePlan(_ window: AXWindow) -> ActionPlan {
        ActionPlan(title: WindowAction.minimize.title, symbol: WindowAction.minimize.symbol,
                   preview: window.frame, isDestructive: false) {
            window.isMinimized = true
        }
    }

    private func framePlan(_ window: AXWindow, to rect: CGRect, title: String, symbol: String) -> ActionPlan {
        ActionPlan(title: title, symbol: symbol, preview: rect, isDestructive: false) { [weak self] in
            self?.apply(rect, to: window)
        }
    }

    private func apply(_ rect: CGRect, to window: AXWindow) {
        guard let current = window.frame else { return }
        if let id = window.windowID {
            // Remember the "free" frame only if the user placed it there (not Flick).
            if let last = lastApplied[id], approxEqual(current, last) {
                // keep existing restore frame
            } else {
                restoreFrames[id] = current
            }
            if let restore = restoreFrames[id], approxEqual(rect, restore) {
                restoreFrames[id] = nil
                lastApplied[id] = nil
            } else {
                lastApplied[id] = rect
            }
        }
        window.setFrame(rect)
    }

    /// Restore frame, if Flick moved this window and the user has not moved it since.
    private func pendingRestore(for window: AXWindow) -> CGRect? {
        guard let id = window.windowID, let current = window.frame,
              let last = lastApplied[id], approxEqual(current, last) else { return nil }
        return restoreFrames[id]
    }

    // MARK: Layout

    private func frame(for action: WindowAction, window: AXWindow, current: CGRect, screen: NSScreen) -> CGRect? {
        let visible = Screens.visibleFrame(of: screen)
        func part(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, in v: CGRect = visible) -> CGRect {
            CGRect(x: v.minX + v.width * x, y: v.minY + v.height * y,
                   width: v.width * w, height: v.height * h).integral
        }

        switch action {
        case .leftHalf: return smartSide(left: true, current: current, screen: screen)
        case .rightHalf: return smartSide(left: false, current: current, screen: screen)
        case .topHalf: return part(0, 0, 1, 0.5)
        case .bottomHalf: return part(0, 0.5, 1, 0.5)
        case .topLeftQuarter: return part(0, 0, 0.5, 0.5)
        case .topRightQuarter: return part(0.5, 0, 0.5, 0.5)
        case .bottomLeftQuarter: return part(0, 0.5, 0.5, 0.5)
        case .bottomRightQuarter: return part(0.5, 0.5, 0.5, 0.5)
        case .leftThird: return part(0, 0, 1.0 / 3, 1)
        case .centerThird: return part(1.0 / 3, 0, 1.0 / 3, 1)
        case .rightThird: return part(2.0 / 3, 0, 1.0 / 3, 1)
        case .leftTwoThirds: return part(0, 0, 2.0 / 3, 1)
        case .rightTwoThirds: return part(1.0 / 3, 0, 2.0 / 3, 1)

        case .maximize:
            let maximized = visible.integral
            if approxEqual(current, maximized), let restore = pendingRestore(for: window) {
                return restore
            }
            return maximized

        case .center:
            let size = CGSize(width: min(current.width, visible.width), height: min(current.height, visible.height))
            return CGRect(x: visible.midX - size.width / 2, y: visible.midY - size.height / 2,
                          width: size.width, height: size.height).integral

        case .restore:
            return pendingRestore(for: window)

        case .nextDisplay, .previousDisplay:
            guard let target = Screens.cycle(from: screen, forward: action == .nextDisplay) else { return nil }
            return translate(current, from: screen, to: target)

        default:
            return nil
        }
    }

    /// Left/right half with two extras:
    /// - already on that half and a display exists on that side → jump to the facing half of that display;
    /// - otherwise cycle ½ → ⅔ → ⅓ → ½.
    private func smartSide(left: Bool, current: CGRect, screen: NSScreen) -> CGRect {
        let v = Screens.visibleFrame(of: screen)
        func side(_ fraction: CGFloat, on frame: CGRect, left: Bool) -> CGRect {
            let width = frame.width * fraction
            return CGRect(x: left ? frame.minX : frame.maxX - width, y: frame.minY,
                          width: width, height: frame.height).integral
        }
        let half = side(0.5, on: v, left: left)
        let twoThirds = side(2.0 / 3, on: v, left: left)
        let third = side(1.0 / 3, on: v, left: left)

        if approxEqual(current, half) {
            if prefs.moveAcrossDisplays, let other = Screens.neighbor(of: screen, left ? .left : .right) {
                return side(0.5, on: Screens.visibleFrame(of: other), left: !left)
            }
            return prefs.cycleSizes ? twoThirds : half
        }
        if prefs.cycleSizes {
            if approxEqual(current, twoThirds) { return third }
            if approxEqual(current, third) { return half }
        }
        return half
    }

    /// Same relative position and size on another display.
    private func translate(_ rect: CGRect, from source: NSScreen, to destination: NSScreen) -> CGRect {
        let a = Screens.visibleFrame(of: source)
        let b = Screens.visibleFrame(of: destination)
        let sx = b.width / a.width, sy = b.height / a.height
        return CGRect(x: b.minX + (rect.minX - a.minX) * sx,
                      y: b.minY + (rect.minY - a.minY) * sy,
                      width: min(rect.width * sx, b.width),
                      height: min(rect.height * sy, b.height)).integral
    }

    /// Windows with size increments (Terminal…) never land exactly on the requested frame.
    private func approxEqual(_ a: CGRect, _ b: CGRect, tolerance: CGFloat = 24) -> Bool {
        abs(a.minX - b.minX) <= tolerance && abs(a.minY - b.minY) <= tolerance &&
            abs(a.width - b.width) <= tolerance && abs(a.height - b.height) <= tolerance
    }
}
