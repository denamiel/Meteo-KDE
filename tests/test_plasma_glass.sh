#!/usr/bin/env bash
set -euo pipefail
export QT_QPA_PLATFORM=wayland WAYLAND_DISPLAY=wayland-meteotest
export XDG_SESSION_TYPE=wayland XDG_SESSION_DESKTOP=KDE
unset DISPLAY
## The packaged compositor may carry CAP_SYS_NICE, unavailable in the disposable container.
## Copy without elevated file capabilities; no additional privileges are granted.
install -m 0755 "$(command -v kwin_wayland)" "$XDG_RUNTIME_DIR/kwin_wayland"
if command -v getcap >/dev/null; then
    test -z "$(getcap "$XDG_RUNTIME_DIR/kwin_wayland")"
fi
"$XDG_RUNTIME_DIR/kwin_wayland" --virtual --width 1280 --height 800 --socket "$WAYLAND_DISPLAY" --no-lockscreen --no-global-shortcuts > kwin-glass.log 2>&1 &
kwinpid=$!
shellpid=
trap 'if [[ -n "$shellpid" ]]; then kill "$shellpid" 2>/dev/null || true; fi; kill "$kwinpid" 2>/dev/null || true; cat kwin-glass.log; if [[ -f plasma-glass.log ]]; then cat plasma-glass.log; fi' EXIT
for n in {1..30}; do
    kill -0 "$kwinpid"
    if [[ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ]] && gdbus introspect --session --dest org.kde.KWin --object-path /KWin >/dev/null 2>&1; then break; fi
    sleep 1
done
test -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY"
plasmashell > plasma-glass.log 2>&1 &
shellpid=$!
for n in {1..30}; do
    kill -0 "$shellpid"
    if gdbus introspect --session --dest org.kde.plasmashell --object-path /PlasmaShell >/dev/null 2>&1; then break; fi
    sleep 1
done
# Wait for the new disposable desktop, then add a demo widget with no network access.
sleep 6
gdbus call --session --dest org.kde.plasmashell --object-path /PlasmaShell --method org.kde.PlasmaShell.evaluateScript 'var ds=desktops(); if (ds.length === 0) { throw Error("No desktop"); } var w=ds[0].addWidget("org.denamiel.meteo"); w.geometry= new Rect(50,50,620,450);'
for n in {1..30}; do
    kill -0 "$shellpid"
    if grep -F 'METEO_KDE_SMOKE glass active' plasma-glass.log && grep -F 'METEO_KDE_SMOKE configuration' plasma-glass.log; then
        grep -F 'METEO_KDE_SMOKE view' plasma-glass.log
        if grep -E 'org.denamiel.meteo.*(TypeError|ReferenceError|Binding loop|Cannot assign|Invalid property|is not a type)' plasma-glass.log; then exit 1; fi
        exit 0
    fi
    sleep 1
done
exit 1
