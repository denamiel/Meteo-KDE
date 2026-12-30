#!/usr/bin/env bash
set -euo pipefail
export QT_QPA_PLATFORM=xcb QT_QUICK_BACKEND=software QT_QPA_PLATFORMTHEME=generic QT_NO_XDG_DESKTOP_PORTAL=1 QT_FORCE_STDERR_LOGGING=1
export XDG_CURRENT_DESKTOP=KDE TZ=Europe/Paris
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp -a package "$work/widget"
sed -i 's/<entry name="demoMode" type="Bool"><default>false/<entry name="demoMode" type="Bool"><default>true/' "$work/widget/contents/config/main.xml"
for entry in 'planar 350x480' 'planar 600x480' 'horizontal 600x480' 'horizontal 280x32'; do
    read -r form size <<< "$entry"
    export XDG_RUNTIME_DIR="$work/runtime-$form-$size" XDG_CONFIG_HOME="$work/config-$form-$size" XDG_CACHE_HOME="$work/cache-$form-$size" XDG_DATA_HOME="$work/data-$form-$size"
    mkdir -m 700 "$XDG_RUNTIME_DIR" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME" "$XDG_DATA_HOME"
    install -Dpm 0644 data/meteo-kde.svg "$XDG_DATA_HOME/icons/hicolor/scalable/apps/meteo-kde.svg"
    log="$work/$form-$size.log"
    location=floating
    [[ "$form" != horizontal ]] || location=topedge
    set +e
    timeout --kill-after=5s 25s xvfb-run -a -s '-screen 0 1280x720x24' dbus-run-session -- plasmoidviewer -a "$work/widget" -l "$location" -f "$form" -s "$size" > "$log" 2>&1
    rc=$?
    set -e
    cat "$log"
    test "$rc" = 124 -o "$rc" = 0
    grep -E 'METEO_KDE_SMOKE sunrise sunset [0-9]+ h [0-9]{2} \(de [0-9]{2}:[0-9]{2} à [0-9]{2}:[0-9]{2}\)' "$log"
    grep -F 'METEO_KDE_SMOKE hourly 6' "$log"
    grep -F 'METEO_KDE_SMOKE panel configuration' "$log"
    if [[ "$form" == horizontal ]]; then
        for mode in {1..7}; do grep -F "METEO_KDE_SMOKE compact combination $mode " "$log"; done
        grep -F 'METEO_KDE_SMOKE compact fallback' "$log"
        grep -F 'METEO_KDE_SMOKE compact finished' "$log"
        if grep -F 'METEO_KDE_SMOKE compact échoué' "$log" || grep -F 'METEO_KDE_SMOKE compact fallback échoué' "$log"; then exit 1; fi
    fi
    sed '/org\.kde\.desktopcontainment\/contents\/ui\/main\.qml:63: TypeError: Property .isScreenUiReady. of object Plasma::Corona.*is not a function/d' "$log" > "$log.checked"
    if grep -E 'Error loading QML file|Invalid property assignment|is not a type|Cannot assign|ReferenceError|TypeError|Binding loop|METEO_KDE_SMOKE sunrise sunset échoué' "$log.checked"; then exit 1; fi
done
