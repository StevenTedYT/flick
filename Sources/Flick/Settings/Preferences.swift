import Foundation
import CoreGraphics

/// Key that, when held, lets a gesture start anywhere on a window (not only on its title bar).
enum ModifierKey: String, CaseIterable, Identifiable {
    case none, option, control, command, function

    var id: String { rawValue }

    var title: String {
        switch self {
        case .none: return "Off"
        case .option: return "⌥ Option"
        case .control: return "⌃ Control"
        case .command: return "⌘ Command"
        case .function: return "fn"
        }
    }

    func isPressed(in flags: CGEventFlags) -> Bool {
        switch self {
        case .none: return false
        case .option: return flags.contains(.maskAlternate)
        case .control: return flags.contains(.maskControl)
        case .command: return flags.contains(.maskCommand)
        case .function: return flags.contains(.maskSecondaryFn)
        }
    }
}

/// All user settings, persisted in UserDefaults.
final class Preferences: ObservableObject {
    static let shared = Preferences()

    private let defaults = UserDefaults.standard

    @Published var isEnabled: Bool { didSet { defaults.set(isEnabled, forKey: "isEnabled") } }
    @Published var showPreview: Bool { didSet { defaults.set(showPreview, forKey: "showPreview") } }
    @Published var showMenuBarIcon: Bool { didSet { defaults.set(showMenuBarIcon, forKey: "showMenuBarIcon") } }
    /// Minimum finger travel (points) before a swipe counts.
    @Published var swipeThreshold: Double { didSet { defaults.set(swipeThreshold, forKey: "swipeThreshold") } }
    /// Minimum accumulated magnification before a pinch counts.
    @Published var pinchThreshold: Double { didSet { defaults.set(pinchThreshold, forKey: "pinchThreshold") } }
    /// Height of the band at the top of a window treated as its title bar.
    @Published var titleBarHeight: Double { didSet { defaults.set(titleBarHeight, forKey: "titleBarHeight") } }
    @Published var anywhereModifier: ModifierKey { didSet { defaults.set(anywhereModifier.rawValue, forKey: "anywhereModifier") } }
    @Published var diagonalSwipes: Bool { didSet { defaults.set(diagonalSwipes, forKey: "diagonalSwipes") } }
    @Published var moveAcrossDisplays: Bool { didSet { defaults.set(moveAcrossDisplays, forKey: "moveAcrossDisplays") } }
    @Published var cycleSizes: Bool { didSet { defaults.set(cycleSizes, forKey: "cycleSizes") } }
    @Published var hotkeysEnabled: Bool { didSet { defaults.set(hotkeysEnabled, forKey: "hotkeysEnabled") } }
    @Published var excludedBundleIDs: [String] { didSet { defaults.set(excludedBundleIDs, forKey: "excludedBundleIDs") } }
    @Published private(set) var mapping: [String: String] { didSet { defaults.set(mapping, forKey: "gestureMapping") } }

    private init() {
        defaults.register(defaults: [
            "isEnabled": true,
            "showPreview": true,
            "showMenuBarIcon": true,
            "swipeThreshold": 30.0,
            "pinchThreshold": 0.25,
            "titleBarHeight": 44.0,
            "anywhereModifier": ModifierKey.option.rawValue,
            "diagonalSwipes": true,
            "moveAcrossDisplays": true,
            "cycleSizes": true,
            "hotkeysEnabled": true,
        ])
        isEnabled = defaults.bool(forKey: "isEnabled")
        showPreview = defaults.bool(forKey: "showPreview")
        showMenuBarIcon = defaults.bool(forKey: "showMenuBarIcon")
        swipeThreshold = defaults.double(forKey: "swipeThreshold")
        pinchThreshold = defaults.double(forKey: "pinchThreshold")
        titleBarHeight = defaults.double(forKey: "titleBarHeight")
        anywhereModifier = ModifierKey(rawValue: defaults.string(forKey: "anywhereModifier") ?? "") ?? .option
        diagonalSwipes = defaults.bool(forKey: "diagonalSwipes")
        moveAcrossDisplays = defaults.bool(forKey: "moveAcrossDisplays")
        cycleSizes = defaults.bool(forKey: "cycleSizes")
        hotkeysEnabled = defaults.bool(forKey: "hotkeysEnabled")
        excludedBundleIDs = defaults.stringArray(forKey: "excludedBundleIDs") ?? []
        mapping = (defaults.dictionary(forKey: "gestureMapping") as? [String: String]) ?? [:]
    }

    func action(for gesture: GestureKind) -> WindowAction {
        mapping[gesture.rawValue].flatMap(WindowAction.init(rawValue:)) ?? gesture.defaultAction
    }

    func setAction(_ action: WindowAction, for gesture: GestureKind) {
        mapping[gesture.rawValue] = action.rawValue
    }

    func resetGestures() {
        mapping = [:]
    }

    func isExcluded(bundleID: String?) -> Bool {
        guard let bundleID else { return false }
        return excludedBundleIDs.contains(bundleID)
    }
}
