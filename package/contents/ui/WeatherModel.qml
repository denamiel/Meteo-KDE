import QtQuick
import QtQuick.LocalStorage as Storage
import "PortableClock.js" as Clock
import "WeatherData.js" as Data

Item {
    id: provider
    readonly property bool english: i18n("en") !== "fr"
    property string latitude: "45.68"
    property string longitude: "6.39"
    property int altitude: 340
    property bool autoAltitude: false
    property string timeZone: ""
    function localParts(ms) {
        var now=Date.now()
        return Clock.inRange(now) && Clock.inRange(now+7*86400000) ? Clock.parts(ms,timeZone) : {}
    }
    property var weather: null
    property bool busy: false
    property string message: i18n("Loading…")
    property bool stale: false
    property real updated: 0
    property real validUntil: 0
    property var request: null
    property string requestKey: ""
    property int generation: 0
    property bool initialized: false
    property bool demo: false
    property var demoPayload: null
    visible: false
    function database() {
        var db=Storage.LocalStorage.openDatabaseSync("MeteoKDE", "1.0", "Cache des prévisions MET Norway", 1024*1024)
        db.transaction(function(tx) { tx.executeSql("CREATE TABLE IF NOT EXISTS forecasts (key TEXT PRIMARY KEY, body TEXT, expires REAL, modified TEXT, updated REAL, retry REAL)") })
        return db
    }
    function get(key) {
        try {
            var db=database(), entry=null
            db.readTransaction(function(tx) {
                var result=tx.executeSql("SELECT * FROM forecasts WHERE key=?",[key])
                if (result.rows.length) { var r=result.rows.item(0); entry={body:r.body,expires:r.expires,modified:r.modified,updated:r.updated,retry:r.retry} }
            })
            return entry || Data.memoryCache[key] || null
        } catch(e) { return Data.memoryCache[key] || null }
    }
    function put(key,e) {
        Data.memoryCache[key]=e
        var keys=Object.keys(Data.memoryCache)
        if(keys.length>8) delete Data.memoryCache[keys[0]]
        try { database().transaction(function(tx) {
            tx.executeSql("INSERT OR REPLACE INTO forecasts VALUES (?, ?, ?, ?, ?, ?)",[key,e.body,e.expires,e.modified,e.updated,e.retry])
            tx.executeSql("DELETE FROM forecasts WHERE key NOT IN (SELECT key FROM forecasts ORDER BY MAX(updated,retry) DESC LIMIT 8)")
        }); } catch(err) { console.warn("Météo KDE : cache indisponible") }
    }
    function apply(entry, now) {
        if (!entry || !entry.body) { weather=null; updated=0; return false }
        try {
            weather=Data.model(JSON.parse(entry.body),now,provider.timeZone?provider.localParts:null,provider.english)
            updated=entry.updated; validUntil=entry.expires; stale=now>=entry.expires
            return true
        } catch(e) { weather=null; updated=0; return false }
    }
    function cancel() {
        generation++
        if(request) { delete Data.inFlight[requestKey]; var old=request; request=null; old.abort() }
        deadline.stop(); busy=false
    }
    function locationChanged() {
        if (!initialized) return
        cancel(); weather=null; updated=0; stale=false; message=i18n("Loading…"); debounce.restart()
    }
    onLatitudeChanged: locationChanged()
    onLongitudeChanged: locationChanged()
    onAltitudeChanged: locationChanged()
    onAutoAltitudeChanged: locationChanged()
    onTimeZoneChanged: locationChanged()
    function refresh() {
        if (demo) { if(demoPayload) { weather=Data.model(demoPayload,Date.now(),provider.timeZone?provider.localParts:null,provider.english);updated=Date.now();stale=false;message="" }; return }
        var key=Data.coordinates(latitude,longitude,altitude,autoAltitude)
        if(!key) { weather=null; message=i18n("Invalid coordinates");return }
        if(busy) return
        var now=Date.now(), entry=get(key)
        var cached=apply(entry,now)
        if(entry && cached && now<entry.expires) { message="";return }
        if(entry && now<entry.retry) { message=cached?i18n("Last available forecast"):i18n("Weather temporarily unavailable");return }
        if(busy || Data.inFlight[key]) return
        busy=true; message=cached?i18n("Refreshing…"):i18n("Loading…")
        var original=entry || {body:"",expires:0,modified:"",updated:0,retry:0}
        var seq=++generation, xhr=new XMLHttpRequest(); request=xhr; requestKey=key; Data.inFlight[key]=true
        xhr.onreadystatechange=function() {
            if(xhr.readyState!==XMLHttpRequest.DONE || seq!==generation) return
            deadline.stop();request=null;delete Data.inFlight[key];busy=false
            var at=Date.now(), status=xhr.status
            if(status===304 && original.body) {
                original.expires=Data.expiry(xhr.getResponseHeader("Expires"),at); original.updated=at;original.retry=0
                put(key,original);apply(original,at);message="";return
            }
            if(status===200 || status===203) {
                try {
                    var body=xhr.responseText
                    if(body.length>1000000) throw Error("Réponse trop grande")
                    var parsed=Data.model(JSON.parse(body),at,provider.timeZone?provider.localParts:null,provider.english)
                    var e={body:body,expires:Data.expiry(xhr.getResponseHeader("Expires"),at),modified:xhr.getResponseHeader("Last-Modified")||"",updated:at,retry:0}
                    put(key,e);weather=parsed;updated=at;validUntil=e.expires;stale=false;message="";return
                } catch(err) { status=0 }
            }
            original.retry=Data.retryTime(xhr.getResponseHeader("Retry-After"),status,at)
            put(key,original);apply(original,at);stale=!!weather
            message=weather?i18n("Last available forecast"):(status?i18n("Weather unavailable (HTTP %1)",status):i18n("Weather unavailable"))
        }
        try {
            xhr.open("GET","https://api.met.no/weatherapi/locationforecast/2.0/complete?"+key,true)
            xhr.setRequestHeader("User-Agent","Mirivue-Meteo/0.2.0 (https://github.com/denamiel/Mirivue-Meteo)")
            xhr.setRequestHeader("Accept","application/json")
            if(original.modified && original.body) xhr.setRequestHeader("If-Modified-Since",original.modified)
            xhr.send();deadline.restart()
        } catch(err) { cancel();original.retry=Data.retryTime("",0,Date.now());put(key,original);message=i18n("Weather unavailable");stale=!!weather }
    }
    Timer { id: deadline; interval: 20000; onTriggered: { var key=provider.requestKey;provider.cancel(); var e=provider.get(key)||{body:"",expires:0,modified:"",updated:0,retry:0};e.retry=Date.now()+30*60000;provider.put(key,e);provider.message=provider.weather?i18n("Last available forecast"):i18n("Connection timed out");provider.stale=!!provider.weather } }
    Timer { id: debounce; interval: 500; onTriggered: provider.refresh() }
    Timer { interval: 300000; repeat: true; running: provider.initialized && !provider.demo; onTriggered: provider.refresh() }
    Component.onCompleted: { initialized=true; debounce.restart() }
    Component.onDestruction: cancel()
}
