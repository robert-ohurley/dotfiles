#!/usr/bin/env bash
# Apply the matching autorandr profile on display hotplug. Needs no root.
#
# Replaces the packaged autorandr.service for this job. That unit ships
# StartLimitIntervalSec=5 / StartLimitBurst=1, and one dock emits a BURST of drm
# change events: systemd runs the first -- which fires before the link has
# trained, so the external has no geometry yet -- and rejects every later one
# with 'start-limit-hit', including the settled event that would actually apply
# the profile. Result is a connected-but-dark screen with nothing in the journal
# but 'start-limit-hit'. Raising the burst needs a drop-in under /etc, which the
# dotfiles link step does not restore and package updates have reverted twice.
#
# `udevadm monitor` reads the same drm events without root, so this listens
# directly and does the work itself -- same pattern as touchscreen-map.sh.
set -uo pipefail

INT=eDP-1
POSTSWITCH="$HOME/.config/autorandr/postswitch"

# Outputs with a sink attached but no active geometry.
dark() {
  xrandr --query 2>/dev/null \
    | grep -E "^[A-Za-z0-9-]+ connected" \
    | grep -vE "connected (primary )?[0-9]+x[0-9]+\+" \
    | cut -d' ' -f1
}

preferred() {
  xrandr --query 2>/dev/null | awk -v o="$1" '
    $1==o && $2=="connected" {f=1; next} f&&/^[^ \t]/{exit} f&&/\+/{print $1; exit}'
}

apply() {
  autorandr --change 2>&1 | sed 's/^/autorandr: /'

  # A cold link -- 4K60 especially -- can report success and still leave the
  # output dark. Train it at 1080p first, then step to its preferred mode. Done
  # here rather than leaning on postswitch's copy: postswitch takes a
  # non-blocking flock and exits when another copy holds it, so its warm-up is
  # not guaranteed to run on any given event.
  local o pref
  for o in $(dark); do
    pref=$(preferred "$o")
    [ -n "$pref" ] || continue
    echo "warm-up: $o -> 1920x1080 -> $pref"
    xrandr --output "$o" --set "max bpc" 8 2>/dev/null
    xrandr --output "$o" --mode 1920x1080 --right-of "$INT" 2>/dev/null && sleep 1
    xrandr --output "$o" --mode "$pref" --right-of "$INT" 2>/dev/null && sleep 1
  done

  [ -x "$POSTSWITCH" ] && "$POSTSWITCH"

  # Anything still dark has no profile covering it.
  local still
  still=$(dark | tr '\n' ' ')
  if [ -n "${still// /}" ]; then
    echo "unconfigured: $still"
    command -v notify-send >/dev/null 2>&1 && \
      notify-send -u critical "Display not configured" \
        "${still}is connected but dark. Run: monitors --save <name>"
  fi
}

apply   # covers "already docked when the service starts"

stdbuf -oL -eL udevadm monitor --udev --subsystem-match=drm 2>/dev/null | \
while read -r _; do
  while read -r -t 1 _; do :; done   # swallow the rest of the burst
  sleep 1                            # let geometry settle
  apply
done
