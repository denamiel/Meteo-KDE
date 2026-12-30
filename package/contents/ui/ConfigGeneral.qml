import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import "PortableClock.js" as Clock
Kirigami.FormLayout {
    id: config
    property alias cfg_timeZone: zone.text
    property bool demo: false
    readonly property string searchButtonText: searchButton.text
    readonly property string panelTemperatureText: panelTemperature.text
    property alias cfg_autoAltitude: automaticAlt.checked
    property string locationMessage: ""
    PortableLocator {
        id: locator
        demo: config.demo
        onLocationReady: function(position) {
            config.selectPlace(position)
            config.locationMessage = position.accuracy >= 0 ? i18n("Location detected · estimated accuracy %1 m. Check before applying.", Math.round(position.accuracy)) : i18n("Location detected. Check before applying.")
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
    function searchPlace(text) { search.text=text; locator.search(text) }
    readonly property var locationResults: locator.results
    readonly property bool locationSearching: locator.searching
    RowLayout {
        Layout.fillWidth:true
        Kirigami.FormData.label: i18n("Search for a place:")
        QQC2.TextField {
            id: search; placeholderText:i18n("City, neighbourhood, postal code"); maximumLength:100; Layout.fillWidth:true
            onTextChanged: { locationMessage=""; locator.clearSearch() }
            onAccepted: if(text.trim().length>=2 && !locator.searching) locator.search(text)
        }
        QQC2.Button {id:searchButton;text:i18n("Search");enabled:search.text.trim().length>=2 && !locator.searching;onClicked:locator.search(search.text)}
    }
    RowLayout {
        Layout.fillWidth:true; visible: locator.results.length>0 && !locator.searching
        QQC2.ComboBox {id:matches;Layout.fillWidth:true;model:locator.results;textRole:"label";Accessible.name:i18n("Search results")}
        QQC2.Button {text:i18n("Select");enabled:matches.currentIndex>=0;onClicked:config.selectPlace(locator.results[matches.currentIndex])}
    }
    QQC2.Label { visible:locator.results.length>0; textFormat:Text.RichText; text:i18n("Places: <a href=\"https://open-meteo.com/en/docs/geocoding-api\">Open-Meteo</a> / <a href=\"https://www.geonames.org/\">GeoNames</a>"); onLinkActivated: link => Qt.openUrlExternally(link); Layout.fillWidth:true; wrapMode:Text.Wrap }
    QQC2.Label {visible:locator.searching || locator.searchMessage.length>0;text:locator.searching?i18n("Searching online…"):locator.searchMessage;wrapMode:Text.Wrap;Layout.fillWidth:true;Layout.preferredWidth:Kirigami.Units.gridUnit*20}
    QQC2.Button { text: locator.locating?i18n("Cancel location"):i18n("Locate me"); onClicked: { if(locator.locating) {locator.cancelLocation();locationMessage=i18n("Location cancelled.")} else {locationMessage=i18n("Locating via GeoClue…"); locator.locate()} } }
    QQC2.Label { text:i18n("Search sends the entered place name to Open-Meteo only when you request it. “Locate me” makes a one-time request to GeoClue. No continuous tracking. Selected coordinates are saved locally; weather forecasts are independent of the search service."); wrapMode:Text.Wrap; Layout.fillWidth:true; Layout.preferredWidth:Kirigami.Units.gridUnit*20 }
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
    QQC2.TextField { id: place; Kirigami.FormData.label: i18n("Place:"); placeholderText: "Albertville"; maximumLength: 80; onTextEdited: locator.cancelLocation() }
    QQC2.TextField { id: lat; Kirigami.FormData.label: i18n("Latitude:"); placeholderText: "45,68"; maximumLength: 12; onTextEdited: { config.cfg_timeZone=""; locator.cancelLocation() }
        validator: DoubleValidator { bottom: -90; top: 90; decimals: 4; notation: DoubleValidator.StandardNotation }
    }
    QQC2.TextField { id: lon; Kirigami.FormData.label: i18n("Longitude:"); placeholderText: "6,39"; maximumLength: 12; onTextEdited: { config.cfg_timeZone=""; locator.cancelLocation() }
        validator: DoubleValidator { bottom: -180; top: 180; decimals: 4; notation: DoubleValidator.StandardNotation }
    }
    QQC2.SpinBox { id: alt; Kirigami.FormData.label: i18n("Elevation (m):"); from: -400; to: 9000; editable: true; enabled: !automaticAlt.checked }
    QQC2.CheckBox { id: automaticAlt; text:i18n("Automatic elevation (MET Norway)") }
    QQC2.TextField { id:zone; Kirigami.FormData.label:i18n("Time zone:"); placeholderText:i18n("Computer (default)"); maximumLength:100; Layout.fillWidth:true }
    QQC2.Label {
        visible:zone.text.length>0 && (!Clock.known(zone.text) || !Clock.inRange(Date.now()+7*86400000))
        text:i18n("Time zone unavailable or out of date; using the computer's time zone.")
        wrapMode:Text.Wrap;Layout.fillWidth:true;Layout.preferredWidth:Kirigami.Units.gridUnit*20
    }
    QQC2.Label {
        text:i18n("IANA time zone data: %1. Keep the widget updated when time zone rules change.",Clock.version())
        opacity:.75;wrapMode:Text.Wrap;Layout.fillWidth:true;Layout.preferredWidth:Kirigami.Units.gridUnit*20
    }
    QQC2.CheckBox { id: title; text: i18n("Show place name") }
    QQC2.CheckBox { id: details; text: i18n("Show pressure, humidity and wind") }
    QQC2.CheckBox { id: forecast; text: i18n("Show forecasts") }
    QQC2.CheckBox { id: decimals; text: i18n("Show decimal places") }
    QQC2.CheckBox { id: daylight; text: i18n("Show daylight duration") }
    Kirigami.Separator { Kirigami.FormData.isSection: true; Kirigami.FormData.label: i18n("Panel") }
    QQC2.CheckBox { id: panelIcon; text: i18n("Weather icon"); checked: true; enabled: !checked || panelPlace.checked || panelTemperature.checked }
    QQC2.CheckBox { id: panelPlace; text: i18n("Place name"); checked: true; enabled: !checked || panelIcon.checked || panelTemperature.checked }
    QQC2.CheckBox { id: panelTemperature; text: i18n("Temperature"); checked: true; enabled: !checked || panelIcon.checked || panelPlace.checked }
    QQC2.ComboBox { id: background; Kirigami.FormData.label: i18n("Widget background:"); model: [i18n("Plasma background"), i18n("No background"), i18n("Frosted glass")] }
    RowLayout {
        Kirigami.FormData.label: i18n("Blur level:")
        visible: background.currentIndex === 2
        Layout.fillWidth: true
        QQC2.Slider {
            id: blurLevel
            from: 0; to: 100; stepSize: 5
            snapMode: QQC2.Slider.SnapAlways
            Layout.fillWidth: true
            Accessible.name: i18n("Blur level")
        }
        QQC2.Label {
            id: percentage
            text: Math.round(blurLevel.value) + " %"
            Layout.minimumWidth: Kirigami.Units.gridUnit * 3
            horizontalAlignment: Text.AlignRight
        }
    }
    QQC2.Label { visible:background.currentIndex===2; text:i18n("Frosted glass blurs only the desktop wallpaper behind the widget. If the graphics effect is unavailable, the Plasma background is used."); wrapMode:Text.Wrap; Layout.preferredWidth:Kirigami.Units.gridUnit*20; Layout.fillWidth:true }
    QQC2.Label { text: i18n("The entered coordinates are sent to MET Norway. An approximate town centre is sufficient."); wrapMode: Text.Wrap; Layout.preferredWidth: Kirigami.Units.gridUnit * 20; Layout.fillWidth: true }
    QQC2.Label {
        Kirigami.FormData.label: i18n("Forecast source:")
        textFormat: Text.RichText
        text: i18n("Forecasts from the Norwegian Meteorological Institute (<a href=\"https://api.met.no/weatherapi/locationforecast/2.0/documentation\">MET Norway</a>), licensed under <a href=\"https://creativecommons.org/licenses/by/4.0/\">CC BY 4.0</a>. Daily forecasts are aggregated; daylight duration is calculated locally. Place search: <a href=\"https://open-meteo.com/en/docs/geocoding-api\">Open-Meteo</a> / <a href=\"https://www.geonames.org/\">GeoNames</a> (CC BY 4.0, non-commercial service).")
        onLinkActivated: link => Qt.openUrlExternally(link)
        wrapMode: Text.Wrap
        Layout.preferredWidth: Kirigami.Units.gridUnit * 20
        Layout.fillWidth: true
    }
}
