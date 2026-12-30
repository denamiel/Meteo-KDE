%global commit 8d69ca3f7c372e964b13fcaf3bf7a6d3f2682bf2
Name:           meteo-kde
Version:        0.1.0
Release:        0.13.rc13%{?dist}
Summary:        Mirivue Météo - plasmoïde météo autonome pour KDE Plasma 6
License:        MIT AND CC-BY-4.0 AND etalab-2.0
URL:            https://github.com/denamiel/Meteo-KDE
Source0:        %{url}/archive/%{commit}.tar.gz#/Meteo-KDE-%{commit}.tar.gz
BuildRequires:  python3
BuildRequires:  cmake
BuildRequires:  gcc-c++
BuildRequires:  qt6-qtbase-devel
BuildRequires:  qt6-qtdeclarative-devel
BuildRequires:  qt6-qtpositioning-devel
BuildRequires:  pkgconfig(zlib)
BuildRequires:  nodejs
BuildRequires:  plasma-sdk
BuildRequires:  plasma-desktop
BuildRequires:  dbus-daemon
BuildRequires:  xorg-x11-server-Xvfb
BuildRequires:  xorg-x11-xauth
Requires:       plasma-workspace >= 6
Requires:       qt6-qtdeclarative
Requires:       kf6-kirigami
Requires:       hicolor-icon-theme
Requires:       qt6-qtpositioning
Recommends:     geoclue2
%description
Plasmoïde natif Plasma 6 avec prévisions MET Norway et cache local.
%prep
%autosetup -n Meteo-KDE-%{commit}
cp package/contents/icons/LICENSE LICENSE-MET-Norway
cp package/contents/locations/LICENSE-GEONAMES.txt LICENSE-GEONAMES.txt
cp package/contents/locations/LICENSE-COMMUNES.txt LICENSE-COMMUNES.txt
%build
cmake -S location -B build-location -DCMAKE_BUILD_TYPE=RelWithDebInfo -DCMAKE_INSTALL_PREFIX=%{_prefix} -DMETEO_QML_INSTALL_DIR=%{_libdir}/qt6/qml
cmake --build build-location -j%{?_smp_build_ncpus}
%install
DESTDIR=%{buildroot} cmake --install build-location
install -Dpm 0644 data/org.denamiel.meteo-location.desktop %{buildroot}%{_datadir}/applications/org.denamiel.meteo-location.desktop
install -d %{buildroot}%{_datadir}/plasma/plasmoids/org.denamiel.meteo
cp -a package/. %{buildroot}%{_datadir}/plasma/plasmoids/org.denamiel.meteo/
install -Dpm 0644 data/meteo-kde.svg %{buildroot}%{_datadir}/icons/hicolor/scalable/apps/meteo-kde.svg
%check
ctest --test-dir build-location --output-on-failure
export QML_IMPORT_PATH="$PWD/build-location/qml"
node tests/test_weather.js
node -e 'if(require("./package/metadata.json").KPlugin.Icon!=="meteo-kde") process.exit(1)'
test -s %{buildroot}%{_datadir}/icons/hicolor/scalable/apps/meteo-kde.svg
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
    grep -E 'METEO_KDE_SMOKE configuration$' "widget-$form.log"
    grep -F 'METEO_KDE_SMOKE location search and selection' "widget-$form.log"
    grep -F 'METEO_KDE_SMOKE shared catalogue Conflans' "widget-$form.log"
    grep -F 'METEO_KDE_SMOKE cache' "widget-$form.log"
    grep -F 'METEO_KDE_SMOKE hourly 6' "widget-$form.log"
    grep -F 'METEO_KDE_SMOKE decimals' "widget-$form.log"
    grep -F 'METEO_KDE_SMOKE daylight' "widget-$form.log"
    grep -E 'METEO_KDE_SMOKE sunrise sunset [0-9]+ h [0-9]{2} \(de [0-9]{2}:[0-9]{2} à [0-9]{2}:[0-9]{2}\)' "widget-$form.log"
    grep -F 'METEO_KDE_SMOKE blur percentage' "widget-$form.log"
    grep -F 'METEO_KDE_SMOKE panel configuration' "widget-$form.log"
    if [[ "$form" == horizontal ]]; then
        for mode in {1..7}; do grep -F "METEO_KDE_SMOKE compact combination $mode " "widget-$form.log"; done
        grep -F 'METEO_KDE_SMOKE compact finished' "widget-$form.log"
        if grep -E 'METEO_KDE_SMOKE compact.*échoué' "widget-$form.log"; then exit 1; fi
    fi
    for icon in pressure humidity wind daylight; do
        grep -F "METEO_KDE_SMOKE detail $icon" "widget-$form.log"
    done
    # Known plasmoidviewer Corona incompatibility in the distribution desktop containment, not in this applet.
    sed '/org\.kde\.desktopcontainment\/contents\/ui\/main\.qml:63: TypeError: Property .isScreenUiReady. of object Plasma::Corona.*is not a function/d' "widget-$form.log" > "widget-$form.checked.log"
    if grep -E 'error when loading applet|Error loading QML file|Invalid property assignment|is not a type|Cannot assign|ReferenceError|TypeError|module .* is not installed|Binding loop|METEO_KDE_SMOKE configuration (impossible|échouée)|METEO_KDE_SMOKE sunrise sunset échoué' "widget-$form.checked.log"; then exit 1; fi
done
%files
%license LICENSE LICENSE-MET-Norway LICENSE-GEONAMES.txt LICENSE-COMMUNES.txt
%doc README.md
%{_datadir}/plasma/plasmoids/org.denamiel.meteo/
%{_datadir}/icons/hicolor/scalable/apps/meteo-kde.svg
%{_datadir}/applications/org.denamiel.meteo-location.desktop
%{_libdir}/qt6/qml/org/denamiel/meteolocation/
%changelog
* Wed Dec 30 2026 Meteo KDE contributors - 0.1.0-0.13.rc13
- Affichage permanent et configurable dans le panneau Plasma (icône, lieu, température).
* Wed Dec 30 2026 Meteo KDE contributors - 0.1.0-0.12.rc12
- Catalogue partagé Windows/KDE de 308 278 lieux, incluant quartiers, hameaux et communes de rattachement.
- Recherche et attribution géographique vérifiées sur Conflans et Sainte-Clotilde ; réglages existants conservés.
* Tue Dec 29 2026 Meteo KDE contributors - 0.1.0-0.11.rc11
- Recherche locale de villes et communes, géolocalisation facultative et fuseau horaire du lieu.
- Migration du paquet vers le module Qt natif, sans changement d'identifiant ni des réglages.
* Tue Dec 29 2026 Meteo KDE contributors - 0.1.0-0.10.rc10
- Nouveau nom visible : Mirivue Météo. Identifiant, paquet et réglages inchangés.
* Tue Dec 29 2026 Meteo KDE contributors - 0.1.0-0.9.rc9
- Heures locales de lever et de coucher du soleil après la durée du jour courant.
* Mon Dec 28 2026 Meteo KDE contributors - 0.1.0-0.8.rc8
- Affichage du pourcentage du flou au fil du réglage.
* Mon Dec 28 2026 Meteo KDE contributors - 0.1.0-0.7.rc7
- Verre dépoli réglable, repli sûr, icône du sélecteur et carte épurée.
* Mon Dec 28 2026 Meteo KDE contributors - 0.1.0-0.6.rc6
- Jours en français, pictogrammes colorés, décimales configurables et durée du jour.
* Mon Dec 28 2026 Meteo KDE contributors - 0.1.0-0.5.rc5
- Corrige la largeur du texte de la page de configuration.
* Mon Dec 28 2026 Meteo KDE contributors - 0.1.0-0.4.rc4
- Corrige la génération de la spécification RPM sans modifier le widget.
* Mon Dec 28 2026 Meteo KDE contributors - 0.1.0-0.3.rc3
- Vérification explicite des paramètres et renforcement du contrôle graphique.
* Mon Dec 28 2026 Meteo KDE contributors - 0.1.0-0.2.rc2
- Corrige le conflit de propriété QML et distingue les licences.
* Mon Dec 28 2026 Meteo KDE contributors - 0.1.0-0.1.rc1
- Préversion initiale du plasmoïde météo autonome.
