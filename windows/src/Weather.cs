using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Net;
using System.Net.Http;
using System.Net.Http.Headers;
using System.Text.Json;
using System.Text.RegularExpressions;
using System.Threading;
using System.Threading.Tasks;

namespace MeteoWindows;
public sealed class Preferences
{
    public string Place {get;set;} = "Albertville";
    public string Latitude {get;set;} = "45.68";
    public string Longitude {get;set;} = "6.39";
    public int Altitude {get;set;} = 340;
    public bool ShowTitle {get;set;} = true;
    public bool ShowDetails {get;set;} = true;
    public bool ShowForecast {get;set;} = true;
    public bool ShowDaylight {get;set;} = true;
    public bool ShowDecimals {get;set;}
    public int Background {get;set;} = 2;
    public int Intensity {get;set;} = 65;
    public double Width {get;set;} = 460;
    public double? Left {get;set;}
    public double? Top {get;set;}
    public bool Topmost {get;set;}
    public string Key => WeatherData.Coordinates(Latitude, Longitude, Altitude);
    public static Preferences Load(string folder) {
        try {
            var p=JsonSerializer.Deserialize<Preferences>(File.ReadAllText(Path.Combine(folder,"preferences.json")))!;
            _=p.Key;
            if(string.IsNullOrWhiteSpace(p.Place)||p.Place.Length>80||p.Background<0||p.Background>2||p.Intensity<0||p.Intensity>100||!double.IsFinite(p.Width)) return new();
            p.Width=Math.Clamp(p.Width,400,850);
            return p;
        } catch {return new();}
    }
    public void Save(string folder) => Storage.Write(Path.Combine(folder,"preferences.json"), JsonSerializer.Serialize(this));
}
public static class Storage
{
    public static void Write(string path,string content) {
        string tmp=path+"."+Guid.NewGuid().ToString("N")+".tmp";
        Directory.CreateDirectory(Path.GetDirectoryName(path)!);
        try { File.WriteAllText(tmp,content); File.Move(tmp,path,true); }
        finally { if(File.Exists(tmp))File.Delete(tmp); }
    }
}
public sealed record Hour(DateTimeOffset Time,double Temperature,string Symbol);
public sealed class Day
{
    public DateTimeOffset Time {get;set;}
    public double High {get;set;}
    public double Low {get;set;}
    public string Symbol {get;set;}="unknown";
    public bool Partial {get;set;}
    internal double Score=double.MaxValue;
}
public sealed record Forecast(double Temperature,string Symbol,string Condition,double? Pressure,double? Humidity,double? Wind,string Direction,List<Day> Daily,List<Hour> Hourly);
public static class WeatherData
{
    static readonly CultureInfo Fr=CultureInfo.GetCultureInfo("fr-FR");
    static readonly CultureInfo Inv=CultureInfo.InvariantCulture;
    public static string Coordinates(string lat,string lon,int altitude) {
        static double Coord(string value,int max) {
            var text=value.Trim().Replace(',','.');
            if(!Regex.IsMatch(text,@"^[+-]?\d+(?:\.\d{1,4})?$")||!double.TryParse(text,NumberStyles.Float,CultureInfo.InvariantCulture,out double n)||!double.IsFinite(n)||Math.Abs(n)>max)
                throw new FormatException("Coordonnées invalides");
            return n;
        }
        if(altitude< -400||altitude>9000)throw new FormatException("Altitude invalide");
        return FormattableString.Invariant($"lat={Coord(lat,90):F4}&lon={Coord(lon,180):F4}&altitude={altitude}");
    }
    public static string Number(double? x,int decimals) => x.HasValue && double.IsFinite(x.Value) ? Math.Round(x.Value,decimals,MidpointRounding.AwayFromZero).ToString("N"+decimals,Fr):"—";
    public static string Degrees(double? x,int digits) => x.HasValue?Number(x,digits)+"°":"—";
    public static string Temperature(double? x,int digits) => x.HasValue?Number(x,digits)+" °C":"—";
    // Same NOAA approximation and minute rounding as the Plasma widget.
    sealed record SolarDay(int Minutes,double Half,double EquationTime);
    static SolarDay Solar(DateTime date,double lat) {
        if(Math.Abs(lat)>90||!double.IsFinite(lat))throw new FormatException("Latitude invalide");
        double g=2*Math.PI*(date.DayOfYear-1)/(DateTime.IsLeapYear(date.Year)?366:365),
            dec=0.006918-0.399912*Math.Cos(g)+0.070257*Math.Sin(g)-0.006758*Math.Cos(2*g)+0.000907*Math.Sin(2*g)-0.002697*Math.Cos(3*g)+0.001480*Math.Sin(3*g), p=lat*Math.PI/180;
        double x=(Math.Cos(90.833*Math.PI/180)-Math.Sin(p)*Math.Sin(dec))/(Math.Cos(p)*Math.Cos(dec));
        if(x>=1)return new(0,0,0);
        if(x<=-1)return new(1440,720,0);
        double half=720*Math.Acos(x)/Math.PI;
        double equation=229.18*(0.000075+0.001868*Math.Cos(g)-0.032077*Math.Sin(g)-0.014615*Math.Cos(2*g)-0.040849*Math.Sin(2*g));
        return new((int)Math.Floor(2*half+0.5),half,equation);
    }
    static bool SolarAngle(string? value,int limit,out double n) {
        string text=(value??"").Trim().Replace(',','.');
        n=0;
        return Regex.IsMatch(text,@"^[+-]?\d+(?:\.\d{1,4})?$")&&double.TryParse(text,NumberStyles.Float,Inv,out n)&&double.IsFinite(n)&&Math.Abs(n)<=limit;
    }
    static string Duration(int n) => $"{n/60} h {n%60:00}";
    public static int Daylight(DateTime date,double lat) => Solar(date,lat).Minutes;
    public static string DaylightText(DateTime date,string latitude) =>
        SolarAngle(latitude,90,out double lat)?Duration(Daylight(date,lat)):"—";
    public static string DaylightWithTimes(DateTime date,string latitude,string longitude,TimeZoneInfo zone) {
        if(!SolarAngle(latitude,90,out double lat))return "—";
        var day=Solar(date,lat);string label=Duration(day.Minutes);
        if(day.Minutes==0&&day.Half==0)return label+" (nuit polaire)";
        if(day.Minutes==1440&&day.Half==720)return label+" (jour polaire)";
        if(!SolarAngle(longitude,180,out double lon))return label;
        var midnight=new DateTimeOffset(date.Year,date.Month,date.Day,0,0,0,TimeSpan.Zero);
        double noon=720-4*lon-day.EquationTime;
        var rise=midnight.AddMinutes(Math.Floor(noon-day.Half+0.5));
        var set=rise.AddMinutes(day.Minutes);
        string Clock(DateTimeOffset utc) {
            var local=TimeZoneInfo.ConvertTime(utc,zone);
            int offset=(local.Date-date.Date).Days;
            return local.ToString("HH:mm",Inv)+(offset==0?"":$" (J{(offset>0?"+":"−")}{Math.Abs(offset)})");
        }
        return $"{label} (de {Clock(rise)} à {Clock(set)})";
    }
    public static string DayLabel(DateTime d) => new[]{"dim.","lun.","mar.","mer.","jeu.","ven.","sam."}[(int)d.DayOfWeek];
    public static string Condition(string code) {
        var c=Regex.Replace(code,"_(day|night|polartwilight)$","");
        return c switch {"clearsky"=>"Ciel dégagé","fair"=>"Peu nuageux","partlycloudy"=>"Partiellement nuageux","cloudy"=>"Nuageux","fog"=>"Brouillard",
           _ when c.Contains("thunder")=>"Orages",_ when c.Contains("sleet")=>"Pluie et neige",_ when c.Contains("snow")=>c.Contains("shower")?"Averses de neige":"Neige",
           _ when c.Contains("rain")=>c.Contains("shower")?"Averses":"Pluie",_=>"Indisponible"};
    }
    public static string Direction(double? d) => d.HasValue?new[]{"N","N-NE","NE","E-NE","E","E-SE","SE","S-SE","S","S-SO","SO","O-SO","O","O-NO","NO","N-NO"}[(int)Math.Round(((d.Value%360+360)%360)/22.5,MidpointRounding.AwayFromZero)%16]:"";
    static JsonElement Get(JsonElement j,string name) => j.ValueKind==JsonValueKind.Object&&j.TryGetProperty(name,out var x)?x:default;
    static double? Num(JsonElement j,string name) => Get(j,name).ValueKind==JsonValueKind.Number&&Get(j,name).TryGetDouble(out double n)&&double.IsFinite(n)?n:null;
    static string? Str(JsonElement j,string name) => Get(j,name).ValueKind==JsonValueKind.String?Get(j,name).GetString():null;
    static string Symbol(JsonElement data,params string[] periods) {
        foreach(var p in periods) { string? s=Str(Get(Get(data,p),"summary"),"symbol_code");if(s!=null&&Regex.IsMatch(s,"^[a-z_]{1,48}$"))return s; }
        return "unknown";
    }
    sealed record Row(DateTimeOffset Time,JsonElement Data,JsonElement Info,double Temperature);
    public static Forecast Parse(string json,DateTimeOffset now, TimeZoneInfo zone) {
        using var doc=JsonDocument.Parse(json);
        var props=Get(doc.RootElement,"properties");var units=Get(Get(props,"meta"),"units");var entries=Get(props,"timeseries");
        if(Str(units,"air_temperature")!="celsius"||Str(units,"wind_speed")!="m/s")throw new FormatException("Unités inattendues");
        if(entries.ValueKind!=JsonValueKind.Array||entries.GetArrayLength()>10000)throw new FormatException("Prévisions absentes");
        var rows=new List<Row>();
        foreach(var e in entries.EnumerateArray()) {
            var data=Get(e,"data");var info=Get(Get(data,"instant"),"details");double? t=Num(info,"air_temperature");
            if(t.HasValue&&DateTimeOffset.TryParse(Str(e,"time"),Inv,DateTimeStyles.AssumeUniversal,out var time))
                rows.Add(new(time,data,info,t.Value));
        }
        rows=rows.OrderBy(r=>r.Time).GroupBy(r=>r.Time).Select(g=>g.First()).ToList();
        if(rows.Count==0||rows[^1].Time<now)throw new FormatException("Prévisions expirées");
        int k=Math.Max(0,rows.FindLastIndex(r=>r.Time<=now)); var c=rows[k];
        var code=Symbol(c.Data,"next_1_hours","next_6_hours","next_12_hours");
        DateTime Local(DateTimeOffset t)=>TimeZoneInfo.ConvertTime(t,zone).DateTime;
        DateTime today=Local(now).Date;var days=new SortedDictionary<DateTime,Day>();
        foreach(var row in rows) {
            DateTime loc=Local(row.Time),day=loc.Date;
            if(day<today)continue;
            if(!days.TryGetValue(day,out var g))days.Add(day,g=new Day{Time=row.Time,High=row.Temperature,Low=row.Temperature,Partial=day==today&&loc.TimeOfDay>TimeSpan.Zero});
            g.High=Math.Max(g.High,row.Temperature);g.Low=Math.Min(g.Low,row.Temperature);
            var p=Get(Get(row.Data,"next_6_hours"),"details");
            if(Local(row.Time.AddHours(6).AddMilliseconds(-1)).Date==day) {
                if(Num(p,"air_temperature_max") is double max)g.High=Math.Max(g.High,max);
                if(Num(p,"air_temperature_min") is double min)g.Low=Math.Min(g.Low,min);
            }
            double score=Math.Abs(loc.TimeOfDay.TotalHours-12);string ds=Symbol(row.Data,"next_6_hours","next_12_hours","next_1_hours");
            if(ds!="unknown"&&score<g.Score){g.Score=score;g.Symbol=ds;}
        }
        var daily=days.Values.Take(6).ToList();
        if(daily.Count>0&&Local(daily[0].Time).Date==today&&daily[0].Symbol=="unknown")daily[0].Symbol=code;
        var hourly=new List<Hour>();
        for(int i=k;i<rows.Count&&hourly.Count<6;i++) {
            if(i>k&&rows[i].Time-rows[i-1].Time>TimeSpan.FromHours(1))break;
            hourly.Add(new(rows[i].Time,rows[i].Temperature,Symbol(rows[i].Data,"next_1_hours","next_6_hours")));
        }
        return new(c.Temperature,code,Condition(code),Num(c.Info,"air_pressure_at_sea_level"),Num(c.Info,"relative_humidity"),Num(c.Info,"wind_speed")*3.6,Direction(Num(c.Info,"wind_from_direction")),daily,hourly);
    }
    public static DateTimeOffset Expiry(DateTimeOffset? expires,DateTimeOffset now)=>expires.HasValue?(expires.Value>now.AddMinutes(15)?expires.Value:now.AddMinutes(15)):now.AddHours(1);
    public static DateTimeOffset Retry(DateTimeOffset? retry, int status, DateTimeOffset now) {
        var min=now.AddMinutes(status==403?360:30);return retry.HasValue&&retry.Value>min?retry.Value:min;
    }
    public static string Fixture(DateTimeOffset now) {
        var start=new DateTimeOffset(now.Year,now.Month,now.Day,now.Hour,0,0,now.Offset);
        var rows=Enumerable.Range(0,144).Select(i=>new {time=start.AddHours(i).ToString("O"),data=new {instant=new {details=new {air_temperature=8+4*Math.Sin(i/24.0*6.283),air_pressure_at_sea_level=1025.8,relative_humidity=80,wind_speed=.9,wind_from_direction=247.5}},next_1_hours=new {summary=new {symbol_code=i<24?"cloudy":i<48?"clearsky_day":"rain"}},next_6_hours=new {summary=new {symbol_code=i<24?"cloudy":i<48?"clearsky_day":"rain"},details=new {air_temperature_min=6+4*Math.Sin(i/24.0*6.283),air_temperature_max=10+4*Math.Sin(i/24.0*6.283)}}}});
        return JsonSerializer.Serialize(new{properties=new{meta=new{units=new{air_temperature="celsius",wind_speed="m/s"}},timeseries=rows}});
    }
}
public sealed record CacheEntry(string Key,string Body,DateTimeOffset Expires,DateTimeOffset? Modified,DateTimeOffset Updated,DateTimeOffset Retry);
public sealed record WeatherResult(Forecast? Forecast,DateTimeOffset Updated,string Message);
public sealed class WeatherClient: IDisposable
{
    readonly HttpClient client;
    readonly string folder;
    CacheEntry? memory;
    public WeatherClient(string folder,HttpMessageHandler? handler=null) {
        this.folder=folder;
        client=handler==null?new HttpClient(new HttpClientHandler{AllowAutoRedirect=false,AutomaticDecompression=DecompressionMethods.GZip|DecompressionMethods.Deflate}):new HttpClient(handler);
        client.Timeout=TimeSpan.FromSeconds(20);
        client.DefaultRequestHeaders.UserAgent.ParseAdd("Meteo-Windows/0.1.4 (+https://github.com/denamiel/Meteo-KDE)");
        client.DefaultRequestHeaders.Accept.ParseAdd("application/json");
        client.MaxResponseContentBufferSize=1_000_000;
    }
    CacheEntry? Read(string key) {
        if(memory?.Key==key)return memory;
        try {
            string path=Path.Combine(folder,"forecast.json");
            if(new FileInfo(path).Length>2_000_000)return null;
            var e=JsonSerializer.Deserialize<CacheEntry>(File.ReadAllText(path));
            return e?.Key==key?e:null;
        } catch {return null;}
    }
    void Save(CacheEntry e) {memory=e;try{Storage.Write(Path.Combine(folder,"forecast.json"),JsonSerializer.Serialize(e));}catch(IOException){}catch(UnauthorizedAccessException){}}
    static Forecast? Model(CacheEntry? e,DateTimeOffset now) {
        try{return e!=null&&!string.IsNullOrEmpty(e.Body)?WeatherData.Parse(e.Body,now,TimeZoneInfo.Local):null;}catch(FormatException){return null;}catch(JsonException){return null;}
    }
    public async Task<WeatherResult> Refresh(Preferences p,CancellationToken cancel) {
        string key=p.Key;var now=DateTimeOffset.UtcNow;var entry=Read(key);var model=Model(entry,now);
        if(entry!=null&&model!=null&&now<entry.Expires)return new(model,entry.Updated,"");
        if(entry!=null&&now<entry.Retry)return new(model,entry.Updated,model==null?"Météo momentanément indisponible":"Dernières prévisions disponibles");
        entry??=new(key,"",DateTimeOffset.MinValue,null,DateTimeOffset.MinValue,DateTimeOffset.MinValue);
        int status=0; DateTimeOffset? retry=null;
        using var req=new HttpRequestMessage(HttpMethod.Get,"https://api.met.no/weatherapi/locationforecast/2.0/complete?"+key);
        if(entry.Modified.HasValue && model!=null)req.Headers.IfModifiedSince=entry.Modified;
        try {
            using var timeout=CancellationTokenSource.CreateLinkedTokenSource(cancel);timeout.CancelAfter(TimeSpan.FromSeconds(20));
            using var resp=await client.SendAsync(req,HttpCompletionOption.ResponseHeadersRead,timeout.Token).ConfigureAwait(false);
            status=(int)resp.StatusCode; now=DateTimeOffset.UtcNow;
            retry=resp.Headers.RetryAfter?.Date??(resp.Headers.RetryAfter?.Delta is TimeSpan delay?now+delay:null);
            if(status==304&&model!=null) {
                entry=entry with{Expires=WeatherData.Expiry(resp.Content.Headers.Expires,now),Updated=now,Retry=DateTimeOffset.MinValue};Save(entry);return new(model,now,"");
            }
            if(status is 200 or 203) {
                if(resp.Content.Headers.ContentLength>1_000_000)throw new FormatException("Réponse trop grande");
                using var input=await resp.Content.ReadAsStreamAsync(timeout.Token).ConfigureAwait(false);
                using var ms=new MemoryStream();byte[] buffer=new byte[8192];int n;
                while((n=await input.ReadAsync(buffer,timeout.Token).ConfigureAwait(false))>0){if(ms.Length+n>1_000_000)throw new FormatException("Réponse trop grande");ms.Write(buffer,0,n);}
                string body=System.Text.Encoding.UTF8.GetString(ms.ToArray());
                model=WeatherData.Parse(body,now,TimeZoneInfo.Local);
                entry=new(key,body,WeatherData.Expiry(resp.Content.Headers.Expires,now),resp.Content.Headers.LastModified,now,DateTimeOffset.MinValue);Save(entry);return new(model,now,"");
            }
        } catch(OperationCanceledException) when(cancel.IsCancellationRequested){throw;}
          catch(Exception e) when(e is HttpRequestException or OperationCanceledException or IOException or FormatException or JsonException){status=0;}
        now=DateTimeOffset.UtcNow;entry=entry with{Retry=WeatherData.Retry(retry,status,now)};Save(entry);
        model=Model(entry,now);return new(model,entry.Updated, model!=null?"Dernières prévisions disponibles":status==0?"Météo indisponible":$"Météo indisponible (HTTP {status})");
    }
    public void Dispose()=>client.Dispose();
}
