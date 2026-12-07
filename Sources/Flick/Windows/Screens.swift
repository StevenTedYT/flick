import AppKit

/// Screen geometry helpers. Cocoa uses a bottom-left origin; AX/CGEvent use top-left.
/// `flip` converts between the two (it is its own inverse).
enum Screens {
    enum Direction { case left, right, up, down }

    static var primaryHeight: CGFloat { NSScreen.screens.first?.frame.maxY ?? 0 }

    static func flip(_ rect: CGRect) -> CGRect {
        CGRect(x: rect.minX, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
    }

    static func frame(of screen: NSScreen) -> CGRect { flip(screen.frame) }
    static func visibleFrame(of screen: NSScreen) -> CGRect { flip(screen.visibleFrame) }

    static func screen(at point: CGPoint) -> NSScreen? {
        NSScreen.screens.first { frame(of: $0).contains(point) }
    }

    /// Screen holding the largest part of a rect.
    static func screen(for rect: CGRect) -> NSScreen? {
        var best: NSScreen?
        var bestArea: CGFloat = 0
        for screen in NSScreen.screens {
            let overlap = frame(of: screen).intersection(rect)
            guard !overlap.isNull else { continue }
            let area = overlap.width * overlap.height
            if area > bestArea {
                best = screen
                bestArea = area
            }
        }
        return best ?? screen(at: CGPoint(x: rect.midX, y: rect.midY)) ?? NSScreen.main
    }

    /// Closest display physically located in a direction.
    static func neighbor(of screen: NSScreen, _ direction: Direction) -> NSScreen? {
        let origin = frame(of: screen)
        let candidates = NSScreen.screens.filter { other in
            guard other != screen else { return false }
            let f = frame(of: other)
            switch direction {
            case .left: return f.maxX <= origin.minX + 1
            case .right: return f.minX >= origin.maxX - 1
            case .up: return f.maxY <= origin.minY + 1
            case .down: return f.minY >= origin.maxY - 1
            }
        }
        return candidates.min { distance(frame(of: $0), origin) < distance(frame(of: $1), origin) }
    }

    /// Next / previous display, ordered left to right, wrapping around.
    static func cycle(from screen: NSScreen, forward: Bool) -> NSScreen? {
        let ordered = NSScreen.screens.sorted { frame(of: $0).minX < frame(of: $1).minX }
        guard ordered.count > 1, let index = ordered.firstIndex(of: screen) else { return nil }
        let next = (index + (forward ? 1 : -1) + ordered.count) % ordered.count
        return ordered[next]
    }

    private static func distance(_ a: CGRect, _ b: CGRect) -> CGFloat {
        hypot(a.midX - b.midX, a.midY - b.midY)
    }
}
