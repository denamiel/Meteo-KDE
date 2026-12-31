#!/usr/bin/env bash
set -euo pipefail
export QT_QPA_PLATFORM=xcb QT_QUICK_BACKEND=software QT_QPA_PLATFORMTHEME=generic QT_NO_XDG_DESKTOP_PORTAL=1 QT_FORCE_STDERR_LOGGING=1
export XDG_CURRENT_DESKTOP=KDE TZ=Europe/Paris LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 LANGUAGE=en
work=$(mktemp -d)
pid=""
trap '[[ -z "$pid" ]] || kill "$pid" 2>/dev/null || true; rm -rf "$work"' EXIT
export XDG_RUNTIME_DIR="$work/runtime" XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache" XDG_DATA_HOME="$work/data"
mkdir -m 700 "$XDG_RUNTIME_DIR" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME" "$XDG_DATA_HOME"
# Fail closed: no host system bus or positioning provider accessible in this disposable runner.
export DBUS_SYSTEM_BUS_ADDRESS="unix:path=$work/no-system-bus"
cp -a package "$work/widget"
python3 tests/portable_http_fixture.py "$work/port" "$work/requests.jsonl" &
pid=$!
for i in {1..50}; do [[ -s "$work/port" ]] && break; sleep .1; done
test -s "$work/port"
python3 - "$work/widget" "$(cat "$work/port")" <<'PY'
from pathlib import Path
import sys
p=Path(sys.argv[1])
code=p/"contents/ui/Geocoding.js"
s=code.read_text()
needle="https://geocoding-api.open-meteo.com"
assert s.count(needle)==1
code.write_text(s.replace(needle,"http://127.0.0.1:"+sys.argv[2]))
weather=p/"contents/ui/WeatherModel.qml"
s=weather.read_text()
needle="https://api.met.no"
assert s.count(needle)==1
weather.write_text(s.replace(needle,"http://127.0.0.1:"+sys.argv[2]))
config=p/"contents/config/main.xml"
s=config.read_text()
config.write_text(s.replace('<entry name="demoMode" type="Bool"><default>false','<entry name="demoMode" type="Bool"><default>true'))
# Instrument only the disposable copy; retain real QtPositioning and geoclue2 code.
position=p/"contents/ui/PortablePosition.qml"
s=position.read_text()
needle="    id: location\n"
assert s.count(needle)==1
position.write_text(s.replace(needle,needle+'    Component.onCompleted: console.info("METEO_PORTABLE_REAL_POSITION_COMPONENT_LOADED", source.valid)\n'))
main=p/"contents/ui/main.qml"
s=main.read_text()
needle="    id: root\n"
assert s.count(needle)==1
main.write_text(s.replace(needle,needle+"""
    WeatherModel { id: netWeather; latitude:"45.6669";longitude:"6.3978";altitude:337;timeZone:"Europe/Paris" }
    Timer {
      id: weatherTest
      property int phase: 0
      property double since: Date.now()
      property string modified: ""
      running:true;repeat:true;interval:300
      function advance(p) { phase=p;since=Date.now() }
      function fail(label) { console.error("METEO_PORTABLE_MET_FAIL",phase,label);stop() }
      function expire() {
          var key=Data.coordinates(netWeather.latitude,netWeather.longitude,netWeather.altitude,netWeather.autoAltitude)
          var entry=netWeather.get(key)
          entry.expires=Date.now()-1;netWeather.put(key,entry)
          netWeather.refresh()
      }
      onTriggered: {
          var elapsed=Date.now()-since
          if(elapsed>12000){fail("phase timeout");return}
          var key=Data.coordinates(netWeather.latitude,netWeather.longitude,netWeather.altitude,netWeather.autoAltitude)
          var entry=netWeather.get(key)
          if(phase===0 && netWeather.weather && !netWeather.busy) {
              if(!entry || !entry.modified || entry.expires<=Date.now() || netWeather.weather.temperature!==8){fail("200 cache");return}
              modified=entry.modified; netWeather.refresh(); advance(1)
          } else if(phase===1 && elapsed>1000) {
              if(netWeather.busy){fail("fresh cache skipped");return}
              expire();advance(2)
          } else if(phase===2 && !netWeather.busy && elapsed>500) {
              if(!entry || entry.modified!==modified || entry.expires<=Date.now() || netWeather.stale){fail("304 cache");return}
              expire();advance(3)
          } else if(phase===3 && !netWeather.busy && elapsed>500) {
              if(!entry || entry.retry<Date.now()+1700*1000 || !netWeather.stale || !netWeather.weather){fail("429 stale fallback");return}
              netWeather.refresh();advance(4)
          } else if(phase===4 && elapsed>1000) {
              if(netWeather.busy || !netWeather.weather){fail("retry after");return}
              console.info("METEO_PORTABLE_MET_HEADERS_OK");stop()
          }
      }
    }
    PortableLocator { id: netLocator; onLocationReady: console.error("METEO_PORTABLE_NET_FAIL unexpected location"); onLocationFailed: function(message) { console.info("METEO_PORTABLE_LOCATION_FALLBACK", message); netTest.geofailed=true } }
    Timer {
      id: netTest
      property int phase: 0
      property double since: 0
      property bool geofailed: false
      running: true
      repeat: true
      interval: 200
      function advance(p) { phase=p; since=Date.now() }
      function require(ok, label) { if(!ok){console.error("METEO_PORTABLE_NET_FAIL",label,phase,netLocator.searchMessage);stop();return false} return true }
      onTriggered: {
        var elapsed=Date.now()-since
        if(phase===0) {
          if(!require(netLocator.results.length===0 && !netLocator.searching,"no startup search")) return
          netLocator.search("x")
          if(!require(!netLocator.searching && netLocator.searchMessage.length>0,"minimum query length")) return
          netLocator.search("Conflans");advance(1)
        } else if(phase===1 && !netLocator.searching) {
          if(!require(netLocator.results.length===1 && netLocator.results[0].name==="Conflans" && netLocator.results[0].altitude===337,"first result"))return
          netLocator.search("Conflans")
          if(!require(!netLocator.searching && netLocator.results.length===1,"cache hit"))return
          netLocator.search("Throttle")
          if(!require(!netLocator.searching && netLocator.searchMessage.length>0,"throttle"))return
          advance(2)
        } else if(phase===2 && elapsed>1200) {
          netLocator.search("Slow");advance(3)
        } else if(phase===3 && elapsed>450) {
          netLocator.clearSearch()
          if(!require(!netLocator.searching && netLocator.results.length===0,"cancel"))return
          advance(4)
        } else if(phase===4 && elapsed>1200) {
          netLocator.search("Sainte-Clotilde");advance(5)
        } else if(phase===5 && !netLocator.searching && elapsed>2400) {
          if(!require(netLocator.results.length===1 && netLocator.results[0].name==="Sainte-Clotilde" && netLocator.results[0].timeZone==="Indian/Reunion","stale response excluded"))return
          netLocator.search("Invalid");advance(6)
        } else if(phase===6 && !netLocator.searching && elapsed>1200) {
          if(!require(netLocator.results.length===0 && netLocator.searchMessage.indexOf("Invalid")>=0,"invalid response"))return
          netLocator.search("Timeout");advance(7)
        } else if(phase===7 && !netLocator.searching) {
          if(!require(elapsed>=11000 && netLocator.searchMessage.indexOf("timed out")>=0,"timeout"))return
          netLocator.search("Limited");advance(8)
        } else if(phase===8 && !netLocator.searching && elapsed>1200) {
          if(!require(netLocator.results.length===0 && netLocator.searchMessage.length>0,"429 response"))return
          netLocator.search("Cooldown")
          if(!require(!netLocator.searching && netLocator.searchMessage.indexOf("Please wait")>=0,"retry-after respected"))return
          netLocator.locate();advance(9)
        } else if(phase===9 && geofailed) {
          if(!require(!netLocator.locating,"optional positioning unavailable"))return
          console.info("METEO_PORTABLE_NET_OK");stop()
        } else if(phase!==0 && elapsed>19500) {
          console.error("METEO_PORTABLE_NET_FAIL","phase timeout",phase);stop()
        }
      }
    }
"""))
PY
kpackagetool6 --type Plasma/Applet -i "$work/widget"
set +e
timeout --kill-after=5s 65s xvfb-run -a -s '-screen 0 1280x720x24' dbus-run-session -- plasmoidviewer -a org.denamiel.meteo -f planar -l floating -s 600x480 >"$work/viewer.log" 2>&1
rc=$?
set -e
cat "$work/viewer.log"
test "$rc" = 124 -o "$rc" = 0
grep -F 'METEO_PORTABLE_NET_OK' "$work/viewer.log"
grep -F 'METEO_PORTABLE_MET_HEADERS_OK' "$work/viewer.log"
! grep -F 'METEO_PORTABLE_MET_FAIL' "$work/viewer.log"
grep -F 'METEO_PORTABLE_LOCATION_FALLBACK' "$work/viewer.log"
grep -F 'METEO_PORTABLE_REAL_POSITION_COMPONENT_LOADED' "$work/viewer.log"
! grep -F 'METEO_PORTABLE_LOCATION_FALLBACK System location unavailable.' "$work/viewer.log"
! grep -F 'METEO_PORTABLE_NET_FAIL' "$work/viewer.log"
python3 - "$work/requests.jsonl" <<'PY'
import json,pathlib,sys
entries=[json.loads(line) for line in pathlib.Path(sys.argv[1]).read_text().splitlines()]
weather=[e for e in entries if "weather" in e]
assert [e["weather"] for e in weather]==[1,2,3],weather
assert all(e["userAgent"]=="Mirivue-Meteo/0.2.0 (https://github.com/denamiel/Mirivue-Meteo)" and e["accept"]=="application/json" for e in weather),weather
assert weather[0]["modified"] is None and weather[1]["modified"] and weather[2]["modified"]==weather[1]["modified"],weather
print("METEO_PORTABLE_MET_WIRE_HEADERS_OK",len(weather))
entries=[e for e in entries if "name" in e]
assert [e["name"][0] for e in entries]==["Conflans","Slow","Sainte-Clotilde","Invalid","Timeout","Limited"],entries
assert all(e.get("language")==["en"] for e in entries),entries
print("METEO_PORTABLE_EN_REQUEST_COUNT_OK",len(entries))
PY
