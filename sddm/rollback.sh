#!/usr/bin/env bash
# Roll the greeter back to the stock theme. Designed to be run from a TTY when
# the graphical login is broken — no GUI, no assumptions, no network.
#
#   sudo ~/dotfiles-archsetup/sddm/rollback.sh
#
# Then: sudo systemctl restart sddm   (or reboot)
set -euo pipefail

CONF="/etc/sddm.conf.d/10-theme.conf"

[ "$(id -u)" -eq 0 ] || { echo "run with sudo" >&2; exit 1; }

# Prefer the most recent backup if one exists; otherwise just stop forcing a theme.
LATEST_BACKUP="$(ls -1t "$CONF".bak-* 2>/dev/null | head -1 || true)"

if [ -n "$LATEST_BACKUP" ]; then
    cp -a "$LATEST_BACKUP" "$CONF"
    echo "restored from $LATEST_BACKUP"
else
    rm -f "$CONF"
    echo "removed $CONF — SDDM falls back to its default theme"
fi

# Belt and braces: if the file exists but still points at the custom theme, fix it.
if [ -f "$CONF" ] && grep -q "catppuccin-mocha" "$CONF"; then
    sed -i 's/^Current=.*/Current=maldives/' "$CONF"
    echo "forced Current=maldives"
fi

echo
echo "now run:  sudo systemctl restart sddm"
