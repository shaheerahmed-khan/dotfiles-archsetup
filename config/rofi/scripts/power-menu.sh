#!/usr/bin/env bash

rofi_dir="$HOME/.config/rofi"

options=(
    "  󰌾  Lock"
    "  󰐥  Shutdown"
    "  󰜉  Reboot"
    "  󰍃  Logout"
    "  󰤄  Suspend"
    "  󰤃  Hibernate"
)

chosen=$(printf '%s\n' "${options[@]}" | rofi -dmenu -theme "$rofi_dir/power-menu.rasi" -p "Power")

case "$chosen" in
    *"Lock")      pidof hyprlock || hyprlock ;;
    *"Shutdown")  systemctl poweroff ;;
    *"Reboot")    systemctl reboot ;;
    *"Logout")    hyprctl dispatch exit ;;
    *"Suspend")   systemctl suspend ;;
    *"Hibernate") systemctl hibernate ;;
esac
