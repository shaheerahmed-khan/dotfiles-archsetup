#!/usr/bin/env bash
# System-level fixes from the 2026-12-24 full-system scan.
# Everything here needs root; the userland half was already applied.
#
#   sudo bash ~/system-fix-2026-12-24.sh
#
set -euo pipefail

[[ $EUID -eq 0 ]] || { echo "run me with sudo" >&2; exit 1; }

log() { printf '\n\033[1;36m== %s\033[0m\n' "$*"; }

# ── 1. seatd.service fails 25x per boot ──────────────────────────────────
# Cause: the packaged unit runs with ProtectSystem=strict, which makes /run
# read-only, so seatd cannot create /run/seatd.sock. It fails, restarts 5
# times, then hits start-limit-hit. Every boot since install.
# It is also not needed: Hyprland runs on the logind session (seat0, wayland),
# and there has never been a /run/seatd.sock. Nothing on this box consumes it.
log "masking seatd.service (unused; Hyprland uses logind)"
systemctl mask --now seatd.service

# ── 2. pkgfile-update.service fails at every boot ────────────────────────
# Cause: the unit orders itself After=network-online.target, but
# systemd-networkd-wait-online.service is disabled, so that target is reached
# instantly, before DNS is up. pkgfile then cannot resolve any mirror.
# Fix (targeted, no boot delay): wait for DNS before running pkgfile.
log "adding a DNS-wait drop-in for pkgfile-update.service"
install -d /etc/systemd/system/pkgfile-update.service.d
cat > /etc/systemd/system/pkgfile-update.service.d/10-wait-for-dns.conf <<'EOF'
[Service]
# network-online.target is a no-op here (systemd-networkd-wait-online is
# disabled), so wait for resolver answers ourselves before hitting the mirrors.
ExecStartPre=/usr/bin/bash -c 'for i in $(seq 1 30); do getent hosts geo.mirror.pkgbuild.com >/dev/null 2>&1 && exit 0; sleep 2; done; exit 0'
EOF
systemctl daemon-reload
systemctl reset-failed pkgfile-update.service
systemctl start pkgfile-update.service || echo "(still failing — check: journalctl -u pkgfile-update -n 30)"

# ── 3. leftover -debug orphan packages ───────────────────────────────────
log "removing orphaned -debug packages"
mapfile -t orphans < <(pacman -Qtdq 2>/dev/null || true)
if ((${#orphans[@]})); then
  pacman -Rns --noconfirm "${orphans[@]}"
else
  echo "(no orphans)"
fi

# ── 4. verify ────────────────────────────────────────────────────────────
log "result"
systemctl --failed --no-pager
echo
echo "orphans left: $(pacman -Qtdq 2>/dev/null | wc -l)"
echo
echo "NOT automated here (run by hand, they change a lot at once):"
echo "  sudo pacman -Syu                      # 90 updates pending"
echo "  sudo paccache -rk1                    # /var/cache/pacman/pkg is 6.0G"
