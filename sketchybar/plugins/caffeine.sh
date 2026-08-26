#!/bin/sh

# Coffee-cup toggle that replaces Caffeine.app: click keeps the display and
# system from idle-sleeping (via caffeinate), click again to let it sleep
# normally. State is tracked in a pidfile since caffeinate has no query
# command of its own.

PIDFILE="$CONFIG_DIR/.caffeine.pid"

is_running() {
  [ -f "$PIDFILE" ] && kill -0 "$(cat "$PIDFILE")" 2>/dev/null
}

if [ "$SENDER" = "mouse.clicked" ]; then
  if is_running; then
    kill "$(cat "$PIDFILE")" 2>/dev/null
    rm -f "$PIDFILE"
  else
    caffeinate -d -i &
    echo $! > "$PIDFILE"
  fi
fi

if is_running; then
  sketchybar --set "$NAME" icon="" icon.color=0xffffffff
else
  sketchybar --set "$NAME" icon="" icon.color=0xff8e8e93
fi
