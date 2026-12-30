.pragma library

var inFlight = ({})
var memoryCache = ({})

function coordinates(lat, lon, alt, autoAltitude) {
    function coord(value, limit) {
        var text = String(value).trim().replace(",", ".")
        if (!/^[+-]?\d+(?:\.\d{1,4})?$/.test(text)) return null
        var n = Number(text)
        return isFinite(n) && Math.abs(n) <= limit ? n.toFixed(4) : null
    }
    var a = coord(lat, 90), b = coord(lon, 180), h = Number(alt)
    if (a === null || b === null || (!autoAltitude && (!isFinite(h) || h < -400 || h > 9000))) return null
    return "lat=" + a + "&lon=" + b + (autoAltitude ? "" : "&altitude=" + Math.round(h))
}
function number(n) { return typeof n === "number" && isFinite(n) ? n : null }
// NOAA GML: déclinaison, équation du temps et angle horaire à 90,833°.
// Horizon dégagé, sans modèle de relief. Fuseau du lieu si connu, sinon celui du système.
function dateParts(time,clock) {
    if(clock) { var parts=clock(time); if(parts && parts.year!==undefined) return parts }
    var date=new Date(time); return {year:date.getFullYear(),month:date.getMonth(),day:date.getDate(),weekday:date.getDay(),hour:date.getHours(),minute:date.getMinutes(),midnight:new Date(date.getFullYear(),date.getMonth(),date.getDate()).getTime()}
}
function solarAngle(value, limit) {
    var str=String(value).trim().replace(",",".")
    if(!/^[+-]?\d+(?:\.\d{1,4})?$/.test(str)) return null
    var n=Number(str)
    return isFinite(n) && Math.abs(n)<=limit ? n : null
}
function solarDay(time, latitude, clock) {
    var lat=solarAngle(latitude,90), d=dateParts(time,clock)
    if(lat===null || !isFinite(d.year)) return null
    var start=Date.UTC(d.year,0,1), next=Date.UTC(d.year+1,0,1)
    var midnight=Date.UTC(d.year,d.month,d.day)
    var day=(midnight-start)/86400000
    var gamma=2*Math.PI*day/((next-start)/86400000)
    var dec=0.006918-0.399912*Math.cos(gamma)+0.070257*Math.sin(gamma)-0.006758*Math.cos(2*gamma)+0.000907*Math.sin(2*gamma)-0.002697*Math.cos(3*gamma)+0.001480*Math.sin(3*gamma)
    var phi=lat*Math.PI/180
    var x=(Math.cos(90.833*Math.PI/180)-Math.sin(phi)*Math.sin(dec))/(Math.cos(phi)*Math.cos(dec))
    if(x>=1) return {minutes:0, polar:"night"}
    if(x<=-1) return {minutes:1440, polar:"day"}
    var half=720*Math.acos(x)/Math.PI
    var eqtime=229.18*(0.000075+0.001868*Math.cos(gamma)-0.032077*Math.sin(gamma)-0.014615*Math.cos(2*gamma)-0.040849*Math.sin(2*gamma))
    return {minutes:Math.round(2*half), polar:"", half:half, eqtime:eqtime, midnight:midnight}
}
function daylightMinutes(time, latitude,clock) {
    var day=solarDay(time,latitude,clock)
    return day===null ? null : day.minutes
}
function durationLabel(m) {
    if(m===null) return "—"
    return Math.floor(m/60)+" h "+("0"+m%60).slice(-2)
}
function daylightLabel(time, latitude,clock) {
    return durationLabel(daylightMinutes(time,latitude,clock))
}
function sunClockLabel(ms, midnight,clock,english) {
    var d=dateParts(Math.round(ms/60000)*60000,clock)
    var localDay=Date.UTC(d.year,d.month,d.day)
    var offset=Math.round((localDay-midnight)/86400000)
    return ("0"+d.hour).slice(-2)+":"+("0"+d.minute).slice(-2)
        +(offset ? (english?" (D":" (J")+(offset>0?"+":"−")+Math.abs(offset)+")" : "")
}
function daylightWithTimes(time, latitude, longitude,clock,english) {
    var day=solarDay(time,latitude,clock), lon=solarAngle(longitude,180)
    if(day===null) return "—"
    var label=durationLabel(day.minutes)
    if(day.polar==="day") return label+(english?" (polar day)":" (jour polaire)")
    if(day.polar==="night") return label+(english?" (polar night)":" (nuit polaire)")
    if(lon===null) return label
    var noon=720-4*lon-day.eqtime
    // Arrondir l’intervalle à la minute comme la durée affichée. Les deux
    // horaires restent cohérents à une minute près avec le calcul NOAA.
    var rise=Math.round((day.midnight+(noon-day.half)*60000)/60000)*60000
    var set=rise+day.minutes*60000
    return label+(english?" (from ":" (de ")+sunClockLabel(rise,day.midnight,clock,english)+(english?" to ":" à ")+sunClockLabel(set,day.midnight,clock,english)+")"
}
function dayLabel(time,clock,english) { return (english?["Sun","Mon","Tue","Wed","Thu","Fri","Sat"]:["dim.","lun.","mar.","mer.","jeu.","ven.","sam."])[dateParts(time,clock).weekday] }
function hourLabel(time,clock) { var p=dateParts(time,clock); return ("0"+p.hour).slice(-2)+":"+("0"+p.minute).slice(-2) }
function dayKey(date) { return date.year + "/" + (date.month + 1) + "/" + date.day }
function symbol(data, periods) {
    for (var i = 0; i < periods.length; i++) {
        var p = data[periods[i]]
        var code = p && p.summary && p.summary.symbol_code
        if (typeof code === "string" && /^[a-z_]{1,48}$/.test(code)) return code
    }
    return "unknown"
}
function condition(code,english) {
    var base = String(code || "").replace(/_(day|night|polartwilight)$/, "")
    if (base === "clearsky") return (english?"Clear sky":"Ciel dégagé")
    if (base === "fair") return (english?"Fair":"Peu nuageux")
    if (base === "partlycloudy") return (english?"Partly cloudy":"Partiellement nuageux")
    if (base === "cloudy") return (english?"Cloudy":"Nuageux")
    if (base === "fog") return (english?"Fog":"Brouillard")
    if (base.indexOf("thunder") >= 0) return (english?"Thunderstorms":"Orages")
    if (base.indexOf("sleet") >= 0) return (english?"Sleet":"Pluie et neige")
    if (base.indexOf("snow") >= 0) return base.indexOf("shower") >= 0 ? (english?"Snow showers":"Averses de neige") : (english?"Snow":"Neige")
    if (base.indexOf("rain") >= 0) return base.indexOf("shower") >= 0 ? (english?"Rain showers":"Averses") : (english?"Rain":"Pluie")
    return (english?"Unavailable":"Indisponible")
}
function windDirection(deg,english) {
    if (number(deg) === null) return ""
    return (english?["N","N-NE","NE","E-NE","E","E-SE","SE","S-SE","S","S-SW","SW","W-SW","W","W-NW","NW","N-NW"]:["N","N-NE","NE","E-NE","E","E-SE","SE","S-SE","S","S-SO","SO","O-SO","O","O-NO","NO","N-NO"])[Math.round(((deg % 360 + 360) % 360) / 22.5) % 16]
}
function model(payload, now, clock,english) {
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
    var result = {temperature:current.temperature, symbol:code, condition:condition(code,english), time:current.time,
        pressure:number(info.air_pressure_at_sea_level), humidity:number(info.relative_humidity),
        wind:number(info.wind_speed) === null ? null : info.wind_speed * 3.6,
        direction:windDirection(info.wind_from_direction,english), daily:[], hourly:[]}
    var firstDay = dateParts(now,clock), groups = ({}), order = []
    for (i=0; i<rows.length; i++) {
        var r=rows[i], date=dateParts(r.time,clock), key=dayKey(date)
        if (r.time < firstDay.midnight) continue
        if (!groups[key]) { groups[key]={time:r.time, high:r.temperature, low:r.temperature, symbol:"unknown", score:1e9, partial:false}; order.push(key) }
        var g=groups[key]
        g.high=Math.max(g.high,r.temperature);g.low=Math.min(g.low,r.temperature)
        var period=r.data.next_6_hours, end=dateParts(r.time+6*3600000-1,clock)
        if (period && period.details && dayKey(end)===key) {
            var high=number(period.details.air_temperature_max), low=number(period.details.air_temperature_min)
            if (high!==null) g.high=Math.max(g.high,high)
            if (low!==null) g.low=Math.min(g.low,low)
        }
        var score=Math.abs(date.hour+date.minute/60-12)
        var dailyCode=symbol(r.data,["next_6_hours","next_12_hours","next_1_hours"])
        if (dailyCode!=="unknown" && score<g.score) { g.symbol=dailyCode;g.score=score }
    }
    for(i=0;i<Math.min(order.length,6);i++) {
        var day=groups[order[i]]
        if (order[i]===dayKey(firstDay)) {
            day.partial=day.time>firstDay.midnight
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
