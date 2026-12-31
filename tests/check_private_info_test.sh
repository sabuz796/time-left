#!/bin/bash
# Self-check for scripts/check_private_info.sh: made-up secrets must be caught,
# ordinary text must pass. Samples are joined at run time so this file is clean.
set -euo pipefail

SCAN="$(cd "$(dirname "$0")/.." && pwd)/scripts/check_private_info.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
cd "$TMP"
git init -q .
failures=0
R=$(printf 'abcdEFGH1234%.0s' 1 2 3 4 5) # 60 random-looking characters

check() { # WANT(0 passes, 1 caught) LABEL FILE TEXT
    printf '%s\n' "$4" > "$3"
    local got=0
    "$SCAN" >/dev/null 2>&1 || got=$?
    rm "$3"
    [ "$got" = "$1" ] || { echo "FAIL scanner, $2: exit $got, want $1"; failures=$((failures + 1)); }
}

check 1 "GitHub token"        a.txt "ghp""_${R:0:36}"
check 1 "AWS key id"          a.txt "AKIA""ABCDEFGHIJKLMNOP"
check 1 "Stripe test key"     a.txt "sk""_test_${R:0:24}"
check 1 "bare signing key"    a.txt "${R:0:43}="
check 1 "private key block"   a.txt "-----BEGIN OPENSSH PRIVATE"" KEY-----"
check 1 "quoted password"     a.txt "pass""word = \"correct horse\""
check 1 "email address"       a.txt "someone.real""@gmail.com"
check 1 "home folder"         a.txt "/Users""/realperson/x"
check 1 "secret file name"    .env  "x"
check 1 "Windows line end"    a.txt "${R:0:43}="$'\r'
check 1 "spaces around a key" a.txt "  ${R:0:43}=  "
check 1 "lookalike address"   a.txt "bob""@example.com.realcompany.org"
check 1 "capital letters"     CERT.P12  "x"
check 0 "two example emails"  a.txt "a@example.com, b@example.org. c@example.com"
printf 'hi\n' > ./-
check 1 "after a file named -" z.txt "ghp""_${R:0:36}"
rm ./-
check 0 "ordinary text"       a.txt "Time Left shows how much of your year is gone."
check 0 "GitHub's own emails" a.txt "1+me@users.noreply.github.com"
check 0 "key inside markup"   a.txt "<string>${R:0:43}=</string>"

mkdir -p My.app/_CodeSignature
printf '\t%s\n' "${R:0:43}=" > My.app/_CodeSignature/CodeResources
"$SCAN" --app My.app >/dev/null 2>&1 || { echo "FAIL scanner, checksums in a built app"; failures=$((failures + 1)); }
printf '%s\n' "${R:0:43}=" > My.app/key.txt
! "$SCAN" --app My.app >/dev/null 2>&1 || { echo "FAIL scanner, key inside a built app"; failures=$((failures + 1)); }

[ "$failures" = 0 ] || exit 1
echo "All scanner checks passed."
