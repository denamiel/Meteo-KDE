#!/usr/bin/env bash
# Real installed Plasma Viewer plus its actual desktop containment, copied into a temporary directory.
# A synthetic wallpaper Item exercises the public Plasma wallpaperGraphicsObject property.
# All image grabs and test-only edits are confined to the disposable test package.
set -euo pipefail
export QT_QPA_PLATFORM=xcb QSG_RHI_BACKEND=opengl LIBGL_ALWAYS_SOFTWARE=1
export XDG_RUNTIME_DIR=$(mktemp -d) XDG_CONFIG_HOME=$(mktemp -d) XDG_CACHE_HOME=$(mktemp -d) XDG_DATA_HOME=$(mktemp -d)
chmod 700 "$XDG_RUNTIME_DIR"
export XDG_CURRENT_DESKTOP=KDE QT_FORCE_STDERR_LOGGING=1 QT_NO_XDG_DESKTOP_PORTAL=1
work=$(mktemp -d)
export QA_DIR="$work"
trap 'rm -rf "$work" "$XDG_RUNTIME_DIR" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME" "$XDG_DATA_HOME"' EXIT
cp -a package "$work/widget"
cp -a /usr/share/plasma/plasmoids/org.kde.desktopcontainment "$work/containment"
python3 tests/prepare_viewer_glass.py "$work"
kpackagetool6 --type Plasma/Applet -i "$work/containment"
kpackagetool6 --type Plasma/Applet -i "$work/widget"
install -Dpm 0644 data/meteo-kde.svg "$XDG_DATA_HOME/icons/hicolor/scalable/apps/meteo-kde.svg"
for render in opengl software; do
  if [[ "$render" == software ]]; then
    export QT_QUICK_BACKEND=software
  else
    unset QT_QUICK_BACKEND
  fi
  export QA_RENDER="$render"
  set +e
  xvfb-run -a -s '-screen 0 1280x720x24' dbus-run-session -- timeout --signal=TERM 25s plasmoidviewer -c org.denamiel.meteo.qacontainment -a org.denamiel.meteo -f planar -l floating -s 1000x600 >"$work/$render.log" 2>&1
  status=$?
  set -e
  cat "$work/$render.log"
  test "$status" = 124 -o "$status" = 0
  grep -F 'METEO_KDE_QA wallpaper assigned' "$work/$render.log"
  for marker in 'view' 'configuration' 'model 6 6' 'cache' 'hourly 6' 'decimals' 'daylight'; do grep -F "METEO_KDE_SMOKE $marker" "$work/$render.log"; done
  grep -E 'METEO_KDE_SMOKE sunrise sunset [0-9]+ h [0-9]{2} \(de [0-9]{2}:[0-9]{2} à [0-9]{2}:[0-9]{2}\)' "$work/$render.log"
  # The upstream desktop containment calls a ShellCorona method that ViewerCorona does not provide.
  # Exclude only the precisely observed warning of the copied test containment.
  sed '/org\.denamiel\.meteo\.qacontainment\/contents\/ui\/main\.qml:81: TypeError: Property .isScreenUiReady. of object Plasma::Corona.*is not a function/d' "$work/$render.log" > "$work/$render.checked.log"
  if grep -E 'TypeError|ReferenceError|Binding loop|Cannot assign|Invalid property|is not a type|METEO_KDE_SMOKE configuration (impossible|échouée)' "$work/$render.checked.log"; then exit 1; fi
  if [[ "$render" == software ]]; then
    grep -F 'METEO_KDE_QA fallback true' "$work/$render.log"
  else
    grep -F 'METEO_KDE_SMOKE glass active' "$work/$render.log"
    grep -F 'METEO_KDE_QA sharp true' "$work/$render.log"
    grep -F 'METEO_KDE_QA blurred true' "$work/$render.log"
    python3 tests/compare_plasma_pixels.py "$work/sharp.png" "$work/blurred.png"
  fi
done
