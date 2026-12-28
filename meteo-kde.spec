%global commit 42437cbda7c4d76207a39ae4dbceafb222d670c9
Name:           meteo-kde
Version:        0.1.0
Release:        0.3.rc3%{?dist}
Summary:        Plasmoid météo autonome pour KDE Plasma 6
License:        MIT
URL:            https://github.com/denamiel/Meteo-KDE
Source0:        %{url}/archive/%{commit}.tar.gz#/Meteo-KDE-%{commit}.tar.gz
BuildArch:      noarch
BuildRequires:  nodejs
BuildRequires:  plasma-sdk
BuildRequires:  plasma-desktop
BuildRequires:  dbus-daemon
BuildRequires:  xorg-x11-server-Xvfb
BuildRequires:  xorg-x11-xauth
Requires:       plasma-workspace >= 6
Requires:       qt6-qtdeclarative
Requires:       kf6-kirigami
%description
Plasmoïde natif Plasma 6 avec prévisions MET Norway et cache local.
%prep
%autosetup -n Meteo-KDE-%{commit}
cp package/contents/icons/LICENSE LICENSE-MET-Norway
%build
%install
install -d %{buildroot}%{_datadir}/plasma/plasmoids/org.denamiel.meteo
cp -a package/. %{buildroot}%{_datadir}/plasma/plasmoids/org.denamiel.meteo/
%check
node tests/test_weather.js
# Load the true Plasma widget in a disposable session; no live weather requests.
cp -a package qa-package
sed -i 's/<entry name="demoMode" type="Bool"><default>false/<entry name="demoMode" type="Bool"><default>true/' qa-package/contents/config/main.xml
export QT_QPA_PLATFORM=xcb QT_QUICK_BACKEND=software QT_QPA_PLATFORMTHEME=generic QT_NO_XDG_DESKTOP_PORTAL=1 QT_FORCE_STDERR_LOGGING=1
export XDG_CURRENT_DESKTOP=KDE QT_LOGGING_RULES='*.warning=true;*.critical=true'
for form in planar horizontal; do
    export XDG_RUNTIME_DIR=$(mktemp -d)
    chmod 700 "$XDG_RUNTIME_DIR"
    export XDG_CONFIG_HOME=$(mktemp -d) XDG_CACHE_HOME=$(mktemp -d) XDG_DATA_HOME=$(mktemp -d)
    set +e
    timeout --kill-after=5s 25s xvfb-run -a -s "-screen 0 1280x720x24" dbus-run-session -- plasmoidviewer -a "$PWD/qa-package" -l floating -f "$form" -s 600x480 > "widget-$form.log" 2>&1
    rc=$?
    set -e
    cat "widget-$form.log"
    test "$rc" = 124 -o "$rc" = 0
    grep -F 'METEO_KDE_SMOKE model 6 6' "widget-$form.log"
    grep -F 'METEO_KDE_SMOKE view' "widget-$form.log"
    grep -E 'METEO_KDE_SMOKE configuration "widget-$form.log"
    grep -F 'METEO_KDE_SMOKE cache' "widget-$form.log"
    grep -F 'METEO_KDE_SMOKE hourly 6' "widget-$form.log"
    # Known plasmoidviewer Corona incompatibility in the distribution desktop containment, not in this applet.
    sed '/org\.kde\.desktopcontainment\/contents\/ui\/main\.qml:63: TypeError: Property .isScreenUiReady. of object Plasma::Corona.*is not a function/d' "widget-$form.log" > "widget-$form.checked.log"
    if grep -E 'error when loading applet|Error loading QML file|Invalid property assignment|is not a type|Cannot assign|ReferenceError|TypeError|module .* is not installed|Binding loop|METEO_KDE_SMOKE configuration (impossible|échouée)' "widget-$form.checked.log"; then exit 1; fi
done
%files
%license LICENSE LICENSE-MET-Norway
%doc README.md
%{_datadir}/plasma/plasmoids/org.denamiel.meteo/
%changelog
* Mon Dec 28 2026 Meteo KDE contributors - 0.1.0-0.3.rc3
- Vérification explicite des paramètres et renforcement du contrôle graphique.
* Mon Dec 28 2026 Meteo KDE contributors - 0.1.0-0.2.rc2
- Corrige le conflit de propriété QML et distingue les licences.
* Mon Dec 28 2026 Meteo KDE contributors - 0.1.0-0.1.rc1
- Préversion initiale du plasmoïde météo autonome.
 "widget-$form.log"
    grep -F 'METEO_KDE_SMOKE cache' "widget-$form.log"
    grep -F 'METEO_KDE_SMOKE hourly 6' "widget-$form.log"
    # Known plasmoidviewer Corona incompatibility in the distribution desktop containment, not in this applet.
    sed '/org\.kde\.desktopcontainment\/contents\/ui\/main\.qml:63: TypeError: Property .isScreenUiReady. of object Plasma::Corona.*is not a function/d' "widget-$form.log" > "widget-$form.checked.log"
    ! grep -E 'error when loading applet|Error loading QML file|Invalid property assignment|is not a type|Cannot assign|ReferenceError|TypeError|module .* is not installed|Binding loop' "widget-$form.checked.log"
done
%files
%license LICENSE LICENSE-MET-Norway
%doc README.md
%{_datadir}/plasma/plasmoids/org.denamiel.meteo/
%changelog
* Mon Dec 28 2026 Meteo KDE contributors - 0.1.0-0.2.rc2
- Corrige le conflit de propriété QML et distingue les licences.
* Mon Dec 28 2026 Meteo KDE contributors - 0.1.0-0.1.rc1
- Préversion initiale du plasmoïde météo autonome.
