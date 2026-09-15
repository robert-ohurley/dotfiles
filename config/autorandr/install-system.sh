#!/usr/bin/env bash
# Install the system-level (root-owned) half of the display setup.
#
# Everything else in this repo is user-level and symlinked into ~/.config, but
# two fixes live outside $HOME and so are NOT restored by the usual dotfiles
# link step. They have now been silently reverted at least once by a package
# update, each time costing an hour of "why is my monitor dark" -- hence this
# script. It is idempotent; run it after any autorandr upgrade or OS reinstall.
set -uo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OVERRIDE_DIR=/etc/systemd/system/autorandr.service.d
OVERRIDE="$OVERRIDE_DIR/override.conf"
DEAD_RULE=/etc/udev/rules.d/99-i3-monitor-hotplug.rules
DEAD_BIN=/usr/local/bin/i3-monitor-hotplug

[ "$(id -u)" -eq 0 ] || { echo "install-system.sh: must run as root (sudo $0)" >&2; exit 1; }

changed=0

# 1. Raise autorandr.service's start limit. See the drop-in for the full why.
if ! cmp -s "$REPO/system/autorandr-override.conf" "$OVERRIDE" 2>/dev/null; then
  install -d -m 755 "$OVERRIDE_DIR"
  install -m 644 "$REPO/system/autorandr-override.conf" "$OVERRIDE"
  echo "installed $OVERRIDE"
  changed=1
else
  echo "ok: $OVERRIDE already current"
fi

# 2. Remove a dead pre-autorandr hotplug handler. It fires on every drm change
#    and calls ~/.config/i3/auto_reassign_workspaces.sh, which no longer exists,
#    so it burns a 2s sleep and fails on each event for nothing.
for f in "$DEAD_RULE" "$DEAD_BIN"; do
  if [ -e "$f" ]; then
    rm -f "$f" && echo "removed stale $f"
    changed=1
  else
    echo "ok: $f already absent"
  fi
done

if [ "$changed" -eq 1 ]; then
  systemctl daemon-reload
  udevadm control --reload-rules
  echo "reloaded systemd + udev"
fi

burst=$(systemctl show autorandr.service -p StartLimitBurst --value)
echo "StartLimitBurst is now $burst (want 10)"
