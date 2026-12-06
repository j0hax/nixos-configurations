#!/usr/bin/env bash
# Sporadic mouse jiggler: every 5-30 s nudges the cursor by a few random
# pixels, undoing the previous nudge first so the pointer stays roughly where
# you left it instead of drifting into a corner. Press ^C to stop.

set -euo pipefail

MIN_SLEEP=5
MAX_SLEEP=30
MAX_STEP=100

trap 'echo; echo "Goodbye!"; exit 0' INT TERM

dx=0
dy=0
echo "Jiggling the mouse; press ^C to stop..."

while :; do
    sleep $(( MIN_SLEEP + RANDOM % (MAX_SLEEP - MIN_SLEEP + 1) ))

    # Undo the previous nudge, then pick a new random direction.
    if (( dx || dy )); then
        ydotool mousemove -- $(( -dx )) $(( -dy ))
    fi
    dx=$(( RANDOM % (2 * MAX_STEP + 1) - MAX_STEP ))
    dy=$(( RANDOM % (2 * MAX_STEP + 1) - MAX_STEP ))
    ydotool mousemove -- $dx $dy
done
