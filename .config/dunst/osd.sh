#!/bin/sh
set -e
export LC_ALL=C

notify() {
    qs ipc call osd indicate "$1" "$2" >/dev/null 2>&1 ||
        dunstify -a i3-osd --stack-tag=osd -u low -t 1200 "$1"
    exit
}

case "$1" in
    brightness)
        if ! result=$(brightnessctl -c backlight -m set "$2" 2>/dev/null); then
            notify "Backlight unavailable" 0
        fi
        level=$(printf '%s\n' "$result" | awk -F, 'NR == 1 {print $4 + 0}')
        notify "Brightness  $level%" "$level"
        ;;
    mic)
        pactl set-source-mute @DEFAULT_SOURCE@ toggle
        mute=$(pactl get-source-mute @DEFAULT_SOURCE@)
        [ "$mute" = "Mute: yes" ] && notify "Microphone muted" 0
        notify "Microphone on" 100
        ;;
    mute) pactl set-sink-mute @DEFAULT_SINK@ toggle ;;
    volume) pactl set-sink-volume @DEFAULT_SINK@ "$2" ;;
    *) exit 2 ;;
esac

killall -SIGUSR1 i3status || true
mute=$(pactl get-sink-mute @DEFAULT_SINK@)
[ "$mute" = "Mute: yes" ] && notify "Muted" 0
volume=$(pactl get-sink-volume @DEFAULT_SINK@)
level=$(printf '%s\n' "$volume" | awk -F/ 'NR == 1 {print $2 + 0}')
notify "Volume  $level%" "$level"
