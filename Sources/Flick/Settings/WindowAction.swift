import Foundation

/// Everything Flick can do to a window or an app.
enum WindowAction: String, CaseIterable, Identifiable {
    case none

    // Halves
    case leftHalf, rightHalf, topHalf, bottomHalf
    // Quarters
    case topLeftQuarter, topRightQuarter, bottomLeftQuarter, bottomRightQuarter
    // Thirds
    case leftThird, centerThird, rightThird, leftTwoThirds, rightTwoThirds
    // Whole screen
    case maximize, center, restore
    // Displays
    case nextDisplay, previousDisplay
    // Window state
    case minimize, minimizeOrRestore, close, toggleFullscreen
    // App
    case hideApp, quitApp, showAllWindows

    var id: String { rawValue }

    var title: String {
        switch self {
        case .none: return "Do nothing"
        case .leftHalf: return "Left half"
        case .rightHalf: return "Right half"
        case .topHalf: return "Top half"
        case .bottomHalf: return "Bottom half"
        case .topLeftQuarter: return "Top-left quarter"
        case .topRightQuarter: return "Top-right quarter"
        case .bottomLeftQuarter: return "Bottom-left quarter"
        case .bottomRightQuarter: return "Bottom-right quarter"
        case .leftThird: return "Left third"
        case .centerThird: return "Center third"
        case .rightThird: return "Right third"
        case .leftTwoThirds: return "Left two thirds"
        case .rightTwoThirds: return "Right two thirds"
        case .maximize: return "Maximize"
        case .center: return "Center"
        case .restore: return "Restore"
        case .nextDisplay: return "Move to next display"
        case .previousDisplay: return "Move to previous display"
        case .minimize: return "Minimize"
        case .minimizeOrRestore: return "Restore, or minimize"
        case .close: return "Close window"
        case .toggleFullscreen: return "Toggle full screen"
        case .hideApp: return "Hide app"
        case .quitApp: return "Quit app"
        case .showAllWindows: return "Show all app windows"
        }
    }

    var symbol: String {
        switch self {
        case .none: return "nosign"
        case .leftHalf: return "rectangle.lefthalf.filled"
        case .rightHalf: return "rectangle.righthalf.filled"
        case .topHalf: return "rectangle.tophalf.filled"
        case .bottomHalf: return "rectangle.bottomhalf.filled"
        case .topLeftQuarter: return "rectangle.inset.topleft.filled"
        case .topRightQuarter: return "rectangle.inset.topright.filled"
        case .bottomLeftQuarter: return "rectangle.inset.bottomleft.filled"
        case .bottomRightQuarter: return "rectangle.inset.bottomright.filled"
        case .leftThird, .leftTwoThirds: return "rectangle.leadingthird.inset.filled"
        case .centerThird: return "rectangle.center.inset.filled"
        case .rightThird, .rightTwoThirds: return "rectangle.trailingthird.inset.filled"
        case .maximize: return "rectangle.fill"
        case .center: return "rectangle.center.inset.filled"
        case .restore: return "arrow.uturn.backward"
        case .nextDisplay: return "arrow.right.to.line"
        case .previousDisplay: return "arrow.left.to.line"
        case .minimize, .minimizeOrRestore: return "minus.rectangle"
        case .close: return "xmark.rectangle"
        case .toggleFullscreen: return "arrow.up.left.and.arrow.down.right"
        case .hideApp: return "eye.slash"
        case .quitApp: return "power"
        case .showAllWindows: return "macwindow.on.rectangle"
        }
    }

    var isDestructive: Bool { self == .close || self == .quitApp }

    /// Actions that make sense on a Dock icon (no window involved).
    static let appActions: [WindowAction] = [.none, .showAllWindows, .hideApp, .quitApp]
}
