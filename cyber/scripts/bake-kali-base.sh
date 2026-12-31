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
#   bash ~/dotfiles-archsetup/cyber/scripts/bake-kali-base.sh
set -euo pipefail

CYBER="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VM=kali-attack
IMAGES=/var/lib/libvirt/images
BASE="$IMAGES/kali-base.qcow2"
OVERLAY="$IMAGES/$VM.qcow2"
NEW="$IMAGES/kali-base-new.qcow2"

[[ -f "$OVERLAY" ]] || {
	echo "no overlay at $OVERLAY — is $VM spawned?"; exit 1
}
[[ -w "$IMAGES" ]] || {
	echo "$IMAGES is not writable by you"; exit 1
}

avail_kb=$(df -Pk "$IMAGES" | awk 'NR==2{print $4}')
if [[ "${avail_kb:-0}" -lt $((20 * 1024 * 1024)) ]]; then
	echo "not enough free disk to flatten safely (need ~20 GB free in $IMAGES, have $((avail_kb / 1024)) MB)" >&2
	exit 1
fi

ram_kb=$(virsh dominfo "$VM" 2>/dev/null | awk '/^Max memory/{print $3}')
cpus=$(virsh dominfo "$VM" 2>/dev/null | awk '/^CPU\(s\)/{print $2}')
ram_mb=$((${ram_kb:-4194304} / 1024))
cpus=${cpus:-2}

echo "· shutting down $VM"
virsh shutdown "$VM" >/dev/null 2>&1 || true
for _ in $(seq 1 30); do
	[[ "$(virsh domstate "$VM" 2>/dev/null)" == "shut off" ]] && break
	sleep 1
done
virsh destroy "$VM" >/dev/null 2>&1 || true

echo "· flattening base + overlay into a single image (~14-16 GB)"
qemu-img convert -O qcow2 "$OVERLAY" "$NEW"

echo "· swapping in the new base"
"$CYBER/bin/cyberlab" destroy "$VM" >/dev/null
rm -f "$BASE"
mv "$NEW" "$BASE"
chmod 444 "$BASE"

echo "· spawning a fresh $VM from the new base"
"$CYBER/bin/cyberlab" spawn "$VM" "$ram_mb" "$cpus" --base kali
