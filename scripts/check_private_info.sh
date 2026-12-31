#!/bin/bash
# Stops private information from being published. Runs locally, changes nothing,
# and names the file and line without repeating what it found.
#
#   check_private_info.sh                 every file git would publish
#   check_private_info.sh --outgoing      commits on this branch not yet on a remote
#   check_private_info.sh --push REMOTE   commits being pushed (from the pre-push hook)
#   check_private_info.sh --app PATH      a built app
#
# It can't recognise names or read text in images: look at those yourself.
set -euo pipefail
export LC_ALL=C
TAB=$'\t'

EMAIL='[A-Za-z0-9._%+-]+@([A-Za-z0-9-]+\.)+[A-Za-z]{2,}'
# GitHub's private addresses, examples, git@host: remotes, icon@2x.png and react@18.2.0-rc.1.
# The first group of every *_OK is what stands before the match; it is kept.
EMAIL_OK='(^|[^A-Za-z0-9._%+-])([A-Za-z0-9._%+-]+@users\.noreply\.github\.com|noreply@[A-Za-z0-9.-]+|[A-Za-z0-9._%+-]+@example\.(com|org|net)|git@[A-Za-z0-9.-]+|[A-Za-z0-9._%+-]+@[0-9]x\.[a-z]+|[A-Za-z0-9._%+-]+@[0-9]+\.[0-9]+\.[0-9]+[A-Za-z0-9.+-]*)'
# Random bytes in a binary can look like an address, so ask for a common ending there.
EMAIL_BINARY='[A-Za-z0-9._%+-]{3,}@([A-Za-z0-9-]{2,}\.)+(com|org|net|io|dev|app|me|edu|gov|eu|de|uk|fr|es|it|nl|in|bd)([^A-Za-z]|$)'
HOME_PATH='/Users/[A-Za-z0-9._-]+|/home/[A-Za-z0-9._-]+/'
HOME_OK='(^|.)/(Users|home)/(runner|Shared|you|yourname|username|user|name)([^A-Za-z0-9._-]|$)'
# Tokens by area, joined into TOKEN below.
WEB='vc[aikpr]_[A-Za-z0-9]{24,}|nfp_[A-Za-z0-9]{30,}|cf(k|ut|at|ast)_[A-Za-z0-9]{40,}|sntry[su]_[A-Za-z0-9+/=_-]{40,}|sk\.eyJ[A-Za-z0-9_-]{20,}\.[A-Za-z0-9_-]{20,}|shp(at|ca|pa|ss)_[A-Fa-f0-9]{32}|figd_[A-Za-z0-9_-]{30,}|EAA[B-Z][A-Za-z0-9]{100,}'
BACKEND='GOCSPX-[A-Za-z0-9_-]{24,}|ya29\.[A-Za-z0-9_-]{30,}|1//0[A-Za-z0-9_-]{40,}|hooks\.slack\.com/(services|workflows|triggers)/[A-Za-z0-9+/]{40,}|SK[0-9a-f]{32}|key-[0-9a-f]{32}|[0-9a-f]{32}-us[0-9]{1,2}|re_[A-Za-z0-9]{8}_[A-Za-z0-9]{24}|HRKU-[A-Za-z0-9_-]{36,}|fo1_[A-Za-z0-9_-]{43}|fm[12][ar]?_[A-Za-z0-9+/]{100,}|hv[bs]\.[A-Za-z0-9_-]{24,}|[A-Za-z0-9]{14}\.atlasv1\.[A-Za-z0-9_=-]{60,}|dckr_[op]at_[A-Za-z0-9_-]{27,}|pypi-AgEI[A-Za-z0-9_-]{50,}|rubygems_[0-9a-f]{48}|hf_[A-Za-z0-9]{30,}|gsk_[A-Za-z0-9]{40,}|xai-[A-Za-z0-9_]{70,}|pplx-[A-Za-z0-9]{48}|r8_[A-Za-z0-9_-]{37}|glc_[A-Za-z0-9+/]{32,}|glsa_[A-Za-z0-9]{32}_[A-Fa-f0-9]{8}|[A-Za-z0-9_~.]{3}[0-9]Q~[A-Za-z0-9_~.-]{31,}'
DATABASE='sb_secret_[A-Za-z0-9_-]{20,}|sbp_[A-Za-z0-9_]{40,}|pscale_(tkn|pw|oauth)_[A-Za-z0-9_.=-]{32,}|napi_[A-Za-z0-9]{40,}|dapi[0-9a-f]{32}|mdb_sa_sk_[A-Za-z0-9_-]{20,}'
# The last part is a line holding only a 32-byte key in base64, which is how Sparkle exports the update-signing key.
TOKEN='(^|[^A-Za-z0-9])(gh[oprsu]_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{22,}|glpat-[A-Za-z0-9_-]{20,}|npm_[A-Za-z0-9]{36}|sk-[A-Za-z0-9_-]{20,}|A[KS]IA[0-9A-Z]{16}|AIza[A-Za-z0-9_-]{35}|xox[abprs]-[A-Za-z0-9-]{10,}|[rs]k_(live|test)_[A-Za-z0-9]{16,}|SG\.[A-Za-z0-9_-]{16,}\.[A-Za-z0-9_-]{32,}|[Bb]earer +[A-Za-z0-9._~+/-]{20,}|do[opr]_v1_[a-f0-9]{64}|gl(rt|ptt|dt)-[A-Za-z0-9_-]{20,}|[0-9]{8,10}:AA[A-Za-z0-9_-]{33}|discord(app)?\.com/api/webhooks/[0-9]+/[A-Za-z0-9_-]{30,}|eyJ[A-Za-z0-9_-]{10,}\.eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}|AccountKey=[A-Za-z0-9+/]{40,}|client-key-data: *[A-Za-z0-9+/=]{20,}|"auth" *: *"[A-Za-z0-9+/=]{20,}"|'"$WEB|$BACKEND|$DATABASE"')|BEGIN ([A-Z]+ )*PRIVATE KEY|'"$TAB"' *[A-Za-z0-9+/]{43}=[[:space:]]*$'
# A web or database address with a password in it. Allowed: localhost, and stand-ins such as ${DB_PASS} or "password".
URL_LOGIN="[a-z]://[^]\"'\`:/@[:space:][]*:[^\"'\`@/[:space:]]+@"
URL_LOGIN_OK="(.|^)[a-z]://([^@[:space:]]*@(localhost|127\.0\.0\.1)|[^:/@[:space:]]*:([\$<*{(]|(password|pass|changeme|secret)@))"
SECRET_NAME='(password|passwd|passphrase|(^|[^a-z])(pass|pwd)|secret|(api|access|secret|private|signing|encryption)[_-]?key|(access|auth)[_-]?token)'
PASSWORD="$SECRET_NAME[\"']?[[:space:]]*[:=][[:space:]]*(\"[^\"\$<{(]{8,}\"|'[^'\$<{(]{8,}')"
PASSWORD_OK="(.|^)([:=][[:space:]]*[\"'](your|my|example|change|enter)[ _-][a-z _-]*[\"']|[:=][[:space:]]*[\"']--[a-z][a-z0-9-]*[\"']|[[:space:]][A-Za-z0-9/+]*EXAMPLEKEY)" # api_key = "YOUR_API_KEY_HERE", "token": "--color-gray-100"
# "token" alone is a common word in code, so its value needs a digit.
QUOTED_TOKEN="token[\"']?[[:space:]]*[:=][[:space:]]*[\"']([^\"'[:space:]\$<{(]{7,}[0-9]|[0-9][^\"'[:space:]\$<{(]{7,})[^\"'[:space:]\$<{(]*[\"']"
# password=abc12345 or password: abc12345, as in settings files. Needs a digit, so code rarely matches.
BARE_PASSWORD="($SECRET_NAME|token)"'([[:space:]]*=[[:space:]]*|: +)([A-Za-z0-9_!@#%^&*+/=-]{4,}[0-9]|[0-9][A-Za-z0-9_!@#%^&*+/=-]{6,})[A-Za-z0-9_!@#%^&*+/=-]*[[:space:]]*(;.*|(#|//).*)?$'
# Known by the name next to them: AWS secret keys, Apple app-specific passwords (abcd-efgh-ijkl-mnop), and
# Android signing passwords, which Gradle also accepts without an equals sign.
NAMED_SECRET="aws[a-z_-]{0,12}secret[a-z_-]{0,12}[\"']?[[:space:]]*[:=][[:space:]\"']*[A-Za-z0-9/+]{40}([^A-Za-z0-9/+=]|\$)|password[^a-z]{1,8}[a-z]{4}(-[a-z]{4}){3}([^a-z-]|\$)|(store|key)Password[[:space:](]+[\"'][^\"'\$<{(]{4,}[\"']|(store|key)Password=[^[:space:]\"'\$<{(]{6,}[[:space:]]*\$"
# Stand-ins from Apple's and Amazon's own guides, and Android's public debug password.
NAMED_SECRET_OK="(^|.)([Xx]{4}(-[Xx]{4}){3}|abcd-efgh-ijkl-mnop|[A-Za-z0-9/+]*EXAMPLEKEY|Password[ =(]*[\"']?android([\"']|\$))"
SSN='(^|[^0-9-])[0-9]{3}-[0-9]{2}-[0-9]{4}([^0-9-]|$)'
SECRET_FILE='(^|/)(\.env(\.[^/]*)?|\.netrc|\.dockercfg|kubeconfig|(key|keystore)\.properties|id_(rsa|dsa|ecdsa|ed25519)|[^/]*\.(p8|p12|pfx|pem|key|ppk|cer|mobileprovision|provisionprofile|keychain|keychain-db|jks|keystore))$'
SECRET_FILE_OK='\.env\.(example|sample|template)$'
# Backups, database dumps and saved browser data often hold private information. Not .sql or .db: projects use those on purpose.
RISKY_FILE='(^|/)(cookies\.txt|Cookies|Login Data|[^/]*\.(har|bak|backup|old|orig|dump|sql\.gz))$'

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
found="$work/found"; : > "$found"

# awk is about 40 times faster than macOS grep on a pattern as long as TOKEN. Some older versions of awk
# can't read it, so try it on a made-up key first and keep grep for those.
fast=$(printf 'AKIA%016d\n' 0 | PATTERN="$TOKEN" awk '$0 ~ ENVIRON["PATTERN"]' 2>/dev/null || true)
search() { # PATTERN [GREP-FLAG], lines on stdin
    if [ -n "$fast" ]; then
        PATTERN="$1" FLAG="${2:-}" awk '
            BEGIN { pattern = ENVIRON["PATTERN"]; any_case = ENVIRON["FLAG"] == "-i"; if (any_case) pattern = tolower(pattern) }
            (any_case ? tolower($0) : $0) ~ pattern'
    else grep -aE ${2:-} -e "$1" || true; fi
}

# look LINES KIND PATTERN ALLOWED [GREP-FLAG] [STAND-IN]. LINES holds "place<TAB>line<TAB>text".
# STAND-IN is left where something allowed was taken out.
look() {
    sed -E "s~$4~\\1${6:-}~g${5:+I}" "$1" | search "$3" ${5:-} \
        | awk -F'\t' -v kind="$2" '{ print $1 ($2 == "" ? "" : " line " $2) " contains " kind }' >> "$found"
}

check_lines() { # LINES [EMAIL-PATTERN]
    # The stand-in keeps a real address visible when it only starts like an example.
    look "$1" "an email address" "${2:-$EMAIL}" "$EMAIL_OK" "" aaa@aa
    look "$1" "a home-folder path" "$HOME_PATH" "$HOME_OK"
    look "$1" "a token or private key" "$TOKEN" '(^$)'
    look "$1" "a password or secret" "$PASSWORD|$QUOTED_TOKEN|$BARE_PASSWORD" "$PASSWORD_OK" -i
    look "$1" "a password or secret" "$NAMED_SECRET" "$NAMED_SECRET_OK" -i
    look "$1" "a US social security number" "$SSN" '(^$)'
    look "$1" "a web or database address with a password" "$URL_LOGIN" "$URL_LOGIN_OK" -i
}

check_names() { # paths on stdin
    cat > "$work/names"
    { grep -aiE "$SECRET_FILE" "$work/names" || true; } | { grep -aivE "$SECRET_FILE_OK" || true; } \
        | sed 's/$/ is a secret or certificate file/' >> "$found"
    { grep -aiE "$RISKY_FILE" "$work/names" || true; } \
        | sed 's/$/ is a backup, database dump or saved browser data file/' >> "$found"
}

check_binary() { # PLACE, bytes on stdin
    cat > "$work/raw"
    case "$(head -c 2 "$work/raw" | od -An -tx1 | tr -d ' \n')" in
        fffe|feff) iconv -f UTF-16 -t UTF-8 "$work/raw" > "$work/utf8" 2>/dev/null && mv "$work/utf8" "$work/raw" ;; # text, not binary
    esac
    tr -c '[:print:]' '\n' < "$work/raw" | awk -v place="$1" 'length >= 6 { print place "\t\t" $0 }' > "$work/binary"
    check_lines "$work/binary" "$EMAIL_BINARY"
}

check_files() {
    cd "$(git rev-parse --show-toplevel)"
    git ls-files -co --exclude-standard -z > "$work/files"
    : > "$work/lines"
    : > "$work/present"
    local file
    while IFS= read -r -d '' file; do
        [ -e "$file" ] || [ -L "$file" ] || continue # deleted, not committed yet
        printf '%s\n' "$file" >> "$work/present"
        if [ -L "$file" ]; then
            printf '%s\t\t%s\n' "$file" "$(readlink "$file")" >> "$work/lines"
        elif [ ! -f "$file" ]; then
            continue # a nested repository
        elif [ ! -s "$file" ] || grep -qI '' < "$file"; then # "<": a file can be named "-"
            PLACE="$file" awk '{ print ENVIRON["PLACE"] "\t" FNR "\t" $0 }' < "$file" >> "$work/lines"
        else
            check_binary "$file" < "$file"
        fi
    done < "$work/files"
    check_names < "$work/present"
    check_lines "$work/lines"
}

# Only what each commit adds. Older lines are already public.
check_commit() {
    local sha=$1 short=${1:0:7} file
    git log -1 --format='%an <%ae>%n%cn <%ce>%n%B' "$sha" \
        | awk -v place="commit $short (author or message)" '{ print place "\t\t" $0 }' > "$work/lines"
    git -c core.quotePath=false show --remerge-diff --format= --no-color --no-ext-diff --no-textconv \
        --no-renames --src-prefix=a/ --dst-prefix=b/ -U0 "$sha" \
        | awk -v commit="$short" '
            minus > 0 && /^-/ { minus--; next }
            plus > 0 && /^\+/ { plus--; print file " (commit " commit ")\t" line++ "\t" substr($0, 2); next }
            /^\+\+\+ / { file = substr($0, 7); sub(/\t$/, "", file); next }
            /^@@ / {
                split($2, a, ","); split($3, b, ",")
                minus = (a[2] == "" ? 1 : a[2]); plus = (b[2] == "" ? 1 : b[2])
                line = substr(b[1], 2) + 0
            }' >> "$work/lines"
    check_lines "$work/lines"

    git show --remerge-diff --format= --no-renames --diff-filter=d --name-only -z "$sha" > "$work/files"
    tr '\0' '\n' < "$work/files" | check_names
    git show --remerge-diff --format= --no-renames --diff-filter=d --numstat -z "$sha" \
        | tr '\0' '\n' | { grep -a "^-$TAB-$TAB" || true; } | cut -f3- > "$work/binaries"
    while IFS= read -r file; do
        git cat-file blob "$sha:$file" | check_binary "$file (commit $short)"
    done < "$work/binaries"
}

check_commits() { # git rev-list arguments
    git rev-list "$@" > "$work/commits"
    local sha
    while read -r sha; do check_commit "$sha"; done < "$work/commits"
}

case "${1:-}" in
    "") check_files ;;
    --outgoing) check_commits HEAD --not --remotes ;;
    --push)
        # One line per branch or tag: local ref, local id, remote ref, remote id.
        while read -r _ sha _ _; do
            case "$sha" in *[!0]*) ;; *) continue ;; esac # all zeros: deleting a branch
            if [ "$(git cat-file -t "$sha")" = tag ]; then
                git cat-file tag "$sha" | awk '{ print "tag\t\t" $0 }' > "$work/tag"
                check_lines "$work/tag"
            fi
            check_commits "$sha" --not --remotes="${2:?remote name missing}"
        done ;;
    --app)
        [ -d "${2:?app path missing}" ] || { echo "No app at $2" >&2; exit 2; }
        # The code signature lists a checksum per file, and those look like keys.
        find "$2" -type f ! -path '*/_CodeSignature/CodeResources' > "$work/files"
        check_names < "$work/files"
        while IFS= read -r file; do check_binary "${file#"$2"/}" < "$file"; done < "$work/files" ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
esac

if [ -s "$found" ]; then
    echo "❌ Private information found. Nothing should be published yet:" >&2
    sort -u "$found" | sed 's/^/   /' >&2
    exit 1
fi
echo "✅ No private information found."
