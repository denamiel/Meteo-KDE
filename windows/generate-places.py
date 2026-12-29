"""Generate an offline world + official French communes index for the packaged app."""
import argparse, csv, gzip, hashlib, io, pathlib, urllib.request, zipfile
parser=argparse.ArgumentParser()
parser.add_argument("--cities",type=pathlib.Path)
parser.add_argument("--communes",type=pathlib.Path,default=pathlib.Path("windows/data/communes-fr.tsv.gz"))
parser.add_argument("--output",type=pathlib.Path,default=pathlib.Path("windows/src/Assets/places.tsv.gz"))
args=parser.parse_args()
if args.cities:
    raw=args.cities.read_bytes()
else:
    req=urllib.request.Request("https://download.geonames.org/export/dump/cities500.zip",headers={"User-Agent":"Mirivue-Meteo-build/0.1.6 (+https://github.com/denamiel/Meteo-KDE)"})
    with urllib.request.urlopen(req,timeout=60) as response:
        raw=response.read(25_000_001)
if len(raw)>25_000_000: raise ValueError("GeoNames archive too large")
print("GeoNames cities500 SHA256:",hashlib.sha256(raw).hexdigest())
communes_raw=args.communes.read_bytes()
expected="1e2ec6c4854796c1f8786a93ae27aeea2922309a791a539755b06e65830f968f"
if hashlib.sha256(communes_raw).hexdigest()!=expected: raise ValueError("French commune index fingerprint mismatch")
with gzip.GzipFile(fileobj=io.BytesIO(communes_raw)) as file:
    communes=[tuple(line.rstrip("\n").split("\t")) for line in io.TextIOWrapper(file,encoding="utf-8")]
if len(communes)!=34969 or any(len(row)!=10 for row in communes) or len({row[9] for row in communes})!=len(communes):
    raise ValueError("French commune index incomplete")
covered={row[2] for row in communes}
if covered!={"FR","GP","MQ","GF","RE","YT"}: raise ValueError("Unexpected coverage")
with zipfile.ZipFile(io.BytesIO(raw)) as z:
    entry=z.getinfo("cities500.txt")
    if entry.file_size>90_000_000: raise ValueError("GeoNames data too large")
    rows=[]
    for row in csv.reader(io.TextIOWrapper(z.open(entry),encoding="utf-8"),delimiter="\t",quoting=csv.QUOTE_NONE):
        if len(row)!=19 or row[6]!="P" or not row[1] or not row[8] or not row[17] or row[8] in covered: continue
        lat,lon=float(row[4]),float(row[5])
        if not (-90<=lat<=90 and -180<=lon<=180): continue
        alt=row[15] or row[16]
        if alt and not -400<=int(alt)<=9000: alt=""
        name=row[1][:120];ascii_name=row[2][:120]; country=row[8];admin=row[10][:24];zone=row[17][:100]
        rows.append((name,ascii_name,country,admin,f"{lat:.4f}",f"{lon:.4f}",alt,zone,row[14] or "0"))
if not 100000<len(rows)<500000: raise ValueError("Unexpected city count")
print(f"Official French communes: {len(communes)}; GeoNames international: {len(rows)}")
rows.extend(communes)
args.output.parent.mkdir(parents=True,exist_ok=True)
with args.output.open("wb") as target, gzip.GzipFile(filename="",mode="wb",fileobj=target,mtime=0) as compressed:
    compressed.write(("\n".join("\t".join(x) for x in rows)+"\n").encode())
print(f"Total places: {len(rows)}, compressed bytes: {args.output.stat().st_size}")
