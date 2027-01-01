#!/usr/bin/env bash
# Run after editor import. Camera alignment needs a real display and runs separately.
set -euo pipefail
mapfile -t suites < <(git ls-files '*.gd' |
  grep -E '(^tests/|/test[^/]*\.gd$|abilities/smoke|environment/check)' |
  grep -Ev 'legacy_fixture|camera/(capture|alignment)')
(( ${#suites[@]} > 0 ))
for suite in "${suites[@]}"; do
  echo "Running $suite"
  profile=$(mktemp -d)
  XDG_DATA_HOME="$profile" timeout 600 godot --headless --path . -s "$suite" 2>&1 | tee "$profile/output.log"
  if grep -E 'SCRIPT ERROR|Parse Error' "$profile/output.log"; then exit 1; fi
done
echo "Passed ${#suites[@]} headless suites"
