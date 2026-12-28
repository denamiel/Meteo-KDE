import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
Kirigami.FormLayout {
    property alias cfg_place: place.text
    property alias cfg_latitude: lat.text
    property alias cfg_longitude: lon.text
    property alias cfg_altitude: alt.value
    property alias cfg_showDetails: details.checked
    property alias cfg_showTitle: title.checked
    property alias cfg_showForecast: forecast.checked
    property alias cfg_showDecimals: decimals.checked
    property alias cfg_showDaylight: daylight.checked
    QQC2.TextField { id: place; Kirigami.FormData.label: "Lieu :"; placeholderText: "Albertville"; maximumLength: 80 }
    QQC2.TextField { id: lat; Kirigami.FormData.label: "Latitude :"; placeholderText: "45,68"; maximumLength: 12; validator: DoubleValidator { bottom: -90; top: 90; decimals: 4; notation: DoubleValidator.StandardNotation } }
    QQC2.TextField { id: lon; Kirigami.FormData.label: "Longitude :"; placeholderText: "6,39"; maximumLength: 12; validator: DoubleValidator { bottom: -180; top: 180; decimals: 4; notation: DoubleValidator.StandardNotation } }
    QQC2.SpinBox { id: alt; Kirigami.FormData.label: "Altitude (m) :"; from: -400; to: 9000; editable: true }
    QQC2.CheckBox { id: title; text: "Afficher le nom du lieu" }
    QQC2.CheckBox { id: details; text: "Afficher pression, humidité et vent" }
    QQC2.CheckBox { id: forecast; text: "Afficher les prévisions" }
    QQC2.CheckBox { id: decimals; text: "Afficher les décimales" }
    QQC2.CheckBox { id: daylight; text: "Afficher la durée du jour" }
    QQC2.Label { text: "Les coordonnées saisies sont envoyées à MET Norway. Le centre approximatif d’une commune suffit. Le fond se règle dans les options natives de Plasma."; wrapMode: Text.Wrap; Layout.preferredWidth: Kirigami.Units.gridUnit * 20; Layout.fillWidth: true }
}
