const fs = require('fs'), vm=require('vm'), assert=require('assert/strict'), path=require('path');
const src=fs.readFileSync(path.join(__dirname,'../package/contents/ui/WeatherData.js'),'utf8').replace(/^\.pragma library\s*/, '');
const ctx=vm.createContext({Date,Math,Number,isFinite});vm.runInContext(src,ctx);
assert.equal(ctx.coordinates('45,68','6.39',340),'lat=45.6800&lon=6.3900&altitude=340');
for(const x of ['', 'NaN','45&lon=1','999','1.12345','1e2']) assert.equal(ctx.coordinates(x,'6.39',340),null);
assert.equal(ctx.coordinates('45.68','-181',0),null);assert.equal(ctx.coordinates('45.68','6.39',9001),null);
const now=Date.parse('2026-12-28T10:05:00Z'); const fixture=ctx.fixture(now);const model=ctx.model(fixture,now);
assert.equal(model.daily.length,6);assert.equal(model.hourly.length,6);assert.equal(model.condition,'Nuageux');assert.equal(model.humidity,80);assert.equal(model.pressure,1025.8);assert.ok(Math.abs(model.wind-3.24)<.001);assert.equal(model.direction,'O-SO');
assert.ok(model.daily.every(d=>d.high>=d.low));assert.equal(ctx.condition('rainshowersandthunder_night'),'Orages');assert.equal(ctx.symbol({next_1_hours:{summary:{symbol_code:'../../bad'}}},['next_1_hours']),'unknown');
assert.equal(ctx.expiry(new Date(now+7200000).toUTCString(),now),now+7200000);assert.equal(ctx.expiry('',now),now+3600000);assert.equal(ctx.retryTime('7200',429,now),now+7200000);assert.ok(ctx.retryTime('',403,now)>=now+21600000);
assert.throws(()=>ctx.model({properties:{timeseries:[]}},now));assert.throws(()=>ctx.model(fixture,now+200*3600000));
if(process.argv[2]) { const payload=JSON.parse(fs.readFileSync(process.argv[2]));const time=Date.parse(payload.properties.timeseries[0].time);const real=ctx.model(payload,time);assert.ok(real.daily.length>=5);assert.ok(real.hourly.length>=5);console.log('MET Norway : réponse réelle analysée',real.daily.length,'jours'); }
console.log('Tests modèle, validation, cache, météo et agrégation : OK');
