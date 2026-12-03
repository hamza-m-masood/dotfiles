#!/bin/sh

# Memory pressure, not raw PhysMem "used" — on macOS "used" always trends
# toward 90%+ since the kernel deliberately fills spare RAM with reclaimable
# disk cache, so it constantly looks alarming while meaning nothing. The
# free percentage memory_pressure reports is the same signal Activity
# Monitor's pressure gauge is built from, so it only goes red when the
# system is actually short on memory (evidenced by real swap activity).

FREE_PCT="$(memory_pressure 2>/dev/null | sed -n 's/System-wide memory free percentage: \([0-9]*\)%/\1/p')"
PCT="$((100 - FREE_PCT))"

if [ "$PCT" -ge 80 ]; then
  COLOR=0xffe06c75
elif [ "$PCT" -ge 65 ]; then
  COLOR=0xffe5c07b
else
  COLOR=0xffffffff
fi

sketchybar --set "$NAME" label="${PCT}%" label.color="$COLOR" icon.color="$COLOR"
