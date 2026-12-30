import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC
import org.kde.kirigami as Kirigami
import "WeatherData.js" as Data
import "PortableClock.js" as Clock

PlasmoidItem {
    id: root
    readonly property bool english: i18n("en") !== "fr"
    Plasmoid.icon: Qt.resolvedUrl("../icons/mirivue-meteo.svg").toString()
    readonly property int backgroundMode: Plasmoid.configuration.backgroundMode
    readonly property Item wallpaperItem: {
        if (Plasmoid.formFactor !== PlasmaCore.Types.Planar || !Plasmoid.containment)
            return null
        var item=Plasmoid.containment.wallpaperGraphicsObject
        return item && typeof item.mapToItem==="function" ? item : null
    }
    readonly property bool glassReady: !!fullRepresentationItem && !!fullRepresentationItem.glassReady
    Plasmoid.backgroundHints: backgroundMode===1 || glassReady
        ? PlasmaCore.Types.NoBackground
        : backgroundMode===2 ? PlasmaCore.Types.DefaultBackground
        : PlasmaCore.Types.DefaultBackground | PlasmaCore.Types.ConfigurableBackground
    preferredRepresentation: Plasmoid.formFactor === PlasmaCore.Types.Planar ? fullRepresentation : compactRepresentation
    toolTipMainText: Plasmoid.configuration.place || i18n("Weather")
    toolTipSubText: provider.weather ? provider.weather.condition + " · " + root.temp(provider.weather.temperature) : provider.message
    property bool hourly: false
    property double dayClock: Date.now()
    readonly property bool zoneFallback: !!provider.timeZone
        && (!Clock.known(provider.timeZone) || !Clock.inRange(root.dayClock) || !Clock.inRange(root.dayClock + 7*86400000))
    readonly property int digits: Plasmoid.configuration.showDecimals ? 1 : 0
    readonly property var forecast: provider.weather
    function number(value,digits) { return value===null || value===undefined ? "—" : Number(value).toLocaleString(Qt.locale(),"f",digits) }
    function temp(value) { return value===null || value===undefined ? "—" : number(value,digits)+" °C" }
    function degree(value) { return value===null || value===undefined ? "—" : number(value,digits)+"°" }
    function iconUrl(code) { return /^[a-z_]{1,48}$/.test(code || "") && code!=="unknown" ? Qt.resolvedUrl("../icons/"+code+".svg") : "" }
    function age() {
        if(!provider.updated) return ""
        var n=Math.max(0,Math.floor((Date.now()-provider.updated)/60000))
        if(n<1) return i18n("Just now")
        if(n<60) return i18n("%1 min ago", n)
        return i18n("%1 h ago", Math.floor(n/60))
    }
    property string ageText: age()
    Connections { target:provider; function onUpdatedChanged() { root.ageText=root.age() } }
    Timer { interval:60000; repeat:true; running:true; onTriggered: { root.ageText=root.age(); root.dayClock=Date.now() } }
    WeatherModel {
        id:provider
        latitude:Plasmoid.configuration.latitude
        longitude:Plasmoid.configuration.longitude
        altitude:Plasmoid.configuration.altitude
        autoAltitude:Plasmoid.configuration.autoAltitude
        timeZone:Plasmoid.configuration.timeZone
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
        id:qaTimer; interval:500; repeat:true; property int phase:0; property var qaSettings:null; property int attempts:0
        onTriggered: {
            if(phase===0) {
                var object=settingsPage.createObject(root,{visible:false,demo:true})
                if(object) {
                    object.cfg_place="Essai"; object.cfg_latitude="45.68"; object.cfg_longitude="6.39"; object.cfg_altitude=340
                    object.cfg_showDetails=true; object.cfg_showTitle=false; object.cfg_showForecast=true; object.cfg_showDecimals=false; object.cfg_showDaylight=true; object.cfg_backgroundMode=2; object.cfg_blurStrength=55
                    if(object.cfg_place==="Essai" && object.cfg_latitude==="45.68" && object.cfg_longitude==="6.39" && object.cfg_altitude===340 && object.cfg_showDetails && !object.cfg_showTitle && object.cfg_showForecast && !object.cfg_showDecimals && object.cfg_showDaylight && object.cfg_backgroundMode===2 && object.cfg_blurStrength===55)
                        console.info("METEO_KDE_SMOKE configuration")
                    else console.error("METEO_KDE_SMOKE configuration échouée")
                    var percentOk = object.blurPercentageText === "55 %"
                    object.cfg_blurStrength=0
                    percentOk = percentOk && object.blurPercentageText === "0 %"
                    object.cfg_blurStrength=100
                    percentOk = percentOk && object.blurPercentageText === "100 %"
                    object.cfg_blurStrength=55
                    if (percentOk && object.blurPercentageText === "55 %") console.info("METEO_KDE_SMOKE blur percentage")
                    else console.error("METEO_KDE_SMOKE pourcentage échoué")
                    if(Data.daylightMinutes(new Date(2026,11,28).getTime(),"45.68") > 500 && Data.daylightMinutes(new Date(2026,11,28).getTime(),"45.68") < 560) console.info("METEO_KDE_SMOKE daylight")
                    object.cfg_showPanelIcon=false; object.cfg_showPanelPlace=true; object.cfg_showPanelTemperature=false
                    if(!object.cfg_showPanelIcon && object.cfg_showPanelPlace && !object.cfg_showPanelTemperature) console.info("METEO_KDE_SMOKE panel configuration")
                    else console.error("METEO_KDE_SMOKE panel configuration échouée")
                    object.cfg_showDecimals=true
                    if(object.cfg_showDecimals) {
                        Plasmoid.configuration.showDecimals=false
                        var rounded=root.degree(8.7)
                        Plasmoid.configuration.showDecimals=true
                        if(rounded==="9°" && root.degree(8.7)===(root.english?"8.7°":"8,7°")) console.info("METEO_KDE_SMOKE decimals")
                    }
                    if(object.searchButtonText===(root.english?"Search":"Rechercher") && object.panelTemperatureText===(root.english?"Temperature":"Température") && fullRepresentationItem && fullRepresentationItem.daylightTitle===(root.english?"Daylight duration":"Durée du jour") && fullRepresentationItem.dailyText===(root.english?"Daily":"Quotidienne") && fullRepresentationItem.hourlyText===(root.english?"Hourly":"Heure par heure") && root.forecast.condition===(root.english?"Cloudy":"Nuageux"))
                        console.info("METEO_PORTABLE_I18N",root.english?"en":"fr",root.forecast.condition,object.searchButtonText,object.panelTemperatureText)
                    else console.error("METEO_KDE_SMOKE traduction échouée",root.english,object.searchButtonText,object.panelTemperatureText,root.forecast.condition)
                    qaSettings=object; object.searchPlace("Albertville")
                } else console.error("METEO_KDE_SMOKE configuration impossible")
                if(fullRepresentationItem && (root.english?/^\d+ h \d{2} \(from \d{2}:\d{2} to \d{2}:\d{2}\)$/:/^\d+ h \d{2} \(de \d{2}:\d{2} à \d{2}:\d{2}\)$/).test(fullRepresentationItem.solarLabel) && fullRepresentationItem.solarFits)
                    console.info("METEO_KDE_SMOKE sunrise sunset",fullRepresentationItem.solarLabel)
                else console.error("METEO_KDE_SMOKE sunrise sunset échoué")
                provider.put("qa",{body:JSON.stringify(provider.demoPayload),expires:Date.now()+3600000,modified:"",updated:Date.now(),retry:0})
                if(provider.get("qa").body) console.info("METEO_KDE_SMOKE cache")
                root.hourly=true;phase=1
                var parisSpring=Clock.parts(Date.UTC(2026,2,29,1,0),"Europe/Paris")
                var parisAutumn=Clock.parts(Date.UTC(2026,9,25,1,0),"Europe/Paris")
                var reunion=Clock.parts(Date.UTC(2026,11,30,20,30),"Indian/Reunion")
                if(parisSpring.hour===3 && parisAutumn.hour===2 && reunion.day===31 && reunion.hour===0 && reunion.minute===30 && Clock.version().length>0)
                    console.info("METEO_PORTABLE_QML_TIMEZONES_OK",Clock.version())
                else console.error("METEO_PORTABLE_QML_TIMEZONES_FAIL")
                if(Plasmoid.icon.indexOf("/contents/icons/mirivue-meteo.svg")>=0)
                    console.info("METEO_PORTABLE_BRAND_OK")
            } else if(phase===1) {
                if(qaSettings && !qaSettings.locationSearching && qaSettings.locationResults.length>0) {
                    var found=qaSettings.locationResults[0]
                    qaSettings.selectPlace(found)
                    if(found.label.indexOf("Savoie")>=0 && qaSettings.cfg_place==="Albertville" && qaSettings.cfg_timeZone==="Europe/Paris" && !qaSettings.cfg_autoAltitude && qaSettings.cfg_altitude===346 && +qaSettings.cfg_latitude>45 && +qaSettings.cfg_longitude>6)
                        console.info("METEO_KDE_SMOKE location search and selection")
                    else console.error("METEO_KDE_SMOKE location search échoué")
                    attempts=0; qaSettings.searchPlace("Conflans"); phase=2
                } else if(++attempts>25) {
                    console.error("METEO_KDE_SMOKE location search échoué")
                    if(qaSettings) qaSettings.destroy()
                    qaSettings=null;phase=3
                }
            } else if(phase===2) {
                if(qaSettings && !qaSettings.locationSearching && qaSettings.locationResults.length>0) {
                    var found=qaSettings.locationResults[0]; qaSettings.selectPlace(found)
                    if(found.parent==="Albertville" && qaSettings.cfg_altitude===337 && qaSettings.cfg_place==="Conflans" && qaSettings.cfg_latitude==="45.6669" && qaSettings.cfg_longitude==="6.3978" && qaSettings.cfg_timeZone==="Europe/Paris")
                        console.info("METEO_KDE_SMOKE shared catalogue Conflans")
                    else console.error("METEO_KDE_SMOKE shared catalogue échoué")
                    attempts=0; qaSettings.searchPlace("Sainte-Clotilde"); phase=21
                } else if(++attempts>25) {
                    console.error("METEO_KDE_SMOKE shared catalogue échoué")
                    if(qaSettings) qaSettings.destroy()
                    qaSettings=null;phase=3
                }
            } else if(phase===21) {
                if(qaSettings && !qaSettings.locationSearching && qaSettings.locationResults.length>0) {
                    var found=qaSettings.locationResults[0]; qaSettings.selectPlace(found)
                    if(found.parent==="Saint-Denis" && qaSettings.cfg_place==="Sainte-Clotilde" && qaSettings.cfg_latitude==="-20.9043" && qaSettings.cfg_longitude==="55.4783" && qaSettings.cfg_altitude===133 && qaSettings.cfg_timeZone==="Indian/Reunion")
                        console.info("METEO_PORTABLE_SMOKE Sainte-Clotilde")
                    else console.error("METEO_KDE_SMOKE Sainte-Clotilde échoué")
                    qaSettings.destroy();qaSettings=null;phase=3
                } else if(++attempts>25) {
                    console.error("METEO_KDE_SMOKE Sainte-Clotilde échoué")
                    if(qaSettings) qaSettings.destroy()
                    qaSettings=null;phase=3
                }
            } else if(phase===3) {
                console.info("METEO_KDE_SMOKE hourly",root.forecast.hourly.length)
                if(Plasmoid.formFactor!==PlasmaCore.Types.Horizontal) { stop(); return }
                root.expanded=false
                Plasmoid.configuration.place="Conflans"
                Plasmoid.configuration.showDecimals=false
                phase=4
            } else if(phase>=4 && phase<=17) {
                // All seven non-empty combinations, with a layout turn after every change.
                var mode=Math.floor((phase-4)/2)+1
                if(phase%2===0) {
                    Plasmoid.configuration.showPanelIcon=!!(mode&1)
                    Plasmoid.configuration.showPanelPlace=!!(mode&2)
                    Plasmoid.configuration.showPanelTemperature=!!(mode&4)
                } else {
                    var mini=root.compactRepresentationItem
                    if(mini && mini.visible && mini.compactIconVisible===!!(mode&1)
                        && mini.compactPlaceVisible===!!(mode&2) && mini.compactTemperatureVisible===!!(mode&4)
                        && mini.compactPlaceText==="Conflans" && mini.compactTemperatureText===root.temp(root.forecast.temperature)
                        && mini.compactTextFits && mini.width>=mini.implicitWidth-1)
                        console.info("METEO_KDE_SMOKE compact combination",mode,mini.width,mini.height,mini.compactPlaceText,mini.compactTemperatureText)
                    else console.error("METEO_KDE_SMOKE compact échoué",mode,mini ? mini.width : -1,mini ? mini.implicitWidth : -1, mini ? mini.compactDiagnostics : "absent")
                }
                phase++
            } else if(phase===18) {
                Plasmoid.configuration.showPanelIcon=false
                Plasmoid.configuration.showPanelPlace=false
                Plasmoid.configuration.showPanelTemperature=false
                phase=19
            } else if(phase===19) {
                var min=root.compactRepresentationItem
                if(min && min.compactIconVisible && !min.compactPlaceVisible && !min.compactTemperatureVisible) console.info("METEO_KDE_SMOKE compact fallback")
                else console.error("METEO_KDE_SMOKE compact fallback échoué")
                Plasmoid.configuration.showPanelIcon=true
                Plasmoid.configuration.showPanelPlace=true
                Plasmoid.configuration.showPanelTemperature=true
                phase=20
            } else {
                console.info("METEO_KDE_SMOKE compact finished")
                stop()
            }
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
        id: compact
        readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
        // At least one item remains visible even if a manually edited configuration disables all three.
        readonly property bool panelIcon: Plasmoid.configuration.showPanelIcon ||
            (!Plasmoid.configuration.showPanelPlace && !Plasmoid.configuration.showPanelTemperature)
        readonly property bool panelPlace: Plasmoid.configuration.showPanelPlace
        readonly property bool panelTemperature: Plasmoid.configuration.showPanelTemperature
        readonly property bool compactIconVisible: panelWeatherIcon.visible
        readonly property bool compactPlaceVisible: panelLocation.visible
        readonly property bool compactTemperatureVisible: panelDegrees.visible
        readonly property string compactDiagnostics: [panelWeatherIcon.visible, panelLocation.visible, panelDegrees.visible, panelLocation.width, panelLocation.contentWidth, panelLocation.truncated, panelDegrees.width, panelDegrees.contentWidth, panelDegrees.truncated, panelLocation.text, panelDegrees.text].join("|")
        readonly property string compactPlaceText: panelLocation.text
        readonly property string compactTemperatureText: panelDegrees.text
        readonly property bool compactTextFits: (!panelPlace || (!panelLocation.truncated && panelLocation.contentWidth <= panelLocation.width+1))
            && (!panelTemperature || (!panelDegrees.truncated && panelDegrees.contentWidth <= panelDegrees.width+1))
        implicitWidth: Math.ceil(panelContent.implicitWidth)
        implicitHeight: Math.ceil(panelContent.implicitHeight)
        // Plasma uses these hints, not just the implicit size, to allocate a panel applet.
        Layout.minimumWidth: vertical ? 0 : implicitWidth
        Layout.preferredWidth: implicitWidth
        Layout.maximumWidth: vertical ? Infinity : implicitWidth
        Layout.minimumHeight: vertical ? implicitHeight : 0
        Layout.preferredHeight: implicitHeight
        Layout.maximumHeight: vertical ? implicitHeight : Infinity
        onClicked: root.expanded = !root.expanded
        Accessible.name: root.toolTipMainText + " · " + root.toolTipSubText
        Accessible.role: Accessible.Button
        GridLayout {
            id: panelContent
            columns: compact.vertical ? 1 : 3
            columnSpacing: Kirigami.Units.smallSpacing
            rowSpacing: Kirigami.Units.smallSpacing
            anchors.centerIn: parent
            width: Math.min(parent.width, Math.ceil(implicitWidth))
            height: Math.min(parent.height, Math.ceil(implicitHeight))
            WeatherIcon {
                id: panelWeatherIcon
                visible: compact.panelIcon
                extent: Math.max(1, Math.min(Kirigami.Units.iconSizes.medium,
                        compact.vertical ? (compact.width || Kirigami.Units.iconSizes.medium)
                                         : (compact.height || Kirigami.Units.iconSizes.medium)))
                symbol: root.forecast ? root.forecast.symbol : "unknown"
                Layout.preferredWidth: extent
                Layout.preferredHeight: extent
                Layout.alignment: Qt.AlignCenter
            }
            PC.Label {
                id: panelLocation
                visible: compact.panelPlace
                text: root.toolTipMainText
                elide: Text.ElideRight
                wrapMode: Text.NoWrap
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredWidth: Math.min(Math.ceil(implicitWidth)+2, Kirigami.Units.gridUnit * 12)
                Layout.alignment: Qt.AlignVCenter
                horizontalAlignment: compact.vertical ? Text.AlignHCenter : Text.AlignLeft
            }
            PC.Label {
                id: panelDegrees
                visible: compact.panelTemperature
                text: root.forecast ? (compact.vertical ? root.degree(root.forecast.temperature) : root.temp(root.forecast.temperature)) : "—"
                Layout.fillWidth: compact.vertical
                Layout.minimumWidth: compact.vertical ? 0 : Math.ceil(implicitWidth)+2
                Layout.preferredWidth: Math.ceil(implicitWidth)+2
                Layout.alignment: Qt.AlignVCenter
                horizontalAlignment: compact.vertical ? Text.AlignHCenter : Text.AlignLeft
            }
        }
    }
    component DetailRow: RowLayout {
        id: detailRow
        property string iconName
        property string title
        property string value
        property bool wrapValue: false
        readonly property bool valueFits: !titleLabel.truncated && !valueLabel.truncated && valueLabel.contentWidth <= valueLabel.width + 1 && valueLabel.contentHeight <= valueLabel.height + 1
        Layout.fillWidth:true
        spacing:Kirigami.Units.largeSpacing
        Image {
            id: detailIcon
            source: Qt.resolvedUrl("../icons/details/"+detailRow.iconName+".svg")
            fillMode: Image.PreserveAspectFit
            Layout.preferredWidth:Kirigami.Units.iconSizes.smallMedium
            Layout.preferredHeight:Kirigami.Units.iconSizes.smallMedium
            onStatusChanged: if(provider.demo && status===Image.Ready) console.info("METEO_KDE_SMOKE detail",detailRow.iconName)
            Component.onCompleted: if(provider.demo && status===Image.Ready) console.info("METEO_KDE_SMOKE detail",detailRow.iconName)
        }
        PC.Label { id: titleLabel; text:title; Layout.fillWidth:true;elide:Text.ElideRight }
        PC.Label {
            id: valueLabel
            text:value
            horizontalAlignment:Text.AlignRight
            wrapMode:detailRow.wrapValue ? Text.Wrap : Text.NoWrap
            Layout.maximumWidth:detailRow.wrapValue ? Math.max(1,detailRow.width-detailIcon.width-2*detailRow.spacing-titleLabel.implicitWidth) : implicitWidth
            Layout.minimumWidth:detailRow.wrapValue ? 0 : implicitWidth
        }
    }
    fullRepresentation: Item {
        id: cardWrapper
        readonly property bool glassReady: glass.ready
        readonly property string solarLabel: daylightRow.value
        readonly property string daylightTitle: daylightRow.title
        readonly property string dailyText: dailyButton.text
        readonly property string hourlyText: hourlyButton.text
        readonly property bool solarFits: daylightRow.valueFits
        readonly property int padding: glassReady ? Kirigami.Units.largeSpacing : 0
        Layout.minimumWidth: Kirigami.Units.gridUnit*18+2*padding
        Layout.preferredWidth: Kirigami.Units.gridUnit*25+2*padding
        Layout.minimumHeight: implicitHeight
        Layout.preferredHeight: implicitHeight
        implicitWidth: Kirigami.Units.gridUnit*25+2*padding
        implicitHeight: card.implicitHeight+2*padding
        FrostedBackground {
            id: glass
            anchors.fill: parent
            wallpaper: root.wallpaperItem
            requested: root.backgroundMode===2 && Plasmoid.formFactor===PlasmaCore.Types.Planar
            strength: Plasmoid.configuration.blurStrength / 100
            tintColor: Qt.rgba(Kirigami.Theme.backgroundColor.r,Kirigami.Theme.backgroundColor.g,Kirigami.Theme.backgroundColor.b,0.55)
            onReadyChanged: if(provider.demo && ready) console.info("METEO_KDE_SMOKE glass active",sampleRegion.width,sampleRegion.height)
        }
        ColumnLayout {
        id: card
        anchors.fill: parent
        anchors.margins: cardWrapper.padding
        Component.onCompleted: if(provider.demo) console.info("METEO_KDE_SMOKE view")
        spacing:Kirigami.Units.smallSpacing
        RowLayout {
            visible:Plasmoid.configuration.showTitle
            Layout.fillWidth:true
            PC.Label { text:Plasmoid.configuration.place||i18n("Weather");font.bold:true;Layout.fillWidth:true;elide:Text.ElideRight }
            PC.ToolButton { icon.name:"view-refresh"; text:i18n("Refresh"); display:QQC2.AbstractButton.IconOnly; enabled:!provider.busy;onClicked:provider.refresh(); Accessible.name:i18n("Refresh forecast") }
        }
        RowLayout {
            Layout.fillWidth:true;spacing:Kirigami.Units.largeSpacing
            WeatherIcon { extent:Kirigami.Units.iconSizes.huge; symbol:root.forecast?root.forecast.symbol:"unknown";Layout.alignment:Qt.AlignVCenter }
            ColumnLayout {
                Layout.fillWidth:true;spacing:0
                PC.Label { text:root.forecast?root.forecast.condition:i18n("Weather");font.pointSize:Kirigami.Theme.defaultFont.pointSize*1.35;Layout.fillWidth:true;wrapMode:Text.WordWrap }
                PC.Label { text:provider.message||root.ageText;opacity:.65;font.pointSize:Kirigami.Theme.smallFont.pointSize;Layout.fillWidth:true;wrapMode:Text.WordWrap }
            }
            ColumnLayout {
                spacing:0;Layout.alignment:Qt.AlignVCenter
                PC.Label { text:root.forecast?root.temp(root.forecast.temperature):"—";font.pointSize:Kirigami.Theme.defaultFont.pointSize*1.5;Layout.alignment:Qt.AlignRight }
                PC.Label {
                    text:root.forecast && root.forecast.daily.length?root.degree(root.forecast.daily[0].high)+" / "+root.degree(root.forecast.daily[0].low):""
                    opacity:.65;font.pointSize:Kirigami.Theme.smallFont.pointSize;Layout.alignment:Qt.AlignRight
                    HoverHandler { id: rangeHover }
                    QQC2.ToolTip.visible: rangeHover.hovered && !!root.forecast && root.forecast.daily.length>0 && !!root.forecast.daily[0].partial
                    QQC2.ToolTip.text: i18n("Minimum and maximum temperatures forecast for the rest of today.")
                }
            }
            PC.ToolButton { visible:!Plasmoid.configuration.showTitle;icon.name:"view-refresh";text:i18n("Refresh");display:QQC2.AbstractButton.IconOnly;enabled:!provider.busy;onClicked:provider.refresh(); Accessible.name:i18n("Refresh forecast") }
        }
        ColumnLayout {
            visible:Plasmoid.configuration.showDetails; Layout.fillWidth:true;spacing:Kirigami.Units.smallSpacing
            DetailRow { iconName:"pressure"; title:i18n("Atmospheric pressure"); value:root.forecast && root.forecast.pressure!==null?root.number(root.forecast.pressure,root.digits)+" hPa":"—" }
            DetailRow { iconName:"humidity"; title:i18n("Humidity"); value:root.forecast && root.forecast.humidity!==null?root.number(root.forecast.humidity,0)+" %":"—" }
            DetailRow { iconName:"wind"; title:i18n("Wind speed"); value:root.forecast && root.forecast.wind!==null?root.number(root.forecast.wind,root.digits)+" km/h"+(root.forecast.direction?" ("+root.forecast.direction+")":""):"—" }
        }
        DetailRow {
            id: daylightRow
            visible:Plasmoid.configuration.showDaylight
            iconName:"daylight"; title:i18n("Daylight duration"); wrapValue:true
            value:Data.daylightWithTimes(root.dayClock,Plasmoid.configuration.latitude,Plasmoid.configuration.longitude,provider.timeZone?provider.localParts:null,root.english)
            HoverHandler { id: sunHover }
            QQC2.ToolTip.visible:sunHover.hovered
            QQC2.ToolTip.text:i18n("Calculated sunrise and sunset in the selected location's time zone, or the computer's time zone if unknown, assuming an unobstructed horizon.")
        }
        PC.Label {
            visible:root.zoneFallback
            text:i18n("Time zone unavailable or out of date; using the computer's time zone.")
            wrapMode:Text.WordWrap; Layout.fillWidth:true; opacity:.8
        }
        ColumnLayout {
            visible:Plasmoid.configuration.showForecast
            Layout.fillWidth:true;spacing:Kirigami.Units.smallSpacing
            RowLayout {
                Layout.fillWidth:true;spacing:0
                PC.Button { id:dailyButton; text:i18n("Daily"); checkable:true;checked:!root.hourly;Layout.fillWidth:true;onClicked:root.hourly=false }
                PC.Button { id:hourlyButton; text:i18n("Hourly");checkable:true;checked:root.hourly;Layout.fillWidth:true;onClicked:root.hourly=true }
            }
            RowLayout {
                Layout.fillWidth:true;spacing:Kirigami.Units.smallSpacing
                Repeater {
                    model:root.forecast?(root.hourly?root.forecast.hourly:root.forecast.daily):[]
                    delegate:ColumnLayout {
                        required property var modelData
                        Layout.fillWidth:true;Layout.minimumWidth:0
                        spacing:0
                        HoverHandler { id: dayHover }
                        QQC2.ToolTip.visible: dayHover.hovered && !root.hourly && !!modelData.partial
                        QQC2.ToolTip.text: i18n("Today's minimum and maximum temperatures cover only the remaining hours.")
                        PC.Label { text:(root.hourly?Data.hourLabel(modelData.time,provider.timeZone?provider.localParts:null):Data.dayLabel(modelData.time,provider.timeZone?provider.localParts:null,root.english));Layout.fillWidth:true;horizontalAlignment:Text.AlignHCenter;elide:Text.ElideRight;font.pointSize:Kirigami.Theme.smallFont.pointSize }
                        WeatherIcon { extent:Kirigami.Units.iconSizes.medium;symbol:modelData.symbol;Layout.alignment:Qt.AlignHCenter }
                        PC.Label { text:root.degree(root.hourly?modelData.temperature:modelData.high);Layout.fillWidth:true;horizontalAlignment:Text.AlignHCenter }
                        PC.Label { visible:!root.hourly;text:root.degree(modelData.low);opacity:.65;font.pointSize:Kirigami.Theme.smallFont.pointSize;Layout.fillWidth:true;horizontalAlignment:Text.AlignHCenter }
                        PC.Label { visible:!root.hourly && Plasmoid.configuration.showDaylight; text:Data.daylightLabel(modelData.time,Plasmoid.configuration.latitude,provider.timeZone?provider.localParts:null); font.pointSize:Kirigami.Theme.smallFont.pointSize; opacity:.8; Layout.fillWidth:true; horizontalAlignment:Text.AlignHCenter }
                    }
                }
            }
            PC.Label { visible:!root.forecast; text:provider.message;wrapMode:Text.WordWrap;Layout.fillWidth:true;opacity:.7 }
        }
        }
    }
}
