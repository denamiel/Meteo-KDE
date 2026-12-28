#!/usr/bin/env bash
set -euo pipefail
plasmashell > plasma-glass.log 2>&1 &
shellpid=$!
trap 'kill "$shellpid" 2>/dev/null || true; cat plasma-glass.log' EXIT
for n in {1..30}; do
    if gdbus introspect --session --dest org.kde.plasmashell --object-path /PlasmaShell >/dev/null 2>&1; then break; fi
    sleep 1
done
# Wait for the new disposable desktop, then add a demo widget with no network access.
sleep 4
gdbus call --session --dest org.kde.plasmashell --object-path /PlasmaShell --method org.kde.PlasmaShell.evaluateScript 'var ds=desktops(); if (ds.length === 0) { throw Error("No desktop"); } var w=ds[0].addWidget("org.denamiel.meteo"); w.geometry= new Rect(50,50,620,450);'
for n in {1..30}; do
    if grep -F 'METEO_KDE_SMOKE glass active' plasma-glass.log && grep -F 'METEO_KDE_SMOKE configuration' plasma-glass.log; then
        grep -F 'METEO_KDE_SMOKE view' plasma-glass.log
        if grep -E 'org.denamiel.meteo.*(TypeError|ReferenceError|Binding loop|Cannot assign|Invalid property|is not a type)' plasma-glass.log; then exit 1; fi
        exit 0
    fi
    sleep 1
done
exit 1
