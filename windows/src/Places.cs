using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Reflection;
using System.Text;
namespace MeteoWindows;
public sealed record Place(string Name,string Ascii,string Country,string Region,double Latitude,double Longitude,int? Altitude,string Zone,int Population,string? InseeCode=null)
{
    public string Label {
        get {
            if(InseeCode is not null) {
                int i=Region.LastIndexOf(" (",StringComparison.Ordinal);
                if(i>0&&Region.EndsWith(")",StringComparison.Ordinal)) {
                    string department=Region[..i], code=Region[(i+2)..^1];
                    return $"{Name} ({code}) – {department}, France";
                }
            }
            return $"{Name} ({Country}{(string.IsNullOrEmpty(Region)?"":", "+Region)})";
        }
    }
}
public sealed class Places
{
    readonly List<Place> entries;
    Places(List<Place> entries){this.entries=entries;}
    public int Count=>entries.Count;
    public static Places Read(TextReader reader) {
        var list=new List<Place>();string? line;
        while((line=reader.ReadLine())!=null){
            var v=line.Split('\t');
            if((v.Length!=9&&v.Length!=10)||!double.TryParse(v[4],NumberStyles.Float,CultureInfo.InvariantCulture,out double lat)||!double.TryParse(v[5],NumberStyles.Float,CultureInfo.InvariantCulture,out double lon)||!double.IsFinite(lat)||!double.IsFinite(lon)||Math.Abs(lat)>90||Math.Abs(lon)>180)continue;
            int? alt=int.TryParse(v[6],NumberStyles.Integer,CultureInfo.InvariantCulture,out int a)&&a>=-400&&a<=9000?a:null;
            int.TryParse(v[8],NumberStyles.Integer,CultureInfo.InvariantCulture,out int pop);
            list.Add(new(v[0],v[1],v[2],v[3],lat,lon,alt,v[7],pop,v.Length==10?v[9]:null));
        }
        return new(list);
    }
    public static Places Open(){
        using var stream=Assembly.GetExecutingAssembly().GetManifestResourceStream("MeteoWindows.Places")??throw new IOException("Offline place index is missing");
        using var gz=new GZipStream(stream,CompressionMode.Decompress);
        using var reader=new StreamReader(gz,Encoding.UTF8);
        return Read(reader);
    }
    static string Normalize(string s){
        var b=new StringBuilder();foreach(char c in s.Normalize(NormalizationForm.FormD)){if(CharUnicodeInfo.GetUnicodeCategory(c)!=UnicodeCategory.NonSpacingMark)b.Append(char.ToLowerInvariant(c));}
        return b.ToString();
    }
    public List<Place> Search(string query){
        query=Normalize(query.Trim());if(query.Length<2||query.Length>120)return new();
        return entries.Select(p=>(Place:p,Name:Normalize(p.Name),Ascii:Normalize(p.Ascii)))
            .Where(x=>x.Name.Contains(query,StringComparison.Ordinal)||x.Ascii.Contains(query,StringComparison.Ordinal))
            .OrderBy(x=>x.Name==query||x.Ascii==query?0:x.Name.StartsWith(query,StringComparison.Ordinal)||x.Ascii.StartsWith(query,StringComparison.Ordinal)?1:2)
            .ThenByDescending(x=>x.Place.Population).ThenBy(x=>x.Place.Name,StringComparer.Ordinal).Take(20).Select(x=>x.Place).ToList();
    }
    public static double Distance(double lat,double lon,double lat2,double lon2){
        double rad=Math.PI/180;
        double a=Math.Pow(Math.Sin((lat2-lat)*rad/2),2)+Math.Cos(lat*rad)*Math.Cos(lat2*rad)*Math.Pow(Math.Sin((lon2-lon)*rad/2),2);
        return 2*6371*Math.Asin(Math.Sqrt(Math.Clamp(a,0,1)));
    }
    public Place? Nearest(double lat,double lon,double maxKm=25) {
        Place? closest=null;
        foreach(var p in entries){
            if(Math.Abs(p.Latitude-lat)>maxKm/110)continue;
            double d=Distance(lat,lon,p.Latitude,p.Longitude);
            if(d<=maxKm){closest=p;maxKm=d;}
        }
        return closest;
    }
}
