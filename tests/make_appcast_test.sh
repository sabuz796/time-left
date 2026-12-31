#!/bin/bash
# Self-check for scripts/make-appcast.sh: a good release passes, a bad one stops
# with no appcast.xml written. Uses a throwaway key and a fake curl, so it needs
# no secrets and no network. Run scripts/build.sh once first: it fetches Sparkle.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/repo/dist" "$TMP/bin"
cp -R "$ROOT/scripts" "$ROOT/TimeLeft" "$TMP/repo/"
ln -s "$ROOT/build" "$TMP/repo/build"
echo "pretend DMG" > "$TMP/repo/dist/TimeLeft.dmg"
PLIST="$TMP/repo/TimeLeft/Info.plist"

# Two throwaway key pairs, "private public" on each line.
swift - > "$TMP/keys" <<'EOF'
import CryptoKit
for _ in 1...2 {
    let key = Curve25519.Signing.PrivateKey()
    print(key.rawRepresentation.base64EncodedString(), key.publicKey.rawRepresentation.base64EncodedString())
}
EOF
{ read -r RIGHT PUBLIC; read -r WRONG _; } < "$TMP/keys"
/usr/libexec/PlistBuddy -c "Set :SUPublicEDKey $PUBLIC" -c "Set :CFBundleVersion 5" \
  -c "Set :CFBundleShortVersionString 9.9.9" "$PLIST"

# Stands in for curl: writes $FEED_TEXT to the -o file and prints $FEED_CODE.
cat > "$TMP/bin/curl" <<'EOF'
#!/bin/bash
while [ $# -gt 0 ]; do [ "$1" = -o ] && printf '%s' "$FEED_TEXT" > "$2"; shift; done
printf '%s' "$FEED_CODE"
EOF
chmod +x "$TMP/bin/curl"

failures=0
check() { # WANT(0 passes, 1 stops) LABEL KEY TAG CODE FEED
    echo "old" > "$TMP/repo/dist/appcast.xml"
    local got=0
    PATH="$TMP/bin:$PATH" SPARKLE_ED_PRIVATE_KEY="$3" GITHUB_REF_TYPE=tag GITHUB_REF_NAME="$4" \
      FEED_CODE="$5" FEED_TEXT="$6" "$TMP/repo/scripts/make-appcast.sh" >"$TMP/log" 2>&1 || got=1
    local wrote=1
    [ -e "$TMP/repo/dist/appcast.xml" ] && wrote=0
    [ "$got $wrote" = "$1 $1" ] && return
    echo "FAIL release script, $2: exit $got, want $1"; cat "$TMP/log"; failures=$((failures + 1))
}
feed() { echo "<sparkle:version>$1</sparkle:version>"; }

check 0 "first release with a feed"  "$RIGHT" v9.9.9 404 "Not Found"
check 0 "build number went up"       "$RIGHT" v9.9.9 200 "$(feed 4)"
check 1 "build number stayed"        "$RIGHT" v9.9.9 200 "$(feed 5)"
check 1 "unreadable feed"            "$RIGHT" v9.9.9 200 "hello"
check 1 "GitHub is down"             "$RIGHT" v9.9.9 500 ""
check 1 "tag is not the version"     "$RIGHT" v9.9.8 404 ""
check 1 "wrong signing key"          "$WRONG" v9.9.9 404 ""
check 1 "broken signing key"         "oops"   v9.9.9 404 ""

[ "$failures" = 0 ] || exit 1
echo "All release script checks passed."
