#!/bin/bash
# Self-check for the calendar + timer math and the private-info scanner. No test framework, no dependency —
# swiftc compiles the pure file plus the checks, then runs it.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
SDK="$(xcrun --sdk macosx --show-sdk-path)"

swiftc \
  -sdk "$SDK" \
  -parse-as-library \
  "$ROOT/YearPassing/TimeCalculations.swift" \
  "$ROOT/tests/TimeCalculationsTests.swift" \
  -o "$TMP/TimeLeftTests"

"$TMP/TimeLeftTests"
"$ROOT/tests/check_private_info_test.sh"

