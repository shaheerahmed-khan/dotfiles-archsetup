#!/bin/bash
# ══════════════════════════════════════════════════════════════════════
#  sysfix.sh — bring this Arch laptop back in line with the dotfiles,
#              then keep it clean and fast.  Idempotent; safe to re-run.
#
#  Usage:
#     sudo bash ~/dotfiles-archsetup/scripts/sysfix.sh [--dry-run] [tiers]
#
#  Tiers (opt-in, off by default because they are heavy):
#     --with-security   nmap wireshark-cli sqlmap nikto hashcat john
#     --with-vm         qemu-full libvirt virt-manager virt-viewer
#     --with-db         postgresql valkey
#     --with-apps       blender gimp inkscape libreoffice-fresh vlc
#                       discord dnsmasq usb_modeswitch qt5ct
#                       qt5-quickcontrols2 qt6-imageformats ex-vi-compat
#     --with-aur        catppuccin themes + kvantum theme (via yay)
#     --with-all        every tier above
#
#  Tier 1 (always) is the small, safe set the dotfiles declare but that is
#  not installed: cpupower thermald usbutils dmidecode dosfstools ntfs-3g
#  gptfdisk libva-utils stow.
# ══════════════════════════════════════════════════════════════════════
set -uo pipefail

DRY=0
TIER_SEC=0; TIER_VM=0; TIER_DB=0; TIER_APPS=0; TIER_AUR=0

for a in "$@"; do
  case "$a" in
    --dry-run)       DRY=1 ;;
    --with-security) TIER_SEC=1 ;;
    --with-vm)       TIER_VM=1 ;;
    --with-db)       TIER_DB=1 ;;
    --with-apps)     TIER_APPS=1 ;;
    --with-aur)      TIER_AUR=1 ;;
    --with-all)      TIER_SEC=1; TIER_VM=1; TIER_DB=1; TIER_APPS=1; TIER_AUR=1 ;;
    -h|--help)       sed -n '2,26p' "$0"; exit 0 ;;
    *) echo "unknown argument: $a (try --help)"; exit 2 ;;
  esac
done

[[ $EUID -eq 0 ]] || { echo "run me with sudo"; exit 1; }
# Whoever invoked us (sudo, pkexec, or the first human account) — never a baked-in name
REAL_USER=""
[ -n "${SUDO_USER:-}" ] && [ "$SUDO_USER" != root ] && REAL_USER="$SUDO_USER"
if [ -z "$REAL_USER" ] && [ -n "${PKEXEC_UID:-}" ]; then
  REAL_USER="$(getent passwd "$PKEXEC_UID" 2>/dev/null | cut -d: -f1)"
fi
[ -n "$REAL_USER" ] && [ "$REAL_USER" != root ] || REAL_USER="$(logname 2>/dev/null || true)"
[ -n "$REAL_USER" ] && [ "$REAL_USER" != root ] || REAL_USER="$(getent passwd 1000 2>/dev/null | cut -d: -f1)"
[ -n "$REAL_USER" ] || { echo "cannot determine the user to configure"; exit 1; }

c_ok()   { printf '  \033[32m✔\033[0m %s\n' "$*"; }
c_warn() { printf '  \033[33m!\033[0m %s\n' "$*"; }
c_skip() { printf '  \033[90m·\033[0m %s\n' "$*"; }
head1()  { printf '\n\033[1m── %s\033[0m\n' "$*"; }
# run: execute, or just print when --dry-run.  Returns 0 in dry-run so the
# caller's `&&` chain still reads naturally.
run() { if (( DRY )); then printf '  [dry-run] %s\n' "$*"; return 0; else "$@"; fi; }
# change: for commands that mutate state; in dry-run we must NOT report success
# as if it happened, so we print and skip entirely.
# print to stderr so `change foo >/dev/null` still shows the dry-run line
change() { if (( DRY )); then printf '  [dry-run] %s\n' "$*" >&2; return 1; else "$@"; fi; }

# ─────────────────────────────────────────────────────────────────────
head1 "1/8  Failed units"
if systemctl is-failed --quiet pkgfile-update.service 2>/dev/null; then
  # Its only failure mode on this machine was a transient DNS outage.
  if run systemctl start pkgfile-update.service 2>/dev/null; then
    c_ok "pkgfile-update.service restarted"
  else
    c_warn "pkgfile-update still failing — check: journalctl -u pkgfile-update -n 30"
  fi
else
  c_skip "no failed units"
fi
systemctl reset-failed 2>/dev/null

# ─────────────────────────────────────────────────────────────────────
head1 "2/8  Declared packages that are missing"
# pacman -Qu needs root on some setups; checkupdates works unprivileged
PENDING=$( (checkupdates 2>/dev/null || pacman -Qu 2>/dev/null) | wc -l )
if (( PENDING )); then
  c_warn "$PENDING package updates pending — run: sudo pacman -Syu"
else
  c_ok "system up to date"
fi
TIER1=(cpupower thermald usbutils dmidecode dosfstools ntfs-3g gptfdisk libva-utils stow)
mapfile -t TIER1 < <(for p in "${TIER1[@]}"; do pacman -Qq "$p" &>/dev/null || echo "$p"; done)

SEC=(nmap wireshark-cli sqlmap nikto hashcat john)
VM=(qemu-full libvirt virt-manager virt-viewer)
DB=(postgresql valkey)
APPS=(blender gimp inkscape libreoffice-fresh vlc discord dnsmasq usb_modeswitch qt5ct qt5-quickcontrols2 qt6-imageformats ex-vi-compat)

WANT=("${TIER1[@]}")
(( TIER_SEC ))  && WANT+=("${SEC[@]}")
(( TIER_VM ))   && WANT+=("${VM[@]}")
(( TIER_DB ))   && WANT+=("${DB[@]}")
(( TIER_APPS )) && WANT+=("${APPS[@]}")
mapfile -t WANT < <(printf '%s\n' "${WANT[@]}" | awk 'NF' | sort -u)

if (( ${#WANT[@]} )); then
  c_warn "installing ${#WANT[@]}: ${WANT[*]}"
  run pacman -S --needed --noconfirm "${WANT[@]}" || c_warn "some packages failed — re-run to retry the rest"
else
  c_ok "nothing missing for the tiers you selected"
fi

# root filesystem is ext4, so btrfs-progs is declared but not needed here
pacman -Qq btrfs-progs &>/dev/null || c_skip "btrfs-progs skipped: / is ext4 (fstab), not btrfs"

# ─────────────────────────────────────────────────────────────────────
head1 "3/8  AUR themes declared in install.sh"
AUR=(catppuccin-gtk-theme-mocha catppuccin-cursors-mocha kvantum-theme-catppuccin-git)
mapfile -t AURMISS < <(for p in "${AUR[@]}"; do pacman -Qq "$p" &>/dev/null || echo "$p"; done)
if (( TIER_AUR )) && (( ${#AURMISS[@]} )); then
  if command -v yay &>/dev/null; then
    c_warn "building as $REAL_USER: ${AURMISS[*]}"
    if (( DRY )); then
      printf '  [dry-run] su %s -c "yay -S --needed --noconfirm %s"\n' "$REAL_USER" "${AURMISS[*]}"
    else
      su "$REAL_USER" -c "yay -S --needed --noconfirm ${AURMISS[*]}" \
        || c_warn "AUR build failed — run manually: yay -S ${AURMISS[*]}"
    fi
  else
    c_warn "yay not found; install a helper first"
  fi
elif (( ${#AURMISS[@]} )); then
  c_skip "${#AURMISS[@]} AUR theme(s) missing — add --with-aur to build them"
else
  c_ok "AUR themes present"
fi

# ─────────────────────────────────────────────────────────────────────
head1 "4/8  Boot time (GRUB menu was holding ~5.5s)"
if [[ -f /etc/default/grub ]]; then
  cur=$(grep -oP '^GRUB_TIMEOUT=\K.*' /etc/default/grub || echo "")
  if [[ "$cur" == "5" || "$cur" == "10" ]]; then
    if change cp -n /etc/default/grub "/etc/default/grub.bak.$(date +%F)"; then
      sed -i 's/^GRUB_TIMEOUT=.*/GRUB_TIMEOUT=2/' /etc/default/grub
      if grep -q '^GRUB_TIMEOUT_STYLE' /etc/default/grub; then
        sed -i 's/^GRUB_TIMEOUT_STYLE=.*/GRUB_TIMEOUT_STYLE=menu/' /etc/default/grub
      else
        echo 'GRUB_TIMEOUT_STYLE=menu' >> /etc/default/grub
      fi
      if grub-mkconfig -o /boot/grub/grub.cfg >/dev/null 2>&1; then
        c_ok "GRUB_TIMEOUT ${cur}s → 2s (saves ~$(( cur - 2 ))s per boot)"
      else
        c_warn "grub-mkconfig failed; /etc/default/grub updated, regenerate by hand"
      fi
    fi
  else
    c_skip "GRUB_TIMEOUT already '$cur'"
  fi
else
  c_skip "no /etc/default/grub"
fi

# ─────────────────────────────────────────────────────────────────────
head1 "5/8  Package cache (was 4.9G)"
if command -v paccache &>/dev/null; then
  # keep the 3 most recent per package and drop versions no longer installed
  # `paccache -r` (what paccache.timer runs) keeps 3 versions and left the dir
  # at 4.9G, so go to 1 version + drop everything for uninstalled packages.
  # Downgrade ability is lost for anything older than the current version.
  if change paccache -rk1 >/dev/null; then
    c_ok "paccache -rk1 (keep only the current version)"
    change paccache -ruk0 >/dev/null && c_ok "paccache -ruk0 (drop uninstalled)"
  fi
  # leftover half-downloaded dirs from interrupted transactions
  if [[ -d /var/cache/pacman/pkg ]]; then
    LEFT=$(find /var/cache/pacman/pkg -maxdepth 1 -name 'download-*' -type d 2>/dev/null | wc -l)
    if (( LEFT )); then
      change find /var/cache/pacman/pkg -maxdepth 1 -name 'download-*' -type d -exec rm -rf {} + \
        && c_ok "removed $LEFT stale download-* dirs"
    fi
  fi
  (( DRY )) || c_ok "cache now: $(du -sh /var/cache/pacman/pkg 2>/dev/null | cut -f1)"
else
  c_warn "paccache not found (pacman-contrib); skipping"
fi

# ─────────────────────────────────────────────────────────────────────
head1 "6/8  Journal (was 81M)"
if (( DRY )); then
  printf '  [dry-run] journalctl --vacuum-size=200M\n'
else
  journalctl --vacuum-size=200M >/dev/null 2>&1 && c_ok "capped at 200M"
fi
if [[ ! -f /etc/systemd/journald.conf.d/size.conf ]]; then
  if (( DRY )); then
    printf '  [dry-run] persist SystemMaxUse=200M in /etc/systemd/journald.conf.d/size.conf\n'
  else
    mkdir -p /etc/systemd/journald.conf.d
    printf '[Journal]\nSystemMaxUse=200M\n' > /etc/systemd/journald.conf.d/size.conf
    systemctl restart systemd-journald 2>/dev/null
    c_ok "cap persisted (SystemMaxUse=200M)"
  fi
else
  c_skip "journald cap already configured"
fi

# ─────────────────────────────────────────────────────────────────────
head1 "7/8  sysctl: collapse the conflicting files into one"
# Before this script: /etc/sysctl.d/99-performance.conf said swappiness=150,
# the dotfiles copy said 180, and optimize-system.sh wrote a third file saying
# 10.  Keep ONE authoritative file.  180 is deliberate here: the only swap is
# a 4G zram device, and swapping into zram is cheaper than dropping page cache.
CONF=/etc/sysctl.d/99-performance.conf
if [[ -f $CONF ]] || (( DRY )); then
  (( DRY )) || cp -n "$CONF" "$CONF.bak.$(date +%F)"
  read -r -d '' BODY <<'EOF'
# Single source of truth for tunables on this laptop (ext4 root, 4G zram swap,
# Intel TigerLake-H + NVIDIA T1200).  Maintained in dotfiles/system/sysctl.d/.
vm.swappiness = 180
vm.dirty_ratio = 15
vm.dirty_background_ratio = 5
vm.vfs_cache_pressure = 50
vm.min_free_kbytes = 131072
vm.watermark_scale_factor = 125
vm.watermark_boost_factor = 1
net.core.somaxconn = 4096
net.core.default_qdisc = fq
net.ipv4.tcp_congestion_control = bbr
fs.inotify.max_user_watches = 1048576
EOF
  if (( DRY )); then
    printf '  [dry-run] write %s and sysctl --system\n' "$CONF"
    [[ -f /etc/sysctl.d/99-optimize.conf ]] \
      && printf '  [dry-run] rm /etc/sysctl.d/99-optimize.conf (duplicate)\n'
  else
    printf '%s\n' "$BODY" > "$CONF"
    sysctl --system >/dev/null 2>&1 && c_ok "applied $CONF"
    if [[ -f /etc/sysctl.d/99-optimize.conf ]]; then
      rm -f /etc/sysctl.d/99-optimize.conf && c_ok "removed duplicate 99-optimize.conf"
    else
      c_skip "no duplicate 99-optimize.conf to remove"
    fi
    c_ok "swappiness now $(cat /proc/sys/vm/swappiness) (zram-backed)"
    c_ok "congestion control: $(sysctl -n net.ipv4.tcp_congestion_control 2>/dev/null)"
  fi
else
  c_warn "$CONF missing — run the dotfiles' root-setup.sh first"
fi

# ─────────────────────────────────────────────────────────────────────
head1 "8/8  Optional services"
if (( TIER_VM )) && pacman -Qq libvirt &>/dev/null; then
  change systemctl enable --now libvirtd.socket 2>/dev/null && c_ok "libvirtd.socket enabled"
  change usermod -aG libvirt "$REAL_USER" && c_ok "$REAL_USER added to libvirt group (relogin to apply)"
fi
PROFILE=$(tuned-adm active 2>/dev/null | sed -n 's/^Current active profile: //p')
[[ -n $PROFILE ]] || PROFILE=$(su "$REAL_USER" -c 'powerprofilesctl get' 2>/dev/null)
[[ -n $PROFILE ]] || PROFILE=unknown
c_skip "power profile: $PROFILE (change with: powerprofilesctl set performance)"
# The packaged file is /etc/default/cpupower-service.conf (the old check looked
# for /etc/default/cpupower, which never exists, so it could never fire).
if pacman -Qq cpupower &>/dev/null && [[ -f /etc/default/cpupower-service.conf ]] \
   && ! systemctl is-enabled --quiet cpupower.service; then
  c_skip "cpupower installed but its service is disabled — tuned owns the governor (by design)"
fi

printf '\n\033[1mDone.\033[0m  Re-check with: lab doctor && systemd-analyze && df -h /\n\n'
