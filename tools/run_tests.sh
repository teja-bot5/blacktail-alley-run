#!/bin/bash
# Every automated check. Usage: GODOT=path tools/run_tests.sh [quick]
GODOT=${GODOT:-godot}
cd "$(dirname "$0")/.."
fail=0
run() {
  out=$(timeout 900 "$@" 2>&1)
  echo "$out" | grep -E "^(PASS|FAIL|RESULT)|^  [a-z]+( bot|:)"
  if echo "$out" | grep -E -A2 "SCRIPT ERROR|triangulation failed|^FAIL"; then fail=1; fi
  echo "$out" | grep -qE "^RESULT .* 0 failed" || { echo "no clean result from: $*"; fail=1; }
}
H="$GODOT --headless --fixed-fps 120 --"
runs=8; secs=200; monkey=900; [ "$1" = quick ] && { runs=3; secs=90; monkey=200; }
run $H --unit
run $H --perf --secs=60
run $H --fair --runs=$runs --secs=$secs
for s in 1 2 3; do run $H --monkey --secs=$monkey --seed=$s; done
# Real touch events need a real display server: use a virtual one.
run xvfb-run -a "$GODOT" --rendering-driver opengl3 --fixed-fps 60 -- --touch
[ $fail = 0 ] && echo "ALL TESTS PASS" || { echo "SOME TESTS FAILED"; exit 1; }
