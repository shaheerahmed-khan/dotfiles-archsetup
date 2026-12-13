# Package manifests

There are two sources of truth in this repo and they had drifted apart:

| File | Role | Size (2026-12-13) |
|---|---|---|
| `../install.sh` (`*_PKGS` arrays) | **what the installer actually installs**, split by role | 151 packages |
| `pacman-packages.txt` | full snapshot of the machine, incl. base/firmware/apps | 187 packages |
| `aur-packages.txt` | AUR packages | 9 entries |

## Known drift (unresolved, needs a decision)

`pacman-packages.txt` is a **snapshot**, not an install list. 66 of its entries
never appear in `install.sh`: `base`, `linux`, `linux-headers`, `grub`,
`efibootmgr`, `bluez-utils`, `firefox`, `vim`, `nano`, `jq`, `tree`, `htop`,
`btop`, `thunar`, `sddm`, `rofi`, `gvfs`, `unzip`, `parted`, `noto-fonts`, and
the heavy apps below.

35 entries exist in the snapshot but were not installed on 2026-12-13:
blender, btrfs-progs, cpupower, discord, dmidecode, dnsmasq, dosfstools,
ex-vi-compat, gimp, gnu-efi, gptfdisk, hashcat, inkscape, john,
libreoffice-fresh, libva-utils, libvirt, nikto, nmap, ntfs-3g, postgresql,
qemu-full, qt5ct, qt5-quickcontrols2, qt6-imageformats, sqlmap, stow,
thermald, usb_modeswitch, usbutils, valkey, virt-manager, virt-viewer, vlc,
wireshark-cli.

`aur-packages.txt` also lists `yay-bin`, `paru` and `paru-debug`, but the
installed helper is the **source-built `yay` 13.1.0**, and paru is absent.

## Reproducing the declared state

```bash
# small, safe, declared-but-missing set (tier 1)
sudo bash ../scripts/sysfix.sh

# plus the heavy optional tiers
sudo bash ../scripts/sysfix.sh --with-security --with-vm --with-db --with-apps --with-aur
```

`sysfix.sh --dry-run` prints every action without changing anything.

## Note

`btrfs-progs` is declared but `/` is **ext4** (see `/etc/fstab`), so it is
intentionally skipped by `sysfix.sh`. Either drop it from the snapshot or keep
it for the `btrfs` CLI tools.
