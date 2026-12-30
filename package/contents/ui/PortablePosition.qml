import QtQuick
import QtPositioning
Item {
    id: location
    signal ready(var position)
    signal failed(string message)
    property bool pending: false
    function locate() {pending=true; if(!source.valid){finish(i18n("Location service unavailable."));return} deadline.restart();source.update(15000)}
    function finish(message) {if(!pending)return;pending=false;deadline.stop();source.stop();failed(message)}
    PositionSource {
        id: source
        name: "geoclue2"
        active: false
        PluginParameter { name: "desktopId"; value: "org.denamiel.meteo-location" }
        onPositionChanged: {
            if(!location.pending || !position.latitudeValid || !position.longitudeValid) return
            var age=Math.abs(Date.now()-position.timestamp.getTime())
            if(!isFinite(age)||age>300000) return
            location.pending=false;deadline.stop();stop()
            location.ready({name:i18n("Detected location"),lat:position.coordinate.latitude.toFixed(4),lon:position.coordinate.longitude.toFixed(4),altitude:0,altitudeKnown:false,timeZone:"",accuracy:position.horizontalAccuracyValid?position.horizontalAccuracy:-1})
        }
        onSourceErrorChanged: if(sourceError!==PositionSource.NoError) location.finish(i18n("Location denied or unavailable."))
    }
    Timer {id:deadline;interval:17000;onTriggered:location.finish(i18n("Location request timed out."))}
}
