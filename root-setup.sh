#!/usr/bin/env bash
set -uo pipefail

if [ "$(id -u)" -ne 0 ]; then
    echo "Run as root:  sudo bash $0"
    exit 1
fi

echo "[1/8] Full system upgrade"
pacman -Syu --needed --noconfirm || { echo "upgrade failed"; exit 1; }

echo "[2/8] Installing official packages"
pacman -S --needed --noconfirm \
    base-devel git curl wget man-db man-pages bash-completion intel-ucode \
    networkmanager wpa_supplicant network-manager-applet \
    systemd-resolvconf \
    waybar rofi dunst hyprlock hyprpaper hypridle hyprpolkitagent \
    wl-clipboard cliphist grim slurp swappy imv gvfs \
    brightnessctl upower playerctl pavucontrol \
    papirus-icon-theme qt6ct kvantum polkit-gnome blueman \
    kitty alacritty neovim tmux \
    zsh zsh-autosuggestions zsh-syntax-highlighting fish starship zoxide \
    fzf fd bat eza the_silver_searcher \
    github-cli git-delta lazygit python python-pip nodejs npm jq \
    btop fastfetch tree pacman-contrib \
    firefox code thunar yazi obsidian \
    noto-fonts noto-fonts-emoji ttf-jetbrains-mono-nerd ttf-nerd-fonts-symbols \
    ananicy-cpp earlyoom irqbalance \
    pkgfile direnv htop udisks2 xdg-desktop-portal-gtk imagemagick

echo "[3/8] Applying kernel / sysctl tuning"
# One authoritative file and one authoritative value set.  The tracked copy in
# system/sysctl.d/99-performance.conf is the source; the heredoc below is only
# a fallback for running this script outside the repo.  Do not reintroduce
# per-script values (avoids the swappiness 10/150/180 drift this repo had).
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ -f "$HERE/system/sysctl.d/99-performance.conf" ]; then
    install -Dm644 "$HERE/system/sysctl.d/99-performance.conf" /etc/sysctl.d/99-performance.conf
else
    cat > /etc/sysctl.d/99-performance.conf <<'EOF'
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
fi
# Competing filenames from older revisions must not survive: whichever file
# sorts last would win, which is exactly how the values drifted before.
rm -f /etc/sysctl.d/99-optimize.conf /etc/sysctl.d/99-desktop-tuning.conf \
      /etc/sysctl.d/99-dotfiles-exquisite.conf
echo tcp_bbr > /etc/modules-load.d/bbr.conf
modprobe tcp_bbr 2>/dev/null || true
sysctl --system >/dev/null

cat > /etc/tmpfiles.d/thp.conf <<'EOF'
w /sys/kernel/mm/transparent_hugepage/enabled - - - - madvise
w /sys/kernel/mm/transparent_hugepage/defrag - - - - madvise
EOF
cat > /etc/udev/rules.d/60-nvme-scheduler.rules <<'EOF'
ACTION=="add|change", KERNEL=="nvme[0-9]*n[0-9]*", ATTR{queue/rotational}=="0", ATTR{queue/scheduler}="none"
EOF
systemd-tmpfiles --create /etc/tmpfiles.d/thp.conf || true
udevadm control --reload-rules || true
udevadm trigger --subsystem-match=block || true

echo "[4/8] Enabling system services"
systemctl enable --now bluetooth cups seatd tuned earlyoom ananicy-cpp irqbalance || true
systemctl enable --now pkgfile-update.timer || true
systemctl enable --now paccache.timer || true
systemctl enable fstrim.timer || true
systemctl disable NetworkManager-wait-online.service 2>/dev/null || true

echo "[5/8] Microcode initrd"
if [ -f /boot/intel-ucode.img ]; then
    need_regen=0
    if ! grep -q '^GRUB_EARLY_INITRD_LINUX_CUSTOM=.*intel-ucode' /etc/default/grub; then
        echo 'GRUB_EARLY_INITRD_LINUX_CUSTOM="intel-ucode.img"' >> /etc/default/grub
        need_regen=1
    fi
    if ! grep -q 'intel-ucode' /boot/grub/grub.cfg 2>/dev/null; then
        need_regen=1
    fi
    if [ "$need_regen" -eq 1 ]; then
        grub-mkconfig -o /boot/grub/grub.cfg
    fi
fi

echo "[6/8] DNS backend for NetworkManager"
mkdir -p /etc/NetworkManager/conf.d
printf '[main]\ndns=systemd-resolved\n' > /etc/NetworkManager/conf.d/dns.conf
systemctl enable systemd-resolved.service || true

echo "[7/8] Switching Wi-Fi stack to NetworkManager"
systemctl disable --now systemd-networkd.service systemd-networkd.socket systemd-networkd-wait-online.service 2>/dev/null || true
systemctl disable --now iwd.service 2>/dev/null || true
systemctl enable --now NetworkManager.service || true

echo "[8/8] Default shell -> zsh"
# Any username, and zsh wherever this distro installs it.
TARGET_USER=""
[ -n "${SUDO_USER:-}" ] && [ "$SUDO_USER" != root ] && TARGET_USER="$SUDO_USER"
[ -n "$TARGET_USER" ] || TARGET_USER="$(logname 2>/dev/null || true)"
[ -n "$TARGET_USER" ] && [ "$TARGET_USER" != root ] || TARGET_USER="$(getent passwd 1000 2>/dev/null | cut -d: -f1)"
ZSH_BIN="$(command -v zsh || echo /usr/bin/zsh)"
[ -n "$TARGET_USER" ] && chsh -s "$ZSH_BIN" "$TARGET_USER" || true

echo
echo "Root setup complete."
echo "If Wi-Fi dropped, connect once with:  nmtui   (or the network applet)"
echo "Then, as your user, run the AUR themes + finish with:"
echo "  yay -S --needed catppuccin-gtk-theme-mocha catppuccin-cursors-mocha kvantum-theme-catppuccin-git"
echo "  ./user-setup.sh   # from the repo clone"
