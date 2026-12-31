# ASHBOUND 0.9.2 persistent Android signing

Every Android build is signed with one permanent key held in GitHub Actions secrets. The build fails unless the APK carries the one certificate the owner has approved in Git.

**Status: implemented, not activated.** No permanent key exists yet and `tools/android/signing_certificate.sha256` says `UNAPPROVED`. Until the [owner setup](#owner-setup) is finished, every run of the Android workflow stops at "Sign and verify APK" and publishes no APK. Finish the setup before merging to keep `main` green.

## What was wrong

The old workflow created `~/.android/debug.keystore` whenever it was absent. It is always absent on a fresh hosted runner, so each run invented a new key and discarded it with the runner. All 24 successful Android runs up to 52985050465 log `Generating 2,048 bit RSA key pair`. The five runs that also printed a certificate show five different ones:

| Run | Branch | Certificate SHA-256 |
|---|---|---|
| 52951882691 | integration/mobile-091 | b9806c48d57d1b4e898073ee9cf5530bf27de331339e96d2f4b0daf3c01ecb94 |
| 52952333143 | integration/mobile-091 | ebf707bfeeec3ca4c549c608635094cbd2c1342b40eb3aeb7ff9ee3ff9995941 |
| 52967972600 | integration/mobile-091 | ae30007124d6cd4ddb1a2e7cf2bf9168e65dc83691afe4a58b65bc17cb75c1ec |
| 52968234291 | integration/mobile-091 | 32d545aa93e4c933006ba3aa95cfd8000e5c86ca5d329ebe2b0cd64aea18f451 |
| 52985050465 | main (0.9.1) | 752244c713995db993797d997f01393e049f3176d3c9db403018c1737a1a45ec |

Android only installs an update signed by the same key as the installed app, or by a successor that key has endorsed. No two of these builds can update each other.

**The old keys cannot be recovered.** Git history on every branch contains no keystore file or PEM private key. No version of the workflow cached or uploaded a keystore; it only ever uploaded the APK, which holds the public certificate and not the private key. The runners are gone. The one exception is an APK exported on someone's own computer, which uses that computer's debug keystore.

## How signing works now

1. Godot exports an aligned, unsigned APK. It never receives the key, because its verbose log prints the debug keystore password.
2. `tools/android/test_signing.sh` checks the failure cases with throwaway keys. This needs no secrets.
3. `tools/android/sign_apk.sh` checks that the secrets are present, that a certificate is approved and that the keystore holds it. Only then does it sign. The keystore is in a private temporary folder that is removed on exit, and the password is passed through the environment, not the command line.
4. `tools/android/verify_apk.sh` requires a valid signature from exactly one signer, the approved certificate digest and the application ID `com.christoferwa.ashbound`.
5. `build/Ashbound.apk` appears only after all of that passes, so an unsigned or wrongly signed APK is never uploaded.

The approved digest is public and lives in Git on purpose. Changing the secrets alone cannot change the signing identity: that also takes a visible commit.

Godot 4.5.1, Java 17, SDK 35, Build-Tools 35.0.0, the debug export template, version numbers and the application ID are unchanged. `export_presets.cfg` is also unchanged; the workflow turns off Godot's own signing in its checkout only. Exports made on your own computer still use your local debug key and cannot update CI builds.

## Owner setup

Do steps 1 and 2 on a computer you trust. Never paste the keystore or password into a chat, issue, pull request or this repository.

### 1. Create the key

Run this outside the repository. It needs Java 17, and works in PowerShell, macOS and Linux:

```
keytool -genkeypair -storetype PKCS12 -keystore ashbound-signing.p12 -alias ashbound -keyalg RSA -keysize 4096 -sigalg SHA256withRSA -validity 10950 -dname "CN=Ashbound"
```

keytool asks for a password. Generate a long random one in a password manager. A PKCS12 file uses the same password for the store and the key. The name in `-dname` is visible in every APK.

Show the certificate digest, which is safe to share:

```
keytool -list -v -keystore ashbound-signing.p12 -alias ashbound
```

Copy the `SHA256:` line.

### 2. Back it up

**If this key or its password is lost, no installed copy can ever be updated again.** GitHub secrets cannot be read back, so they are not a backup.

- Keep two copies of `ashbound-signing.p12` in separate places, for example an encrypted USB drive and a password manager that stores files.
- Keep the password in the password manager, not beside the file.
- Test each copy by running the `keytool -list` command on it and comparing the digest.
- Then delete working copies, including the base64 text from step 3.

### 3. Add the GitHub secrets

In the repository, open **Settings → Environments → New environment** and name it `android-signing`. Under **Deployment branches and tags**, choose **Selected branches and tags** and add `main` and `integration/world-090`, plus `feature/android-signing-092` until it is merged. The workflow cannot run on a branch missing from this list. Optionally add yourself as a required reviewer, in which case every build waits for your approval.

Add these three **environment secrets**:

| Secret | Value |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | `ashbound-signing.p12` encoded as base64 |
| `ANDROID_KEYSTORE_PASSWORD` | The keystore password |
| `ANDROID_KEY_ALIAS` | `ashbound` |

To copy the base64 text to the clipboard:

```
# Windows PowerShell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("$PWD\ashbound-signing.p12")) | Set-Clipboard
# macOS
base64 -i ashbound-signing.p12 | pbcopy
# Linux, with the GitHub CLI, no clipboard needed
base64 -w0 ashbound-signing.p12 | gh secret set ANDROID_KEYSTORE_BASE64 --env android-signing --repo ChristoferWa/Ashbound
```

Ordinary repository secrets with the same names also work, but any workflow on any branch could then read them.

### 4. Approve the identity

In `tools/android/signing_certificate.sha256`, replace `UNAPPROVED` with the digest from step 1 and commit it to `feature/android-signing-092`. Either form, with or without colons, is accepted. **This commit is the owner's approval of the permanent signing identity.** Nobody else should make it.

### 5. Test, then merge

1. Run **Build Ashbound Android** on `feature/android-signing-092` twice.
2. Check that "Sign and verify APK" prints the approved digest in both runs.
3. Install the first APK on a **spare** device or one without ASHBOUND, play until it saves, install the second over it, and confirm the save is still there.
4. Merge the pull request.

## Existing installations

**The first permanently signed APK cannot install over any existing CI build.** Android refuses it with `INSTALL_FAILED_UPDATE_INCOMPATIBLE`. The refusal is harmless: the old app and its saves stay as they were.

> **Uninstalling ASHBOUND deletes its saves from the device.** The game disables Android backup and has no save export. Do not uninstall unless you have a tested backup or accept the loss.

| Option | Saves | Notes |
|---|---|---|
| Keep the old app | Kept | It works but gets no more updates |
| Install the new build on another device | Kept on the old one | Starts fresh on the new one |
| Copy the saves over USB, below | Transferred | Tested on an emulator only. Needs a computer |
| Uninstall and install the new build | **Lost** | Only if the progress does not matter |

Key rotation cannot help: Android requires the old private key to endorse the new one, and the old keys are gone. A second application ID, or turning off signature checks, would break the app's identity or security and is not proposed.

### Copying saves over USB

Every CI build so far is a debuggable export, so Android's `run-as` tool can read the app's private files without root. Try this on a device whose progress you can afford to lose first. Some manufacturers disable `run-as`; if step 2 fails, stop, and nothing has been changed.

You need [Android platform-tools](https://developer.android.com/tools/releases/platform-tools), USB debugging, and the new `Ashbound.apk`.

1. Close ASHBOUND.

   ```
   adb shell am force-stop com.christoferwa.ashbound
   ```
2. Copy the files to the computer.

   ```
   adb shell "run-as com.christoferwa.ashbound tar -cf - files > /data/local/tmp/ashbound-save.tar"
   adb pull /data/local/tmp/ashbound-save.tar
   ```
3. **Check the copy.** The list must include `files/ashbound/save`. If it does not, stop here.

   ```
   tar -tvf ashbound-save.tar
   ```
4. Keep a second copy of `ashbound-save.tar`. The next step deletes the saves on the device.

   ```
   adb uninstall com.christoferwa.ashbound
   adb install Ashbound.apk
   ```
5. Restore before opening the game. `tar` may warn about `chown`; that is expected.

   ```
   adb push ashbound-save.tar /data/local/tmp/ashbound-save.tar
   adb shell "cat /data/local/tmp/ashbound-save.tar | run-as com.christoferwa.ashbound tar -xf -"
   adb shell run-as com.christoferwa.ashbound ls -l files/ashbound
   ```
6. Open ASHBOUND and check the progress. Then remove the copy left on the device.

   ```
   adb shell rm /data/local/tmp/ashbound-save.tar
   ```

Restoring needs the new APK to be debuggable too. It is today. If the project later moves to non-debuggable exports, migrate old installations first.

## Release AAB signing

The same three secrets, environment and approved digest can sign a release bundle later. The remaining work is a Gradle-based export (`gradle_build/use_gradle_build=true`, `export_format=1`, `--export-release`). An AAB is signed with `jarsigner`, not `apksigner`:

```
jarsigner -keystore "$KEYSTORE" -storepass:env ANDROID_KEYSTORE_PASSWORD -digestalg SHA-256 -sigalg SHA256withRSA Ashbound.aab "$ANDROID_KEY_ALIAS"
keytool -printcert -jarfile Ashbound.aab
```

**Decide one thing when enrolling in Google Play.** Play re-signs what users download with its own app signing key. If you let Google generate that key, Play installs and GitHub APKs cannot update each other. To keep them compatible, choose to provide your own app signing key and upload this one, then create a separate upload key for the AABs. In that case the bundle is checked against the upload certificate, so it needs its own approved digest.

Play does not accept debuggable builds, so a Play release also needs the release export.

## Test results

Run on 31 December 2026 in a Linux container with Godot 4.5.1.stable, Java 17.0.21, Build-Tools 35.0.0 and throwaway keys that are not in this repository. The export and signing commands were the workflow's own step text.

| Check | Result |
|---|---|
| Two arm64 APKs built from separate clones, same key | Passed. Files differ (`435edb30…`, `36435cdc…`), certificate identical (`f06a9ddf…c210`) |
| Package, version, SDK | `com.christoferwa.ashbound`, 0.9.1, code 13, min 24, target 35, arm64-v8a |
| Signature schemes | v2 and v3, the same as before |
| Alignment, 4-byte and 16 KB pages | Passed |
| `test_signing.sh` | 13 of 13 passed: missing secrets, unapproved identity, replaced key, wrong password or alias, corrupt base64, stale output, leftovers |
| Signing step without secrets | Failed as intended, naming all three secrets |
| Password in export or signing logs | Not found |
| `actionlint` on the workflow | No findings |

**Emulator:** Android 9 x86_64 with software CPU and graphics. The APKs were the same project exported for x86_64, because that image cannot run arm64. The second had version code 14, in the test copy only. The save came from the game's own departure test.

| Check | Result |
|---|---|
| Update from code 13 to 14 with the same key | Passed. Installed in place, `firstInstallTime` unchanged |
| Save files and control settings after the update | SHA-256 identical |
| Updated app reads the save | Passed. With `save.bak` removed, the app rebuilt it identically, which it only does after validating `save` |
| Update signed by a different key | Refused with `INSTALL_FAILED_UPDATE_INCOMPATIBLE`; data unchanged |
| USB copy from an old-style debug build to the new key | Passed. Files identical, and the app read the save the same way |

## Not verified

- **The GitHub Actions run itself.** The changed workflow has not run on GitHub, and no real secrets exist.
- **A physical phone**, the arm64 APK on any device, and manufacturer-specific `run-as` behaviour.
- **The game screen on the emulator.** Its software graphics could not link Godot's shaders, so the results above rely on files and package data, not on seeing the game.
- **A real AAB.** `jarsigner` with this keystore type was tried on a placeholder archive only, and gave the expected certificate.

## Known limitations

- Builds are still debuggable, as before. Anyone with an unlocked phone and USB debugging can read its saves. Changing that is a separate decision because it closes the USB migration route.
- Anyone who can push to an allowed branch can change the workflow and use the secrets. Keep the branch list short.
- Builds with the same version code can be installed over each other. Raise it for every release.
