#!/usr/bin/env python3
"""Reassemble the pinned shared Windows + KDE location snapshot from repository blobs, offline."""
from pathlib import Path
import hashlib
root=Path(__file__).resolve().parents[1]
parts=root/"location-data/world"
dest=root/"package/contents/locations/places.tsv.gz"
expected="350a1f5bae71a849ecabbdaee7358ba2b0d4478071ccd0a84b3165795a2991f4"
data=b"".join((parts/f"places.tsv.gz.part-{i:02}").read_bytes() for i in range(10))
if hashlib.sha256(data).hexdigest()!=expected:
    raise SystemExit("Shared location snapshot checksum mismatch")
if not dest.exists() or dest.read_bytes()!=data:
    temp=dest.with_suffix(".tmp")
    temp.write_bytes(data)
    temp.replace(dest)
print(f"GeoNames snapshot verified: {len(data)} bytes")
