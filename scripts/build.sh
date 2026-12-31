#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SDK="$(xcrun --sdk macosx --show-sdk-path)"
APP="$ROOT/build/.apps/TimeLeft.app"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# Sparkle (auto-updates). Pinned version + checksum, cached in build/.
SPARKLE_VERSION="2.11.0"
SPARKLE_SHA256="34940e60a4f8a0b1c3bcbb8a6ecc15a0708b55d0b667e9a3bfc732df354bb89e"
SPARKLE="$ROOT/build/sparkle-$SPARKLE_VERSION"
if [ ! -d "$SPARKLE/Sparkle.framework" ]; then
  TAR="$TMP/sparkle.tar.xz"
  curl -fsSL -o "$TAR" \
    "https://github.com/sparkle-project/Sparkle/releases/download/$SPARKLE_VERSION/Sparkle-$SPARKLE_VERSION.tar.xz"
  echo "$SPARKLE_SHA256  $TAR" | shasum -a 256 -c - >/dev/null
  # Moved into place only when complete, so an interrupted run just starts over.
  mkdir "$TMP/sparkle"
  tar -xf "$TAR" -C "$TMP/sparkle"
  mkdir -p "$ROOT/build"
  rm -rf "$SPARKLE"
  mv "$TMP/sparkle" "$SPARKLE"
fi

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Frameworks" "$APP/Contents/Resources"
SPARKLE_FLAGS=(-F "$SPARKLE" -framework Sparkle -Xlinker -rpath -Xlinker @executable_path/../Frameworks)
swiftc -O \
  -target arm64-apple-macos13.0 \
  -sdk "$SDK" \
  "${SPARKLE_FLAGS[@]}" \
  "$ROOT"/YearPassing/*.swift \
  -o "$TMP/TimeLeft-arm64"
swiftc -O \
  -target x86_64-apple-macos13.0 \
  -sdk "$SDK" \
  "${SPARKLE_FLAGS[@]}" \
  "$ROOT"/YearPassing/*.swift \
  -o "$TMP/TimeLeft-x86_64"
lipo -create "$TMP/TimeLeft-arm64" "$TMP/TimeLeft-x86_64" \
  -output "$APP/Contents/MacOS/TimeLeft"
cp "$ROOT/YearPassing/Info.plist" "$APP/Contents/Info.plist"
# GitHub mark (Octicons, MIT) as vector PDF: tinted as a template image.
cp "$ROOT/YearPassing/github-mark.pdf" "$APP/Contents/Resources/"

ditto "$SPARKLE/Sparkle.framework" "$APP/Contents/Frameworks/Sparkle.framework"
# The XPC services are only for sandboxed apps; this app isn't sandboxed.
rm -rf "$APP/Contents/Frameworks/Sparkle.framework/Versions/B/XPCServices" \
       "$APP/Contents/Frameworks/Sparkle.framework/XPCServices"

ICONSET="$ROOT/build/AppIcon.iconset"
rm -rf "$ICONSET"
swiftc \
  -target arm64-apple-macos13.0 \
  -sdk "$SDK" \
  -parse-as-library \
  "$ROOT/scripts/gen_icon.swift" \
  -o "$TMP/gen_icon"
"$TMP/gen_icon" "$ICONSET"
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"

# Re-sign ad-hoc AFTER all bundle contents are final (icon etc.) so the
# signature isn't stale. Required on Apple Silicon and avoids odd
# Gatekeeper errors on unsigned apps.
codesign --force --deep -s - "$APP"

echo "Built $APP"