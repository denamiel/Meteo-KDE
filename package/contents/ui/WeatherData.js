.pragma library

var inFlight = ({})
var memoryCache = ({})

function coordinates(lat, lon, alt) {
    function coord(value, limit) {
        var text = String(value).trim().replace(",", ".")
        if (!/^[+-]?\d+(?:\.\d{1,4})?$/.test(text)) return null
        var n = Number(text)
        return isFinite(n) && Math.abs(n) <= limit ? n.toFixed(4) : null
    }
    var a = coord(lat, 90), b = coord(lon, 180), h = Number(alt)
    if (a === null || b === null || !isFinite(h) || h < -400 || h > 9000) return null
    return "lat=" + a + "&lon=" + b + "&altitude=" + Math.round(h)
}
function number(n) { return typeof n === "number" && isFinite(n) ? n : null }
// Approximation de la déclinaison solaire et angle horaire à 90,833° (NOAA GML).
// Durée théorique entre lever et coucher, horizon dégagé ; aucun modèle de relief.
function daylightMinutes(time, latitude) {
    var str=String(latitude).trim().replace(",",".")
    if(!/^[+-]?\d+(?:\.\d{1,4})?$/.test(str)) return null
    var lat=Number(str), d=new Date(time)
    if(!isFinite(lat) || Math.abs(lat)>90 || !isFinite(d.getTime())) return null
    var start=Date.UTC(d.getFullYear(),0,1), next=Date.UTC(d.getFullYear()+1,0,1)
    var day=(Date.UTC(d.getFullYear(),d.getMonth(),d.getDate())-start)/86400000
    var gamma=2*Math.PI*day/((next-start)/86400000)
    var dec=0.006918-0.399912*Math.cos(gamma)+0.070257*Math.sin(gamma)-0.006758*Math.cos(2*gamma)+0.000907*Math.sin(2*gamma)-0.002697*Math.cos(3*gamma)+0.001480*Math.sin(3*gamma)
    var phi=lat*Math.PI/180
    var x=(Math.cos(90.833*Math.PI/180)-Math.sin(phi)*Math.sin(dec))/(Math.cos(phi)*Math.cos(dec))
    if(x>=1) return 0
    if(x<=-1) return 1440
    return Math.max(0,Math.min(1440,Math.round(1440*Math.acos(x)/Math.PI)))
}
function daylightLabel(time, latitude) {
    var m=daylightMinutes(time,latitude)
    if(m===null) return "—"
    return Math.floor(m/60)+" h "+("0"+m%60).slice(-2)
}
function dayLabel(time) { return ["dim.","lun.","mar.","mer.","jeu.","ven.","sam."][new Date(time).getDay()] }
function dayKey(date) { return date.getFullYear() + "/" + (date.getMonth() + 1) + "/" + date.getDate() }
function symbol(data, periods) {
    for (var i = 0; i < periods.length; i++) {
        var p = data[periods[i]]
        var code = p && p.summary && p.summary.symbol_code
        if (typeof code === "string" && /^[a-z_]{1,48}$/.test(code)) return code
    }
    return "unknown"
}
function condition(code) {
    var base = String(code || "").replace(/_(day|night|polartwilight)$/, "")
    if (base === "clearsky") return "Ciel dégagé"
    if (base === "fair") return "Peu nuageux"
    if (base === "partlycloudy") return "Partiellement nuageux"
    if (base === "cloudy") return "Nuageux"
    if (base === "fog") return "Brouillard"
    if (base.indexOf("thunder") >= 0) return "Orages"
    if (base.indexOf("sleet") >= 0) return "Pluie et neige"
    if (base.indexOf("snow") >= 0) return base.indexOf("shower") >= 0 ? "Averses de neige" : "Neige"
    if (base.indexOf("rain") >= 0) return base.indexOf("shower") >= 0 ? "Averses" : "Pluie"
    return "Indisponible"
}
function windDirection(deg) {
    if (number(deg) === null) return ""
    return ["N","N-NE","NE","E-NE","E","E-SE","SE","S-SE","S","S-SO","SO","O-SO","O","O-NO","NO","N-NO"][Math.round(((deg % 360 + 360) % 360) / 22.5) % 16]
}
function model(payload, now) {
    var entries = payload && payload.properties && payload.properties.timeseries
    if (!Array.isArray(entries) || !entries.length) throw Error("Prévisions absentes")
    var units = payload.properties.meta && payload.properties.meta.units || {}
    if (units.air_temperature !== "celsius" || units.wind_speed !== "m/s") throw Error("Unités inattendues")
    var rows = []
    for (var i = 0; i < entries.length; i++) {
        var e = entries[i], ms = Date.parse(e.time), d = e.data, details = d && d.instant && d.instant.details
        if (!isFinite(ms) || !details || number(details.air_temperature) === null) continue
        rows.push({time:ms, data:d, temperature:details.air_temperature, details:details})
    }
    rows.sort(function(a,b) { return a.time-b.time })
    if (!rows.length) throw Error("Prévisions invalides")
    var current = rows[0], k = 0
    for (i=0; i<rows.length; i++) { if (rows[i].time <= now) { current=rows[i]; k=i } else break }
    if (rows[rows.length-1].time < now) throw Error("Prévisions expirées")
    var code = symbol(current.data,["next_1_hours","next_6_hours","next_12_hours"])
    var info = current.details
    var result = {temperature:current.temperature, symbol:code, condition:condition(code), time:current.time,
        pressure:number(info.air_pressure_at_sea_level), humidity:number(info.relative_humidity),
        wind:number(info.wind_speed) === null ? null : info.wind_speed * 3.6,
        direction:windDirection(info.wind_from_direction), daily:[], hourly:[]}
    var firstDay = new Date(now), groups = ({}), order = []
    for (i=0; i<rows.length; i++) {
        var r=rows[i], date=new Date(r.time), key=dayKey(date)
        if (r.time < new Date(firstDay.getFullYear(),firstDay.getMonth(),firstDay.getDate()).getTime()) continue
        if (!groups[key]) { groups[key]={time:r.time, high:r.temperature, low:r.temperature, symbol:"unknown", score:1e9, partial:false}; order.push(key) }
        var g=groups[key]
        g.high=Math.max(g.high,r.temperature);g.low=Math.min(g.low,r.temperature)
        var period=r.data.next_6_hours, end=new Date(r.time+6*3600000-1)
        if (period && period.details && dayKey(end)===key) {
            var high=number(period.details.air_temperature_max), low=number(period.details.air_temperature_min)
            if (high!==null) g.high=Math.max(g.high,high)
            if (low!==null) g.low=Math.min(g.low,low)
        }
        var score=Math.abs(date.getHours()+date.getMinutes()/60-12)
        var dailyCode=symbol(r.data,["next_6_hours","next_12_hours","next_1_hours"])
        if (dailyCode!=="unknown" && score<g.score) { g.symbol=dailyCode;g.score=score }
    }
    for(i=0;i<Math.min(order.length,6);i++) {
        var day=groups[order[i]]
        if (order[i]===dayKey(firstDay)) {
            day.partial=day.time>new Date(firstDay.getFullYear(),firstDay.getMonth(),firstDay.getDate()).getTime()
            if(day.symbol==="unknown") day.symbol=code
        }
        result.daily.push(day)
    }
    for(i=k;i<rows.length && result.hourly.length<6;i++) {
        var hr=rows[i]
        if (i>k && hr.time-rows[i-1].time>3600000) break
        result.hourly.push({time:hr.time,temperature:hr.temperature,symbol:symbol(hr.data,["next_1_hours","next_6_hours"])})
    }
    return result
}
function expiry(header, now) {
    var ms=Date.parse(header || "")
    return isFinite(ms) ? Math.max(ms, now+15*60000) : now+60*60000
}
function retryTime(header, status, now) {
    var seconds=/^\d+$/.test(String(header||"")) ? Number(header) : null
    var date=seconds===null ? Date.parse(header||"") : now+seconds*1000
    var base=now+(status===403?6*3600000:30*60000)
    return isFinite(date)?Math.max(base,date):base
}
function fixture(now) {
    var start=Math.floor(now/3600000)*3600000, rows=[]
    for(var i=0;i<144;i++) {
        var temp=8+4*Math.sin(i/24*6.283), code=i<24?"cloudy":i<48?"clearsky_day":"rain"
        rows.push({time:new Date(start+i*3600000).toISOString(),data:{instant:{details:{air_temperature:temp,air_pressure_at_sea_level:1025.8,relative_humidity:80,wind_speed:0.9,wind_from_direction:247.5}},next_1_hours:{summary:{symbol_code:code}},next_6_hours:{summary:{symbol_code:code},details:{air_temperature_min:temp-2,air_temperature_max:temp+2}}}})
    }
    return {properties:{meta:{units:{air_temperature:"celsius",wind_speed:"m/s"}},timeseries:rows}}
}
