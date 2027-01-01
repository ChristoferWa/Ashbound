#!/usr/bin/env bash
# Usage: verify_apk.sh APK
# Fails unless the APK has the ASHBOUND package name and a valid signature from
# exactly one signer, the approved certificate.
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

apk="${1:?Usage: verify_apk.sh APK}"
[ -s "$apk" ] || fail "APK missing: $apk"
expected="$(approved_digest)"
apksigner="$(tool apksigner)"
aapt="$(tool aapt)"

report="$("$apksigner" verify --verbose --print-certs "$apk")" || fail "Signature verification failed for $apk."
grep -E '^Verifie[ds]' <<<"$report"
actual="$(sed -n 's/.*certificate SHA-256 digest: *//p' <<<"$report")"
echo "Certificate SHA-256: $actual"
[ "$actual" = "$expected" ] || fail "Unexpected signing certificate. Approved $expected, found ${actual:-none}."

badging="$("$aapt" dump badging "$apk")" || fail "Cannot read the manifest of $apk."
grep -qF "package: name='$PACKAGE'" <<<"$badging" || fail "Application ID is not $PACKAGE."
echo "Verified $apk"
