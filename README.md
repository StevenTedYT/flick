# Flick

**Window management with trackpad gestures, for macOS.** Free and open source.

Swipe on a window's title bar to snap it. Pinch to go full screen or close it. Swipe on a Dock icon to hide or quit an app. A live preview shows where the window will land before you lift your fingers.

Flick is a native Swift app (AppKit + SwiftUI). It lives in the menu bar, has no dependencies, and needs macOS 13 or later.

## Gestures

All gestures use **two fingers** on the trackpad. They start on a window's **title bar**, or **anywhere on the window while holding ⌥** (configurable).

| Gesture (title bar) | Default action |
| --- | --- |
| Swipe ← / → | Left / right half. Swipe again: move to the next display on that side, or cycle ½ → ⅔ → ⅓ |
| Swipe ↑ | Maximize (swipe ↑ again to restore) |
| Swipe ↓ | Restore if Flick moved the window, otherwise minimize |
| Swipe ↖ ↗ ↙ ↘ | Quarters |
| Pinch out | Toggle full screen |
| Pinch in | Close window |

| Gesture (Dock icon) | Default action |
| --- | --- |
| Swipe ↑ | Show all the app's windows |
| Swipe ↓ | Hide the app |
| Pinch in | Quit the app |

Every gesture can be remapped in **Settings → Gestures** to any of 25 actions (halves, quarters, thirds, two-thirds, maximize, center, restore, next/previous display, minimize, close, full screen, hide, quit…).

Swipe back toward the start before lifting your fingers to cancel.

## Keyboard shortcuts

Act on the focused window. Can be turned off in Settings.

| Shortcut | Action |
| --- | --- |
| ⌃⌥ ← → ↑ ↓ | Halves |
| ⌃⌥ U I J K | Quarters |
| ⌃⌥ D F G | Thirds |
| ⌃⌥ ↩ | Maximize |
| ⌃⌥ C | Center |
| ⌃⌥ ⌫ | Restore |
| ⌃⌥⌘ ← → | Previous / next display |

## Install from source

Requires Xcode command line tools (Swift 5.10+).

```bash
git clone https://github.com/StevenTedYT/flick.git && cd flick
make install      # builds build/Flick.app, copies it to /Applications and opens it
```

Other targets: `make build` (debug build), `make app` (bundle only), `make run`, `make clean`.

On first launch, macOS asks for **Accessibility** access (System Settings → Privacy & Security → Accessibility). Flick needs it to read trackpad gestures and move windows. Gestures start as soon as access is granted, no restart needed.

> **Rebuilding?** `make app` signs with the first "Apple Development" certificate in your keychain, so the Accessibility permission survives rebuilds. Without one it falls back to ad-hoc signing: macOS then treats each rebuild as a new app, and you need `tccutil reset Accessibility app.flick.Flick` and to enable Flick again. Pick a certificate with `SIGN_IDENTITY="…" make app`.

## How it works

```
Sources/Flick
├── App/            main.swift, AppDelegate (menu bar item, permission flow)
├── Gestures/
│   ├── GestureEngine.swift   CGEventTap on scroll + magnify events
│   └── HotkeyManager.swift   Carbon global hotkeys
├── Accessibility/  AX helpers, AXWindow wrapper, Dock item lookup
├── Windows/
│   ├── WindowManager.swift   layouts, restore memory, action plans
│   └── Screens.swift         coordinate flipping, display neighbors
├── UI/             snap preview overlay, SwiftUI settings window
└── Settings/       Preferences (UserDefaults), GestureKind, WindowAction
```

1. **Capture.** A session event tap receives every scroll and magnify event. Two-finger trackpad swipes arrive as scroll events with a phase (`began`, `changed`, `ended`) and pinches as magnify events.
2. **Claim.** When a gesture *begins*, Flick hit-tests the point with `AXUIElementCopyElementAtPosition`. If it lands on a title bar (top `titleBarHeight` points of a standard window), on a window with the modifier held, or on a running app's Dock icon, Flick claims the gesture. It swallows all of its events and the momentum after it, so the app underneath never scrolls or zooms.
3. **Preview.** While the fingers move, the accumulated travel gives a direction (8 sectors, ±25° cones for cardinals). The mapped action is resolved into an `ActionPlan` whose target frame is drawn by a click-through overlay panel.
4. **Act.** On release, the plan runs: frames are set through `kAXPositionAttribute` / `kAXSizeAttribute`, minimize / full screen / close go through AX attributes and buttons, app actions through `NSRunningApplication`.

Natural scrolling is handled: deltas are converted back to physical finger direction with `isDirectionInvertedFromDevice`.

## Status

Early (v0.1). Known gaps:

- Pinch detection relies on magnify events reaching a session event tap. If an app still zooms on pinch, please open an issue with the app name.
- Spaces gestures, the resizable grid, and Magic Mouse–specific gestures are not implemented yet.
- Shortcuts are fixed (not yet customizable).

## Contributing

Issues and pull requests are welcome. Keep the app dependency-free and native. Run `make app` and test on a real trackpad before opening a PR.

## License

[MIT](LICENSE)
