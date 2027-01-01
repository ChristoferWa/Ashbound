# ASHBOUND changelog

## 0.9.2a (Android build 15)

- Defeated enemies leave equipment, gold and ore on the ledge beneath them. Elevated gear retains its height after Continue.
- Chests animate when opened. Gear names use rarity colors and pickup messages show the gold, ore and gear collected.
- The Gatekeeper asks before replacing a saved run. Cancel or Android Back keeps the run. Confirming permanently abandons the current run, including its gear and gold. Permanent progress stays.
- The owner verified an in-place Android update from permanently signed 0.9.2 with progress intact and confirmed all three changes on device.

[Build b85a2db](https://github.com/ChristoferWa/Ashbound/actions/runs/53202039658) passed 52 headless suites and 29 rendered alignment checks. The APK uses the same package and signing certificate as the preceding signed build.

## 0.9.2 (Android build 14)

- Added save recovery, legacy migration and quarantine for invalid runs.
- Fixed melee and ability height on platforms and removed the duplicate sword from character rigs.
- Improved Android Back, interrupted touch input and app suspension.
- Introduced permanent signing in [build 32de0d8](https://github.com/ChristoferWa/Ashbound/actions/runs/53184309100). Earlier temporary builds with the same version number used a different certificate.
