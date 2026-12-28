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
    property alias cfg_backgroundMode: background.currentIndex
    property alias cfg_blurStrength: blurLevel.value
    readonly property string blurPercentageText: percentage.text
    QQC2.TextField { id: place; Kirigami.FormData.label: "Lieu :"; placeholderText: "Albertville"; maximumLength: 80 }
    QQC2.TextField { id: lat; Kirigami.FormData.label: "Latitude :"; placeholderText: "45,68"; maximumLength: 12; validator: DoubleValidator { bottom: -90; top: 90; decimals: 4; notation: DoubleValidator.StandardNotation } }
    QQC2.TextField { id: lon; Kirigami.FormData.label: "Longitude :"; placeholderText: "6,39"; maximumLength: 12; validator: DoubleValidator { bottom: -180; top: 180; decimals: 4; notation: DoubleValidator.StandardNotation } }
    QQC2.SpinBox { id: alt; Kirigami.FormData.label: "Altitude (m) :"; from: -400; to: 9000; editable: true }
    QQC2.CheckBox { id: title; text: "Afficher le nom du lieu" }
    QQC2.CheckBox { id: details; text: "Afficher pression, humidité et vent" }
    QQC2.CheckBox { id: forecast; text: "Afficher les prévisions" }
    QQC2.CheckBox { id: decimals; text: "Afficher les décimales" }
    QQC2.CheckBox { id: daylight; text: "Afficher la durée du jour" }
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
        text: "Données de l’Institut météorologique norvégien (<a href=\"https://api.met.no/weatherapi/locationforecast/2.0/documentation\">MET Norway</a>), sous licence <a href=\"https://creativecommons.org/licenses/by/4.0/\">CC BY 4.0</a>. Les données sont agrégées par jour ; la durée astronomique du jour est calculée localement."
        onLinkActivated: link => Qt.openUrlExternally(link)
        wrapMode: Text.Wrap
        Layout.preferredWidth: Kirigami.Units.gridUnit * 20
        Layout.fillWidth: true
    }
}
