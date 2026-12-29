"""Generate compact offline GeoNames city index for the packaged app."""
import argparse, csv, gzip, hashlib, io, pathlib, urllib.request, zipfile
parser=argparse.ArgumentParser()
parser.add_argument("--cities",type=pathlib.Path)
parser.add_argument("--output",type=pathlib.Path,default=pathlib.Path("windows/src/Assets/places.tsv.gz"))
args=parser.parse_args()
if args.cities:
    raw=args.cities.read_bytes()
else:
    req=urllib.request.Request("https://download.geonames.org/export/dump/cities500.zip",headers={"User-Agent":"Mirivue-Meteo-build/0.1.5 (+https://github.com/denamiel/Meteo-KDE)"})
    with urllib.request.urlopen(req,timeout=60) as response:
        raw=response.read(25_000_001)
if len(raw)>25_000_000: raise ValueError("GeoNames archive too large")
print("GeoNames cities500 SHA256:",hashlib.sha256(raw).hexdigest())
with zipfile.ZipFile(io.BytesIO(raw)) as z:
    entry=z.getinfo("cities500.txt")
    if entry.file_size>90_000_000: raise ValueError("GeoNames data too large")
    rows=[]
    for row in csv.reader(io.TextIOWrapper(z.open(entry),encoding="utf-8"),delimiter="\t",quoting=csv.QUOTE_NONE):
        if len(row)!=19 or row[6]!="P" or not row[1] or not row[8] or not row[17]: continue
        lat,lon=float(row[4]),float(row[5])
        if not (-90<=lat<=90 and -180<=lon<=180): continue
        alt=row[15] or row[16]
        if alt and not -400<=int(alt)<=9000: alt=""
        name=row[1][:120];ascii_name=row[2][:120]; country=row[8];admin=row[10][:24];zone=row[17][:100]
        rows.append((name,ascii_name,country,admin,f"{lat:.4f}",f"{lon:.4f}",alt,zone,row[14] or "0"))
if not 100000<len(rows)<500000: raise ValueError("Unexpected city count")
args.output.parent.mkdir(parents=True,exist_ok=True)
with args.output.open("wb") as target, gzip.GzipFile(filename="",mode="wb",fileobj=target,mtime=0) as compressed:
    compressed.write(("\n".join("\t".join(x) for x in rows)+"\n").encode())
print(f"GeoNames places: {len(rows)}, compressed bytes: {args.output.stat().st_size}")
