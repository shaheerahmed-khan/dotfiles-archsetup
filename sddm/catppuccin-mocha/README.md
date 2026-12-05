# Catppuccin Mocha — SDDM greeter

Matches the hyprlock screen: same wallpaper, same palette, same font.

## Install (needs root)

```bash
sudo ~/dotfiles-archsetup/sddm/install.sh
```

Preview without changing anything:

```bash
QT_QPA_PLATFORM=offscreen sddm-greeter --test-mode --theme ~/dotfiles-archsetup/sddm/catppuccin-mocha
```

## Rollback

```bash
sudo rm /etc/sddm.conf.d/10-theme.conf
sudo systemctl restart sddm    # or reboot
```

The stock theme comes back; nothing else is touched.
