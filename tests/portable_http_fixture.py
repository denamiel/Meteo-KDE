#!/usr/bin/env python3
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json,pathlib,sys,time,urllib.parse,threading,datetime,email.utils
portfile,logfile=map(pathlib.Path,sys.argv[1:3])
lock=threading.Lock()
weather_calls=0
last_modified=email.utils.formatdate(time.time()-120,usegmt=True)
def forecast():
    now=datetime.datetime.now(datetime.timezone.utc).replace(minute=0,second=0,microsecond=0)
    rows=[]
    for i in range(144):
        rows.append({"time":(now+datetime.timedelta(hours=i)).isoformat().replace("+00:00","Z"),"data":{
          "instant":{"details":{"air_temperature":8,"air_pressure_at_sea_level":1012,"relative_humidity":50,"wind_speed":1,"wind_from_direction":180}},
          "next_1_hours":{"summary":{"symbol_code":"cloudy"}},"next_6_hours":{"summary":{"symbol_code":"cloudy"},"details":{"air_temperature_min":6,"air_temperature_max":9}}
        }})
    return {"properties":{"meta":{"units":{"air_temperature":"celsius","wind_speed":"m/s"}},"timeseries":rows}}
class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        global weather_calls
        url=urllib.parse.urlsplit(self.path)
        params=urllib.parse.parse_qs(url.query)
        if url.path.startswith("/weatherapi/"):
            with lock:
                weather_calls+=1
                call=weather_calls
                with logfile.open("a") as out:out.write(json.dumps({"weather":call,"params":params,"userAgent":self.headers.get("User-Agent"),"modified":self.headers.get("If-Modified-Since"),"accept":self.headers.get("Accept")})+"\n")
            status=200 if call==1 else 304 if call==2 and self.headers.get("If-Modified-Since")==last_modified else 429 if call==3 else 400
            body=json.dumps(forecast()).encode() if status==200 else b""
            self.send_response(status)
            self.send_header("Content-Type","application/json")
            self.send_header("Expires",email.utils.formatdate(time.time()+3600,usegmt=True))
            if status==200:self.send_header("Last-Modified",last_modified)
            if status==429:self.send_header("Retry-After","1800")
            self.send_header("Content-Length",str(len(body)));self.end_headers()
            if body:self.wfile.write(body)
            return
        q=params.get("name",[""])[0]
        with lock:
            with logfile.open("a") as out:out.write(json.dumps(params,ensure_ascii=False)+"\n")
        status=200;headers={};payload={"results":[]}
        if q=="Conflans":payload={"results":[{"name":"Conflans","admin4":"Albertville","admin2":"Savoie","latitude":45.6669,"longitude":6.3978,"elevation":337,"timezone":"Europe/Paris"}]}
        elif q=="Slow":time.sleep(3);payload={"results":[{"name":"Stale","latitude":1,"longitude":2}]}
        elif q=="Sainte-Clotilde":payload={"results":[{"name":"Sainte-Clotilde","admin4":"Saint-Denis","admin2":"Réunion","latitude":-20.90429,"longitude":55.47826,"elevation":133,"timezone":"Indian/Reunion"}]}
        elif q=="Timeout":time.sleep(14)
        elif q=="Limited":status=429;headers={"Retry-After":"120"}
        elif q=="Invalid":payload="{" 
        body=(payload if isinstance(payload,str) else json.dumps(payload)).encode()
        try:
            self.send_response(status);self.send_header("Content-Type","application/json")
            for k,v in headers.items():self.send_header(k,v)
            self.send_header("Content-Length",str(len(body)));self.end_headers();self.wfile.write(body)
        except (BrokenPipeError,ConnectionResetError):pass
    def log_message(self,*args):pass
server=ThreadingHTTPServer(("127.0.0.1",0),Handler)
portfile.write_text(str(server.server_port));server.serve_forever()
