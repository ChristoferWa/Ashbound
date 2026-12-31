#!/usr/bin/env bash
# Usage: sign_apk.sh UNSIGNED_APK SIGNED_APK
# Reads ANDROID_KEYSTORE_BASE64, ANDROID_KEYSTORE_PASSWORD and ANDROID_KEY_ALIAS
# from the environment. SIGNED_APK only appears once it has been verified.
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
{ set +x; } 2>/dev/null
umask 077

input="${1:?Usage: sign_apk.sh UNSIGNED_APK SIGNED_APK}"
output="${2:?Usage: sign_apk.sh UNSIGNED_APK SIGNED_APK}"
rm -f "$output"
[ -s "$input" ] || fail "Unsigned APK missing: $input"

missing=()
for name in ANDROID_KEYSTORE_BASE64 ANDROID_KEYSTORE_PASSWORD ANDROID_KEY_ALIAS; do
  [ -n "${!name:-}" ] || missing+=("$name")
done
[ ${#missing[@]} -eq 0 ] || fail "Missing GitHub secrets: ${missing[*]}. See docs/ANDROID_SIGNING_092.md."
expected="$(approved_digest)"
apksigner="$(tool apksigner)"
zipalign="$(tool zipalign)"

work="$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/signing.XXXXXX")"
trap 'rm -rf "$work"' EXIT
base64 --decode <<<"$ANDROID_KEYSTORE_BASE64" >"$work/keystore" 2>/dev/null ||
  fail "ANDROID_KEYSTORE_BASE64 is not valid base64."
unset ANDROID_KEYSTORE_BASE64

# Tool output is discarded here because keytool echoes the alias on failure.
keytool -exportcert -keystore "$work/keystore" -storepass:env ANDROID_KEYSTORE_PASSWORD \
  -alias "$ANDROID_KEY_ALIAS" -file "$work/certificate" >/dev/null 2>&1 ||
  fail "Cannot open the keystore. Check the keystore, password and alias secrets."
actual="$(sha256sum "$work/certificate" | cut -d' ' -f1)"
[ "$actual" = "$expected" ] ||
  fail "The keystore holds an unexpected certificate. Approved $expected, found $actual. Nothing was signed."

"$zipalign" -c 4 "$input" >/dev/null || fail "Unsigned APK is not aligned."
"$apksigner" sign --ks "$work/keystore" --ks-key-alias "$ANDROID_KEY_ALIAS" \
  --ks-pass env:ANDROID_KEYSTORE_PASSWORD --key-pass env:ANDROID_KEYSTORE_PASSWORD \
  --v4-signing-enabled false --out "$work/signed.apk" "$input" ||
  fail "apksigner could not sign the APK."

"$HERE/verify_apk.sh" "$work/signed.apk"
mkdir -p "$(dirname "$output")"
install -m 644 "$work/signed.apk" "$output"
echo "Signed $output"
