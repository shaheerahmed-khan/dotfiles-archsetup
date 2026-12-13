#!/usr/bin/env bash
# ══════════════════════════════════════════════════════════════════════
#  optimize-system.sh — DEPRECATED shim.
#
#  This script used to write its own copy of the tuning, which drifted from
#  the rest of the repo and made the effective sysctl values arbitrary:
#
#    * vm.swappiness=10 into /etc/sysctl.d/99-optimize.conf, while
#      root-setup.sh wrote 99-performance.conf and install.sh wrote a third
#      value — whichever file sorted last won.
#    * an invalid udev rule (`USB_AUTOSUSPEND=0` is a shell variable, not
#      udev syntax, so the rule never did anything).
#    * `pacman -Scc` (wipes every cached package, breaks downgrade) and
#      `rm -rf /tmp/*`.
#
#  All of that now lives in scripts/sysfix.sh, which is idempotent, writes
#  the single authoritative /etc/sysctl.d/99-performance.conf, and skips
#  anything already in the desired state. This wrapper stays only so the
#  old command line keeps working.
# ══════════════════════════════════════════════════════════════════════
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "  optimize-system.sh is deprecated — running scripts/sysfix.sh instead."
echo "  (same effect, one source of truth, idempotent)"
echo

exec bash "$HERE/sysfix.sh" "$@"
