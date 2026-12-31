#!/usr/bin/env bash
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONFIG_DIR="$HOME/.config"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
MAUVE='\033[0;35m'
NC='\033[0m'
BOLD='\033[1m'

info() { echo -e "${BLUE}[INFO]${NC}  $1"; }
ok() { echo -e "${GREEN}[OK]${NC}    $1"; }
warn() { echo -e "${YELLOW}[WARN]${NC}  $1"; }
err() { echo -e "${RED}[ERR]${NC}   $1"; }
step() { echo -e "\n${MAUVE}${BOLD}═══ $1 ═══${NC}"; }

DISTRO_ID="unknown"
DISTRO_LIKE=""
DISTRO_PRETTY="unknown"
if [ -r /etc/os-release ]; then
  . /etc/os-release
  DISTRO_ID="${ID:-unknown}"
  DISTRO_LIKE="${ID_LIKE:-}"
  DISTRO_PRETTY="${PRETTY_NAME:-${NAME:-$DISTRO_ID}}"
fi

if [ "$(id -u)" -eq 0 ]; then
  SUDO=()
elif command -v sudo >/dev/null 2>&1; then
  SUDO=(sudo)
elif command -v pkexec >/dev/null 2>&1; then
  SUDO=(pkexec)
else
  SUDO=()
fi

PKG_MANAGER=""
if command -v pacman >/dev/null 2>&1; then
  PKG_MANAGER="pacman"
elif command -v apt-get >/dev/null 2>&1; then
  PKG_MANAGER="apt-get"
elif command -v dnf >/dev/null 2>&1; then
  PKG_MANAGER="dnf"
elif command -v zypper >/dev/null 2>&1; then
  PKG_MANAGER="zypper"
elif command -v apk >/dev/null 2>&1; then
  PKG_MANAGER="apk"
elif command -v xbps-install >/dev/null 2>&1; then
  PKG_MANAGER="xbps-install"
elif command -v eopkg >/dev/null 2>&1; then
  PKG_MANAGER="eopkg"
elif command -v emerge >/dev/null 2>&1; then
  PKG_MANAGER="emerge"
fi

run_root() {
  if [ "$(id -u)" -eq 0 ]; then
    "$@"
  elif [ "${#SUDO[@]}" -gt 0 ]; then
    "${SUDO[@]}" "$@"
  else
    err "Root privileges required for: $*"
    return 1
  fi
}

have_distro() {
  local wanted="$1" part
  for part in "$DISTRO_ID" $DISTRO_LIKE; do
    if [ "$part" = "$wanted" ]; then
      return 0
    fi
  done
  return 1
}

map_pkg() {
  local pkg="$1"
  case "$PKG_MANAGER" in
    apt-get)
      case "$pkg" in
        base-devel) printf '%s' 'build-essential' ;;
        bash-completion) printf '%s' 'bash-completion' ;;
        man-pages) printf '%s' 'manpages-dev' ;;
        networkmanager) printf '%s' 'network-manager' ;;
        network-manager-applet) printf '%s' 'network-manager-gnome' ;;
        nm-applet) printf '%s' 'network-manager-gnome' ;;
        kitty) printf '%s' 'kitty' ;;
        alacritty) printf '%s' 'alacritty' ;;
        zsh) printf '%s' 'zsh' ;;
        fish) printf '%s' 'fish' ;;
        starship) printf '%s' 'starship' ;;
        fd) printf '%s' 'fd-find' ;;
        bat) printf '%s' 'bat' ;;
        eza) printf '%s' 'eza' ;;
        the_silver_searcher) printf '%s' 'silversearcher-ag' ;;
        github-cli) printf '%s' 'gh' ;;
        delta) printf '%s' 'git-delta' ;;
        python) printf '%s' 'python3' ;;
        python-pip) printf '%s' 'python3-pip' ;;
        python-pipx) printf '%s' 'pipx' ;;
        python-pytest) printf '%s' 'python3-pytest' ;;
        python-virtualenv) printf '%s' 'python3-venv' ;;
        python-black) printf '%s' 'python3-black' ;;
        mypy) printf '%s' 'mypy' ;;
        ruff) printf '%s' 'ruff' ;;
        nodejs) printf '%s' 'nodejs' ;;
        npm) printf '%s' 'npm' ;;
        rustup) printf '%s' 'rustup' ;;
        rust-analyzer) printf '%s' 'rust-analyzer' ;;
        go) printf '%s' 'golang-go' ;;
        gopls) printf '%s' 'gopls' ;;
        delve) printf '%s' 'delve' ;;
        golangci-lint) printf '%s' 'golangci-lint' ;;
        lua51) printf '%s' 'lua5.1' ;;
        lua-language-server) printf '%s' 'lua-language-server' ;;
        lldb) printf '%s' 'lldb' ;;
        jdk-openjdk) printf '%s' 'default-jdk' ;;
        kotlin) printf '%s' 'kotlin' ;;
        ruby-bundler) printf '%s' 'ruby-bundler' ;;
        docker-compose) printf '%s' 'docker-compose' ;;
        docker-buildx) printf '%s' 'docker-buildx' ;;
        kubectl) printf '%s' 'kubectl' ;;
        rofi-wayland) printf '%s' 'rofi' ;;
        qt6ct) printf '%s' 'qt6ct' ;;
        kvantum) printf '%s' 'qt6-style-kvantum' ;;
        kvantum-theme-catppuccin-git) printf '%s' 'kvantum-theme' ;;
        catppuccin-gtk-theme-mocha) printf '%s' 'catppuccin-gtk-theme' ;;
        catppuccin-cursors-mocha) printf '%s' 'catppuccin-cursor-theme' ;;
        papirus-icon-theme) printf '%s' 'papirus-icon-theme' ;;
        ttf-jetbrains-mono-nerd) printf '%s' 'fonts-jetbrains-mono' ;;
        noto-fonts) printf '%s' 'fonts-noto' ;;
        noto-fonts-emoji) printf '%s' 'fonts-noto-color-emoji' ;;
        noto-fonts-cjk) printf '%s' 'fonts-noto-cjk' ;;
        pipewire-alsa) printf '%s' 'pipewire-alsa' ;;
        pipewire-pulse) printf '%s' 'pipewire-pulse' ;;
        xdg-desktop-portal-hyprland) printf '%s' 'xdg-desktop-portal-hyprland' ;;
        xdg-desktop-portal-gtk) printf '%s' 'xdg-desktop-portal-gtk' ;;
        intel-media-driver) printf '%s' 'intel-media-va-driver' ;;
        libva-intel-driver) printf '%s' 'i965-va-driver' ;;
        mesa-utils) printf '%s' 'mesa-utils' ;;
        vulkan-radeon) printf '%s' 'mesa-vulkan-drivers' ;;
        libva-mesa-driver) printf '%s' 'mesa-va-drivers' ;;
        nvidia-utils) printf '%s' 'nvidia-driver' ;;
        nvidia-settings) printf '%s' 'nvidia-settings' ;;
        # cyber range stack
        libvirt) printf '%s' 'libvirt-daemon-system libvirt-clients virtinst' ;;
        qemu-full) printf '%s' 'qemu-system-x86 qemu-utils' ;;
        openbsd-netcat) printf '%s' 'netcat-openbsd' ;;
        bridge-utils) printf '%s' 'bridge-utils' ;;
        *) printf '%s' "$pkg" ;;
      esac
      ;;
    dnf|yum)
      case "$pkg" in
        base-devel) printf '%s' '@development-tools' ;;
        networkmanager) printf '%s' 'NetworkManager' ;;
        network-manager-applet) printf '%s' 'network-manager-applet' ;;
        nm-applet) printf '%s' 'network-manager-applet' ;;
        python) printf '%s' 'python3' ;;
        python-pip) printf '%s' 'python3-pip' ;;
        python-pipx) printf '%s' 'pipx' ;;
        python-pytest) printf '%s' 'python3-pytest' ;;
        python-virtualenv) printf '%s' 'python3-virtualenv' ;;
        python-black) printf '%s' 'python3-black' ;;
        rustup) printf '%s' 'rustup' ;;
        rust-analyzer) printf '%s' 'rust-analyzer' ;;
        go) printf '%s' 'golang' ;;
        gopls) printf '%s' 'golang-gopls' ;;
        delve) printf '%s' 'delve' ;;
        golangci-lint) printf '%s' 'golangci-lint' ;;
        lua51) printf '%s' 'lua' ;;
        lua-language-server) printf '%s' 'lua-language-server' ;;
        jdk-openjdk) printf '%s' 'java-latest-openjdk-devel' ;;
        kotlin) printf '%s' 'kotlin' ;;
        ruby-bundler) printf '%s' 'rubygem-bundler' ;;
        docker) printf '%s' 'moby-engine' ;;
        docker-compose) printf '%s' 'docker-compose' ;;
        docker-buildx) printf '%s' 'docker-buildx' ;;
        rofi-wayland) printf '%s' 'rofi-wayland' ;;
        qt6ct) printf '%s' 'qt6ct' ;;
        kvantum) printf '%s' 'kvantum' ;;
        catppuccin-gtk-theme-mocha) printf '%s' 'catppuccin-gtk-theme' ;;
        catppuccin-cursors-mocha) printf '%s' 'catppuccin-cursor-theme' ;;
        ttf-jetbrains-mono-nerd) printf '%s' 'jetbrains-mono-nf-fonts' ;;
        noto-fonts) printf '%s' 'google-noto-fonts' ;;
        noto-fonts-emoji) printf '%s' 'google-noto-emoji-fonts' ;;
        noto-fonts-cjk) printf '%s' 'google-noto-sans-cjk-fonts' ;;
        pipewire-alsa) printf '%s' 'pipewire-alsa' ;;
        pipewire-pulse) printf '%s' 'pipewire-pulseaudio' ;;
        xdg-desktop-portal-hyprland) printf '%s' 'xdg-desktop-portal-hyprland' ;;
        intel-media-driver) printf '%s' 'intel-media-driver' ;;
        libva-intel-driver) printf '%s' 'libva-intel-driver' ;;
        vulkan-radeon) printf '%s' 'mesa-vulkan-drivers' ;;
        libva-mesa-driver) printf '%s' 'mesa-va-drivers' ;;
        nvidia-utils) printf '%s' 'nvidia-driver' ;;
        # cyber range stack
        libvirt) printf '%s' 'libvirt virt-install' ;;
        qemu-full) printf '%s' 'qemu-kvm qemu-img' ;;
        openbsd-netcat) printf '%s' 'nmap-ncat' ;;
        *) printf '%s' "$pkg" ;;
      esac
      ;;
    zypper)
      case "$pkg" in
        base-devel) printf '%s' 'devel_basis' ;;
        networkmanager) printf '%s' 'NetworkManager' ;;
        python) printf '%s' 'python3' ;;
        python-pip) printf '%s' 'python3-pip' ;;
        python-pipx) printf '%s' 'python3-pipx' ;;
        python-pytest) printf '%s' 'python3-pytest' ;;
        python-virtualenv) printf '%s' 'python3-virtualenv' ;;
        python-black) printf '%s' 'python3-black' ;;
        nodejs) printf '%s' 'nodejs' ;;
        npm) printf '%s' 'npm' ;;
        go) printf '%s' 'go' ;;
        gopls) printf '%s' 'gopls' ;;
        jdk-openjdk) printf '%s' 'java-openjdk-devel' ;;
        kvantum) printf '%s' 'kvantum' ;;
        ttf-jetbrains-mono-nerd) printf '%s' 'jetbrains-mono-fonts' ;;
        noto-fonts) printf '%s' 'noto-sans-fonts' ;;
        noto-fonts-emoji) printf '%s' 'noto-coloremoji-fonts' ;;
        *) printf '%s' "$pkg" ;;
      esac
      ;;
    apk)
      case "$pkg" in
        base-devel) printf '%s' 'build-base' ;;
        networkmanager) printf '%s' 'networkmanager' ;;
        bash-completion) printf '%s' 'bash-completion' ;;
        man-db) printf '%s' 'mandoc' ;;
        man-pages) printf '%s' 'man-pages' ;;
        python) printf '%s' 'python3' ;;
        python-pip) printf '%s' 'py3-pip' ;;
        python-pipx) printf '%s' 'pipx' ;;
        nodejs) printf '%s' 'nodejs' ;;
        npm) printf '%s' 'npm' ;;
        go) printf '%s' 'go' ;;
        jdk-openjdk) printf '%s' 'openjdk17' ;;
        bat) printf '%s' 'bat' ;;
        eza) printf '%s' 'eza' ;;
        fd) printf '%s' 'fd' ;;
        the_silver_searcher) printf '%s' 'the_silver_searcher' ;;
        ttf-jetbrains-mono-nerd) printf '%s' 'font-jetbrains-mono-nerd' ;;
        noto-fonts) printf '%s' 'font-noto' ;;
        noto-fonts-emoji) printf '%s' 'font-noto-emoji' ;;
        *) printf '%s' "$pkg" ;;
      esac
      ;;
    *) printf '%s' "$pkg" ;;
  esac
}

install_pkgs() {
  [ "$#" -eq 0 ] && return 0
  if [ "${DOTFILES_DRY_RUN:-0}" = "1" ]; then
    info "would install: $*"
    return 0
  fi
  case "$PKG_MANAGER" in
    pacman) run_root pacman -S --needed --noconfirm "$@" || warn "Some packages failed: $*" ;;
    apt-get) run_root env DEBIAN_FRONTEND=noninteractive apt-get install -y "$@" || warn "Some packages failed: $*" ;;
    dnf) run_root dnf install -y "$@" || warn "Some packages failed: $*" ;;
    zypper) run_root zypper --non-interactive install "$@" || warn "Some packages failed: $*" ;;
    apk) run_root apk add "$@" || warn "Some packages failed: $*" ;;
    xbps-install) run_root xbps-install -y "$@" || warn "Some packages failed: $*" ;;
    eopkg) run_root eopkg -y install "$@" || warn "Some packages failed: $*" ;;
    emerge) run_root emerge --ask=n "$@" || warn "Some packages failed: $*" ;;
    *) warn "No supported package manager; skipping packages: $*" ;;
  esac
}

install_available() {
  local pkg mapped
  local -a pieces=()
  for pkg in "$@"; do
    mapped="$(map_pkg "$pkg")"
    [ -n "$mapped" ] || continue
    pieces=()
    read -r -a pieces <<< "$mapped"
    [ "${#pieces[@]}" -gt 0 ] || continue
    install_pkgs "${pieces[@]}"
  done
}

refresh_packages() {
  if [ "${DOTFILES_DRY_RUN:-0}" = "1" ]; then
    info "would refresh package metadata"
    return 0
  fi
  case "$PKG_MANAGER" in
    pacman) run_root pacman -Sy || warn "Could not refresh pacman databases" ;;
    apt-get) run_root apt-get update || warn "Could not refresh apt metadata" ;;
    dnf) run_root dnf makecache || warn "Could not refresh dnf metadata" ;;
    zypper) run_root zypper --non-interactive refresh || warn "Could not refresh zypper metadata" ;;
    apk) run_root apk update || warn "Could not refresh apk metadata" ;;
    xbps-install) run_root xbps-install -S || warn "Could not refresh xbps metadata" ;;
    emerge) run_root emerge --sync || warn "Could not refresh portage tree" ;;
    eopkg) run_root eopkg -y update-repo || warn "Could not refresh eopkg repositories" ;;
    *) warn "No supported package manager found" ;;
  esac
}

install_tracked_themes() {
  install_available \
    kitty alacritty neovim tmux \
    zsh fish starship \
    papirus-icon-theme \
    ttf-jetbrains-mono-nerd noto-fonts noto-fonts-emoji \
    kvantum kvantum-theme-catppuccin-git qt6ct \
    catppuccin-gtk-theme-mocha catppuccin-cursors-mocha
}

apply_tracked_themes() {
  step "Applying Tracked Catppuccin Mocha Themes"

  mkdir -p "$CONFIG_DIR" "$HOME/.local/share" "$HOME/.themes" "$HOME/.icons"

  if [ -x "$DOTFILES_DIR/link.sh" ]; then
    bash "$DOTFILES_DIR/link.sh"
  else
    err "Missing link.sh"
    return 1
  fi

  if command -v gsettings >/dev/null 2>&1; then
    gsettings set org.gnome.desktop.interface gtk-theme 'catppuccin-mocha-blue-standard+default' 2>/dev/null || warn "Could not set GTK theme"
    gsettings set org.gnome.desktop.interface icon-theme 'Papirus-Dark' 2>/dev/null || warn "Could not set icon theme"
    gsettings set org.gnome.desktop.interface cursor-theme 'Catppuccin Mocha Dark' 2>/dev/null || warn "Could not set cursor theme"
    gsettings set org.gnome.desktop.interface font-name 'JetBrainsMono Nerd Font 10' 2>/dev/null || true
    gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark' 2>/dev/null || true
  fi

  if command -v fc-cache >/dev/null 2>&1; then
    fc-cache -f >/dev/null 2>&1 || true
  fi

  if command -v sddm >/dev/null 2>&1; then
    run_root bash "$DOTFILES_DIR/sddm/install.sh" || warn "Could not install SDDM theme; repo theme remains tracked"
  fi

  ok "Catppuccin Kitty, Alacritty, Neovim, tmux, Fish, Starship, GTK, Kvantum, SDDM, Oh My Posh, and env themes restored"
}

detect_hardware() {
  step "Scanning Hardware"

  CPU_MODEL="unknown"
  CPU_CORES="1"
  CPU_VENDOR="unknown"
  RAM_KB=0
  RAM_GB=0
  GPU_TYPE="unknown"
  GPU_NAME="unknown"
  STORAGE_TYPE="unknown"
  STORAGE_SIZE="unknown"
  SCREEN_RES="1920x1080"
  IS_LAPTOP=false
  MICROCODE=""

  if command -v lscpu >/dev/null 2>&1; then
    CPU_MODEL=$(lscpu | awk -F: '/Model name/{gsub(/^[ \t]+/, "", $2); print $2; exit}' || true)
    CPU_MODEL="${CPU_MODEL:-unknown}"
    CPU_CORES=$(lscpu | awk -F: '/^CPU\(s\)/{gsub(/[ \t]+/, "", $2); print $2; exit}' || true)
    CPU_CORES="${CPU_CORES:-1}"
    CPU_VENDOR=$(lscpu | awk -F: '/Vendor ID/{gsub(/^[ \t]+/, "", $2); print $2; exit}' || true)
    CPU_VENDOR="${CPU_VENDOR:-unknown}"
  elif [ -r /proc/cpuinfo ]; then
    CPU_MODEL=$(awk -F: '/model name/{gsub(/^[ \t]+/, "", $2); print $2; exit}' /proc/cpuinfo || true)
    CPU_CORES=$(awk '/^processor/{n++} END{print n+0}' /proc/cpuinfo || true)
    CPU_CORES="${CPU_CORES:-1}"
    CPU_MODEL="${CPU_MODEL:-unknown}"
  fi

  if [ -r /proc/meminfo ]; then
    RAM_KB=$(awk '/MemTotal/{print $2; exit}' /proc/meminfo || true)
    RAM_KB="${RAM_KB:-0}"
    RAM_GB=$((RAM_KB / 1024 / 1024))
  fi

  if command -v lspci >/dev/null 2>&1; then
    GPU_INFO=$(lspci | grep -iE 'VGA|3D|Display' | head -1 || true)
    if grep -qi intel <<<"$GPU_INFO"; then
      GPU_TYPE="intel"
    elif grep -qi nvidia <<<"$GPU_INFO"; then
      GPU_TYPE="nvidia"
    elif grep -qiE 'amd|radeon' <<<"$GPU_INFO"; then
      GPU_TYPE="amd"
    fi
    GPU_NAME=$(echo "$GPU_INFO" | sed 's/.*: //' || true)
    GPU_NAME="${GPU_NAME:-unknown}"
  fi

  if command -v findmnt >/dev/null 2>&1; then
    ROOT_SOURCE=$(findmnt -n -o SOURCE / 2>/dev/null || true)
    ROOT_DISK="${ROOT_SOURCE%%[0-9]*}"
    if [ -n "${ROOT_DISK:-}" ] && [ -f "${ROOT_DISK}queue/rotational" ]; then
      if [ "$(cat "${ROOT_DISK}queue/rotational" 2>/dev/null || echo 0)" = "1" ]; then
        STORAGE_TYPE="HDD"
      else
        STORAGE_TYPE="SSD"
      fi
    elif grep -q nvme <<<"${ROOT_SOURCE:-}"; then
      STORAGE_TYPE="NVMe"
    fi
  fi

  if command -v lsblk >/dev/null 2>&1; then
    ROOT_SOURCE=$(findmnt -n -o SOURCE / 2>/dev/null || true)
    STORAGE_SIZE=$(lsblk -dno SIZE "${ROOT_SOURCE:-}" 2>/dev/null | head -1 | xargs || true)
    STORAGE_SIZE="${STORAGE_SIZE:-unknown}"
  fi

  if compgen -G '/sys/class/power_supply/BAT*' >/dev/null; then
    IS_LAPTOP=true
  elif grep -qiE 'laptop|notebook' /sys/class/dmi/id/product-name 2>/dev/null; then
    IS_LAPTOP=true
  fi

  if [ -d /sys/class/drm ]; then
    for conn in /sys/class/drm/card*-*; do
      [ -e "$conn" ] || continue
      if [ -f "$conn/status" ] && grep -q connected "$conn/status" 2>/dev/null; then
        if [ -f "$conn/modes" ]; then
          SCREEN_RES=$(head -1 "$conn/modes" 2>/dev/null | xargs || true)
          SCREEN_RES="${SCREEN_RES:-1920x1080}"
          break
        fi
      fi
    done
  fi

  if grep -qi amd <<<"$CPU_VENDOR"; then
    MICROCODE="amd-ucode"
  elif grep -qi intel <<<"$CPU_VENDOR"; then
    MICROCODE="intel-ucode"
  fi

  ok "OS: $DISTRO_PRETTY ($DISTRO_ID; ${DISTRO_LIKE:-no ID_LIKE}); packages: ${PKG_MANAGER:-none}"
  ok "CPU: $CPU_MODEL ($CPU_CORES cores; $CPU_VENDOR); RAM: ${RAM_GB}GB; GPU: $GPU_NAME ($GPU_TYPE)"
  ok "Storage: $STORAGE_TYPE ($STORAGE_SIZE); screen: $SCREEN_RES; laptop=$IS_LAPTOP; microcode=${MICROCODE:-none}"
}

apply_sysctl() {
  [ "${DOTFILES_SKIP_SYSTEM_TUNING:-0}" = "1" ] && return 0
  if ! command -v sysctl >/dev/null 2>&1; then
    warn "sysctl not found; skipping kernel tuning"
    return 0
  fi

  local swappiness=100
  if [ "$RAM_GB" -ge 16 ]; then
    swappiness=120
  elif [ "$RAM_GB" -lt 8 ]; then
    swappiness=10
  fi
  case "$STORAGE_TYPE" in
    HDD) swappiness=10 ;;
    NVMe|SSD) swappiness=150 ;;
  esac

  local tmp
  tmp=$(mktemp)
  # Same filename and same key set as system/sysctl.d/99-performance.conf on
  # Arch.  Only vm.swappiness is adapted per distribution here (no guaranteed
  # zram on other distros), so the two boots cannot disagree about which file
  # is authoritative.  page-cluster/zone_reclaim_mode are Arch+zram-only and
  # deliberately absent.
  cat > "$tmp" <<SYSEOF
# Written by dotfiles scripts/portable-install.sh — the portable-build variant
# of system/sysctl.d/99-performance.conf.  One file, one filename, no duplicates.
vm.swappiness = $swappiness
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
SYSEOF

  if run_root mkdir -p /etc/sysctl.d; then
    local dest="/etc/sysctl.d/99-performance.conf"
    if run_root test -f "$dest"; then
      run_root cp "$dest" "$dest.bak-$(date +%Y%m%d-%H%M%S)" || true
    fi
    run_root cp "$tmp" "$dest" || warn "Could not install sysctl tuning"
    # Older revisions wrote these names; leaving them in place makes the
    # effective value depend on filename sort order.
    run_root rm -f /etc/sysctl.d/99-optimize.conf \
                   /etc/sysctl.d/99-desktop-tuning.conf \
                   /etc/sysctl.d/99-dotfiles-exquisite.conf 2>/dev/null || true
    run_root sysctl --system >/dev/null 2>&1 || warn "Could not reload sysctl"
  fi
  rm -f "$tmp"
}

enable_service() {
  local service="$1"
  [ "${DOTFILES_SKIP_SYSTEM_TUNING:-0}" = "1" ] && return 0
  if command -v systemctl >/dev/null 2>&1; then
    run_root systemctl enable --now "$service" 2>/dev/null || warn "Could not enable $service"
  fi
}

apply_portable_config() {
  step "Applying Spec-Aware Configuration"

  local recommended_blur=4 recommended_passes=3 recommended_opacity="0.94" inactive_opacity="0.88"
  if [ "$RAM_GB" -ge 32 ]; then
    recommended_blur=14
    recommended_passes=5
    recommended_opacity="0.98"
    inactive_opacity="0.95"
  elif [ "$RAM_GB" -ge 16 ]; then
    recommended_blur=12
    recommended_passes=4
    recommended_opacity="0.96"
    inactive_opacity="0.92"
  elif [ "$RAM_GB" -ge 8 ]; then
    recommended_blur=10
    recommended_passes=3
    recommended_opacity="0.94"
    inactive_opacity="0.88"
  fi

  local hypr="$CONFIG_DIR/hypr/hyprland.lua"
  if [ -f "$hypr" ]; then
    sed -i \
      -e "s/active_opacity    = [0-9.]*/active_opacity    = $recommended_opacity/" \
      -e "s/inactive_opacity  = [0-9.]*/inactive_opacity  = $inactive_opacity/" \
      -e "s/size           = [0-9]*/size           = $recommended_blur/" \
      -e "s/passes         = [0-9]*/passes         = $recommended_passes/" \
      "$hypr" 2>/dev/null || true
  fi

  if $IS_LAPTOP && [ -f "$hypr" ]; then
    sed -i 's/natural_scroll = false,/natural_scroll = true,/' "$hypr" 2>/dev/null || true
  fi

  ok "Theme + hardware profile: RAM=${RAM_GB}GB GPU=$GPU_TYPE laptop=$IS_LAPTOP screen=$SCREEN_RES"
}

setup_dev_toolchains() {
  if command -v rustup >/dev/null 2>&1; then
    rustup default stable >/dev/null 2>&1 || warn "Could not set Rust stable"
    rustup component add clippy rustfmt rust-analyzer >/dev/null 2>&1 || true
  fi
  if command -v npm >/dev/null 2>&1; then
    if [ -d "$DOTFILES_DIR/cyberpunk-hub" ]; then
      (cd "$DOTFILES_DIR/cyberpunk-hub" && npm install --no-audit --no-fund) || warn "Cyberpunk Hub npm install failed"
    fi
  fi
  if command -v systemctl >/dev/null 2>&1; then
    systemctl --user daemon-reload 2>/dev/null || true
    systemctl --user enable --now cyberpunk-hub.service 2>/dev/null || true
  fi
  if command -v docker >/dev/null 2>&1; then
    if [ "$(id -u)" -ne 0 ]; then
      run_root usermod -aG docker "${USER:-$(id -un)}" 2>/dev/null || true
    fi
    enable_service docker
  fi
}

setup_shell() {
  local zsh_path=""
  zsh_path=$(command -v zsh || true)
  [ -n "$zsh_path" ] || return 0
  if [ "${SHELL:-}" != "$zsh_path" ]; then
    if command -v chsh >/dev/null 2>&1; then
      chsh -s "$zsh_path" 2>/dev/null || run_root chsh -s "$zsh_path" "${USER:-$(id -un)}" 2>/dev/null || warn "Could not change default shell"
    fi
  fi
}

PORTABLE_CORE_PKGS=(
  base-devel git curl wget sudo
  networkmanager network-manager-applet
  bash-completion man-db man-pages
  zsh fish starship zoxide fzf fd bat eza the_silver_searcher
  kitty alacritty neovim tmux
  ttf-jetbrains-mono-nerd noto-fonts noto-fonts-emoji
)

PORTABLE_DESKTOP_PKGS=(
  hyprland hyprlock hyprpaper hypridle hyprpolkitagent
  waybar wofi rofi-wayland dunst
  wl-clipboard cliphist grim slurp
  xdg-desktop-portal-hyprland xdg-desktop-portal-gtk
  polkit-gnome nm-applet blueman
  pipewire pipewire-pulse pipewire-alsa wireplumber
  brightnessctl upower
  papirus-icon-theme
  qt6ct kvantum kvantum-theme-catppuccin-git
  mesa mesa-utils
  catppuccin-gtk-theme-mocha catppuccin-cursors-mocha
  sddm
)

PORTABLE_DEV_PKGS=(
  github-cli delta lazygit
  python python-pip nodejs npm
  clang lld llvm lldb cmake ninja meson ccache gdb
  rustup rust-analyzer
  go gopls delve golangci-lint
  typescript prettier eslint
  python-pipx python-pytest python-virtualenv python-black ruff mypy
  shellcheck shfmt tree-sitter-cli
  stylua mold sccache hyperfine
  docker docker-compose docker-buildx
)

PORTABLE_APP_PKGS=(
  fastfetch obsidian
  qt6-base qt6-wayland gtk3 gtk4
  gvfs
)

# The air-gapped VM range (cyber/bin/cyberlab in this repo). QEMU/libvirt for the
# local VMs, podman for the container attack shell, openvpn for opt-in egress.
PORTABLE_CYBER_PKGS=(
  libvirt qemu-full dnsmasq bridge-utils
  podman openvpn nmap openbsd-netcat
  tmux
)

setup_cyber_range() {
  [ "${DOTFILES_NO_CYBER:-0}" = "1" ] && return 0
  step "Cyber Range (cyberlab)"

  if [ ! -x "$DOTFILES_DIR/cyber/bin/cyberlab" ]; then
    warn "cyber/bin/cyberlab missing from this checkout — skipping range setup"
    return 0
  fi

  install_available "${PORTABLE_CYBER_PKGS[@]}"

  if [ "${DOTFILES_DRY_RUN:-0}" != "1" ]; then
    if getent group libvirt >/dev/null 2>&1 && [ "$(id -u)" -ne 0 ]; then
      run_root usermod -aG libvirt,kvm "${USER:-$(id -un)}" 2>/dev/null || true
    fi
    if command -v systemctl >/dev/null 2>&1; then
      run_root systemctl enable --now libvirtd 2>/dev/null \
        || run_root systemctl enable --now virtqemud.socket 2>/dev/null \
        || warn "Could not enable libvirtd"
    fi
  fi

  if [ -x "$DOTFILES_DIR/link.sh" ]; then
    bash "$DOTFILES_DIR/link.sh" >/dev/null 2>&1 || warn "link.sh reported a problem"
  fi

  ok "Cyber range CLI: $HOME/.local/bin/cyberlab (re-login for the libvirt group)"
  info "Next (root, once):    $(command -v pkexec >/dev/null 2>&1 && echo pkexec || echo sudo) $DOTFILES_DIR/cyber/bootstrap.sh"
  info "Then (big download):  cyberlab build-kali-vm   # ~3.9 GB Kali base"
  info "Offline instead:      cyberlab up && cyberlab spawn target1"
}

apply_gpu_packages() {
  case "$GPU_TYPE" in
    nvidia) install_available nvidia-utils nvidia-settings ;;
    amd) install_available mesa vulkan-radeon libva-mesa-driver ;;
    intel) install_available mesa intel-media-driver libva-intel-driver ;;
    *) install_available mesa ;;
  esac
}

apply_microcode() {
  [ -n "${MICROCODE:-}" ] || return 0
  if [ "$PKG_MANAGER" = "pacman" ] || [ "$PKG_MANAGER" = "apt-get" ] || [ "$PKG_MANAGER" = "dnf" ] || [ "$PKG_MANAGER" = "zypper" ]; then
    install_available "$MICROCODE"
  fi
}

main() {
  step "Universal Dotfiles Installer"
  detect_hardware

  if [ "${DOTFILES_THEMES_ONLY:-0}" = "1" ]; then
    apply_tracked_themes
    return 0
  fi

  if [ "${DOTFILES_DRY_RUN:-0}" != "1" ]; then
    refresh_packages
  else
    refresh_packages
  fi

  install_available "${PORTABLE_CORE_PKGS[@]}"
  install_tracked_themes

  if [ "${DOTFILES_MINIMAL:-0}" != "1" ]; then
    install_available "${PORTABLE_DESKTOP_PKGS[@]}"
    install_available "${PORTABLE_DEV_PKGS[@]}"
    install_available "${PORTABLE_APP_PKGS[@]}"
    apply_gpu_packages
    apply_microcode
    setup_cyber_range
  fi

  apply_tracked_themes
  apply_portable_config

  if [ "${DOTFILES_MINIMAL:-0}" != "1" ]; then
    apply_sysctl
    enable_service NetworkManager
    enable_service bluetooth
    enable_service cups
    enable_service sddm
    setup_dev_toolchains
  fi

  setup_shell

  echo
  ok "Universal installation complete"
  echo "Restart your shell, log out/in, and verify with fastfetch or inxi."
}

if [ "${DOTFILES_SOURCE_ONLY:-0}" != "1" ]; then
  main "$@"
fi
