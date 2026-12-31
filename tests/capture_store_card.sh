#!/usr/bin/env bash
set -euo pipefail
export QT_QPA_PLATFORM=xcb QT_QUICK_BACKEND=software QT_QPA_PLATFORMTHEME=generic QT_NO_XDG_DESKTOP_PORTAL=1 QT_FORCE_STDERR_LOGGING=1
export XDG_CURRENT_DESKTOP=KDE TZ=Europe/Paris
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p captures
cp -a package "$work/widget"
python3 - "$work/widget" <<'PY'
from pathlib import Path
import sys
p=Path(sys.argv[1])
config=p/"contents/config/main.xml"
s=config.read_text()
s=s.replace('<default>Albertville</default>', '<default>Conflans</default>').replace('<default>45.68</default>', '<default>45.6669</default>').replace('<default>6.39</default>', '<default>6.3978</default>').replace('<default>340</default>', '<default>337</default>').replace('name="timeZone" type="String"><default></default>', 'name="timeZone" type="String"><default>Europe/Paris</default>').replace('name="demoMode" type="Bool"><default>false','name="demoMode" type="Bool"><default>true')
config.write_text(s)
main=p/"contents/ui/main.qml"
s=main.read_text()
needle='if(!qaTimer.running) qaTimer.start()'
assert s.count(needle)==1
# Real display with the same fixture, not the automated sequence that switches tabs mid-frame.
s=s.replace(needle,'console.info("METEO_SCREENSHOT_READY", root.english, root.hourly)')
main.write_text(s)
PY
for theme in light dark; do
for lang in fr en; do
  for mode in daily hourly; do
    profile="$work/$theme-$lang-$mode"
    mkdir -p "$profile"
    export XDG_RUNTIME_DIR="$profile/runtime" XDG_CONFIG_HOME="$profile/config" XDG_CACHE_HOME="$profile/cache" XDG_DATA_HOME="$profile/data"
    mkdir -m 700 "$XDG_RUNTIME_DIR" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME" "$XDG_DATA_HOME"
    scheme=BreezeLight
    plasma_theme=breeze-light
    if [[ "$theme" == dark ]]; then scheme=BreezeDark; plasma_theme=breeze-dark; fi
    if [[ -f "/usr/share/color-schemes/$scheme.colors" ]]; then cp "/usr/share/color-schemes/$scheme.colors" "$XDG_CONFIG_HOME/kdeglobals"; fi
    kwriteconfig6 --file kdeglobals --group General --key ColorScheme "$scheme"
    kwriteconfig6 --file plasmarc --group Theme --key name "$plasma_theme"
    cp -a "$work/widget" "$profile/widget"
    if [[ "$mode" == hourly ]]; then sed -i 's/property bool hourly: false/property bool hourly: true/' "$profile/widget/contents/ui/main.qml"; fi
    if [[ "$lang" == fr ]]; then export LANG=fr_FR.UTF-8 LC_ALL=fr_FR.UTF-8 LANGUAGE=fr; else export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 LANGUAGE=en; fi
    kpackagetool6 --type Plasma/Applet -i "$profile/widget"
    export STORE_CAPTURE="$PWD/captures/$theme-$lang-$mode.png" VIEW_LOG="$profile/viewer.log"
    xvfb-run -a -s '-screen 0 1280x800x24' dbus-run-session -- bash -c '
      set -euo pipefail
      plasmoidviewer -a org.denamiel.meteo -f planar -l floating -s 520x530 >"$VIEW_LOG" 2>&1 &
      pid=$!
      trap "kill $pid 2>/dev/null || true" EXIT
      for i in $(seq 1 40); do grep -q METEO_SCREENSHOT_READY "$VIEW_LOG" && break; kill -0 "$pid"; sleep .5; done
      grep METEO_SCREENSHOT_READY "$VIEW_LOG"
      sleep 2
      wid=$(xdotool search --onlyvisible --pid "$pid" | head -n 1)
      test -n "$wid"
      # The eye button in the viewer hides its QA controls. It is not part of the widget.
      xdotool mousemove --window "$wid" 460 502 click 1
      xdotool mousemove 1200 780
      sleep 1
      import -window "$wid" "$STORE_CAPTURE"
      test -s "$STORE_CAPTURE"
    '
    expected="false"
    [[ "$lang" != en ]] || expected="true"
    hourly="false"
    [[ "$mode" != hourly ]] || hourly="true"
    grep -F "METEO_SCREENSHOT_READY $expected $hourly" "$VIEW_LOG"
    python3 - "$STORE_CAPTURE" <<'PY'
from PIL import Image
import sys
im=Image.open(sys.argv[1])
assert min(im.size)>=300, im.size
assert len(im.getcolors(10000000))>100, "empty image"
print("METEO_STORE_CAPTURE_OK",im.size)
PY
  done
done

done
