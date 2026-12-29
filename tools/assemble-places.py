#!/usr/bin/env python3
"""Reassemble the pinned GeoNames snapshot from repository blobs, offline."""
from pathlib import Path
import hashlib
root=Path(__file__).resolve().parents[1]
parts=root/"location-data/world"
dest=root/"package/contents/locations/places.tsv.gz"
expected="97a2894434ccdc70c4bc3d6dcb75f84b24672d144000ca7d849ec56d05e99225"
data=b"".join((parts/f"places.tsv.gz.part-{i:02}").read_bytes() for i in range(8))
if hashlib.sha256(data).hexdigest()!=expected:
    raise SystemExit("GeoNames snapshot checksum mismatch")
if not dest.exists() or dest.read_bytes()!=data:
    temp=dest.with_suffix(".tmp")
    temp.write_bytes(data)
    temp.replace(dest)
print(f"GeoNames snapshot verified: {len(data)} bytes")
