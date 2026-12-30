const fs = require('fs'), vm=require('vm'), assert=require('assert/strict'), path=require('path');
const plugin = require('../package/metadata.json').KPlugin;
assert.equal(plugin.Name,'Mirivue Météo');
assert.equal(plugin.Id,'org.denamiel.meteo');
assert.equal(plugin.Icon,'weather-clouds');
assert.equal(plugin.Version,'0.2.0');
const src=fs.readFileSync(path.join(__dirname,'../package/contents/ui/WeatherData.js'),'utf8').replace(/^\.pragma library\s*/, '');
const ctx=vm.createContext({Date,Math,Number,isFinite});vm.runInContext(src,ctx);
assert.equal(ctx.coordinates('45,68','6.39',340),'lat=45.6800&lon=6.3900&altitude=340');
for(const x of ['', 'NaN','45&lon=1','999','1.12345','1e2']) assert.equal(ctx.coordinates(x,'6.39',340),null);
assert.equal(ctx.coordinates('45.68','-181',0),null);assert.equal(ctx.coordinates('45.68','6.39',9001),null);
assert.equal(ctx.coordinates('45.6745','6.3906',0,true),'lat=45.6745&lon=6.3906');
const now=Date.parse('2026-12-28T10:05:00Z'); const fixture=ctx.fixture(now);const model=ctx.model(fixture,now);
assert.equal(model.daily.length,6);assert.equal(ctx.dayLabel(Date.parse('2026-12-28T12:00:00Z')),'lun.');assert.equal(model.daily[0].partial,true);assert.equal(model.daily[1].partial,false);assert.equal(model.hourly.length,6);assert.equal(model.condition,'Nuageux');assert.equal(model.humidity,80);assert.equal(model.pressure,1025.8);assert.ok(Math.abs(model.wind-3.24)<.001);assert.equal(model.direction,'O-SO');
assert.ok(model.daily.every(d=>d.high>=d.low));
const winter=ctx.daylightMinutes(new Date(2026,11,28,12).getTime(),'45,68');
const summer=ctx.daylightMinutes(new Date(2026,5,21,12).getTime(),'45.68');
assert.ok(winter>500 && winter<560);assert.ok(summer>900 && summer<945);
assert.equal(ctx.daylightMinutes(new Date(2026,5,21,12).getTime(),'90'),1440);
assert.equal(ctx.daylightMinutes(new Date(2026,11,21,12).getTime(),'90'),0);
assert.equal(ctx.daylightMinutes(now,'x'),null);assert.equal(ctx.daylightMinutes(now,''),null);
assert.match(ctx.daylightLabel(now,'45.68'),/^\d+ h \d{2}$/);
// Horaires dans le fuseau local, en hiver, été et jour de changement d'heure.
const oldTZ=process.env.TZ;process.env.TZ='Europe/Paris';
const day=new Date(2026,11,29,12).getTime();
assert.equal(ctx.daylightWithTimes(day,'45,68','6,39'),'8 h 43 (de 08:15 à 16:58)');
assert.equal(ctx.daylightWithTimes(new Date(2026,5,21,12).getTime(),'45.68','6.39'),'15 h 43 (de 05:44 à 21:27)');
assert.equal(ctx.daylightWithTimes(new Date(2026,2,29,12).getTime(),'45.68','6.39'),'12 h 35 (de 07:22 à 19:57)');
assert.equal(ctx.daylightWithTimes(new Date(2026,9,25,12).getTime(),'45.68','6.39'),'10 h 31 (de 07:03 à 17:34)');
assert.equal(ctx.daylightWithTimes(day,'45.68','bad'),ctx.daylightLabel(day,'45.68'));
assert.equal(ctx.daylightWithTimes(day,'bad','6.39'),'—');
assert.equal(ctx.daylightWithTimes(NaN,'45.68','6.39'),'—');
assert.equal(ctx.daylightWithTimes(day,'90','6.39'),'0 h 00 (nuit polaire)');
assert.equal(ctx.daylightWithTimes(new Date(2026,5,21,12).getTime(),'90','6.39'),'24 h 00 (jour polaire)');
assert.equal(ctx.daylightWithTimes(day,'45.68','-8.61'),'8 h 43 (de 09:15 à 17:58)');
assert.match(ctx.daylightWithTimes(day,'0','180'),/J−1/);
process.env.TZ='UTC';
assert.equal(ctx.daylightWithTimes(day,'45.68','6.39'),'8 h 43 (de 07:15 à 15:58)');
if(oldTZ===undefined) delete process.env.TZ; else process.env.TZ=oldTZ;
console.log('Lever et coucher solaires : hiver, été, changement d’heure, longitude, UTC et pôles : OK');
console.log('Durée du jour : Albertville hiver',winter,'min ; été',summer,'min');assert.equal(ctx.condition('rainshowersandthunder_night'),'Orages');assert.equal(ctx.symbol({next_1_hours:{summary:{symbol_code:'../../bad'}}},['next_1_hours']),'unknown');
assert.equal(ctx.expiry(new Date(now+7200000).toUTCString(),now),now+7200000);assert.equal(ctx.expiry('',now),now+3600000);assert.equal(ctx.retryTime('7200',429,now),now+7200000);assert.ok(ctx.retryTime('',403,now)>=now+21600000);
assert.throws(()=>ctx.model({properties:{timeseries:[]}},now));assert.throws(()=>ctx.model(fixture,now+200*3600000));
if(process.argv[2]) { const payload=JSON.parse(fs.readFileSync(process.argv[2]));const time=Date.parse(payload.properties.timeseries[0].time);const real=ctx.model(payload,time);assert.ok(real.daily.length>=5);assert.ok(real.hourly.length>=5);console.log('MET Norway : réponse réelle analysée',real.daily.length,'jours'); }
console.log('Tests modèle, validation, cache, météo et agrégation : OK');

function shiftedClock(offsetHours) { return ms => {
  const d=new Date(ms+offsetHours*3600000);
  return {year:d.getUTCFullYear(),month:d.getUTCMonth(),day:d.getUTCDate(),weekday:d.getUTCDay(),hour:d.getUTCHours(),minute:d.getUTCMinutes(),midnight:Date.UTC(d.getUTCFullYear(),d.getUTCMonth(),d.getUTCDate())-offsetHours*3600000}
};}
const rc=shiftedClock(4);
const remote=Date.parse('2026-12-29T23:30:00Z');
assert.equal(ctx.hourLabel(remote,rc),'03:30');assert.equal(ctx.dayLabel(remote,rc),'mer.');
const rm=ctx.model(ctx.fixture(remote),remote,rc);
assert.equal(ctx.dayLabel(rm.daily[0].time,rc),'mer.');
assert.match(ctx.daylightWithTimes(remote,'-20.88','55.45',rc),/^\d+ h \d{2} \(de \d{2}:\d{2} à \d{2}:\d{2}\)$/);
console.log('Fuseau horaire du lieu et altitude automatique : OK');

const englishModel=ctx.model(fixture,now,null,true);
assert.equal(englishModel.condition,"Cloudy");assert.equal(englishModel.direction,"W-SW");
assert.equal(ctx.dayLabel(remote,rc,true),"Wed");
assert.match(ctx.daylightWithTimes(remote,"-20.88","55.45",rc,true),/^\d+ h \d{2} \(from \d{2}:\d{2} to \d{2}:\d{2}\)$/);
assert.equal(ctx.condition("rainshowersandthunder_night",true),"Thunderstorms");
assert.equal(ctx.condition("partlycloudy_day",true),"Partly cloudy");
console.log("English weather descriptions, wind, weekdays and solar labels: OK");
