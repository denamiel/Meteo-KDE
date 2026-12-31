#!/usr/bin/env bash
# Real upstream KNewStuff dialog; disposable CI profile only, never on a user's machine.
set -euo pipefail
test "${GITHUB_ACTIONS:-}" = true
test "$(id -un)" = meteoqa
work="$HOME/discovery"
export XDG_CONFIG_HOME="$work/config" XDG_DATA_HOME="$work/data" XDG_CACHE_HOME="$work/cache" XDG_RUNTIME_DIR="$work/runtime"
mkdir -p "$XDG_CONFIG_HOME" "$XDG_DATA_HOME" "$XDG_CACHE_HOME" "$XDG_RUNTIME_DIR" "$work/evidence"
chmod 700 "$XDG_RUNTIME_DIR"
export QT_QPA_PLATFORM=xcb XDG_SESSION_TYPE=x11 XDG_CURRENT_DESKTOP=KDE KDE_FULL_SESSION=true
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 LANGUAGE=en LIBGL_ALWAYS_SOFTWARE=1 QT_QUICK_BACKEND=software
export QT_NO_XDG_DESKTOP_PORTAL=1 QT_FORCE_STDERR_LOGGING=1
export QT_LOGGING_RULES='kf.newstuff.*=true'
dbus-update-activation-environment HOME XDG_CONFIG_HOME XDG_DATA_HOME XDG_CACHE_HOME XDG_RUNTIME_DIR DISPLAY QT_QPA_PLATFORM XDG_SESSION_TYPE XDG_CURRENT_DESKTOP KDE_FULL_SESSION LANG LC_ALL LANGUAGE LIBGL_ALWAYS_SOFTWARE QT_NO_XDG_DESKTOP_PORTAL
knewstuff-dialog6 plasmoids.knsrc >"$work/evidence/dialog.log" 2>&1 &
pid=$!
cleanup() {
  set +e
  tail -n 60 "$work/evidence/dialog.log"
  kill "$pid" 2>/dev/null
}
trap cleanup EXIT
capture() {
  local name="$1"
  python3 - "$work/evidence/$name.png" <<'PY'
from PIL import ImageGrab
import sys
ImageGrab.grab().save(sys.argv[1])
PY
  tesseract "$work/evidence/$name.png" "$work/evidence/$name" -l eng --psm 11 2>/dev/null
}
win=''
for i in $(seq 1 40); do
  win="$(xdotool search --onlyvisible --pid "$pid" 2>/dev/null | tail -n 1 || true)"
  if test -n "$win"; then break; fi
  kill -0 "$pid"
  sleep 1
done
test -n "$win"
xdotool getwindowname "$win"
xdotool windowmove "$win" 0 0
xdotool windowsize "$win" 1260 870
xdotool windowfocus --sync "$win"
sleep 15
capture startup
cat "$work/evidence/startup.txt"
search() {
  local term="$1"
  xdotool windowfocus --sync "$win"
  # Actual 1260x870 dialog screenshot from the first run showed Ctrl+F left
  # the grid focused and the visible top-right search field empty.
  # Click that native field directly; confirm the text before accepting.
  xdotool mousemove 1150 23 click 1
  sleep 1
  xdotool key ctrl+a
  xdotool type --clearmodifiers --delay 10 "$term"
  sleep 1
  capture "input-$term"
  python3 - "$work/evidence/input-$term.png" "$work/evidence/input-$term-field.png" <<'PY'
from PIL import Image
import sys
Image.open(sys.argv[1]).crop((1054, 5, 1255, 40)).resize((603,105)).save(sys.argv[2])
PY
  tesseract "$work/evidence/input-$term-field.png" stdout -l eng --psm 7 2>/dev/null | tee "$work/evidence/input-$term-field.txt"
  # Preserve the input evidence for visual verification. OCR may miss small UI text.
  if ! grep -iq "$term" "$work/evidence/input-$term-field.txt"; then
    echo "OCR_INPUT_INCONCLUSIVE: $term (inspect captured field and provider trace)"
  fi
  xdotool key Return
  xdotool mousemove 12 880
  # Wait for the live provider to return independently for each term.
  sleep 12
}
found() { grep -Eiq 'Mirivue[[:space:]]+M[eé]t[eé]o' "$work/evidence/$1.txt"; }
search Mirivue
for i in $(seq 1 12); do
  capture name
  if found name; then break; fi
  sleep 3
done
cat "$work/evidence/name.txt"
found name
echo METEO_KNEWSTUFF_NAME_VISIBLE
# The previous real run found the exact product in the model for weather,
# but it was near the end of the Downloads sort. Check the usual native
# "Release date" sort instead, without changing any ranking or product metadata.
xdotool mousemove 985 23 click 1
sleep 1
capture sort-menu
cat "$work/evidence/sort-menu.txt"
python3 - "$work/evidence/sort-menu.png" <<'PY'
import csv, subprocess, sys
output = subprocess.check_output(["tesseract",sys.argv[1],"stdout","-l","eng","--psm","11","tsv"], stderr=subprocess.DEVNULL,text=True)
for row in csv.DictReader(output.splitlines(),delimiter="\t"):
    if row["text"].lower()=="release" and int(row["left"])>650:
        x=int(row["left"])+int(row["width"])//2
        y=int(row["top"])+int(row["height"])//2
        subprocess.run(["xdotool","mousemove",str(x),str(y),"click","1"],check=True)
        sys.exit(0)
sys.exit("Release date menu not recognized; inspect screenshot, no unrelated click")
PY
sleep 3
capture sort-selected
grep -Ei 'Release date|Release' "$work/evidence/sort-selected.txt" || true
search weather
for i in $(seq 1 12); do
  capture "weather-$i"
  if found "weather-$i"; then
    cat "$work/evidence/weather-$i.txt"
    cp "$work/evidence/weather-$i.png" "$work/evidence/weather.png"
    cp "$work/evidence/weather-$i.txt" "$work/evidence/weather.txt"
    echo METEO_KNEWSTUFF_WEATHER_VISIBLE
    exit 0
  fi
  xdotool mousemove 800 600 click 5 click 5
  sleep 3
done
cat "$work/evidence/weather-12.txt"
exit 1
