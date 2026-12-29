#!/usr/bin/env python3
"""Original ContentPlanner editorial-calendar icon (no external assets)."""
from pathlib import Path
import math, struct, zlib

N = 1024
background = (31, 28, 40)
panel = (48, 43, 64)
paper = (247, 237, 230)
coral = (255, 110, 102)
lavender = (174, 150, 239)
muted = (99, 84, 126)

def box(x,y,cx,cy,hw,hh,r):
    qx,qy=abs(x-cx)-hw+r,abs(y-cy)-hh+r
    return math.hypot(max(qx,0),max(qy,0))+min(max(qx,qy),0)-r

def shade(x,y):
    t=0.10*(1-y/N)+0.04*x/N
    color=tuple(round(v+255*t) for v in background)
    def shape(cx,cy,hw,hh,r,c):
        nonlocal color
        d=box(x,y,cx,cy,hw,hh,r)
        a=max(0,min(1,0.5-d))
        if a: color=tuple(round(v+(w-v)*a) for v,w in zip(color,c))
    # Offset purple folio and warm editorial page.
    shape(515,551,331,313,65,muted)
    shape(495,515,321,310,65,lavender)
    shape(480,498,307,306,57,paper)
    # Two dark binding tabs and coral masthead.
    shape(315,213,20,61,20,background)
    shape(645,213,20,61,20,background)
    shape(480,330,254,45,20,coral)
    # Offset feature story tile with lavender and graphite planning columns.
    shape(363,504,137,91,22,panel)
    shape(363,506,85,4,4,lavender)
    shape(363,476,85,8,8,paper)
    shape(337,543,59,6,6,paper)
    shape(635,504,99,91,22,lavender)
    shape(635,504,56,8,8,background)
    shape(363,665,137,43,18,coral)
    shape(635,665,99,43,18,panel)
    return color

raw=bytearray()
for y in range(N):
    raw.append(0)
    for x in range(N):
        raw.extend(shade(x+.5,y+.5))
def chunk(name,data):
    return struct.pack(">I",len(data))+name+data+struct.pack(">I",zlib.crc32(name+data)&0xffffffff)
path=Path(__file__).resolve().parents[1]/"ContentPlanner/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
path.write_bytes(b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",struct.pack(">IIBBBBB",N,N,8,2,0,0,0))+chunk(b"IDAT",zlib.compress(raw,9))+chunk(b"IEND",b""))
print(path.name,path.stat().st_size,"bytes")
# Native macOS uses the same artwork in its required 1x and 2x icon slots.
import json, subprocess
mac_dir=path.parents[1]/"MacAppIcon.appiconset"
mac_dir.mkdir(exist_ok=True)
images=[]
for base in (16,32,128,256,512):
    for scale in (1,2):
        pixels=base*scale
        name=f"icon-{base}@{scale}x.png"
        subprocess.run(["sips","-z",str(pixels),str(pixels),str(path),"--out",str(mac_dir/name)],check=True,stdout=subprocess.DEVNULL)
        images.append({"filename":name,"idiom":"mac","size":f"{base}x{base}","scale":f"{scale}x"})
(mac_dir/"Contents.json").write_text(json.dumps({"images":images,"info":{"author":"xcode","version":1}},indent=2)+"\n")
