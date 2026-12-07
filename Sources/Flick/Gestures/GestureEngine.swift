import AppKit

/// Low-level gesture capture.
///
/// A session-wide CGEventTap watches trackpad scroll events (two-finger swipes) and
/// magnify events (pinches). When a gesture *begins* over a window title bar or a Dock
/// icon, Flick claims it: every event of that gesture (and its momentum) is swallowed so
/// the app underneath never scrolls or zooms. On release, the mapped action runs.
final class GestureEngine {
    static let shared = GestureEngine()

    /// NSEventType raw values that CGEventType does not name.
    private enum RawType {
        static let gesture: UInt32 = 29
        static let magnify: UInt32 = 30
    }

    private struct Tracking {
        let target: GestureTarget
        let zone: GestureZone
        var dx: CGFloat = 0   // swipe: finger travel right (+) / pinch: total magnification
        var dy: CGFloat = 0   // swipe: finger travel up (+)
    }

    private let prefs = Preferences.shared
    private let overlay = OverlayController.shared

    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    private var swipe: Tracking?
    private var pinch: Tracking?
    private var swallowingMomentum = false
    private var previewedGesture: GestureKind?

    var isRunning: Bool { tap != nil }

    // MARK: Lifecycle

    @discardableResult
    func start() -> Bool {
        guard tap == nil else { return true }
        let mask: CGEventMask = (1 << CGEventMask(CGEventType.scrollWheel.rawValue))
            | (1 << CGEventMask(RawType.gesture))
            | (1 << CGEventMask(RawType.magnify))

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: gestureEngineCallback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            NSLog("Flick: could not create event tap (Accessibility permission missing?)")
            return false
        }

        self.tap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        runLoopSource = source
        CGEvent.tapEnable(tap: tap, enable: true)
        return true
    }

    func stop() {
        if let tap { CGEvent.tapEnable(tap: tap, enable: false) }
        if let runLoopSource { CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes) }
        tap = nil
        runLoopSource = nil
        reset()
    }

    private func reset() {
        swipe = nil
        pinch = nil
        swallowingMomentum = false
        previewedGesture = nil
        overlay.hide()
    }

    // MARK: Event dispatch

    fileprivate func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        let pass = Unmanaged.passUnretained(event)

        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            // The system disables slow taps; turn it straight back on.
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return pass
        case .scrollWheel:
            return handleScroll(event) ? nil : pass
        default:
            if type.rawValue == RawType.magnify {
                return handleMagnify(event) ? nil : pass
            }
            return pass
        }
    }

    // MARK: Swipes

    /// Returns true when the event is consumed.
    private func handleScroll(_ event: CGEvent) -> Bool {
        guard prefs.isEnabled,
              let ns = NSEvent(cgEvent: event),
              ns.hasPreciseScrollingDeltas   // trackpad / Magic Mouse only, not wheel mice
        else { return false }

        let phase = ns.phase
        let momentum = ns.momentumPhase

        // After a claimed swipe, eat the inertial scroll that follows the finger lift.
        if swallowingMomentum {
            if !momentum.isEmpty {
                if momentum.contains(.ended) || momentum.contains(.cancelled) { swallowingMomentum = false }
                return true
            }
            swallowingMomentum = false
        }

        if var tracking = swipe {
            let (fx, fy) = fingerDelta(ns)
            tracking.dx += fx
            tracking.dy += fy

            if phase.contains(.ended) || phase.contains(.cancelled) {
                swipe = nil
                swallowingMomentum = true
                finish(gesture: phase.contains(.cancelled) ? nil : swipeGesture(tracking), target: tracking.target)
            } else {
                swipe = tracking
                preview(gesture: swipeGesture(tracking), target: tracking.target)
            }
            return true
        }

        if phase.contains(.began), let (target, zone) = resolveTarget(at: event.location, flags: event.flags) {
            var tracking = Tracking(target: target, zone: zone)
            (tracking.dx, tracking.dy) = fingerDelta(ns)
            swipe = tracking
            return true
        }

        return false
    }

    /// Converts scroll deltas into physical finger movement (right / up positive),
    /// whatever the "natural scrolling" setting is.
    private func fingerDelta(_ event: NSEvent) -> (CGFloat, CGFloat) {
        let natural = event.isDirectionInvertedFromDevice
        let fx = natural ? event.scrollingDeltaX : -event.scrollingDeltaX
        let fy = natural ? -event.scrollingDeltaY : event.scrollingDeltaY
        return (fx, fy)
    }

    private func swipeGesture(_ tracking: Tracking) -> GestureKind? {
        guard let direction = direction(dx: tracking.dx, dy: tracking.dy) else { return nil }
        return GestureKind.swipe(direction, in: tracking.zone)
    }

    private func direction(dx: CGFloat, dy: CGFloat) -> SwipeDirection? {
        guard hypot(dx, dy) >= prefs.swipeThreshold else { return nil }
        var angle = atan2(dy, dx) * 180 / .pi
        if angle < 0 { angle += 360 }

        // Cardinal directions get a ±25° cone; the rest is diagonal.
        let cardinal = (angle / 90).rounded() * 90
        if !prefs.diagonalSwipes || abs(angle - cardinal) <= 25 {
            switch Int(cardinal) % 360 {
            case 0: return .right
            case 90: return .up
            case 180: return .left
            default: return .down
            }
        }
        switch angle {
        case 0..<90: return .upRight
        case 90..<180: return .upLeft
        case 180..<270: return .downLeft
        default: return .downRight
        }
    }

    // MARK: Pinches

    private func handleMagnify(_ event: CGEvent) -> Bool {
        guard prefs.isEnabled, let ns = NSEvent(cgEvent: event), ns.type == .magnify else { return false }
        let phase = ns.phase

        if var tracking = pinch {
            tracking.dx += ns.magnification
            if phase.contains(.ended) || phase.contains(.cancelled) {
                pinch = nil
                finish(gesture: phase.contains(.cancelled) ? nil : pinchGesture(tracking), target: tracking.target)
            } else {
                pinch = tracking
                preview(gesture: pinchGesture(tracking), target: tracking.target)
            }
            return true
        }

        if phase.contains(.began), let (target, zone) = resolveTarget(at: event.location, flags: event.flags) {
            pinch = Tracking(target: target, zone: zone, dx: ns.magnification)
            return true
        }
        return false
    }

    private func pinchGesture(_ tracking: Tracking) -> GestureKind? {
        guard abs(tracking.dx) >= prefs.pinchThreshold else { return nil }
        return GestureKind.pinch(out: tracking.dx > 0, in: tracking.zone)
    }

    // MARK: Preview & commit

    private func preview(gesture: GestureKind?, target: GestureTarget) {
        guard prefs.showPreview else { return }
        guard gesture != previewedGesture else { return }
        previewedGesture = gesture
        if let gesture, let plan = WindowManager.shared.plan(prefs.action(for: gesture), for: target) {
            overlay.show(plan)
        } else {
            overlay.hide()
        }
    }

    private func finish(gesture: GestureKind?, target: GestureTarget) {
        previewedGesture = nil
        overlay.hide()
        guard let gesture else { return }
        WindowManager.shared.perform(prefs.action(for: gesture), on: target)
    }

    // MARK: Hit testing

    private func resolveTarget(at point: CGPoint, flags: CGEventFlags) -> (GestureTarget, GestureZone)? {
        guard let element = AX.element(at: point) else { return nil }
        let pid = AX.pid(element)
        if pid == ProcessInfo.processInfo.processIdentifier { return nil }

        if pid == DockItem.dockPID {
            guard let app = DockItem.runningApp(for: element), !prefs.isExcluded(bundleID: app.bundleIdentifier) else {
                return nil
            }
            return (.app(app), .dock)
        }

        guard let window = AXWindow.containing(element),
              window.isStandardWindow,
              !window.isFullScreen,
              !prefs.isExcluded(bundleID: window.app?.bundleIdentifier),
              let frame = window.frame
        else { return nil }

        let anywhere = prefs.anywhereModifier.isPressed(in: flags)
        let onTitleBar = point.y >= frame.minY && point.y <= frame.minY + prefs.titleBarHeight
        return (anywhere || onTitleBar) ? (.window(window), .titleBar) : nil
    }
}

/// C callback for the event tap; forwards to the engine on the main run loop.
private func gestureEngineCallback(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    userInfo: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let userInfo else { return Unmanaged.passUnretained(event) }
    let engine = Unmanaged<GestureEngine>.fromOpaque(userInfo).takeUnretainedValue()
    return engine.handle(type: type, event: event)
}
