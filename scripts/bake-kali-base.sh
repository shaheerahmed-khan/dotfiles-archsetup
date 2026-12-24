#!/usr/bin/env bash
# bake-kali-base.sh — make sshd permanent in the golden Kali base image.
#
# The upstream Kali QEMU image ships with ssh DISABLED (it boots to a GDM
# login screen only). sshd has been enabled by hand inside the running
# kali-attack VM, which lives in its copy-on-write overlay — so it survives
# reboots of that VM but NOT a `cyberlab destroy kali-attack`.
#
# This script folds the overlay back into the base with a blockcommit, so every
# future `cyberlab spawn ... --base kali` starts with ssh already on.
#
# Needs root: the base image is owned by libvirt-qemu and mounted read-only.
#
#   sudo bash ~/dev/personal/cyber/scripts/bake-kali-base.sh
set -euo pipefail

VM="${1:-kali-attack}"
BASE=/var/lib/libvirt/images/kali-base.qcow2

[[ $EUID -eq 0 ]] || { echo "run me with sudo (base image is owned by libvirt-qemu)"; exit 1; }
[[ -f "$BASE" ]] || { echo "no base image at $BASE"; exit 1; }
virsh dominfo "$VM" >/dev/null || { echo "no domain '$VM'"; exit 1; }

echo "· shutting down $VM"
virsh shutdown "$VM" >/dev/null 2>&1 || true
for _ in $(seq 1 30); do
  [[ "$(virsh domstate "$VM" 2>/dev/null)" == "shut off" ]] && break
  sleep 1
done
echo "· making the base writable for the commit"
chmod 644 "$BASE"

echo "· committing overlay into the base"
virsh blockcommit "$VM" vda --pivot --wait --verbose

echo "· restoring read-only base"
chmod 444 "$BASE"

echo "· starting $VM again"
virsh start "$VM" >/dev/null
echo "✓ sshd is now part of the golden Kali base"
