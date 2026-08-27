#!/bin/sh

# Shows the focused AeroSpace workspace's friendly name. AeroSpace workspaces
# don't have a separate display name, so the mapping lives here instead;
# anything not listed just shows its raw workspace id. Keep this in sync with
# the on-window-detected app assignments in aerospace.toml.
friendly_name() {
  case "$1" in
    C) echo "Chrome" ;;
    Z) echo "Zoom" ;;
    S) echo "Slack" ;;
    E) echo "Mail" ;;
    F) echo "Term" ;;
    D) echo "Notes" ;;
    *) echo "$1" ;;
  esac
}

# On the forced first run (sketchybar --update) there is no
# $FOCUSED_WORKSPACE, so ask AeroSpace directly for the current one.
WORKSPACE="${FOCUSED_WORKSPACE:-$(aerospace list-workspaces --focused)}"

sketchybar --set "$NAME" label="$(friendly_name "$WORKSPACE")"
