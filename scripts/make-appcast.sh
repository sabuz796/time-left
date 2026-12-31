#!/bin/bash
# Writes dist/appcast.xml for the DMG that build-dmg.sh produced. One item:
# Sparkle only needs the newest version. Upload it as a release asset; the
# app reads releases/latest/download/appcast.xml.
#
# Stops, with nothing written, if the version, build number or signature would
# leave people without the update. tests/make_appcast_test.sh covers each case.
#
# Signing key: SPARKLE_ED_PRIVATE_KEY env var (CI), else the "time-left"
# account in the login Keychain (local).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PLIST="$ROOT/TimeLeft/Info.plist"
DMG="$ROOT/dist/TimeLeft.dmg"
SPARKLE_VERSION=$(sed -n 's/^SPARKLE_VERSION="\(.*\)"$/\1/p' "$ROOT/scripts/build.sh")
SIGN="$ROOT/build/sparkle-$SPARKLE_VERSION/bin/sign_update"
REPO="${GITHUB_REPOSITORY:-sabuz796/time-left}"

SHORT=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$PLIST")
BUILD=$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$PLIST")
TAG="v$SHORT"
fail() { echo "::error::$1" >&2; exit 1; }
rm -f "$ROOT/dist/appcast.xml" # never leave an old one behind to upload

# A tag that doesn't match Info.plist ships the wrong version.
if [ "${GITHUB_REF_TYPE:-}" = tag ] && [ "$GITHUB_REF_NAME" != "$TAG" ]; then
  fail "Tag $GITHUB_REF_NAME does not match Info.plist version $TAG"
fi

# Sparkle never offers an update whose build number didn't go up. 404 = no
# release has a feed yet; anything else unexpected must stop, not skip the check.
FEED="$(mktemp)"
trap 'rm -f "$FEED"' EXIT
CODE=$(curl -sSL -o "$FEED" -w '%{http_code}' "https://github.com/$REPO/releases/latest/download/appcast.xml")
if [ "$CODE" != 404 ]; then
  PREV=$(sed -n 's:.*<sparkle\:version>\([0-9]*\)</sparkle\:version>.*:\1:p' "$FEED" | sort -n | tail -1)
  if [ "$CODE" != 200 ] || [ -z "$PREV" ]; then
    fail "Could not read the last release's build number (HTTP $CODE)"
  fi
  [ "$BUILD" -gt "$PREV" ] || fail "CFBundleVersion $BUILD must be higher than the last release's $PREV"
fi

if [ -n "${SPARKLE_ED_PRIVATE_KEY:-}" ]; then
  SIG=$(printf '%s' "$SPARKLE_ED_PRIVATE_KEY" | "$SIGN" --ed-key-file - "$DMG")
else
  SIG=$("$SIGN" --account time-left "$DMG")
fi

# Signed with some other key, the release looks fine but every app refuses it.
PUBLIC_KEY=$(/usr/libexec/PlistBuddy -c "Print :SUPublicEDKey" "$PLIST")
SIGNATURE=$(sed -n 's/.*edSignature="\([^"]*\)".*/\1/p' <<<"$SIG")
swift - "$PUBLIC_KEY" "$SIGNATURE" "$DMG" <<'EOF' || fail "The signing key does not match SUPublicEDKey in Info.plist"
import CryptoKit
import Foundation
let args = CommandLine.arguments
let key = try Curve25519.Signing.PublicKey(rawRepresentation: Data(base64Encoded: args[1]) ?? Data())
let dmg = try Data(contentsOf: URL(fileURLWithPath: args[3]))
exit(key.isValidSignature(Data(base64Encoded: args[2]) ?? Data(), for: dmg) ? 0 : 1)
EOF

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
