#!/usr/bin/env bash
set -euo pipefail
export QT_QPA_PLATFORM=xcb QT_QUICK_BACKEND=software QT_QPA_PLATFORMTHEME=generic QT_NO_XDG_DESKTOP_PORTAL=1 QT_FORCE_STDERR_LOGGING=1
export XDG_CURRENT_DESKTOP=KDE TZ=Europe/Paris
language=fr
if [[ ${LANGUAGE:-} == en* ]]; then language=en; fi
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp -a package "$work/widget"
sed -i 's/<entry name="demoMode" type="Bool"><default>false/<entry name="demoMode" type="Bool"><default>true/' "$work/widget/contents/config/main.xml"
# Capture the actual compact item, only in the temporary test copy.
python3 - "$work/widget/contents/ui/main.qml" "$work/compact.png" "$work/card.png" <<'PY'
import json, pathlib, sys
p=pathlib.Path(sys.argv[1])
s=p.read_text()
needle='                console.info("METEO_KDE_SMOKE compact finished")'
assert s.count(needle)==1
s=s.replace(needle, '                root.compactRepresentationItem.grabToImage(result => console.info("METEO_KDE_SMOKE compact capture",result.saveToFile('+json.dumps(sys.argv[2])+')))\n'+needle)
needle='            if(phase===0) {'
assert s.count(needle)==1
p.write_text(s.replace(needle,needle+'\n                if(Plasmoid.formFactor===PlasmaCore.Types.Planar && root.fullRepresentationItem) root.fullRepresentationItem.grabToImage(result => console.info("METEO_PORTABLE_CARD_CAPTURE",result.saveToFile('+json.dumps(sys.argv[3])+')))'))
PY
for entry in 'planar 350x480' 'planar 600x480' 'horizontal 600x480' 'horizontal 280x32'; do
    read -r form size <<< "$entry"
    export XDG_RUNTIME_DIR="$work/runtime-$form-$size" XDG_CONFIG_HOME="$work/config-$form-$size" XDG_CACHE_HOME="$work/cache-$form-$size" XDG_DATA_HOME="$work/data-$form-$size"
    mkdir -m 700 "$XDG_RUNTIME_DIR" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME" "$XDG_DATA_HOME"
    test -f "$work/widget/contents/icons/mirivue-meteo.svg"
    # Load by installed package ID: PluginLoader registers bundled translations using the requested name.
    kpackagetool6 --type Plasma/Applet -i "$work/widget"
    log="$work/$form-$size.log"
    location=floating
    containment=org.kde.desktopcontainment
    [[ "$form" != horizontal ]] || location=topedge
    # The desktop containment gives the applet a fixed square when the viewer is tiny.
    # Use the actual Plasma panel containment for the narrow panel test.
    [[ "$size" != 280x32 ]] || containment=org.kde.panel
    rm -f "$work/compact.png" "$work/card.png"
    set +e
    timeout --kill-after=5s 25s xvfb-run -a -s '-screen 0 1280x720x24' dbus-run-session -- plasmoidviewer -c "$containment" -a org.denamiel.meteo -l "$location" -f "$form" -s "$size" > "$log" 2>&1
    rc=$?
    set -e
    cat "$log"
    test "$rc" = 124 -o "$rc" = 0
    if [[ "$language" == fr ]]; then
        grep -E 'METEO_KDE_SMOKE sunrise sunset [0-9]+ h [0-9]{2} \(de [0-9]{2}:[0-9]{2} à [0-9]{2}:[0-9]{2}\)' "$log"
    else
        grep -E 'METEO_KDE_SMOKE sunrise sunset [0-9]+ h [0-9]{2} \(from [0-9]{2}:[0-9]{2} to [0-9]{2}:[0-9]{2}\)' "$log"
    fi
    grep -F "METEO_PORTABLE_I18N $language " "$log"
    grep -F 'METEO_KDE_SMOKE decimals' "$log"
    grep -F 'METEO_PORTABLE_QML_TIMEZONES_OK' "$log"
    grep -F 'METEO_PORTABLE_BRAND_OK' "$log"
    ! grep -F 'METEO_PORTABLE_QML_TIMEZONES_FAIL' "$log"
    if [[ "$form" == planar ]]; then
        grep -F 'METEO_PORTABLE_CARD_CAPTURE true' "$log"
        test -s "$work/card.png"
        python3 - "$work/card.png" <<'PY'
from PIL import Image
import sys
im=Image.open(sys.argv[1])
assert im.width>=200 and im.height>=200, im.size
assert im.getbbox(), "empty card capture"
PY
        if [[ -n "${GITHUB_WORKSPACE:-}" ]]; then
            mkdir -p "$GITHUB_WORKSPACE/panel-captures"
            cp "$work/card.png" "$GITHUB_WORKSPACE/panel-captures/card-$language-$size.png"
        fi
    fi
    ! grep -F 'METEO_KDE_SMOKE traduction échouée' "$log"
    grep -F 'METEO_KDE_SMOKE hourly 6' "$log"
    grep -F 'METEO_KDE_SMOKE panel configuration' "$log"
    grep -F 'METEO_KDE_SMOKE location search and selection' "$log"
    grep -F 'METEO_KDE_SMOKE shared catalogue Conflans' "$log"
    grep -F 'METEO_PORTABLE_SMOKE Sainte-Clotilde' "$log"
    if [[ "$form" == horizontal ]]; then
        for mode in {1..7}; do grep -F "METEO_KDE_SMOKE compact combination $mode " "$log"; done
        grep -F 'METEO_KDE_SMOKE compact fallback' "$log"
        grep -F 'METEO_KDE_SMOKE compact finished' "$log"
        grep -F 'METEO_KDE_SMOKE compact capture true' "$log"
        test -s "$work/compact.png"
        if [[ -n "${GITHUB_WORKSPACE:-}" ]]; then
            mkdir -p "$GITHUB_WORKSPACE/panel-captures"
            cp "$work/compact.png" "$GITHUB_WORKSPACE/panel-captures/$language-$size.png"
        fi
        if grep -F 'METEO_KDE_SMOKE compact échoué' "$log" || grep -F 'METEO_KDE_SMOKE compact fallback échoué' "$log"; then exit 1; fi
    fi
    sed '/org\.kde\.desktopcontainment\/contents\/ui\/main\.qml:63: TypeError: Property .isScreenUiReady. of object Plasma::Corona.*is not a function/d' "$log" > "$log.checked"
    if grep -E 'Error loading QML file|Invalid property assignment|is not a type|Cannot assign|ReferenceError|TypeError|Binding loop|METEO_KDE_SMOKE sunrise sunset échoué' "$log.checked"; then exit 1; fi
done
