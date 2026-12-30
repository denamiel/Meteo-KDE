#!/usr/bin/env bash
# Disposable GitHub Actions Fedora session only. Never run on a desktop user profile.
set -euo pipefail
test "${GITHUB_ACTIONS:-}" = true
test "$(id -un)" = meteoqa
archive="$1"
work="$HOME/migration"
mkdir -p "$work"
export XDG_CONFIG_HOME="$work/config" XDG_DATA_HOME="$work/data" XDG_CACHE_HOME="$work/cache" XDG_RUNTIME_DIR="$work/runtime"
mkdir -p "$XDG_CONFIG_HOME" "$XDG_DATA_HOME" "$XDG_CACHE_HOME" "$XDG_RUNTIME_DIR"
chmod 700 "$XDG_RUNTIME_DIR"
export QT_QPA_PLATFORM=wayland WAYLAND_DISPLAY=meteo-qa XDG_SESSION_TYPE=wayland XDG_CURRENT_DESKTOP=KDE KDE_FULL_SESSION=true
export LANG=fr_FR.UTF-8 LC_ALL=fr_FR.UTF-8 LANGUAGE=fr
export LIBGL_ALWAYS_SOFTWARE=1 QML_DISABLE_DISK_CACHE=1
export QT_FORCE_STDERR_LOGGING=1 QT_NO_XDG_DESKTOP_PORTAL=1 QT_QPA_PLATFORMTHEME=generic
export XDG_SESSION_DESKTOP=KDE
# D-Bus service activation otherwise uses the environment from before the isolated
# XDG directories and Wayland session were established.
dbus-update-activation-environment HOME XDG_CONFIG_HOME XDG_DATA_HOME XDG_CACHE_HOME XDG_RUNTIME_DIR QT_QPA_PLATFORM WAYLAND_DISPLAY XDG_SESSION_TYPE XDG_CURRENT_DESKTOP XDG_SESSION_DESKTOP KDE_FULL_SESSION LANG LC_ALL LANGUAGE LIBGL_ALWAYS_SOFTWARE QT_FORCE_STDERR_LOGGING QT_NO_XDG_DESKTOP_PORTAL QT_QPA_PLATFORMTHEME
# Do not contact live weather/geocoding during this profile migration.
export http_proxy=http://127.0.0.1:9 https_proxy=http://127.0.0.1:9 HTTP_PROXY=http://127.0.0.1:9 HTTPS_PROXY=http://127.0.0.1:9
shellpid= kwinpid=
cleanup() {
  local rc=$?
  set +e
  if [ "$rc" -ne 0 ]; then
    for log in "$work"/*.log; do
      echo "--- $log ---"
      tail -n 40 "$log"
    done
  fi
  [ -z "$shellpid" ] || kill -TERM "$shellpid" 2>/dev/null
  [ -z "$kwinpid" ] || kill -TERM "$kwinpid" 2>/dev/null
}
trap cleanup EXIT
kwin_wayland --virtual --width 1280 --height 800 --socket "$WAYLAND_DISPLAY" --no-lockscreen >"$work/kwin.log" 2>&1 &
kwinpid=$!
for i in $(seq 1 50); do
  test ! -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" || break
  kill -0 "$kwinpid" || { cat "$work/kwin.log"; exit 1; }
  sleep 1
done
test -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY"
evalscript() {
  gdbus call --session --dest org.kde.plasmashell --object-path /PlasmaShell --method org.kde.PlasmaShell.evaluateScript "$1"
}
startshell() {
  local phase="$1"
  QML_IMPORT_TRACE=1 plasmashell >"$work/$phase.log" 2>&1 &
  shellpid=$!
  for i in $(seq 1 60); do
    local output
    output="$(evalscript 'print("READY "+desktops().length)' 2>&1 || true)"
    if [[ "$output" =~ READY\ [1-9] ]]; then echo "$output"; return 0; fi
    if ((i % 10 == 0)); then echo "Shell startup $phase: $output"; fi
    kill -0 "$shellpid"
    sleep 1
  done
  gdbus introspect --session --dest org.kde.plasmashell --object-path /PlasmaShell || true
  echo "No initialized desktop $phase" >&2
  return 1
}
stopshell() {
  kill -TERM "$shellpid"
  for i in $(seq 1 20); do
    if ! kill -0 "$shellpid" 2>/dev/null; then break; fi
    sleep 1
  done
  ! kill -0 "$shellpid" 2>/dev/null
  wait "$shellpid" || true
  shellpid=
}
# Snapshot the two real applets and verify the same instance IDs and settings after restart.
snapshot='var rows=[]; function record(c,kind){var w=c.widgets("org.denamiel.meteo"); for(var i=0;i<w.length;i++){var a=w[i];a.currentConfigGroup=["General"];var keys=["place","latitude","longitude","altitude","autoAltitude","timeZone","backgroundMode","blurStrength","showDecimals","showPanelIcon","showPanelPlace","showPanelTemperature"]; rows.push([kind,a.id].concat(keys.map(function(k){return String(a.readConfig(k,"ABSENT"));})).join("|"));}} desktops().forEach(function(c){record(c,"desktop");}); panels().forEach(function(c){record(c,"panel");}); rows.sort().forEach(function(r){print(r);});'
checksource() {
  local phase="$1" package="$2"
  # QML_IMPORT_TRACE names the source URL for actual root imports, not metadata only.
  for i in $(seq 1 25); do
    if grep -F "$package/contents/ui/main.qml" "$work/$phase.log" >/dev/null; then break; fi
    sleep 1
  done
  grep -m 2 -F "$package/contents/ui/main.qml" "$work/$phase.log"
}
system=/usr/share/plasma/plasmoids/org.denamiel.meteo
localpkg="$XDG_DATA_HOME/plasma/plasmoids/org.denamiel.meteo"
test -f "$system/contents/ui/main.qml"
test ! -e "$localpkg"
startshell rpm
evalscript 'function set(a,values){a.currentConfigGroup=["General"];Object.keys(values).forEach(function(k){a.writeConfig(k,values[k]);}); a.reloadConfig();} var a=desktops()[0].addWidget("org.denamiel.meteo",120,100,430,480); var p=new Panel; p.location="top"; p.height=32; var b=p.addWidget("org.denamiel.meteo"); set(a,{place:"Conflans test",latitude:"45.6669",longitude:"6.3978",altitude:337,autoAltitude:false,timeZone:"Europe/Paris",backgroundMode:2,blurStrength:53,showDecimals:false,showPanelIcon:false,showPanelPlace:true,showPanelTemperature:true}); set(b,{place:"Sainte-Clotilde test",latitude:"-20.9043",longitude:"55.4783",altitude:133,autoAltitude:false,timeZone:"Indian/Reunion",backgroundMode:1,blurStrength:30,showDecimals:true,showPanelIcon:true,showPanelPlace:false,showPanelTemperature:true}); print("MIGRATION_INSTANCES "+a.id+" "+b.id);'
sleep 6
evalscript "$snapshot" | tee "$work/original.txt"
grep -F 'Conflans test|45.6669|6.3978|337|false|Europe/Paris|2|53|false|false|true|true' "$work/original.txt"
grep -F 'Sainte-Clotilde test|-20.9043|55.4783|133|false|Indian/Reunion|1|30|true|true|false|true' "$work/original.txt"
checksource rpm "$system"
stopshell
test -s "$XDG_CONFIG_HOME/plasma-org.kde.plasma.desktop-appletsrc"
cp "$XDG_CONFIG_HOME/plasma-org.kde.plasma.desktop-appletsrc" "$work/original-appletsrc"
kpackagetool6 --type Plasma/Applet -i "$archive" | tee "$work/install.txt"
test -f "$localpkg/contents/ui/ZoneData.js"
startshell portable
sleep 5
evalscript "$snapshot" | tee "$work/portable.txt"
cmp "$work/original.txt" "$work/portable.txt"
checksource portable "$localpkg"
echo METEO_MIGRATION_SAME_INSTANCES_AND_SETTINGS_OK
stopshell
kpackagetool6 --type Plasma/Applet -r org.denamiel.meteo | tee "$work/remove.txt"
test ! -e "$localpkg"
test -f "$system/contents/ui/main.qml"
startshell rollback
sleep 5
evalscript "$snapshot" | tee "$work/rollback.txt"
cmp "$work/original.txt" "$work/rollback.txt"
checksource rollback "$system"
stopshell
echo METEO_MIGRATION_ROLLBACK_OK
