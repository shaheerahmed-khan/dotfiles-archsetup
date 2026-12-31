#!/usr/bin/env bash
# trim-services.sh — switch off the systemd units this laptop does not use.
#
# Audit (2026-12-24): the running system units that do nothing for this machine.
#   docker.service + docker.socket   101 MB   no docker use left (podman only)
#   containerd.service                64 MB   only there to serve docker
#   cups.service/.socket/.path       tiny     lpstat: no printers configured
#
# Deliberately kept, with the reason:
#   tuned.service + tuned-ppd.service          laptop battery (BAT0) power tuning
#   bluetooth.service                          paired device "pro2" (hci0)
#   ollama.service                             AI-OS local models (:11434)
#   libvirtd / virtlogd / virtlockd / sockets  the Kali attack VM
#   sddm.service                               the display manager
#   ananicy-cpp, earlyoom, irqbalance          responsiveness + OOM safety
#   NetworkManager, wpa_supplicant, upower, udisks2, polkit, resolved, timesyncd
#
#   sudo bash ~/dotfiles-archsetup/cyber/scripts/trim-services.sh
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "run me with sudo" >&2; exit 1; }

UNITS=(docker.service docker.socket containerd.service
       cups.service cups.socket cups.path)

echo "· before"
systemd-cgtop -b -n 1 -m --order=memory 2>/dev/null | grep -E 'docker|containerd|cups' || true

echo "· disabling + stopping: ${UNITS[*]}"
systemctl disable --now "${UNITS[@]}"

echo "· after"
systemctl is-enabled docker.service containerd.service cups.service 2>&1 || true
systemctl is-active docker.service containerd.service cups.service 2>&1 || true

echo "· still running and expected:"
systemctl list-units --type=service --state=running --no-legend --no-pager \
  | awk '{print "  " $1}'
