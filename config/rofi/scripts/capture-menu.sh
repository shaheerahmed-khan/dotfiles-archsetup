#!/usr/bin/env bash

rofi_dir="$HOME/.config/rofi"
notes_dir="${XDG_DATA_HOME:-$HOME/.local/share}/insights"
mkdir -p "$notes_dir"

thought=$(rofi -dmenu -theme "$rofi_dir/clipboard-menu.rasi" -p "💡 Quick Insight")

if [ -n "$thought" ]; then
    printf -- '- %s  %s\n' "$(date '+%Y-%m-%d %H:%M')" "$thought" >> "$notes_dir/inbox.md"
    notify-send -a Capture "Captured" "$thought"
fi
