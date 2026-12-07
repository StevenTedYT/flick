import Foundation

/// Where a gesture starts.
enum GestureZone {
    case titleBar
    case dock
}

/// Direction of a two-finger swipe, from the user's point of view (where the fingers go).
enum SwipeDirection {
    case up, down, left, right, upLeft, upRight, downLeft, downRight
}

/// Every gesture Flick recognises. Each one maps to a `WindowAction` in Preferences.
enum GestureKind: String, CaseIterable, Identifiable {
    case titleSwipeLeft, titleSwipeRight, titleSwipeUp, titleSwipeDown
    case titleSwipeUpLeft, titleSwipeUpRight, titleSwipeDownLeft, titleSwipeDownRight
    case titlePinchOut, titlePinchIn
    case dockSwipeUp, dockSwipeDown, dockPinchOut, dockPinchIn

    var id: String { rawValue }

    enum Group: String, CaseIterable {
        case swipe = "Title bar · two-finger swipe"
        case pinch = "Title bar · pinch"
        case dock = "Dock icon"
    }

    var group: Group {
        switch self {
        case .titlePinchIn, .titlePinchOut: return .pinch
        case .dockSwipeUp, .dockSwipeDown, .dockPinchIn, .dockPinchOut: return .dock
        default: return .swipe
        }
    }

    var title: String {
        switch self {
        case .titleSwipeLeft: return "Swipe left"
        case .titleSwipeRight: return "Swipe right"
        case .titleSwipeUp: return "Swipe up"
        case .titleSwipeDown: return "Swipe down"
        case .titleSwipeUpLeft: return "Swipe up-left"
        case .titleSwipeUpRight: return "Swipe up-right"
        case .titleSwipeDownLeft: return "Swipe down-left"
        case .titleSwipeDownRight: return "Swipe down-right"
        case .titlePinchOut: return "Pinch out"
        case .titlePinchIn: return "Pinch in"
        case .dockSwipeUp: return "Swipe up"
        case .dockSwipeDown: return "Swipe down"
        case .dockPinchOut: return "Pinch out"
        case .dockPinchIn: return "Pinch in"
        }
    }

    var symbol: String {
        switch self {
        case .titleSwipeLeft: return "arrow.left"
        case .titleSwipeRight: return "arrow.right"
        case .titleSwipeUp, .dockSwipeUp: return "arrow.up"
        case .titleSwipeDown, .dockSwipeDown: return "arrow.down"
        case .titleSwipeUpLeft: return "arrow.up.left"
        case .titleSwipeUpRight: return "arrow.up.right"
        case .titleSwipeDownLeft: return "arrow.down.left"
        case .titleSwipeDownRight: return "arrow.down.right"
        case .titlePinchOut, .dockPinchOut: return "arrow.up.left.and.arrow.down.right"
        case .titlePinchIn, .dockPinchIn: return "arrow.down.right.and.arrow.up.left"
        }
    }

    var defaultAction: WindowAction {
        switch self {
        case .titleSwipeLeft: return .leftHalf
        case .titleSwipeRight: return .rightHalf
        case .titleSwipeUp: return .maximize
        case .titleSwipeDown: return .minimizeOrRestore
        case .titleSwipeUpLeft: return .topLeftQuarter
        case .titleSwipeUpRight: return .topRightQuarter
        case .titleSwipeDownLeft: return .bottomLeftQuarter
        case .titleSwipeDownRight: return .bottomRightQuarter
        case .titlePinchOut: return .toggleFullscreen
        case .titlePinchIn: return .close
        case .dockSwipeUp: return .showAllWindows
        case .dockSwipeDown: return .hideApp
        case .dockPinchOut: return .none
        case .dockPinchIn: return .quitApp
        }
    }

    var availableActions: [WindowAction] {
        group == .dock ? WindowAction.appActions : WindowAction.allCases
    }

    static func swipe(_ direction: SwipeDirection, in zone: GestureZone) -> GestureKind? {
        switch (zone, direction) {
        case (.titleBar, .left): return .titleSwipeLeft
        case (.titleBar, .right): return .titleSwipeRight
        case (.titleBar, .up): return .titleSwipeUp
        case (.titleBar, .down): return .titleSwipeDown
        case (.titleBar, .upLeft): return .titleSwipeUpLeft
        case (.titleBar, .upRight): return .titleSwipeUpRight
        case (.titleBar, .downLeft): return .titleSwipeDownLeft
        case (.titleBar, .downRight): return .titleSwipeDownRight
        case (.dock, .up): return .dockSwipeUp
        case (.dock, .down): return .dockSwipeDown
        default: return nil
        }
    }

    static func pinch(out: Bool, in zone: GestureZone) -> GestureKind {
        switch zone {
        case .titleBar: return out ? .titlePinchOut : .titlePinchIn
        case .dock: return out ? .dockPinchOut : .dockPinchIn
        }
    }
}
