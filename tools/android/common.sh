# shellcheck shell=bash
# Shared by sign_apk.sh and verify_apk.sh. Source it, do not run it.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PACKAGE=com.christoferwa.ashbound

fail() {
  echo "::error title=Android signing::$*" >&2
  exit 1
}

tool() {
  local path="${ANDROID_HOME:-}/build-tools/35.0.0/$1"
  [ -x "$path" ] || fail "$1 not found in build-tools 35.0.0. Check ANDROID_HOME."
  echo "$path"
}

# Accepts keytool's AA:BB form and apksigner's aabb form.
approved_digest() {
  local file="${SIGNING_CERTIFICATE_FILE:-$HERE/signing_certificate.sha256}" value
  value="$(sed 's/#.*//' "$file" | tr -d ': \t\r\n' | tr 'A-F' 'a-f')"
  [[ "$value" =~ ^[0-9a-f]{64}$ ]] ||
    fail "No approved signing certificate in $(basename "$file"). The owner must approve one, see docs/ANDROID_SIGNING_092.md."
  echo "$value"
}
