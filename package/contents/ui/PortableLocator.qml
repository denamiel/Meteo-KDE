import QtQuick
import "Geocoding.js" as Geo
Item {
    id: backend
    visible: false
    property bool demo: false
    property bool searching: false
    property bool locating: false
    property var results: []
    property string searchMessage: ""
    property var request: null
    property int generation: 0
    signal locationReady(var position)
    signal locationFailed(string message)
    function cancelSearch() {
        generation++
        deadline.stop()
        if(request) { var old=request; request=null; old.abort() }
        searching=false
    }
    function clearSearch() { cancelSearch(); results=[]; searchMessage="" }
    function search(value) {
        clearSearch()
        var q=Geo.query(value)
        if(q.length<2) {searchMessage="Saisis au moins deux caractères."; return}
        if(demo) {results=Geo.fixture(q);return}
        var now=Date.now(), remembered=Geo.cached(q,now)
        if(remembered!==null) {results=remembered;searchMessage=results.length?"":"Aucun lieu trouvé.";return}
        if(now<Geo.cooldownUntil || now-Geo.lastRequest<1000) {searchMessage="Patiente avant de relancer une recherche."; return}
        cancelLocation()
        Geo.begin(now); searching=true
        var seq=++generation,xhr=new XMLHttpRequest();request=xhr
        xhr.onreadystatechange=function() {
            if(xhr.readyState!==XMLHttpRequest.DONE || seq!==generation) return
            deadline.stop();request=null;searching=false
            if(xhr.status===429 || xhr.status===503) Geo.retry(xhr.getResponseHeader("Retry-After"),Date.now())
            if(xhr.status!==200) {searchMessage="Recherche indisponible. Réessaie plus tard ou saisis les coordonnées.";return}
            try {
                if(xhr.responseText.length>500000) throw Error("Réponse trop grande")
                results=Geo.parse(JSON.parse(xhr.responseText))
                Geo.remember(q,results,Date.now())
                searchMessage=results.length?"":"Aucun lieu trouvé."
            } catch(e) {searchMessage="Réponse de recherche invalide. Les coordonnées manuelles restent possibles."}
        }
        try {
            xhr.open("GET",Geo.url(q),true)
            xhr.setRequestHeader("Accept","application/json")
            xhr.send();deadline.restart()
        } catch(e) {cancelSearch();searchMessage="Recherche indisponible."}
    }
    Timer {id:deadline;interval:12000;onTriggered:{backend.cancelSearch();backend.searchMessage="Délai dépassé. Les coordonnées manuelles restent possibles."}}
    Loader {
        id: positioning
        active: false
        source: "PortablePosition.qml"
        onLoaded: { if(backend.locating) item.locate() }
        onStatusChanged: if(status===Loader.Error && backend.locating) {
            backend.locating=false; backend.locationFailed("Localisation système indisponible. Utilise la recherche ou les coordonnées."); Qt.callLater(backend.cancelLocation)
        }
    }
    Connections {
        target: positioning.item
        function onReady(position) {backend.locating=false; Qt.callLater(backend.cancelLocation); backend.locationReady(position)}
        function onFailed(message) {backend.locating=false; Qt.callLater(backend.cancelLocation); backend.locationFailed(message)}
    }
    function locate() { if(locating)return; locating=true; positioning.active=true }
    function cancelLocation() {locating=false;positioning.active=false}
    Component.onDestruction: cancelSearch()
}
