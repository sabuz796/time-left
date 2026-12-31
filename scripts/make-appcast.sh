#!/bin/bash
# Writes dist/appcast.xml for the DMG that build-dmg.sh produced. One item:
# Sparkle only needs the newest version. Upload it as a release asset; the
# app reads releases/latest/download/appcast.xml.
#
# Signing key: SPARKLE_ED_PRIVATE_KEY env var (CI), else the "time-left"
# account in the login Keychain (local).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PLIST="$ROOT/YearPassing/Info.plist"
DMG="$ROOT/dist/TimeLeft.dmg"
SPARKLE_VERSION=$(sed -n 's/^SPARKLE_VERSION="\(.*\)"$/\1/p' "$ROOT/scripts/build.sh")
SIGN="$ROOT/build/sparkle-$SPARKLE_VERSION/bin/sign_update"
REPO="${GITHUB_REPOSITORY:-sabuz796/time-left}"

SHORT=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$PLIST")
BUILD=$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$PLIST")
TAG="v$SHORT"

if [ -n "${SPARKLE_ED_PRIVATE_KEY:-}" ]; then
  SIG=$(printf '%s' "$SPARKLE_ED_PRIVATE_KEY" | "$SIGN" --ed-key-file - "$DMG")
else
  SIG=$("$SIGN" --account time-left "$DMG")
fi

cat > "$ROOT/dist/appcast.xml" <<EOF
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>Time Left</title>
    <item>
      <title>$TAG</title>
      <pubDate>$(LC_ALL=C date -u "+%a, %d %b %Y %H:%M:%S +0000")</pubDate>
      <sparkle:version>$BUILD</sparkle:version>
      <sparkle:shortVersionString>$SHORT</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>13.0</sparkle:minimumSystemVersion>
      <sparkle:fullReleaseNotesLink>https://github.com/$REPO/releases/tag/$TAG</sparkle:fullReleaseNotesLink>
      <enclosure url="https://github.com/$REPO/releases/download/$TAG/TimeLeft.dmg" type="application/octet-stream" $SIG />
    </item>
  </channel>
</rss>
EOF

echo "Wrote $ROOT/dist/appcast.xml ($TAG, build $BUILD)"
