#!/usr/bin/env python3
"""Build a portable IANA transition table using the build host's tzdata / zdump.
Only installed at package creation; no runtime Python requirement."""
import datetime as dt
import json
import os
import pathlib
import re
import subprocess
from zoneinfo import ZoneInfo, available_timezones
UTC=dt.timezone.utc
start=int(dt.datetime(2024,1,1,tzinfo=UTC).timestamp())
end=int(dt.datetime(2046,1,1,tzinfo=UTC).timestamp())
zones={}
version_line=pathlib.Path("/usr/share/zoneinfo/tzdata.zi").read_text().splitlines()[0]
version=re.fullmatch(r"# version ([0-9]{4}[a-z]+)",version_line)
if not version:raise RuntimeError("Cannot identify IANA tzdata release: "+version_line)
version=version.group(1)
env=dict(os.environ,LC_ALL="C",TZ="UTC")
for name in sorted(available_timezones()):
    if name.startswith(("posix/","right/")) or name=="localtime":continue
    z=ZoneInfo(name)
    initial=int(dt.datetime.fromtimestamp(start,UTC).astimezone(z).utcoffset().total_seconds())
    arr=[start,initial]
    # zdump reports both sides of each discontinuity, in UTC, including far-date sentinels.
    raw=subprocess.check_output(["zdump","-V","-c","2024,2046",name],env=env,text=True)
    for line in raw.splitlines():
        match=re.match(r"^\S+\s+(.+?) UT = .*? gmtoff=(-?\d+)\s*$",line)
        if not match or not re.search(r" (?:202[4-9]|203[0-9]|204[0-5])$",match[1]):continue
        stamp=int(dt.datetime.strptime(match[1],"%a %b %d %H:%M:%S %Y").replace(tzinfo=UTC).timestamp())
        off=int(match[2])
        if start<stamp<end and off!=arr[-1]:arr.extend([stamp,off])
    zones[name]=arr
    # Compare independently with zoneinfo on both sides of each recorded transition.
    for i in range(2,len(arr),2):
        t=arr[i]
        for s,want in [(t-1,arr[i-1]),(t,arr[i+1])]:
            assert int(dt.datetime.fromtimestamp(s,UTC).astimezone(z).utcoffset().total_seconds())==want,(name,s,want)
    for year in range(2024,2046):
        for month in (1,4,7,10):
            t=int(dt.datetime(year,month,15,tzinfo=UTC).timestamp())
            expected=int(dt.datetime.fromtimestamp(t,UTC).astimezone(z).utcoffset().total_seconds())
            assert expected==next(arr[i+1] for i in range(len(arr)-2,-1,-2) if arr[i]<=t),(name,t)
target=pathlib.Path("package/contents/ui/ZoneData.js")
target.write_text(".pragma library\nvar version="+json.dumps(version)+"\nvar start="+str(start)+"\nvar end="+str(end)+"\nvar zones="+json.dumps(zones,separators=(",",":"),ensure_ascii=True)+"\n")
print("ZoneData",version,len(zones),target.stat().st_size)
