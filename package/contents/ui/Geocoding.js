.pragma library
// Public, non-commercial Open-Meteo geocoding. Only explicit user searches.
// Attribution: https://open-meteo.com/en/docs/geocoding-api ; GeoNames CC BY 4.0.
var cache = Object.create(null)
var lastRequest = 0
var cooldownUntil = 0
function query(value) {
    return String(value || "").trim().replace(/\s+/g," ").slice(0,100)
}
function safeText(value,limit) {
    return typeof value === "string" ? value.replace(/[\x00-\x1f\x7f<>]/g,"").trim().slice(0,limit) : ""
}
function validNumber(n,max) { return typeof n === "number" && isFinite(n) && Math.abs(n)<=max }
function parse(payload) {
    if (!payload || payload.error || (payload.results !== undefined && !Array.isArray(payload.results))) throw Error("Réponse invalide")
    var rows=[]
    for (var i=0;i<Math.min((payload.results||[]).length,100);i++) {
        var p=payload.results[i]
        if(!p || !validNumber(p.latitude,90) || !validNumber(p.longitude,180)) continue
        var name=safeText(p.name,80), parent=safeText(p.admin4,100), area=safeText(p.admin2,100)
        var region=safeText(p.admin1,100), country=safeText(p.country,100)||safeText(p.country_code,2)
        if (!name) continue
        var parts=[name]
        for (var j=0, extras=[parent,area,region,country];j<extras.length;j++) if(extras[j] && parts.indexOf(extras[j])===-1) parts.push(extras[j])
        var tz=safeText(p.timezone,100)
        if(!/^[A-Za-z0-9_+/-]+$/.test(tz)) tz=""
        var alt=typeof p.elevation==="number" && isFinite(p.elevation) && p.elevation>=-400 && p.elevation<=9000
        rows.push({name:name,parent:parent,label:parts.join(" · "),lat:p.latitude.toFixed(4),lon:p.longitude.toFixed(4),altitudeKnown:alt,altitude:alt?Math.round(p.elevation):0,timeZone:tz})
    }
    return rows
}
function url(q,language) { return "https://geocoding-api.open-meteo.com/v1/search?name="+encodeURIComponent(q)+"&count=100&language="+(language==="en"?"en":"fr") }
function cached(q,now) { var e=cache[q]; return e && now-e.at<86400000 ? e.rows:null }
function remember(q,rows,now) { cache[q]={rows:rows,at:now}; var keys=Object.keys(cache); if(keys.length>32) delete cache[keys[0]] }
function begin(now) {lastRequest=now}
function retry(header,now) {
    var n=/^\d+$/.test(String(header||""))? now+Number(header)*1000:Date.parse(header||"")
    cooldownUntil=Math.max(now+60000,isFinite(n)?n:0)
}
function fixture(q) {
    if(q==="Albertville") return parse({results:[{name:"Albertville",admin2:"Savoie",admin4:"Albertville",country:"France",latitude:45.67452,longitude:6.39061,elevation:346,timezone:"Europe/Paris"}]})
    if(q==="Conflans") return parse({results:[{name:"Conflans",admin2:"Savoie",admin4:"Albertville",country:"France",latitude:45.6669,longitude:6.3978,elevation:337,timezone:"Europe/Paris"}]})
    if(q==="Sainte-Clotilde") return parse({results:[{name:"Sainte-Clotilde",admin1:"Réunion",admin2:"Réunion",admin4:"Saint-Denis",country_code:"RE",latitude:-20.90429,longitude:55.47826,elevation:133,timezone:"Indian/Reunion"}]})
    return []
}
