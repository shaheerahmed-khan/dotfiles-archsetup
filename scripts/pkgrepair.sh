#!/usr/bin/env bash
# ══════════════════════════════════════════════════════════════════════
#  pkgrepair.sh — repair a pacman local database that an interrupted
#                 upgrade left half-written, then finish the upgrade.
#
#  Symptom it fixes:
#      error: failed to commit transaction (conflicting files)
#      python-filelock: /usr/lib/python3.14/site-packages/filelock/...
#      exists in filesystem
#
#  Why that happens: a `pacman -Syu` killed mid-write (Ctrl-C, closed
#  terminal, dead session, `rm db.lck` on a live transaction) leaves
#  entries in /var/lib/pacman/local/<pkg>/ whose `desc` and/or `files`
#  are zero bytes. Those packages then own nothing as far as pacman is
#  concerned, so their own files look unowned and the next upgrade
#  refuses to overwrite them.
#
#  Usage:
#     bash scripts/pkgrepair.sh --check     # read-only, no sudo needed
#     sudo bash scripts/pkgrepair.sh --fix  # repair, then -Syu
#
#  Repairs:
#     * entries with a hole in `files` but an intact `desc`
#       -> `pacman -S --dbonly` (payload on disk is fine, only the file
#          list is missing; --dbonly rewrites the entry, extracts nothing)
#     * entries with both `desc` and `files` empty
#       -> full reinstall with --overwrite, because the payload may have
#          been truncated to zero-length files as well. The overwrite patterns
#          cover /etc as well as /usr: thunar ships
#          /etc/xdg/Thunar/uca.xml and a hollow entry cannot claim it.
#          Existing non-empty /etc files are copied to
#          /var/cache/pkgrepair-backup-<timestamp>/ before being replaced.
#     * stale /var/cache/pacman/pkg/download-* staging dirs (pacman 7
#       DownloadUser=alpm leaves these behind when a download is killed)
# ══════════════════════════════════════════════════════════════════════
set -uo pipefail

DB=/var/lib/pacman/local
CACHE=/var/cache/pacman/pkg
DO_FIX=0

for a in "$@"; do
  case "$a" in
    --check) DO_FIX=0 ;;
    --fix)   DO_FIX=1 ;;
    -h|--help) sed -n '2,33p' "$0"; exit 0 ;;
    *) echo "unknown argument: $a (try --help)"; exit 2 ;;
  esac
done

pkg_name() {
  # Prefer %NAME% from desc; fall back to stripping -version-rel from the dir.
  local d="$1" n
  n=$(awk '/^%NAME%$/{f=1;next} f&&NF{print;exit}' "$d/desc" 2>/dev/null)
  [ -n "$n" ] || n=$(basename "$d" | sed -E 's/-[^-]+-[^-]+$//')
  printf '%s' "$n"
}

DBONLY=()      # intact desc, lost file list
REINSTALL=()   # desc and files both gone
# Payload locations a package can own; --overwrite needs both.
OW=(--overwrite '/usr/*' --overwrite '/etc/*')

for d in "$DB"/*/; do
  d="${d%/}"
  [ -d "$d" ] || continue
  ds=$(stat -c%s "$d/desc" 2>/dev/null || echo 0)
  fs=$(stat -c%s "$d/files" 2>/dev/null || echo 0)
  (( ds >= 10 && fs >= 10 )) && continue
  n=$(pkg_name "$d")
  [ -n "$n" ] || continue
  if (( ds >= 10 )); then
    DBONLY+=("$n")
  else
    REINSTALL+=("$n")
  fi
done

echo
echo "  package database: $DB"
echo "  holes found: ${#DBONLY[@]} file-list-only, ${#REINSTALL[@]} fully hollow"
if (( ${#DBONLY[@]} )); then printf '    file list lost : %s\n' "${DBONLY[*]}"; fi
if (( ${#REINSTALL[@]} )); then printf '    entry hollow   : %s\n' "${REINSTALL[*]}"; fi

STALE=$(ls -d "$CACHE"/download-* 2>/dev/null | wc -l)
echo "  stale download staging dirs: $STALE"
echo

if (( ${#DBONLY[@]} == 0 && ${#REINSTALL[@]} == 0 && STALE == 0 )); then
  echo "  nothing to repair — database looks intact."
  exit 0
fi

if (( ! DO_FIX )); then
  echo "  read-only run. To repair:"
  echo "     sudo bash $0 --fix"
  exit 0
fi

[[ $EUID -eq 0 ]] || { echo "  --fix needs root: sudo bash $0 --fix"; exit 1; }

# 0. stale staging dirs from killed downloads
if (( STALE )); then
  rm -rf "$CACHE"/download-* && echo "  removed $STALE stale download dir(s)"
fi

# 1. file list lost, payload intact -> rewrite the db entry only
if (( ${#DBONLY[@]} )); then
  echo "  repairing db entries (no files extracted): ${DBONLY[*]}"
  pacman -S --noconfirm --dbonly "${DBONLY[@]}" || {
    echo "  ! --dbonly repair failed; retrying as a full reinstall"
    pacman -S --noconfirm "${OW[@]}" "${DBONLY[@]}" || exit 1
  }
fi

# 2. hollow entry, payload possibly zero-length -> real reinstall.
#    --overwrite is required: the broken entry does not claim these files,
#    so pacman would otherwise report them as "exists in filesystem".
#    The pattern must cover /etc too (thunar ships /etc/xdg/Thunar/uca.xml).
if (( ${#REINSTALL[@]} )); then
  BK="/var/cache/pkgrepair-backup-$(date +%Y%m%d-%H%M%S)"
  for p in "${REINSTALL[@]}"; do
    arc=$(ls "$CACHE"/"$p"-[0-9]*.pkg.tar.zst 2>/dev/null | tail -1)
    [ -n "$arc" ] || continue
    while read -r f; do
      # regular, non-empty files only: [ -s /etc/ ] is true for a directory
      # (size 4096), and `cp -a /etc/ ...` would copy the whole tree.
      [ -f "$f" ] && [ -s "$f" ] || continue
      mkdir -p "$BK$(dirname "$f")"
      cp -a "$f" "$BK$f" 2>/dev/null || true
    done < <(bsdtar -tf "$arc" 2>/dev/null | grep '^etc/' | sed 's|^|/|')
  done
  [ -d "$BK" ] && echo "  backed up existing /etc files to $BK"

  echo "  reinstalling hollow entries: ${REINSTALL[*]}"
  pacman -S --noconfirm "${OW[@]}" "${REINSTALL[@]}" || exit 1
fi

echo
echo "  verify ownership is back:"
echo "     pacman -Ql ${REINSTALL[0]:-${DBONLY[0]:-pacman}} | head"
echo "  then finish the upgrade:"
echo "     sudo pacman -Syu"
