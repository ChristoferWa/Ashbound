# Android Back and lifecycle for 0.9.2

Base `origin/main` at `9bd8e7c` (0.9.1). The release router disables Godot's default quit on Back and handles each WM Back request once.

| Current view | Back action |
| --- | --- |
| Active campaign or practice | Open pause |
| Pause | Resume |
| Equipment inventory or layout editor | Return to pause using the existing close or save action |
| Item comparison or merchant | Decline the offer or leave the merchant |
| Archivist subpage, including abandon confirmation | Return to Archivist home |
| Archivist during a run | Return to pause |
| Required route selection | Wait for a route choice |
| Training setup | Cancel setup as Escape does. The existing Refuge controls still leave practice |
| Sanctuary character selection | Return to Gatekeeper |
| Sanctuary station | Close the station |
| Sanctuary without a panel | Show one reusable exit confirmation |
| Exit confirmation | Cancel. Only the explicit Exit button quits |

Focus loss or suspension pauses an active campaign. Existing paused panels stay open. Training retains its direct return controls and detached save service. The 0.9.1 mobile cancellation path clears touch ownership, joystick state and editor drags. Combat also clears guard and queued attack input. Resume and focus gain clear stale touches and refresh layout. The player explicitly resumes a paused fight.

The campaign dismissal change restores the pause state of the underlying menu. Checkpoint writes, save schema and restore rules are unchanged. Agent 2 needs no persistence migration. A killed process still restores the last valid checkpoint, including the existing room-entry rewind for unfinished fights.

## Reproduction

Linux headless Godot 4.5.1 stable official f62fdbde1. Run from the repository root with the official binary extracted to /tmp. Each test gets a new profile.

```bash
HOME=/tmp/ashimport /tmp/Godot_v4*64 --headless --editor --import >/tmp/importlog 2>&1
cat >/tmp/suite <<'SCRIPT'
set -eu
base=$(mktemp -d)
echo "$base"
for test in "$@"; do
 profile=$(mktemp -d "$base/XXXXXX")
 log="$base/$(basename "$test").log"
 status=0
 HOME="$profile" XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config" XDG_CACHE_HOME="$profile/cache" timeout 90 /tmp/Godot_v4.5.1-stable_linux.x86_64 --headless --path . --script "$test" >"$log" 2>&1 || status=$?
 echo "$test $status"
 grep -E 'ERROR|Parse Error' "$log" | head -5 || true
done
SCRIPT
bash /tmp/suite release/test_android_lifecycle.gd training/test_chamber.gd controls/test_mobile.gd tests/hud_smoke.gd inventory/test_run.gd persistence/test_save.gd persistence/test_campaign.gd release/test_departure.gd hub/test_refuge.gd world/test_checkpoint_090.gd tests/readability.gd abilities/test_abilities.gd tests/combat.gd
bash /tmp/suite release/test_android_lifecycle.gd
```

All 13 scripts exited 0. The final targeted rerun added merchant, comparison, window focus loss and pre-departure suspension checks and exited 0. No SCRIPT ERROR or Parse Error appeared in final logs. The inventory test prints RID and resource leak diagnostics at shutdown. Its entire log matched the same isolated test on 9bd8e7c. The sandboxed editor import also reported socket and Android build-tools diagnostics.

## Integration and device checks

The router depends on the release scene types and modal visibility. Register any new overlapping panel ahead of the underlying pause action. Focus notifications apply across platforms. Each delivered Back request is a separate navigation step, so two requests can pause and resume.

Tests propagate Godot notifications and inject touch events. No Android device or APK was tested. Verify system gesture delivery, dialog sizing and cancellation, and Home or lock during multitouch on hardware. Check that returning leaves combat paused and that a fresh press is required after resuming.
