#!/usr/bin/env bash
# ============================================================================
#  Cyber-lab bootstrap  —  the ONLY step that needs root
#  ---------------------------------------------------------------------------
#  Everything this script changes, and why:
#   1. Delete the stale, netns-immutable `vibr-cyber` bridge that was blocking
#      libvirt from creating its own managed bridge (same name).
#   2. Strip leftover UFW rules for bridges that no longer exist (vibr0,
#      virbr0) — including a ROUTE rule that forwarded lab traffic out to the
#      real LAN IP 192.168.100.148, defeating the air-gap.
#   3. Make /var/lib/libvirt/images group-writable by `libvirt` so you can
#      create VM overlay disks WITHOUT root from now on.
#   4. Remove orphan qcow2 overlays that have no matching libvirt domain.
#   5. Start the air-gapped cyber-range network.
#   6. Install lab tooling (repo + AUR).
#
#  Usage:
#     pkexec ./bootstrap.sh --dry-run      # show what would change
#     pkexec ./bootstrap.sh                # do it
#     pkexec ./bootstrap.sh --skip-pkgs    # system fixes only
#     (polkit GUI prompt; sudo is never used on this host)
# ============================================================================
set -euo pipefail

LAB_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
IMAGES=/var/lib/libvirt/images
# The user we configure. pkexec does not set SUDO_USER (it sets PKEXEC_UID), so
# resolve the caller instead of assuming a name.
RUNTIME_USER=""
[ -n "${SUDO_USER:-}" ] && [ "$SUDO_USER" != root ] && RUNTIME_USER="$SUDO_USER"
if [ -z "$RUNTIME_USER" ] && [ -n "${PKEXEC_UID:-}" ]; then
	RUNTIME_USER="$(getent passwd "$PKEXEC_UID" 2>/dev/null | cut -d: -f1)"
fi
[ -n "$RUNTIME_USER" ] && [ "$RUNTIME_USER" != root ] || RUNTIME_USER="$(logname 2>/dev/null || true)"
[ -n "$RUNTIME_USER" ] && [ "$RUNTIME_USER" != root ] || RUNTIME_USER="$(getent passwd 1000 2>/dev/null | cut -d: -f1)"
[ -n "$RUNTIME_USER" ] || { echo "cannot determine the user to configure" >&2; exit 1; }
DRY=0
SKIP_PKGS=0

for a in "$@"; do
	case "$a" in
	--dry-run | -n) DRY=1 ;;
	--skip-pkgs) SKIP_PKGS=1 ;;
	-h | --help)
		sed -n '2,30p' "$0"; exit 0
		;;
	*)
		echo "unknown arg: $a" >&2; exit 2
		;;
	esac
done

c_ok=$'\033[1;32m'
c_warn=$'\033[1;33m'
c_err=$'\033[1;31m'
c_dim=$'\033[2m'
c_0=$'\033[0m'
say() { printf '%s==>%s %s\n' "$c_ok" "$c_0" "$*"; }
warn() { printf '%s!!%s  %s\n' "$c_warn" "$c_0" "$*"; }
die() {
	printf '%sxx%s  %s\n' "$c_err" "$c_0" "$*" >&2; exit 1
}
run() { if ((DRY)); then printf '%s   would run:%s %s\n' "$c_dim" "$c_0" "$*"; else "$@"; fi; }

# Dry-run only prints the commands, so it is safe to preview as a normal user.
if ((DRY)) && [[ $EUID -ne 0 ]]; then
	warn "dry-run as non-root: privileged steps are previewed, not executed"
else
	[[ $EUID -eq 0 ]] || die "run me with root via pkexec:  pkexec $0"
fi

say "Cyber-lab bootstrap  (root=${EUID} user=${RUNTIME_USER} dry-run=${DRY})"

# ---------------------------------------------------------------------------
# 1. Stale bridges that block libvirt
# ---------------------------------------------------------------------------
say "Cleaning stale bridge interfaces"

# A libvirtd restart while a network was active orphans its dnsmasq. That process
# keeps the bridge's IP (and DHCP/DNS sockets) busy, which makes the link
# undeletable and leaves `virsh net-list` reporting "inactive" for a bridge that
# is plainly still there. Clear it before touching the link.

# A device can carry the `netns-immutable` flag (left over from a namespace
# experiment). `ip link del` then fails with "Device or resource busy" while the
# link is still visible. The reliable trick is to move it into a throwaway
# netns and delete it from there.
delete_link() {
	local br=$1 tmp
	ip link set "$br" down 2>/dev/null || true
	ip link del "$br" 2>/dev/null && ! ip link show "$br" >/dev/null 2>&1 && return 0
	tmp="labdel$$"
	ip netns add "$tmp" 2>/dev/null || return 1
	ip link set "$br" netns "$tmp" 2>/dev/null || true
	ip netns exec "$tmp" ip link del "$br" 2>/dev/null || true
	ip netns del "$tmp" 2>/dev/null || true
	! ip link show "$br" >/dev/null 2>&1
}

# `Active: yes` in libvirt is the authoritative test for FUNCTION. A bridge with
# no attached ports legitimately shows NO-CARRIER/state DOWN, so link state alone
# is misleading the other way round.
range_active() { grep -q 'Active:.*yes' <<<"$(virsh net-info cyber-range 2>/dev/null)"; }

# libvirt can lose track of a network while its bridge and dnsmasq keep running
# ("Active: no" next to a live 10.10.10.1). Restarting libvirtd is the only way
# to resync its internal state.
reset_libvirtd() {
	warn "libvirt state is out of sync with the live bridge — restarting libvirtd"
	systemctl restart libvirtd || die "could not restart libvirtd"
	local _
	for _ in $(seq 1 40); do
		virsh net-list >/dev/null 2>&1 && return 0
		sleep 0.5
	done
	warn "libvirtd socket slow to come back"
}

if ((! DRY)); then
	if range_active; then
		printf '%s   range is up; not disturbing it%s\n' "$c_dim" "$c_0"
	else
		# Tear down any half-state before touching the link.
		virsh net-destroy cyber-range >/dev/null 2>&1 || true
		stale_dns=$(pgrep -f 'dnsmasq.*dnsmasq/cyber-range\.conf' 2>/dev/null || true)
		if [[ -n "$stale_dns" ]]; then
			warn "orphaned dnsmasq holding the range address (pids: $stale_dns) — stopping it"
			had_artifacts=1
			for p in $stale_dns; do kill "$p" 2>/dev/null || true; done
			for _ in 1 2 3 4 5; do
				sleep 1
				pgrep -f 'dnsmasq.*dnsmasq/cyber-range\.conf' >/dev/null 2>&1 || break
			done
			for p in $(pgrep -f 'dnsmasq.*dnsmasq/cyber-range\.conf' 2>/dev/null || true); do
				kill -9 "$p" 2>/dev/null || true
			done
			sleep 1
		fi
		# Bridge still attached after the dnsmasq is gone? Remove it.
		if ip link show vibr-cyber >/dev/null 2>&1; then
			delete_link vibr-cyber || true
			had_artifacts=1
		fi
		# If a bridge/dnsmasq was alive while libvirt called the net inactive, libvirt
		# is desynced and will refuse a clean start. Resync before step 5.
		if ((${had_artifacts:-0})) && ! range_active; then reset_libvirtd; fi
	fi
fi

for br in vibr-cyber virbr0 vibr0; do
	if ip link show "$br" >/dev/null 2>&1; then
		# Never remove a bridge libvirt is actively using right now.
		if [[ "$br" == vibr-cyber ]] && grep -q 'Active:.*yes' <<<"$(virsh net-info cyber-range 2>/dev/null)"; then
			printf '%s   %s: active and managed by libvirt, leaving alone%s\n' "$c_dim" "$br" "$c_0"
			continue
		fi
		warn "removing stale link $br"
		if ((DRY)); then
			printf '%s   would run:%s delete %s (with netns fallback)\n' "$c_dim" "$c_0" "$br"
		elif delete_link "$br"; then
			say "deleted $br"
		else
			warn "could not delete $br — remove manually: pkexec ip link del $br"
		fi
	else
		printf '%s   %s: absent, nothing to do%s\n' "$c_dim" "$br" "$c_0"
	fi
done

# ---------------------------------------------------------------------------
# 2. UFW: drop dead/leaky lab rules
# ---------------------------------------------------------------------------
say "Auditing UFW for lab-bridge rules"
# `ufw status` needs root; if it is unavailable fall back to reading the rules file
# directly so a dry-run still reveals problems.
can_query_ufw=0
if ufw status numbered >/dev/null 2>&1; then can_query_ufw=1; fi

if ((can_query_ufw)); then
	leaky=$(ufw status numbered 2>/dev/null | grep -E 'vibr0|virbr0|vibr-cyber' || true)
	if [[ -n "$leaky" ]]; then
		warn "found lab-bridge rules (including any FORWARD/route leak):"
		printf '%s\n' "$leaky" | sed 's/^/     /'
		# Delete highest-numbered first so remaining indices stay valid.
		mapfile -t nums < <(printf '%s\n' "$leaky" | awk -F'[][]' '{print $2}' | sort -rn)
		for n in "${nums[@]}"; do
			run ufw --force delete "$n" >/dev/null || warn "could not delete rule #$n"
		done
	else
		printf '%s   no lab-bridge rules present%s\n' "$c_dim" "$c_0"
	fi
else
	# Not root (dry-run): report from the rules file, numbers are not meaningful.
	leaky=$(grep -E 'ufw-user-(forward|input).*-i (vibr0|virbr0|vibr-cyber)' /etc/ufw/user.rules 2>/dev/null || true)
	if [[ -n "$leaky" ]]; then
		warn "lab-bridge rules present (would be removed by rule number):"
		printf '%s\n' "$leaky" | sed 's/^/     /'
	else
		printf '%s   no lab-bridge rules present%s\n' "$c_dim" "$c_0"
	fi
fi

# Re-add ONLY what an air-gapped range needs: DHCP + DNS on the bridge,
# scoped to the interface. No route/forward rules, ever.
if ((! DRY)); then
	ufw allow in on vibr-cyber to any port 67 proto udp >/dev/null 2>&1 || true
	ufw allow in on vibr-cyber to any port 53 proto udp >/dev/null 2>&1 || true
	ufw allow in on vibr-cyber to any port 53 proto tcp >/dev/null 2>&1 || true
	ufw --force reload >/dev/null 2>&1 || true
fi

# ---------------------------------------------------------------------------
# 3. Image dir: let your user create overlays without sudo
# ---------------------------------------------------------------------------
say "Fixing ownership of $IMAGES -> root:libvirt 2775"
if getent group libvirt >/dev/null; then
	run chown root:libvirt "$IMAGES"
	run chmod 2775 "$IMAGES"
	# setgid (2xxx) means new files inherit group libvirt automatically.
else
	warn "group 'libvirt' missing; skipping"
fi
# The qemu worker must be able to read overlays it does not own (belt and braces
# alongside libvirt's dynamic_ownership).
if getent passwd libvirt-qemu >/dev/null 2>&1; then
	run usermod -aG libvirt libvirt-qemu 2>/dev/null || true
	say "ensured libvirt-qemu is in the 'libvirt' group"
fi
# Base images must stay read-only so no VM can corrupt the golden templates.
for baseimg in debian12-base.qcow2 kali-base.qcow2; do
	if [[ -f "$IMAGES/$baseimg" ]]; then
		run chown libvirt-qemu:libvirt-qemu "$IMAGES/$baseimg" 2>/dev/null || true
		run chmod 0444 "$IMAGES/$baseimg"
		say "base image locked read-only (0444): $baseimg"
	fi
done

# ---------------------------------------------------------------------------
# 4. Orphan overlay disks (never golden bases or anything referenced by a domain)
# ---------------------------------------------------------------------------
say "Looking for orphan overlays in $IMAGES"
domains=$(virsh list --all --name 2>/dev/null | grep -v '^$' || true)
used=""
for d in $domains; do
	while IFS= read -r src; do
		[[ -z "$src" ]] && continue
		used+="$src"$'\n'
		while IFS= read -r bf; do
			[[ -n "$bf" ]] && used+="$bf"$'\n'
		done < <(qemu-img info --backing-chain "$src" 2>/dev/null | sed -nE 's/^backing file: ([^ ]+).*/\1/p')
	done < <(virsh dumpxml "$d" 2>/dev/null | grep -oE "<source file='[^']+'" | cut -d"'" -f2)
done
shopt -s nullglob
for img in "$IMAGES"/*.qcow2; do
	base=$(basename "$img" .qcow2)
	[[ "$base" == debian12-base || "$base" == kali-base ]] && continue
	if grep -qx "$base" <<<"$domains" || grep -qxF "$img" <<<"$used"; then
		printf '%s   keep %s (referenced by a domain)%s\n' "$c_dim" "$base" "$c_0"
	else
		warn "orphan: $base ($(du -h "$img" | cut -f1)) — not referenced by any domain"
		run rm -f "$img"
	fi
done
shopt -u nullglob

# ---------------------------------------------------------------------------
# 5. Bring up the air-gapped range
# ---------------------------------------------------------------------------
say "Starting cyber-range network"
if virsh net-info cyber-range >/dev/null 2>&1; then
	if ((! DRY)); then
		if range_active; then
			printf '%s   already up and healthy%s\n' "$c_dim" "$c_0"
		else
			virsh net-start cyber-range >/dev/null 2>&1 || true
			for _ in 1 2 3 4 5; do
				range_active && break
				sleep 1
			done
			if ! range_active; then
				reset_libvirtd
				virsh net-start cyber-range >/dev/null 2>&1 || true
				for _ in 1 2 3 4 5; do
					range_active && break
					sleep 1
				done
			fi
		fi
		virsh net-autostart cyber-range >/dev/null 2>&1 || true
	fi
else
	warn "cyber-range undefined; run: $LAB_ROOT/bin/cyberlab net up"
fi

# Fail loudly if the range is still not really up, instead of reporting success.
if ((! DRY)) && ! range_active; then
	die "cyber-range did not come up.
     bridge: $(ip -o link show vibr-cyber 2>/dev/null || echo 'absent')
     dnsmasq holding the range: $(pgrep -af 'dnsmasq.*cyber-range' 2>/dev/null || echo none)
     Try manually:   pkexec pkill -f 'dnsmasq.*cyber-range'
                     pkexec ip link del vibr-cyber
                     virsh net-start cyber-range
     then re-run: ./bin/cyberlab doctor"
fi

# Verify the range really is isolated.
if ((! DRY)) && grep -q 'Active:.*yes' <<<"$(virsh net-info cyber-range 2>/dev/null)"; then
	if grep -q '<forward' <<<"$(virsh net-dumpxml cyber-range 2>/dev/null)"; then
		die "FATAL: cyber-range has a <forward> element — range is NOT air-gapped"
	fi
	say "verified: cyber-range has no <forward> (air-gapped)"
fi

# ---------------------------------------------------------------------------
# 6. Packages
# ---------------------------------------------------------------------------
if ((SKIP_PKGS)); then
	say "skipping package install (--skip-pkgs)"
else
	# The manifest lists host-side tooling by ARCH package name ('aur:' entries
	# are AUR-only). Other distros get the range's own dependencies from
	# install.sh (libvirt/QEMU/podman/openvpn/nmap) and everything else from the
	# Kali attack image, so the host manifest is Arch-only by design.
	PM=""
	for _c in pacman apt-get dnf; do
		command -v "$_c" >/dev/null 2>&1 && { PM="$_c"; break; }
	done

	if [[ "$PM" != pacman ]]; then
		warn "etc/packages.txt is an Arch manifest — skipping host tools (${PM:-no package manager})"
		say "range deps come from install.sh; the full toolset lives in the Kali attack image"
		say "  cyberlab build-kali   # build the attack image"
	else
		MANIFEST="$LAB_ROOT/etc/packages.txt"
		[[ -f "$MANIFEST" ]] || die "missing $MANIFEST"
		repo_pkgs=()
		aur_pkgs=()
		while IFS= read -r line || [[ -n "$line" ]]; do
			line="${line%%#*}" # strip inline + full-line comments
			line="$(printf '%s' "$line" | tr -d '[:space:]')"
			[[ -z "$line" ]] && continue
			if [[ "$line" == aur:* ]]; then aur_pkgs+=("${line#aur:}"); else repo_pkgs+=("$line"); fi
		done <"$MANIFEST"

		say "Installing ${#repo_pkgs[@]} repo package(s)"
		missing_repo=()
		for p in "${repo_pkgs[@]}"; do
			pacman -Qq "$p" >/dev/null 2>&1 || missing_repo+=("$p")
		done
		if ((${#missing_repo[@]})); then
			run pacman -S --needed --noconfirm "${missing_repo[@]}" || warn "some repo packages failed"
		else
			printf '%s   all repo packages already installed%s\n' "$c_dim" "$c_0"
		fi

		if ((${#aur_pkgs[@]})); then
			say "Installing ${#aur_pkgs[@]} AUR package(s) as $RUNTIME_USER (this is slow)"
			if ((DRY)); then
				printf '%s   would run: runuser -u %s -- yay -S --needed %s%s\n' "$c_dim" "$RUNTIME_USER" "${aur_pkgs[*]}" "$c_0"
			elif command -v yay >/dev/null 2>&1; then
				runuser -u "$RUNTIME_USER" -- yay -S --needed --noconfirm "${aur_pkgs[@]}" ||
					warn "some AUR packages failed — rerun: yay -S --needed ${aur_pkgs[*]}"
			else
				warn "yay not found; install AUR packages manually: ${aur_pkgs[*]}"
			fi
		fi

		# wireshark group for non-root capture
		if getent group wireshark >/dev/null 2>&1; then
			run usermod -aG wireshark "$RUNTIME_USER" 2>/dev/null || true
			say "added $RUNTIME_USER to 'wireshark' group (re-login to capture unprivileged)"
		fi
	fi
fi

# ---------------------------------------------------------------------------
say "Bootstrap complete."
echo
echo "  Re-login (or 'newgrp libvirt') so the new group memberships apply, then:"
echo "    $LAB_ROOT/bin/cyberlab doctor"
echo "    $LAB_ROOT/bin/cyberlab up"
