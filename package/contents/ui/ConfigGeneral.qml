import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.denamiel.meteolocation 1.0
Kirigami.FormLayout {
    id: config
    property string cfg_timeZone: ""
    property alias cfg_autoAltitude: automaticAlt.checked
    property string locationMessage: ""
    LocationBackend {
        id: locator
        world: Qt.resolvedUrl("../locations/places.tsv.gz")
        onLocationReady: function(position) {
            config.selectPlace(position)
            config.locationMessage = position.accuracy >= 0 ? "Position détectée · précision estimée " + Math.round(position.accuracy) + " m. Vérifie avant d’appliquer." : "Position détectée. Vérifie avant d’appliquer."
        }
        onLocationFailed: function(message) { config.locationMessage = message }
    }
    function selectPlace(row) {
        if(!row || !row.name) return
        locator.cancelLocation()
        place.text = row.name
        lat.text = row.lat; lon.text = row.lon
        automaticAlt.checked = !row.altitudeKnown
        if(row.altitudeKnown) alt.value = row.altitude
        cfg_timeZone=row.timeZone || ""
    }
    function searchPlace(text) { search.text=text; searchDelay.stop(); locator.search(text) }
    readonly property var locationResults: locator.results
    readonly property bool locationSearching: locator.searching
    Timer { id: searchDelay; interval: 300; onTriggered: locator.search(search.text) }
    QQC2.TextField {
        id: search; Kirigami.FormData.label: "Rechercher un lieu :"; placeholderText: "Ville, quartier, département ou code INSEE"; maximumLength:100; Layout.fillWidth:true
        onTextChanged: { locationMessage=""; searchDelay.restart() }
    }
    RowLayout {
        Layout.fillWidth:true; visible: search.text.trim().length >= 2 && locator.results.length > 0 && !locator.searching && !searchDelay.running
        QQC2.ComboBox { id: matches; Layout.fillWidth:true; model: locator.results; textRole: "label"; Accessible.name: "Résultats de la recherche" }
        QQC2.Button { text:"Choisir"; enabled:matches.currentIndex>=0; onClicked: config.selectPlace(locator.results[matches.currentIndex]) }
    }
    QQC2.Label { visible: searchDelay.running || locator.searching || locator.searchMessage.length>0; text:searchDelay.running || locator.searching ? "Recherche hors ligne…" : locator.searchMessage; wrapMode:Text.Wrap; Layout.fillWidth:true; Layout.preferredWidth:Kirigami.Units.gridUnit*20 }
    QQC2.Button { text: locator.locating?"Annuler la localisation":"Me localiser"; onClicked: { if(locator.locating) {locator.cancelLocation();locationMessage="Localisation annulée."} else {locationMessage="Recherche via GeoClue…"; locator.locate()} } }
    QQC2.Label { text:"La recherche de ville est hors ligne. « Me localiser » sollicite ponctuellement GeoClue, qui peut utiliser le réseau selon sa configuration. Aucun suivi permanent. Les coordonnées ne sont utilisées pour les prévisions qu’après application des réglages."; wrapMode:Text.Wrap; Layout.fillWidth:true; Layout.preferredWidth:Kirigami.Units.gridUnit*20 }
    QQC2.Label { visible: locationMessage.length>0; text: locationMessage; wrapMode:Text.Wrap; Layout.fillWidth:true; Layout.preferredWidth:Kirigami.Units.gridUnit*20 }
    property alias cfg_place: place.text
    property alias cfg_latitude: lat.text
    property alias cfg_longitude: lon.text
    property alias cfg_altitude: alt.value
    property alias cfg_showDetails: details.checked
    property alias cfg_showTitle: title.checked
    property alias cfg_showForecast: forecast.checked
    property alias cfg_showDecimals: decimals.checked
    property alias cfg_showDaylight: daylight.checked
    property alias cfg_showPanelIcon: panelIcon.checked
    property alias cfg_showPanelPlace: panelPlace.checked
    property alias cfg_showPanelTemperature: panelTemperature.checked
    property alias cfg_backgroundMode: background.currentIndex
    property alias cfg_blurStrength: blurLevel.value
    readonly property string blurPercentageText: percentage.text
    QQC2.TextField { id: place; Kirigami.FormData.label: "Lieu :"; placeholderText: "Albertville"; maximumLength: 80; onTextEdited: locator.cancelLocation() }
    QQC2.TextField { id: lat; Kirigami.FormData.label: "Latitude :"; placeholderText: "45,68"; maximumLength: 12; onTextEdited: { config.cfg_timeZone=""; locator.cancelLocation() }
        validator: DoubleValidator { bottom: -90; top: 90; decimals: 4; notation: DoubleValidator.StandardNotation }
    }
    QQC2.TextField { id: lon; Kirigami.FormData.label: "Longitude :"; placeholderText: "6,39"; maximumLength: 12; onTextEdited: { config.cfg_timeZone=""; locator.cancelLocation() }
        validator: DoubleValidator { bottom: -180; top: 180; decimals: 4; notation: DoubleValidator.StandardNotation }
    }
    QQC2.SpinBox { id: alt; Kirigami.FormData.label: "Altitude (m) :"; from: -400; to: 9000; editable: true; enabled: !automaticAlt.checked }
    QQC2.CheckBox { id: automaticAlt; text:"Altitude automatique (MET Norway)" }
    QQC2.Label { Kirigami.FormData.label:"Fuseau horaire :"; text:config.cfg_timeZone || "Ordinateur"; wrapMode:Text.Wrap; Layout.fillWidth:true; Layout.preferredWidth:Kirigami.Units.gridUnit*20 }
    QQC2.CheckBox { id: title; text: "Afficher le nom du lieu" }
    QQC2.CheckBox { id: details; text: "Afficher pression, humidité et vent" }
    QQC2.CheckBox { id: forecast; text: "Afficher les prévisions" }
    QQC2.CheckBox { id: decimals; text: "Afficher les décimales" }
    QQC2.CheckBox { id: daylight; text: "Afficher la durée du jour" }
    Kirigami.Separator { Kirigami.FormData.isSection: true; Kirigami.FormData.label: "Barre des tâches" }
    QQC2.CheckBox { id: panelIcon; text: "Icône météo"; checked: true; enabled: !checked || panelPlace.checked || panelTemperature.checked }
    QQC2.CheckBox { id: panelPlace; text: "Nom du lieu"; checked: true; enabled: !checked || panelIcon.checked || panelTemperature.checked }
    QQC2.CheckBox { id: panelTemperature; text: "Température"; checked: true; enabled: !checked || panelIcon.checked || panelPlace.checked }
    QQC2.ComboBox { id: background; Kirigami.FormData.label: "Fond du widget :"; model: ["Fond Plasma", "Aucun fond", "Verre dépoli"] }
    RowLayout {
        Kirigami.FormData.label: "Intensité du flou :"
        visible: background.currentIndex === 2
        Layout.fillWidth: true
        QQC2.Slider {
            id: blurLevel
            from: 0; to: 100; stepSize: 5
            snapMode: QQC2.Slider.SnapAlways
            Layout.fillWidth: true
            Accessible.name: "Intensité du flou"
        }
        QQC2.Label {
            id: percentage
            text: Math.round(blurLevel.value) + " %"
            Layout.minimumWidth: Kirigami.Units.gridUnit * 3
            horizontalAlignment: Text.AlignRight
        }
    }
    QQC2.Label { visible:background.currentIndex===2; text:"Le verre dépoli floute uniquement le papier peint situé derrière le widget sur le bureau. Si l’effet graphique est indisponible, le fond Plasma reste utilisé."; wrapMode:Text.Wrap; Layout.preferredWidth:Kirigami.Units.gridUnit*20; Layout.fillWidth:true }
    QQC2.Label { text: "Les coordonnées saisies sont envoyées à MET Norway. Le centre approximatif d’une commune suffit."; wrapMode: Text.Wrap; Layout.preferredWidth: Kirigami.Units.gridUnit * 20; Layout.fillWidth: true }
    QQC2.Label {
        Kirigami.FormData.label: "Source des prévisions :"
        textFormat: Text.RichText
        text: "Données de l’Institut météorologique norvégien (<a href=\"https://api.met.no/weatherapi/locationforecast/2.0/documentation\">MET Norway</a>), sous licence <a href=\"https://creativecommons.org/licenses/by/4.0/\">CC BY 4.0</a>. Les données sont agrégées par jour ; la durée astronomique du jour est calculée localement. Recherche de lieux : <a href=\"https://www.geonames.org/\">GeoNames</a> (CC BY 4.0) et <a href=\"https://geo.api.gouv.fr/decoupage-administratif\">API Géo</a> (Licence Ouverte 2.0)."
        onLinkActivated: link => Qt.openUrlExternally(link)
        wrapMode: Text.Wrap
        Layout.preferredWidth: Kirigami.Units.gridUnit * 20
        Layout.fillWidth: true
    }
}
