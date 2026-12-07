#!/usr/bin/env bash
# Builds build/Flick.app from the Swift package.
#   CONFIG=debug ./scripts/build-app.sh          # debug build
#   UNIVERSAL=1 ./scripts/build-app.sh           # arm64 + x86_64
#   SIGN_IDENTITY="Apple Development: …" ./scripts/build-app.sh
# Signing: uses SIGN_IDENTITY, else the first "Apple Development" identity in the
# keychain, else ad-hoc ("-"). A real identity keeps the Accessibility permission
# across rebuilds; ad-hoc signing makes macOS see every build as a new app.
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${CONFIG:-release}"
if [[ -z "${SIGN_IDENTITY:-}" ]]; then
  SIGN_IDENTITY="$(security find-identity -v -p codesigning 2>/dev/null | awk '/Apple Development/ {print $2; exit}')"
  SIGN_IDENTITY="${SIGN_IDENTITY:--}"
fi
APP="build/Flick.app"

ARCH_FLAGS=()
if [[ "${UNIVERSAL:-0}" == "1" ]]; then
  ARCH_FLAGS=(--arch arm64 --arch x86_64)
fi

swift build -c "$CONFIG" ${ARCH_FLAGS[@]+"${ARCH_FLAGS[@]}"}
BIN_DIR="$(swift build -c "$CONFIG" ${ARCH_FLAGS[@]+"${ARCH_FLAGS[@]}"} --show-bin-path)"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/Flick" "$APP/Contents/MacOS/Flick"

# SwiftPM stamps the deployment target as the SDK version, which makes macOS run the
# app in compatibility mode (pre-Liquid Glass look). Stamp the real SDK version.
MIN_OS="$(/usr/libexec/PlistBuddy -c 'Print :LSMinimumSystemVersion' Support/Info.plist)"
SDK_VERSION="$(xcrun --sdk macosx --show-sdk-version)"
ARCHS="$(lipo -archs "$APP/Contents/MacOS/Flick")"
for arch in $ARCHS; do
  xcrun vtool -arch "$arch" -set-build-version macos "$MIN_OS" "$SDK_VERSION" -replace \
    -output "$APP/Contents/MacOS/Flick" "$APP/Contents/MacOS/Flick" 2>/dev/null
done
cp Support/Info.plist "$APP/Contents/Info.plist"
[[ -f Support/AppIcon.icns ]] && cp Support/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

codesign --force --options runtime --sign "$SIGN_IDENTITY" "$APP"
echo "Built $APP (signed with: $SIGN_IDENTITY, sdk $SDK_VERSION)"
