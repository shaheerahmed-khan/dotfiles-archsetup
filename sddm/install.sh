#!/usr/bin/env bash
# Install the Catppuccin Mocha SDDM greeter.
#
#   sudo ~/dotfiles-archsetup/sddm/install.sh
#
# SAFETY, learned the hard way: a broken greeter means no graphical login.
# This script therefore
#   1. refuses to install a theme whose QML does not lint,
#   2. backs up the existing /etc/sddm.conf.d/10-theme.conf,
#   3. does NOT restart SDDM for you — you do that with a TTY already open,
#   4. ships sddm/rollback.sh, which works entirely from a TTY.
#
# Before restarting SDDM: press Ctrl+Alt+F3 to get a text console, log in there,
# then run `sudo systemctl restart sddm` from that TTY. If the greeter is broken,
# `sudo ~/dotfiles-archsetup/sddm/rollback.sh` fixes it without a GUI.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
THEME_SRC="$HERE/catppuccin-mocha"
THEME_DST="/usr/share/sddm/themes/catppuccin-mocha"
CONF="/etc/sddm.conf.d/10-theme.conf"

[ "$(id -u)" -eq 0 ] || { echo "run with sudo" >&2; exit 1; }
[ -d "$THEME_SRC" ] || { echo "theme source missing: $THEME_SRC" >&2; exit 1; }

# ── 1. Lint the QML. qmllint resolves types; "unqualified access" warnings are
#      expected because userModel/sessionModel/sddm/config are injected by SDDM
#      at runtime and no linter can know them. Only real errors block install.
QMLLINT=""
for candidate in /usr/lib/qt6/bin/qmllint /usr/bin/qmllint; do
    [ -x "$candidate" ] && { QMLLINT="$candidate"; break; }
done

if [ -n "$QMLLINT" ]; then
    LINT="$("$QMLLINT" "$THEME_SRC/Main.qml" 2>&1 || true)"
    if printf '%s\n' "$LINT" | grep -qiE "Syntax error|is not a type|failed to import|module .* is not installed"; then
        echo "theme failed its QML lint — refusing to install:" >&2
        printf '%s\n' "$LINT" | grep -iE "Syntax error|is not a type|failed to import|not installed" >&2
        exit 1
    fi
    echo "lint: ok (only SDDM-injected objects unresolved, as expected)"
else
    echo "lint: qmllint not found — skipping the static check" >&2
fi

# ── 1b. Qt5 cross-check. THIS is the check that was missing.
#
# qmllint above is a Qt6 tool, so it cannot see a Qt5-only failure: it accepted
# `import QtQuick.Controls 2.15` while the Qt5 greeter — which is also installed
# here — has no Controls module (qt5-quickcontrols2 is not installed). The result
# was a theme that linted clean and then failed at the real login screen with
# "module ... is not installed, failed to load the theme".
#
# Since both greeters exist, every import must resolve in the Qt5 QML tree too.
if [ -x /usr/bin/sddm-greeter ]; then
    for qml in "$THEME_SRC"/*.qml; do
        [ -e "$qml" ] || continue
        while read -r mod; do
            [ -n "$mod" ] || continue
            modpath="${mod//.//}"
            if [ ! -d "/usr/lib/qt/qml/$modpath" ]; then
                echo "refusing to install: $(basename "$qml") imports '$mod', absent from the Qt5 QML tree." >&2
                echo "  /usr/lib/qt/qml/$modpath does not exist, and sddm-greeter (Qt5) is installed." >&2
                echo "  fix: drop the import, or  sudo pacman -S qt5-quickcontrols2" >&2
                exit 1
            fi
        done < <(sed -n 's/^import \([A-Za-z][A-Za-z0-9._]*\).*/\1/p' "$qml")
    done
    echo "qt5 cross-check: ok (every import resolves under Qt5 too)"
fi

# ── 2. Reversible install
mkdir -p "$THEME_DST" "$(dirname "$CONF")"
cp -a "$THEME_SRC/." "$THEME_DST/"

if [ -f "$CONF" ] && ! grep -q "catppuccin-mocha" "$CONF"; then
    BACKUP="$CONF.bak-$(date +%Y%m%d-%H%M%S)"
    cp -a "$CONF" "$BACKUP"
    echo "backed up: $BACKUP"
fi

cat > "$CONF" <<'CONF'
[Theme]
Current=catppuccin-mocha

[General]
Numlock=on
CONF

echo "installed: $THEME_DST"
echo "selected:  $CONF"
echo
echo "── now do this, in this order ──────────────────────────────────────────"
echo "  1. press Ctrl+Alt+F3            (get a text console and log in there)"
echo "  2. sudo systemctl restart sddm  (from that TTY, not from the desktop)"
echo "  3. if the greeter looks wrong:"
echo "     sudo $HERE/rollback.sh"
echo "  4. Ctrl+Alt+F2 / F7 back to the graphical login"
echo "────────────────────────────────────────────────────────────────────────"
