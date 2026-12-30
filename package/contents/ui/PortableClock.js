.pragma library
.import "ZoneData.js" as Data
// Generated IANA transitions, shipped inside the archive; no timezone network request.
function known(zone) { return !zone || Object.prototype.hasOwnProperty.call(Data.zones,zone) }
function version() { return Data.version }
function inRange(ms) { return isFinite(ms) && ms/1000>=Data.start+172800 && ms/1000<Data.end-172800 }
function offsetAt(list, sec) {
    var lo=0,hi=list.length/2
    while(lo+1<hi) {var m=Math.floor((lo+hi)/2);if(list[2*m]<=sec)lo=m;else hi=m}
    return list[2*lo+1]
}
function parts(ms,zone) {
    if(!zone || !known(zone) || !inRange(ms))return {}
    var list=Data.zones[zone], sec=Math.floor(ms/1000), off=offsetAt(list,sec)
    var d=new Date(ms+off*1000), y=d.getUTCFullYear(),m=d.getUTCMonth(),day=d.getUTCDate()
    var localMid=Date.UTC(y,m,day)/1000, earliest=Infinity
    // Intersect local date start with each UTC offset interval (gap/fold at midnight).
    for(var i=0;i<list.length;i+=2) {
        var start=list[i],end=i+2<list.length?list[i+2]:Data.end
        var candidate=Math.max(start,localMid-list[i+1])
        if(candidate<end && candidate+list[i+1]<localMid+86400) earliest=Math.min(earliest,candidate)
    }
    if(!isFinite(earliest))return {}
    return {year:y,month:m,day:day,weekday:d.getUTCDay(),hour:d.getUTCHours(),minute:d.getUTCMinutes(),midnight:earliest*1000}
}
