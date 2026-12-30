const fs=require("node:fs"), vm=require("node:vm"), assert=require("node:assert/strict")
function load(name,context={}) {
    vm.createContext(context)
    vm.runInContext(fs.readFileSync("package/contents/ui/"+name+".js","utf8").replace(/^\.(?:pragma|import).*$/gm,""),context)
    return context
}
const ZoneData=load("ZoneData")
const Geo=load("Geocoding"), Clock=load("PortableClock",{Data:ZoneData})
assert.match(Clock.version(),/^\d{4}[a-z]+$/)
assert.equal(Clock.inRange((ZoneData.start-1)*1000),false)
assert.equal(Clock.inRange((ZoneData.end-1)*1000),false)
assert.equal(Clock.inRange(Date.parse("2026-12-30T12:00:00Z")),true)
assert.equal(Clock.parts((ZoneData.end-1)*1000,"Europe/Paris").year,undefined)
const rows=Geo.parse({results:[{name:"Sainte-Clotilde",admin4:"Saint-Denis",admin2:"Réunion",latitude:-20.90429,longitude:55.47826,elevation:133,timezone:"Indian/Reunion"},{name:"invalid",latitude:91,longitude:0}]})
assert.equal(rows.length,1);assert.equal(rows[0].lat,"-20.9043");assert.equal(rows[0].lon,"55.4783");assert.equal(rows[0].altitude,133);assert.match(rows[0].label,/Saint-Denis.*Réunion/)
assert.equal(Geo.parse({results:[{name:"unknown",latitude:0,longitude:0} ]})[0].altitudeKnown,false)
assert.throws(()=>Geo.parse({error:true}))
assert.match(Geo.url("Paris&countryCode=US"),/name=Paris%26countryCode%3DUS/)
Geo.remember("A",rows,100);assert.equal(Geo.cached("A",101),rows);assert.equal(Geo.cached("A",86400101),null)
Geo.retry("120",100);assert.equal(Geo.cooldownUntil,120100)
const dates=["2026-03-29T00:59:00Z","2026-03-29T01:00:00Z","2026-10-25T00:59:00Z","2026-10-25T01:00:00Z","2026-12-30T23:59:00Z","2027-01-01T00:00:00Z"]
for(const zone of ["Europe/Paris","Indian/Reunion","America/New_York","Asia/Kathmandu","Pacific/Auckland","Australia/Lord_Howe","Pacific/Chatham","UTC"]) {
 const formatter=new Intl.DateTimeFormat("en-GB",{timeZone:zone,year:"numeric",month:"2-digit",day:"2-digit",hour:"2-digit",minute:"2-digit",hourCycle:"h23"})
 for(const date of dates) {
  const ms=Date.parse(date),p=Clock.parts(ms,zone)
  const f=Object.fromEntries(formatter.formatToParts(ms).map(x=>[x.type,x.value]))
  assert.equal(p.year,+f.year,zone);assert.equal(p.month,+f.month-1,zone);assert.equal(p.day,+f.day,zone);assert.equal(p.hour,+f.hour,zone);assert.equal(p.minute,+f.minute,zone)
  const midnight=Clock.parts(p.midnight,zone);assert.equal(midnight.day,p.day,zone);assert.equal(midnight.hour,0,zone);assert.equal(midnight.minute,0,zone)
 }
}
assert.equal(Clock.known("__proto__"),false);assert.equal(Clock.parts(Date.now(),"not-a-zone").year,undefined)
console.log("METEO_PORTABLE_GEOCODING_AND_CLOCK_OK")
