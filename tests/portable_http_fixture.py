#!/usr/bin/env python3
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json,pathlib,sys,time,urllib.parse,threading
portfile,logfile=map(pathlib.Path,sys.argv[1:3])
lock=threading.Lock()
class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        params=urllib.parse.parse_qs(urllib.parse.urlsplit(self.path).query)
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
