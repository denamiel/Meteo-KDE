#!/usr/bin/env python3
"""Build a deterministic offline French municipality index from saved API Géo JSON."""
import argparse
import gzip
import json
from pathlib import Path
import unicodedata

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("communes", type=Path)
parser.add_argument("departements", type=Path)
parser.add_argument("output", type=Path)
args = parser.parse_args()
communes = json.loads(args.communes.read_text())
departements = {item["code"]: item["nom"] for item in json.loads(args.departements.read_text())}
tz = {"971":"America/Guadeloupe", "972":"America/Martinique", "973":"America/Cayenne", "974":"Indian/Reunion", "976":"Indian/Mayotte"}
cc = {"971":"GP", "972":"MQ", "973":"GF", "974":"RE", "976":"YT"}
rows = []
for place in communes:
    if not place.get("centre") or not place["centre"].get("coordinates"):
        continue
    lon, lat = place["centre"]["coordinates"]
    d = place.get("codeDepartement", "")
    name = place["nom"]
    ascii_name = "".join(c for c in unicodedata.normalize("NFKD", name) if not unicodedata.combining(c))
    admin = f"{departements.get(d,d)} ({d})" if d else ""
    row = [name, ascii_name, cc.get(d,"FR"), admin, f"{lat:.4f}", f"{lon:.4f}", "", tz.get(d,"Europe/Paris"), str(place.get("population") or 0), place["code"]]
    if any("\t" in field or "\n" in field for field in row):
        raise ValueError(f"Unescaped delimiter for {place['code']}")
    rows.append("\t".join(row))
args.output.write_bytes(gzip.compress(("\n".join(rows)+"\n").encode(),compresslevel=9,mtime=0))
print(f"{len(rows)} communes")
