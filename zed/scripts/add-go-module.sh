#!/bin/sh
set -eu

file="${ZED_FILE:-}"
wt="${ZED_WORKTREE_ROOT:-}"
wt="${wt%/}"

[ -n "$file" ] || exit 0

# Already inside a workspace worktree shown in the Project Panel
if [ -n "$wt" ] && [ -d "$wt" ]; then
  case "$file" in
    "$wt"/*) exit 0 ;;
  esac
fi

dir=$(dirname "$file")
root=""
d="$dir"
while [ "$d" != "/" ] && [ "$d" != "." ] && [ "$d" != "${HOME:-}" ]; do
  if [ -f "$d/go.mod" ]; then
    root="$d"
    break
  fi
  d=$(dirname "$d")
done

if [ -z "$root" ]; then
  case "$file" in
    *.go) root="$dir" ;;
    *) exit 0 ;;
  esac
fi

zed_cli=$(command -v zed 2>/dev/null || echo "/Applications/Zed.app/Contents/MacOS/cli")
[ -x "$zed_cli" ] || exit 0

"$zed_cli" -a "$root"
