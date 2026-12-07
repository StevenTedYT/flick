#!/bin/bash
# Regenerates docs/screenshots and docs/icon.png from the real views, with sample data.
# Windows briefly appear on screen while it runs; don't touch the mouse for ~10 s.
set -euo pipefail
cd "$(dirname "$0")/.."

./scripts/build-app.sh >/dev/null
OUT="$(mktemp -d)"

# Arguments after --screenshots override settings for this run only (nothing is saved).
build/Flick.app/Contents/MacOS/Flick --screenshots "$OUT" \
  -excludedBundleIDs '(com.apple.Music, com.apple.TV, com.apple.Chess)' \
  -gestureMapping '{}'

mkdir -p docs/screenshots
for f in "$OUT"/*.png; do
  sips -s format jpeg -s formatOptions 88 -Z 1680 "$f" --out "docs/screenshots/$(basename "${f%.png}").jpg" >/dev/null
done
sips -s format png Support/AppIcon.icns --out docs/icon.png -Z 256 >/dev/null
rm -rf "$OUT"
echo "Updated docs/screenshots and docs/icon.png"
