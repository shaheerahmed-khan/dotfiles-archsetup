#!/usr/bin/env bash
# Junk cleanup that needs root — 2026-12-24
#   sudo bash ~/dotfiles-archsetup/cyber/scripts/system-cleanup-2026-12-24.sh
#
# Userland caches were already pruned (~1.7 GB). This is the system half:
# orphan packages, pacman cache, journal, core dumps, and the two failed units
# from the earlier scan that still have not been applied.
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "run me with sudo" >&2; exit 1; }

say() { printf '\n\033[1;36m== %s\033[0m\n' "$*"; }

say "before"
df -h / | tail -1
du -sh /var/cache/pacman/pkg 2>/dev/null || true

# 1. orphan packages (4 leftover -debug builds)
# mapfile keeps package names intact as an array — an unquoted $(... | tr) would
# word-split on whitespace (SC2046) and break on any name with a space.
mapfile -t orphans < <(pacman -Qtdq 2>/dev/null || true)
if ((${#orphans[@]})); then
  say "removing orphans: ${orphans[*]}"
  pacman -Rns --noconfirm "${orphans[@]}"
else
  say "no orphan packages"
fi

# 2. pacman cache — keep one version of each installed package
say "pruning pacman cache (5.5 GB, keeping one version per package)"
paccache -rk1
rm -rf /var/cache/pacman/pkg/download-* 2>/dev/null || true

# 3. journal — cap at 200 MB (currently 124 MB across all boots)
say "vacuuming journal to 200 MB"
journalctl --vacuum-size=200M >/dev/null 2>&1 || true

# 4. core dumps — every one of these is the same crashing a.out exercise
say "clearing core dumps (a.out crashes)"
find /var/lib/systemd/coredump -name 'core.a*' -delete 2>/dev/null || true

# 5. failures left from the earlier scan
say "seatd.service (fails 5x every boot, unused by Hyprland/logind)"
systemctl mask --now seatd.service 2>/dev/null || true
systemctl reset-failed seatd.service 2>/dev/null || true

say "pkgfile-update.service (runs before DNS at boot)"
install -d /etc/systemd/system/pkgfile-update.service.d
cat > /etc/systemd/system/pkgfile-update.service.d/10-wait-for-dns.conf <<'EOF'
[Service]
ExecStartPre=/usr/bin/bash -c 'for i in $(seq 1 30); do getent hosts geo.mirror.pkgbuild.com >/dev/null 2>&1 && exit 0; sleep 2; done; exit 0'
EOF
systemctl daemon-reload
systemctl reset-failed pkgfile-update.service || true
systemctl start pkgfile-update.service || echo "(still failing — journalctl -u pkgfile-update -n 30)"

say "after"
df -h / | tail -1
systemctl --failed --no-pager
echo
echo "left alone on purpose (not junk, your call):"
echo "  podman rmi localhost/lab-kali:latest   # 4.18 GB attack-shell image — the Kali VM now replaces it"
echo "    (cyberlab shell would rebuild it, ~1.5 GB pull)"
echo "  ~/.cargo/registry                      # 426 MB, slows cargo builds if dropped"
echo "  ~/.rustup                              # 1.6 GB, installed toolchains"
echo "  ~/dotfiles-archsetup/cyber/logs              # 120 KB of build logs"
echo "  ~/.dotfiles-backup-20261213-230959     # 96 KB pre-install config backup"
