#!/bin/bash
# Builds the app and packs it into dist/TimeLeft.dmg.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
"$ROOT/scripts/build.sh"

STAGE="$ROOT/build/.dmg-src"
rm -rf "$STAGE"
mkdir -p "$STAGE"
cp -R "$ROOT/build/.apps/TimeLeft.app" "$STAGE/"
ln -s /Applications "$STAGE/Applications" # drag-to-install target

mkdir -p "$ROOT/dist"
hdiutil create \
  -volname "Time Left" \
  -srcfolder "$STAGE" \
  -format UDZO \
  -ov \
  "$ROOT/dist/TimeLeft.dmg"

echo "Built $ROOT/dist/TimeLeft.dmg"