#!/usr/bin/env bash
# bake-kali-base.sh — fold the kali-attack overlay into the golden Kali base.
#
# Everything you install or enable inside kali-attack lives in its copy-on-write
# overlay, so `cyberlab destroy kali-attack` throws it away. This promotes that
# state into the base so every future spawn starts from it.
#
# `virsh blockcommit` is NOT used: libvirt rejects the chain for an inactive
# domain ("could not find image ... beneath ... in chain"). Instead the chain is
# flattened with qemu-img, the base is swapped, and the VM is re-spawned.
#
# Rootless. Needs ~16 GB of free disk for the flatten.
#
#   bash ~/dev/personal/cyber/scripts/bake-kali-base.sh
set -euo pipefail

CYBER="${HOME}/dev/personal/cyber"
VM=kali-attack
IMAGES=/var/lib/libvirt/images
BASE="$IMAGES/kali-base.qcow2"
OVERLAY="$IMAGES/$VM.qcow2"
NEW="$IMAGES/kali-base-new.qcow2"

[[ -f "$OVERLAY" ]] || { echo "no overlay at $OVERLAY — is $VM spawned?"; exit 1; }
[[ -w "$IMAGES" ]] || { echo "$IMAGES is not writable by you"; exit 1; }

echo "· shutting down $VM"
virsh shutdown "$VM" >/dev/null 2>&1 || true
for _ in $(seq 1 30); do
  [[ "$(virsh domstate "$VM" 2>/dev/null)" == "shut off" ]] && break
  sleep 1
done

echo "· flattening base + overlay into a single image (16 GB)"
qemu-img convert -O qcow2 -U "$OVERLAY" "$NEW"

echo "· swapping in the new base"
"$CYBER/bin/cyberlab" destroy "$VM" >/dev/null
rm -f "$BASE"
mv "$NEW" "$BASE"
chmod 444 "$BASE"

echo "· spawning a fresh $VM from the new base"
"$CYBER/bin/cyberlab" spawn "$VM" 4096 2 --base kali
