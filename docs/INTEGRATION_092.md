> Historical report for the temporary 0.9.2 APK. See the [changelog](../CHANGELOG.md) for the signed 0.9.2a release and device verification.

# ASHBOUND 0.9.2 Android integration

[Draft #40](https://github.com/ChristoferWa/Ashbound/pull/40) targets main from `integration/stability-092`. Development build only. Package `com.christoferwa.ashbound`, Android code 14, landscape. The blank preset version name inherits `application/config/version` (0.9.2). No separate hard-coded release labels were found in game scripts or scenes.

## Inputs and resolution

| Delivery | Verified PR head | Integration commit |
|---|---|---|
| #31 Save Integrity, already in main | 4277b4e3caa759dce2814ce6e6a589c7fe819fd5 | 603d73b78f09835ef0588e644593b1c8a9eb7d3a |
| #39 Platform Melee | 635092b1b6b2c51650851c3c6ef0258f4448915e | b8b334de7e0e6ede827069016797e3f376dd0a38 |
| #37 Ghost Sword | 62004c42792851dbbc881d62466d3cc80daa47f6 | 4bf3308e2170dbefece9d0ffcf4c94a0fffd38c3 |
| #36 Android Lifecycle | c0e0f4a5923659102865248d45afe93e49942ee1 | 4183aea952b9e6d0b1638a76d566c53425faea7e |

Git merged #39 and #37 cleanly. The two #36 router conflicts involved preloads and the end of rig replacement. Kept all four types, freed the obsolete rig, inserted the new rig at its original index and retained lifecycle handlers. The router owns transitions and Back. The candidate must start before the Refuge is removed. Campaign dismissal restores the underlying mobile pause state. Camera code, progression, relics, save storage, migrations, tests under persistence, fixtures and generators are unchanged from main.

Initial continuity testing found three unexpected dialogs on reload. The reusable exit confirmation now belongs to a navigation node separate from transient storage notices. Back dismisses a visible save notice first. The lifecycle regression exercises that case.

## Reproduction

Use Godot 4.5.1 stable official f62fdbde1 on Linux. Start in the repository root with the engine on PATH. The last command requires Xvfb (local display :92). CI allocates the display with xvfb-run.

```bash
XDG_DATA_HOME=$(mktemp -d) godot --headless --editor --path . --import --quit
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . --quit-after 120
bash tools/regression_092.sh
DISPLAY=:92 XDG_DATA_HOME=$(mktemp -d) LIBGL_ALWAYS_SOFTWARE=1 timeout 150 godot --rendering-driver opengl3 --audio-driver Dummy --resolution 640x360 -s tests/camera/alignment.gd
```

[The inventory runner](../tools/regression_092.sh) discovers standalone and inherited suites from tracked files. Each uses `XDG_DATA_HOME=$(mktemp -d) timeout 600 godot --headless --path . -s "$suite"`. Fixture writers, capture utilities and the legacy helper are excluded. Android CI now runs the inventory, keeps the explicit Gatekeeper check and rendered alignment, checks manifest ID/code/name and retains debug export and certificate verification. The job allows 45 minutes for fault injection and export.

## Results

The editor import and 120-frame smoke test passed. Across the 51 headless suites and rendered alignment, all passed after the router correction. No SCRIPT ERROR or Parse Error occurred in the passing runs. Save recovery passed 1,082 checks, permanence 30,753, transactions 44,068, continuity 36,509 and unreadable storage 68,026. Relics passed 3,293 checks. Camera passed 1,904 checks and matched 7,200 hazard samples.

Known log noise matches [the save integrity baseline](SAVE_INTEGRITY_092.md). The unreadable-storage test deliberately triggers a directory creation error. Fault injection produces save warnings. Four older economy, enemy expansion, inventory and affix suites still report shutdown resource leaks.

- Save tests include `persistence/test_{integrity,save,campaign,recovery,permanence,transactions,continuity,unreadable}.gd`, `progression/test_progression.gd`, `relics/test_relics.gd` and `release/test_departure.gd`. Integrity passed 800 checks. Profile and active-run fixtures from 0.8.0, 0.9.0 and 0.9.1 load without rewriting v2. First save writes v3 and keeps one original save.v2 copy. The 0.9.1 run preserves 193 shards, purchases, Shade, both relics, receipts, statistics, route, inventory, HP and gold. Invalid runs are retained in quarantine while permanent progress survives. Storage suites interrupt writes, reopen copies and check settlement and recovery.
- Both frozen generators matched six seeds each. World expansion passed 1,000 seeds, 104 layouts and 16 paths. Gallery checks covered all eight biomes. Departure cleared a room, collected loot, travelled and resumed.
- [Platform Melee](PLATFORM_MELEE_092.md) passed 4,591 checks. Shared EnemyKinds.feet drives melee and ability height. Cases covered same platform, above/below, jumps, falls, lift, ground thresholds, enemy zones, bolt muzzle, Shield Bash, Fan of Blades and Flame Wave. Range, damage, HP and timing stayed unchanged. Existing horizontal-only item effects and floor loot behavior remain.
- [Ghost Sword](GHOST_SWORD_092.md) passed 416 character frames across four characters including equipment swaps, shields and finishes. Training keeps its original two poses with one accent each. The lifecycle test checks freed actors, repeat returns, Continue, death and a new run.
- [Android Lifecycle](ANDROID_LIFECYCLE_092.md) uses injected notifications. Checked Back during play, nested panels, merchant, inventory, setup, pause, single reusable exit confirmation, canceled input and unchanged checkpoint on suspension/resume. Resume requires explicit unpause. A killed process can rewind unfinished combat to room entry.
- Camera alignment passed 29 rendered checks. The mobile, camera, hazard and readability suites remain in the inventory.

### Runtime evidence

Live Linux OpenGL compatibility frames at 640 × 360, captured from the release router after eight frames and frame_post_draw in each scene. The active PlayerVisual reported one child and no Facing/Carry in both. These are desktop captures.

![Sanctuary, one sword beside the Blacksmith](integration-092/hub.png)
![Campaign, one sword and shield on the player at left](integration-092/run.png)

## Owner signing and save transfer

[#38](https://github.com/ChristoferWa/Ashbound/pull/38) at 016545fb7b3778f05041db367787812b1c8acdce remains separate. [Pinned owner guide](https://github.com/ChristoferWa/Ashbound/blob/016545fb7b3778f05041db367787812b1c8acdce/docs/ANDROID_SIGNING_092.md). The digest is UNAPPROVED. Its scripts check the keystore before signing, then verify the APK signer and package. No permanent identity was configured or used.

1. On a trusted offline machine follow the guide's PKCS12 keytool steps. Verify alias ashbound and record the public certificate SHA-256 independently. Keep two protected copies of the keystore and separately backed-up password. Never put either or the encoded file in Git, logs, chat or PR text.
2. Restrict the GitHub environment android-signing to reviewed branches and require owner review. Allow the signing feature branch temporarily for validation. Set environment secrets ANDROID_KEYSTORE_BASE64, ANDROID_KEYSTORE_PASSWORD and ANDROID_KEY_ALIAS via secure input. The first is single-line base64. Use the guide's direct pipe.
3. Only the owner should replace UNAPPROVED in tools/android/signing_certificate.sha256 on #38 with the verified public digest. Reconcile workflow changes with this branch's QA gates. Validate negative tests and two signed builds with the same digest, package and increasing codes. Check an in-place update with retained progress before merging signing. The current debug pipeline generates temporary keys. Even the proposed permanent-key debug export remains debuggable and unsuitable for Play.

### USB migration when certificates differ

Android rejects an in-place update across unrelated signers. Do not uninstall a valued installation to try this development APK. Wait for the approved permanent build. Uninstall deletes local progress. Both old and destination builds must permit run-as. First rehearse on a spare device, including restoring the archive to the verified destination **before deleting the original installation**. Use one connected target at a time. Stop on any failed command, missing save, unsupported run-as or failed rehearsal. Keep the original app if transfer cannot be verified.

With USB debugging authorized and platform-tools installed, use a private empty folder on the computer.

```sh
adb devices
adb shell am force-stop com.christoferwa.ashbound
adb shell "run-as com.christoferwa.ashbound tar -cf - files > /data/local/tmp/ashbound-save.tar"
adb pull /data/local/tmp/ashbound-save.tar
tar -tvf ashbound-save.tar
tar -xOf ashbound-save.tar files/ashbound/save | sha256sum
```

Confirm a nonempty files/ashbound/save, keep two verified private copies of the entire archive and record the save checksum. Verify the destination APK with #38's tools/android/verify_apk.sh against the owner-approved digest. Only after a successful rehearsal and backup, uninstall the old package and install the verified APK. Restore **before first launch**.

```sh
adb uninstall com.christoferwa.ashbound
adb install Ashbound.apk
adb push ashbound-save.tar /data/local/tmp/ashbound-save.tar
adb shell "cat /data/local/tmp/ashbound-save.tar | run-as com.christoferwa.ashbound tar -xf -"
adb shell run-as com.christoferwa.ashbound ls -l files/ashbound
adb shell run-as com.christoferwa.ashbound sha256sum files/ashbound/save
```

Compare checksums before opening. Verify permanent progress and Continue, then remove the device staging archive with `adb shell rm /data/local/tmp/ashbound-save.tar` and disable USB debugging. Retain private backups. #38 reports emulator evidence only. No physical migration was performed here.

## Physical Android checklist

- [ ] Use a spare device. Check landscape safe areas, HUD, camera, gestures and three-button Back.
- [ ] Check all four characters and equipment finishes in Sanctuary, Training, combat, death, Continue and new runs.
- [ ] Exercise ledges, lift, jumps, falls, ranged enemies and abilities in all eight biomes.
- [ ] Check stacked panels and rapid Back, cancel and confirm exit, and mandatory route choice.
- [ ] Hold movement, guard and attack while locking, switching apps and suspending. Resume without stuck input. Kill and reopen after a checkpoint.
- [ ] Rehearse USB migration and same-signer updates, verifying purchases, relics, balances and run state.

## Verified development build

[Workflow 53117627813](https://github.com/ChristoferWa/Ashbound/actions/runs/53117627813) completed with conclusion **success** on b07a2c6010940953d7cf956a8496a05d57a1f961. Logs confirm 51 headless suites, 29 alignment checks, apksigner verification and manifest com.christoferwa.ashbound 0.9.2 (14). The subsequent report-only commit leaves the tested code unchanged.

[Download Ashbound-Android artifact 18392467907](https://github.com/ChristoferWa/Ashbound/actions/runs/53117627813/artifacts/18392467907). GitHub reported 30,050,703 bytes, unexpired when checked, expiring 2027-01-08 09:17:14 UTC. GitHub sign-in may be required. Extract Ashbound.apk. The archive and APK passed unzip integrity checks. The downloaded archive matched GitHub's digest.

| File | SHA-256 |
|---|---|
| Ashbound-Android.zip | df9cd79a78d9454e52e1eeaaf3429fe1e8aa9a24f7f115f1d681e75d993fc6d5 |
| Ashbound.apk | 693f51c5f6a45d2e27d662826fd26d15e0ed867f007866b250903bcbe8aaf2b3 |

This APK uses a disposable debug signer. Neither file checksum is a signing certificate fingerprint. Do not approve either as the permanent identity.
