#!/usr/bin/env bash
# Shared helpers for the layout-* commands in ~/.local/bin. Meant to be sourced.

# Monitor outputs, as named by `xrandr`
CENTER="HDMI-0"
LEFT="DP-0"
RIGHT="DP-4"

BROWSER="firefox-devedition"

# Seconds to wait for a launched program to show its window
WINDOW_TIMEOUT=15

warn() {
  echo "$(basename "$0"): $*" >&2
}

# window_ids <class-regex>: print the X11 id of every open window whose class matches
window_ids() {
  i3-msg -t get_tree | jq -r --arg class "$1" '
    .. | objects
    | select(.window? != null)
    | select((.window_properties.class // "") | test($class; "i"))
    | .window'
}

# setup_workspace <number> <output> [layout]
setup_workspace() {
  local number="$1" output="$2" layout="${3:-}"

  i3-msg "workspace number $number" >/dev/null

  if xrandr | grep -q "^${output} connected"; then
    i3-msg "move workspace to output $output" >/dev/null
  else
    warn "monitor $output is not connected, leaving workspace $number where it is"
  fi

  if [[ -n "$layout" ]]; then
    i3-msg "layout $layout" >/dev/null
  fi
}

# open_on <workspace-number> <class-regex> <command...>
# Launch a program, wait for its new window and move it to the workspace.
# Set SETTLE=<seconds> to keep catching windows after the first one, for
# programs that show a splash screen before their main window.
open_on() {
  local number="$1" class="$2"
  shift 2

  if ! command -v "$1" >/dev/null; then
    warn "$1 is not installed, skipping"
    return 0
  fi

  local before id found="" deadline=$((SECONDS + WINDOW_TIMEOUT))
  before="$(window_ids "$class")"

  setsid -f "$@" >/dev/null 2>&1

  while ((SECONDS < deadline)); do
    for id in $(window_ids "$class"); do
      grep -qx "$id" <<<"$before" && continue
      i3-msg "[id=$id] move container to workspace number $number; [id=$id] focus" >/dev/null
      before+=$'\n'"$id"
      if [[ -z "$found" ]]; then
        found=1
        deadline=$((SECONDS + ${SETTLE:-0}))
      fi
    done
    sleep 0.2
  done

  if [[ -z "$found" ]]; then
    warn "no new window from '$1' after ${WINDOW_TIMEOUT}s"
  fi
}
