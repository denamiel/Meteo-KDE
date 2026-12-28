import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC
import org.kde.kirigami as Kirigami
import "WeatherData.js" as Data

PlasmoidItem {
    id: root
    Plasmoid.icon: "weather-partly-cloudy"
    Plasmoid.backgroundHints: PlasmaCore.Types.DefaultBackground | PlasmaCore.Types.ConfigurableBackground
    preferredRepresentation: Plasmoid.formFactor === PlasmaCore.Types.Planar ? fullRepresentation : compactRepresentation
    toolTipMainText: Plasmoid.configuration.place || "Météo"
    toolTipSubText: provider.weather ? provider.weather.condition + " · " + root.temp(provider.weather.temperature) : provider.message
    property bool hourly: false
    readonly property var forecast: provider.weather
    function number(value,digits) { return value===null || value===undefined ? "—" : Number(value).toLocaleString(Qt.locale("fr_FR"),"f",digits) }
    function temp(value) { return value===null || value===undefined ? "—" : number(value,1)+" °C" }
    function degree(value) { return value===null || value===undefined ? "—" : number(value,1)+"°" }
    function iconUrl(code) { return /^[a-z_]{1,48}$/.test(code || "") && code!=="unknown" ? Qt.resolvedUrl("../icons/"+code+".svg") : "" }
    function age() {
        if(!provider.updated) return ""
        var n=Math.max(0,Math.floor((Date.now()-provider.updated)/60000))
        if(n<1) return "À l’instant"
        if(n<60) return "Il y a "+n+" min"
        return "Il y a "+Math.floor(n/60)+" h"
    }
    property string ageText: age()
    Connections { target:provider; function onUpdatedChanged() { root.ageText=root.age() } }
    Timer { interval:60000; repeat:true; running:true; onTriggered:root.ageText=root.age() }
    WeatherModel {
        id:provider
        latitude:Plasmoid.configuration.latitude
        longitude:Plasmoid.configuration.longitude
        altitude:Plasmoid.configuration.altitude
        demo:Plasmoid.configuration.demoMode
        demoPayload:demo ? Data.fixture(Date.now()) : null
        onWeatherChanged: if(demo && weather) {
            console.info("METEO_KDE_SMOKE model",weather.daily.length,weather.hourly.length)
            root.expanded=true
            if(!qaTimer.running) qaTimer.start()
        }
    }
    onExpandedChanged: if(root.expanded && !provider.demo) provider.refresh()
    Component { id: settingsPage; ConfigGeneral {} }
    Timer {
        id:qaTimer; interval:500; repeat:true; property int phase:0
        onTriggered: {
            if(phase===0) {
                var object=settingsPage.createObject(root,{visible:false})
                if(object) {
                    object.cfg_place="Essai"; object.cfg_latitude="45.68"; object.cfg_longitude="6.39"; object.cfg_altitude=340
                    object.cfg_showDetails=true; object.cfg_showTitle=false; object.cfg_showForecast=true
                    if(object.cfg_place==="Essai" && object.cfg_latitude==="45.68" && object.cfg_longitude==="6.39" && object.cfg_altitude===340 && object.cfg_showDetails && !object.cfg_showTitle && object.cfg_showForecast)
                        console.info("METEO_KDE_SMOKE configuration")
                    else console.error("METEO_KDE_SMOKE configuration échouée")
                    object.destroy()
                } else console.error("METEO_KDE_SMOKE configuration impossible")
                provider.put("qa",{body:JSON.stringify(provider.demoPayload),expires:Date.now()+3600000,modified:"",updated:Date.now(),retry:0})
                if(provider.get("qa").body) console.info("METEO_KDE_SMOKE cache")
                root.hourly=true;phase=1
            } else { console.info("METEO_KDE_SMOKE hourly",root.forecast.hourly.length);stop() }
        }
    }
    component WeatherIcon: Item {
        id: iconItem
        property string symbol: "unknown"
        property int extent: Kirigami.Units.iconSizes.medium
        implicitWidth:extent;implicitHeight:extent
        Image { id: img; anchors.fill:parent; fillMode:Image.PreserveAspectFit; source:root.iconUrl(iconItem.symbol); sourceSize.width:iconItem.extent; sourceSize.height:iconItem.extent; visible:status===Image.Ready }
        Kirigami.Icon { anchors.fill:parent; source:"weather-none-available"; visible:!img.visible }
    }
    compactRepresentation: MouseArea {
        implicitWidth: Kirigami.Units.gridUnit * 4
        implicitHeight: Kirigami.Units.gridUnit * 2
        onClicked:root.expanded=!root.expanded
        Accessible.name:root.toolTipSubText
        Accessible.role:Accessible.Button
        RowLayout {
            anchors.fill:parent;spacing:Kirigami.Units.smallSpacing
            WeatherIcon { extent:Math.max(Kirigami.Units.iconSizes.small,Math.min(parent.height,Kirigami.Units.iconSizes.medium));symbol:root.forecast?root.forecast.symbol:"unknown";Layout.alignment:Qt.AlignVCenter }
            PC.Label { visible:parent.width>Kirigami.Units.gridUnit*2; text:root.forecast?root.degree(root.forecast.temperature):"—";Layout.fillWidth:true;elide:Text.ElideRight }
        }
    }
    component DetailRow: RowLayout {
        property string iconName
        property string title
        property string value
        Layout.fillWidth:true
        spacing:Kirigami.Units.largeSpacing
        Kirigami.Icon { source:iconName;Layout.preferredWidth:Kirigami.Units.iconSizes.smallMedium;Layout.preferredHeight:Kirigami.Units.iconSizes.smallMedium; opacity:.8 }
        PC.Label { text:title; Layout.fillWidth:true;elide:Text.ElideRight }
        PC.Label { text:value;horizontalAlignment:Text.AlignRight }
    }
    fullRepresentation: ColumnLayout {
        id: card
        Component.onCompleted: if(provider.demo) console.info("METEO_KDE_SMOKE view")
        spacing:Kirigami.Units.smallSpacing
        Layout.minimumWidth: Kirigami.Units.gridUnit*18
        Layout.preferredWidth: Kirigami.Units.gridUnit*25
        Layout.minimumHeight: implicitHeight
        Layout.preferredHeight:implicitHeight
        RowLayout {
            visible:Plasmoid.configuration.showTitle
            Layout.fillWidth:true
            PC.Label { text:Plasmoid.configuration.place||"Météo";font.bold:true;Layout.fillWidth:true;elide:Text.ElideRight }
            PC.ToolButton { icon.name:"view-refresh"; text:"Actualiser"; display:QQC2.AbstractButton.IconOnly; enabled:!provider.busy;onClicked:provider.refresh(); Accessible.name:"Actualiser les prévisions" }
        }
        RowLayout {
            Layout.fillWidth:true;spacing:Kirigami.Units.largeSpacing
            WeatherIcon { extent:Kirigami.Units.iconSizes.huge; symbol:root.forecast?root.forecast.symbol:"unknown";Layout.alignment:Qt.AlignVCenter }
            ColumnLayout {
                Layout.fillWidth:true;spacing:0
                PC.Label { text:root.forecast?root.forecast.condition:"Météo";font.pointSize:Kirigami.Theme.defaultFont.pointSize*1.35;Layout.fillWidth:true;wrapMode:Text.WordWrap }
                PC.Label { text:provider.message||root.ageText;opacity:.65;font.pointSize:Kirigami.Theme.smallFont.pointSize;Layout.fillWidth:true;wrapMode:Text.WordWrap }
            }
            ColumnLayout {
                spacing:0;Layout.alignment:Qt.AlignVCenter
                PC.Label { text:root.forecast?root.temp(root.forecast.temperature):"—";font.pointSize:Kirigami.Theme.defaultFont.pointSize*1.5;Layout.alignment:Qt.AlignRight }
                PC.Label { text:root.forecast && root.forecast.daily.length?root.degree(root.forecast.daily[0].high)+" / "+root.degree(root.forecast.daily[0].low):"";opacity:.65;font.pointSize:Kirigami.Theme.smallFont.pointSize;Layout.alignment:Qt.AlignRight }
            }
        }
        ColumnLayout {
            visible:Plasmoid.configuration.showDetails; Layout.fillWidth:true;spacing:Kirigami.Units.smallSpacing
            DetailRow { iconName:"measure"; title:"Pression atmosphérique"; value:root.forecast && root.forecast.pressure!==null?root.number(root.forecast.pressure,1)+" hPa":"—" }
            DetailRow { iconName:"weather-showers"; title:"Humidité"; value:root.forecast && root.forecast.humidity!==null?root.number(root.forecast.humidity,0)+" %":"—" }
            DetailRow { iconName:"weather-windy"; title:"Vitesse du vent"; value:root.forecast && root.forecast.wind!==null?root.number(root.forecast.wind,1)+" km/h"+(root.forecast.direction?" ("+root.forecast.direction+")":""):"—" }
        }
        ColumnLayout {
            visible:Plasmoid.configuration.showForecast
            Layout.fillWidth:true;spacing:Kirigami.Units.smallSpacing
            RowLayout {
                Layout.fillWidth:true
                PC.Label { text:"Prévisions"; Layout.fillWidth:true }
                PC.ToolButton { visible:!Plasmoid.configuration.showTitle;icon.name:"view-refresh";text:"Actualiser";display:QQC2.AbstractButton.IconOnly;enabled:!provider.busy;onClicked:provider.refresh() }
            }
            RowLayout {
                Layout.fillWidth:true;spacing:0
                PC.Button { text:"Quotidienne"; checkable:true;checked:!root.hourly;Layout.fillWidth:true;onClicked:root.hourly=false }
                PC.Button { text:"Heure par heure";checkable:true;checked:root.hourly;Layout.fillWidth:true;onClicked:root.hourly=true }
            }
            RowLayout {
                Layout.fillWidth:true;spacing:Kirigami.Units.smallSpacing
                Repeater {
                    model:root.forecast?(root.hourly?root.forecast.hourly:root.forecast.daily):[]
                    delegate:ColumnLayout {
                        required property var modelData
                        Layout.fillWidth:true;Layout.minimumWidth:0
                        spacing:0
                        PC.Label { text:Qt.formatDateTime(new Date(modelData.time),root.hourly?"hh:mm":"ddd");Layout.fillWidth:true;horizontalAlignment:Text.AlignHCenter;elide:Text.ElideRight;font.pointSize:Kirigami.Theme.smallFont.pointSize }
                        WeatherIcon { extent:Kirigami.Units.iconSizes.medium;symbol:modelData.symbol;Layout.alignment:Qt.AlignHCenter }
                        PC.Label { text:root.degree(root.hourly?modelData.temperature:modelData.high);Layout.fillWidth:true;horizontalAlignment:Text.AlignHCenter }
                        PC.Label { visible:!root.hourly;text:root.degree(modelData.low);opacity:.65;font.pointSize:Kirigami.Theme.smallFont.pointSize;Layout.fillWidth:true;horizontalAlignment:Text.AlignHCenter }
                    }
                }
            }
            PC.Label { visible:!root.forecast; text:provider.message;wrapMode:Text.WordWrap;Layout.fillWidth:true;opacity:.7 }
        }
        PC.Label { text:"Prévisions : MET Norway (met.no)";opacity:.6;font.pointSize:Kirigami.Theme.smallFont.pointSize;Layout.fillWidth:true;horizontalAlignment:Text.AlignHCenter;wrapMode:Text.WordWrap }
    }
}
