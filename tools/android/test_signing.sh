#!/usr/bin/env bash
# Usage: test_signing.sh UNSIGNED_APK
# Exercises the signing gates with throwaway keys. Needs no secrets and never
# touches the approved certificate file.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
apk="$(realpath "${1:?Usage: test_signing.sh UNSIGNED_APK}")"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
export RUNNER_TEMP="$work/runner"
mkdir "$RUNNER_TEMP"
password="throwaway-$RANDOM$RANDOM"
checks=0

pass() { checks=$((checks + 1)); echo "ok   $1"; }
die() { echo "FAIL $1"; cat "$work/log"; exit 1; }

make_key() { # name
  THROWAWAY="$password" keytool -genkeypair -storetype PKCS12 -keystore "$work/$1.p12" \
    -storepass:env THROWAWAY -alias ashtest -keyalg RSA -keysize 2048 -validity 30 -dname "CN=Throwaway $1" >/dev/null 2>&1
  THROWAWAY="$password" keytool -exportcert -keystore "$work/$1.p12" -storepass:env THROWAWAY -alias ashtest 2>/dev/null |
    sha256sum | cut -d' ' -f1 >"$work/$1.sha256"
}

sign() { # key, approved digest file, output, then VAR=value overrides
  local key="$1" pin="$2" out="$3"; shift 3
  env ANDROID_KEYSTORE_BASE64="$(base64 "$work/$key.p12")" ANDROID_KEYSTORE_PASSWORD="$password" \
    ANDROID_KEY_ALIAS=ashtest SIGNING_CERTIFICATE_FILE="$pin" "$@" \
    "$here/sign_apk.sh" "$apk" "$out" >"$work/log" 2>&1
}

rejects() { # description, expected message, then sign arguments
  local what="$1" message="$2"; shift 2
  echo stale >"$work/out.apk"
  if sign "$@"; then die "$what was accepted"; fi
  grep -qF "$message" "$work/log" || die "$what gave the wrong error"
  [ ! -e "$work/out.apk" ] || die "$what left an APK behind"
  ! grep -qF "$password" "$work/log" || die "$what leaked the password"
  pass "rejects $what"
}

make_key one
make_key two
echo UNAPPROVED >"$work/unapproved"
one="$work/one.sha256"

sign one "$one" "$work/a.apk" || die "first signing"
! grep -qF "$password" "$work/log" || die "signing leaked the password"
sign one "$one" "$work/b.apk" || die "second signing"
pass "signs twice with the approved key"
SIGNING_CERTIFICATE_FILE="$one" "$here/verify_apk.sh" "$work/a.apk" >"$work/log" 2>&1 || die "verify"
pass "verifies a signed APK"
if SIGNING_CERTIFICATE_FILE="$work/two.sha256" "$here/verify_apk.sh" "$work/a.apk" >"$work/log" 2>&1; then die "verify accepted another certificate"; fi
grep -qF "Unexpected signing certificate" "$work/log" || die "verify gave the wrong error"
pass "verify rejects another certificate"
if SIGNING_CERTIFICATE_FILE="$one" "$here/verify_apk.sh" "$apk" >"$work/log" 2>&1; then die "verify accepted an unsigned APK"; fi
pass "verify rejects an unsigned APK"

for name in ANDROID_KEYSTORE_BASE64 ANDROID_KEYSTORE_PASSWORD ANDROID_KEY_ALIAS; do
  rejects "missing $name" "Missing GitHub secrets: $name." one "$one" "$work/out.apk" "$name="
done
rejects "an unapproved identity" "No approved signing certificate" one "$work/unapproved" "$work/out.apk"
rejects "a replaced key" "unexpected certificate" two "$one" "$work/out.apk"
rejects "a wrong password" "Cannot open the keystore" one "$one" "$work/out.apk" ANDROID_KEYSTORE_PASSWORD=wrong-password
rejects "a wrong alias" "Cannot open the keystore" one "$one" "$work/out.apk" ANDROID_KEY_ALIAS=other
rejects "corrupt base64" "not valid base64" one "$one" "$work/out.apk" 'ANDROID_KEYSTORE_BASE64=%%%'
[ -z "$(ls -A "$RUNNER_TEMP")" ] || die "keystore files were left behind"
pass "leaves no keystore behind"
echo "Signing checks: $checks, failures: 0"
