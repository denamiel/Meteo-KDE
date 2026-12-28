using MeteoWindows;
using System.Net;
using System.Net.Http.Headers;
using System.Text;
using System.Text.Json;
static void Check(bool truth,string tag){if(!truth)throw new Exception(tag);Console.WriteLine("OK "+tag);}
var now=new DateTimeOffset(2026,12,28,18,0,0,TimeSpan.Zero);
var zone=TimeZoneInfo.CreateCustomTimeZone("CET",TimeSpan.FromHours(1),"CET","CET");
var model=WeatherData.Parse(WeatherData.Fixture(now),now,zone);
Check(model.Daily.Count==6&&model.Hourly.Count==6,"six jours / heures");
Check(model.Condition=="Nuageux"&&model.Temperature==8,"conditions et temperature");
Check(model.Wind.HasValue&&Math.Abs(model.Wind.Value-3.24)<.001&&model.Direction=="O-SO","vent en km/h et direction");
Check(model.Daily[0].Partial&&model.Daily[0].High>=model.Daily[0].Low,"extrema partiels");
Check(WeatherData.DayLabel(new DateTime(2026,12,28))=="lun."&&WeatherData.Number(8.7,1)=="8,7"&&WeatherData.Degrees(8.7,0)=="9°","français et décimales");
Check(WeatherData.Daylight(new DateTime(2026,12,28),45.68)==522,"durée du jour Albertville");
Check(WeatherData.Daylight(new DateTime(2026,6,21),89)==1440&&WeatherData.Daylight(new DateTime(2026,12,21),89)==0,"jour et nuit polaires");
Check(WeatherData.Coordinates("45,68","6.39",340)=="lat=45.6800&lon=6.3900&altitude=340","coordonnées");
try{WeatherData.Coordinates("45&lon=0","6.39",340);throw new Exception("injection acceptée");}catch(FormatException){Console.WriteLine("OK injection bloquée");}
Check(WeatherData.Retry(null,403,now)==now.AddHours(6)&&WeatherData.Retry(now.AddHours(4),429,now)==now.AddHours(4),"temporisation erreurs");
var folder=Path.Combine(Path.GetTempPath(),"MeteoWinTests-"+Guid.NewGuid());Directory.CreateDirectory(folder);
try{
  var p=new Preferences{Latitude="45.68",Longitude="6.39",Altitude=340,ShowDecimals=false};p.Save(folder);Check(Preferences.Load(folder).Key==p.Key,"préférences persistées");
  var handler=new Mock();using(var c=new WeatherClient(folder,handler)){
    var a=await c.Refresh(p,CancellationToken.None);var b=await c.Refresh(p,CancellationToken.None);
    Check(a.Forecast!=null&&b.Forecast!=null&&handler.Count==1,"cache bloque requêtes répétées");
  }
  var t=DateTimeOffset.UtcNow;var path=Path.Combine(folder,"forecast.json");
  var data=JsonSerializer.Deserialize<CacheEntry>(File.ReadAllText(path))!;
  Storage.Write(path,JsonSerializer.Serialize(data with{Expires=t.AddMinutes(-1),Modified=t.AddMinutes(-20)}));
  var conditional=new Mock{Status=304};
  using(var c=new WeatherClient(folder,conditional)){
    var a=await c.Refresh(p,CancellationToken.None);
    Check(a.Forecast!=null&&conditional.Conditional,"304 et If-Modified-Since");
  }
  data=JsonSerializer.Deserialize<CacheEntry>(File.ReadAllText(path))!;
  Storage.Write(path,JsonSerializer.Serialize(data with{Expires=t.AddMinutes(-1)}));
  var tooMany=new Mock{Status=429};
  using(var c=new WeatherClient(folder,tooMany)){
    var a=await c.Refresh(p,CancellationToken.None);var b=await c.Refresh(p,CancellationToken.None);
    Check(a.Forecast!=null&&a.Message.Contains("Dernières")&&b.Forecast!=null&&tooMany.Count==1,"429 : cache stale et temporisation");
  }
}finally{Directory.Delete(folder,true);}
Console.WriteLine("TOUS LES TESTS RÉUSSIS");
sealed class Mock:HttpMessageHandler{
 public int Count,Status=200;public bool Conditional;
 protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage req,CancellationToken ct){
   Count++;Conditional=req.Headers.IfModifiedSince.HasValue;
   if(req.RequestUri!.Host!="api.met.no"||req.RequestUri.Scheme!="https")throw new Exception("URL inattendue");
   var r=new HttpResponseMessage((HttpStatusCode)Status){Content=new StringContent(Status==200?WeatherData.Fixture(DateTimeOffset.UtcNow):"",Encoding.UTF8,"application/json")};
   r.Content.Headers.Expires=DateTimeOffset.UtcNow.AddHours(1);r.Content.Headers.LastModified=DateTimeOffset.UtcNow.AddMinutes(-10);
   if(Status==429)r.Headers.RetryAfter=new RetryConditionHeaderValue(TimeSpan.FromHours(1));return Task.FromResult(r);
 }
}
