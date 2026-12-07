<p align="center">
  <img src="docs/icon.png" width="128" alt="Flick icon">
</p>

<h1 align="center">Flick</h1>

<p align="center">
  <strong>Manage your windows with a flick of two fingers.</strong><br>
  A small native macOS app that snaps, maximizes, minimizes and closes windows<br>
  with trackpad gestures on their title bar, and quits or hides apps from the Dock.
</p>

<p align="center">
  <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-000?logo=apple&logoColor=white">
  <img alt="Swift 5.10" src="https://img.shields.io/badge/Swift-5.10-F05138?logo=swift&logoColor=white">
  <img alt="SwiftUI" src="https://img.shields.io/badge/UI-SwiftUI%20%2B%20AppKit-0A84FF">
  <img alt="Apple Silicon + Intel" src="https://img.shields.io/badge/Apple%20Silicon%20%2B%20Intel-supported-555">
  <a href="LICENSE"><img alt="MIT License" src="https://img.shields.io/badge/license-MIT-2EA44F"></a>
  <img alt="No dependencies" src="https://img.shields.io/badge/dependencies-none-8A2BE2">
</p>

<p align="center">
  <img src="docs/screenshots/hero.jpg" width="840" alt="Swiping left on a title bar shows where the window will snap">
</p>

---

## Why

On macOS, tiling a window means dragging it to the edge of the screen and waiting, or reaching for a menu. Your fingers are already on the trackpad.

With Flick, you swipe two fingers on a window's title bar and the window snaps where you swiped. A translucent preview shows where it will land before you lift your fingers. If you change your mind, swipe back and nothing happens.

## Features

- **Swipe to snap**: left and right halves, quarters with diagonal swipes, maximize with a swipe up.
- **Smart repeats**:
  - swipe left again on a left-half window to move it to the display on your left;
  - with a single display, repeated swipes cycle the width ½ → ⅔ → ⅓.
- **Pinch on the title bar**: pinch out for full screen, pinch in to close the window.
- **Swipe down** restores a window Flick moved, or minimizes it otherwise.
- **Dock gestures**: swipe up on an icon to show all of the app's windows, down to hide the app, pinch in to quit it.
- **Gesture anywhere on a window** while holding ⌥ (configurable: ⌃, ⌘, fn, or off).
- **Live snap preview**, red for destructive actions (close, quit).
- **Every gesture is remappable** to one of 25 actions: halves, quarters, thirds, two-thirds, center, restore, next/previous display, minimize, full screen, hide, quit…
- **Keyboard shortcuts** (⌃⌥ + arrows and more) for the focused window.
- **Excluded apps** where Flick stays out of the way.
- **Quiet and local**: menu bar icon (which you can hide), Dock icon only while the settings are open, no network access, no telemetry.

## Gestures

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/swipe-quarter.jpg" alt="Diagonal swipe snapping to a quarter"></td>
    <td width="50%"><img src="docs/screenshots/pinch-close.jpg" alt="Pinch in to close a window"></td>
  </tr>
  <tr>
    <td align="center"><b>Swipe diagonally</b> to snap to a quarter of the screen.</td>
    <td align="center"><b>Pinch in</b> on the title bar to close the window.</td>
  </tr>
</table>

| On a title bar (two fingers) | Default action |
| --- | --- |
| Swipe `←` / `→` | Left / right half. Again: next display on that side, or cycle ½ → ⅔ → ⅓ |
| Swipe `↑` | Maximize. Again: restore |
| Swipe `↓` | Restore if Flick moved the window, minimize otherwise |
| Swipe `↖` `↗` `↙` `↘` | Quarters |
| Pinch out | Toggle full screen |
| Pinch in | Close the window |

| On a Dock icon | Default action |
| --- | --- |
| Swipe `↑` | Show all the app's windows |
| Swipe `↓` | Hide the app |
| Pinch in | Quit the app |

Hold `⌥` to start any title bar gesture from anywhere on the window.

## Screenshots

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/settings-general.jpg" alt="General settings"></td>
    <td width="50%"><img src="docs/screenshots/settings-gestures.jpg" alt="Gesture mapping"></td>
  </tr>
  <tr>
    <td align="center"><b>General</b>: permission status, preview, modifier key, sensitivity.</td>
    <td align="center"><b>Gestures</b>: pick the action for each gesture.</td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/settings-shortcuts.jpg" alt="Keyboard shortcuts"></td>
    <td width="50%"><img src="docs/screenshots/settings-exclusions.jpg" alt="Excluded apps"></td>
  </tr>
  <tr>
    <td align="center"><b>Shortcuts</b>: the same layouts from the keyboard.</td>
    <td align="center"><b>Excluded apps</b>: apps where gestures pass through untouched.</td>
  </tr>
</table>

## Installation

Requires **macOS 14 Sonoma** or later and **Xcode 15.3+** (or the Command Line Tools with Swift 5.10+).

```bash
git clone https://github.com/StevenTedYT/flick.git
cd flick
make install
```

This builds the app, copies it to `/Applications` and launches it. Since it is built on your own Mac, Gatekeeper won't block it.

On first launch, macOS asks for **Accessibility** access. Flick needs it to see trackpad gestures and move windows. Enable Flick in **System Settings ▸ Privacy & Security ▸ Accessibility**: the banner in Flick's settings turns green and gestures work right away, without a restart.

> `make app` only produces `build/Flick.app`. Add `UNIVERSAL=1` for an Apple Silicon + Intel build.

> **Accessibility toggle on but nothing happens?** The build script signs with the first *Apple Development* certificate in your keychain, so the permission survives rebuilds. Without one, it signs ad hoc and macOS treats every rebuild as a new app. Run `tccutil reset Accessibility app.flick.Flick`, relaunch Flick and enable it again.

## Usage

| Anywhere | Action |
| --- | --- |
| Menu bar icon | Toggle gestures, snap the frontmost window, open the settings |
| Relaunch Flick from Spotlight or Finder | Open the settings (how you get back in when the menu bar icon is hidden) |
| Close the settings window | Flick keeps running in the background, the Dock icon goes away |
| **Quit Flick** button, `⌘Q` | Stop Flick completely |

| Keyboard (focused window) | Action |
| --- | --- |
| `⌃⌥` `←` `→` `↑` `↓` | Halves |
| `⌃⌥` `U` `I` `J` `K` | Quarters |
| `⌃⌥` `D` `F` `G` | Thirds |
| `⌃⌥` `↩` | Maximize |
| `⌃⌥` `C` | Center |
| `⌃⌥` `⌫` | Restore |
| `⌃⌥⌘` `←` `→` | Previous / next display |

## Configuration

Settings live in the app's defaults domain, `app.flick.Flick`:

```bash
defaults read app.flick.Flick
```

| Key | Default | Meaning |
| --- | --- | --- |
| `isEnabled` | `true` | Master switch for gestures and shortcuts |
| `showPreview` | `true` | Snap preview while swiping |
| `showMenuBarIcon` | `true` | Menu bar icon |
| `anywhereModifier` | `option` | `none`, `option`, `control`, `command` or `function` |
| `titleBarHeight` | `44` | Height (points) of the band treated as the title bar |
| `swipeThreshold` | `30` | Finger travel (points) before a swipe counts |
| `pinchThreshold` | `0.25` | Magnification before a pinch counts |
| `diagonalSwipes` | `true` | Diagonal swipes snap to quarters |
| `moveAcrossDisplays` | `true` | Repeating a side swipe moves to the next display |
| `cycleSizes` | `true` | Repeating a side swipe cycles ½ → ⅔ → ⅓ |
| `hotkeysEnabled` | `true` | Keyboard shortcuts |
| `excludedBundleIDs` | `[]` | Bundle identifiers Flick ignores |
| `gestureMapping` | `{}` | Gesture → action overrides, e.g. `titlePinchIn = minimize` |

`osascript -e 'id of app "Safari"'` gives the bundle identifier of any app. Quit Flick before editing with `defaults write`.

## How it works

1. **Capture.** A session-wide `CGEventTap` receives every scroll and magnify event. Two-finger swipes arrive as scroll events with a phase (`began`, `changed`, `ended`), pinches as magnify events.
2. **Claim.** When a gesture *begins*, Flick hit-tests the cursor with `AXUIElementCopyElementAtPosition`. On a title bar, on a window with the modifier held, or on a running app's Dock icon, Flick claims the gesture and swallows its events and their momentum, so the app underneath never scrolls or zooms.
3. **Preview.** Finger travel is converted back to physical direction (natural scrolling included) and mapped to one of 8 directions. The mapped action becomes an `ActionPlan` whose target frame is drawn by a click-through overlay.
4. **Act.** On release, the plan runs: frames through `kAXPositionAttribute` / `kAXSizeAttribute`, minimize, full screen and close through AX attributes and buttons, app actions through `NSRunningApplication`.

```
Sources/Flick/
├── App/            Entry point, menu bar item, permission flow, screenshot mode
├── Gestures/       Event tap (swipes, pinches) and global hotkeys
├── Accessibility/  AX helpers, window wrapper, Dock icon lookup
├── Windows/        Layouts, restore memory, multi-display geometry
├── UI/             Snap preview overlay, SwiftUI settings window
└── Settings/       Preferences, gestures and actions
scripts/            App bundle, icon and screenshot generation
```

## Development

```bash
make build                  # debug build
make run                    # build the .app and open it
./scripts/screenshots.sh    # regenerates docs/screenshots (sample data, not your settings)
```

To watch Flick's logs live:

```bash
/usr/bin/log stream --predicate 'process == "Flick"'
```

**Adding an action**: add a case to `WindowAction`, then handle it in `WindowManager.plan(_:for:)`. It shows up in every gesture picker automatically.

## License

Flick is released under the [MIT License](LICENSE): you are free to use, modify and redistribute it, as long as you keep the copyright notice and the license text.
