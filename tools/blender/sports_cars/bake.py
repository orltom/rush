"""Orthographic bake of a rolled hexagonal grille, in millimetres."""
from math import cos, sin, pi, sqrt
from pathlib import Path
import struct
import zlib

import bpy
from mathutils.bvhtree import BVHTree
import numpy as np

assert bpy.app.version == (4, 5, 9)
bpy.ops.wm.read_factory_settings(use_empty=True)
target = Path(__file__).resolve().parents[3] / "game/vehicles/materials"
points, faces = [], []
# Duplicate boundary cells so the normal and horizon samples tile at both seams.
pitch = 32
size = 256
for row in range(-1, 6):
    for col in range(-1, 5):
        x = pitch * (col + (row % 2) / 2)
        y = pitch * sqrt(3) / 2 * row
        for step in range(25):
            a = step * pi / 48
            radius = (13.5 + 2.5*cos(a)) / cos(pi/6)
            for i in range(6):
                theta = (i+.5)*pi/3
                points.append((x+radius*cos(theta), y+radius*sin(theta), 2.5*sin(a)))
            if step:
                for i in range(6):
                    j, k = len(points)-6+i, len(points)-6+(i+1)%6
                    faces.append((j-6,k-6,k,j))
mesh = bpy.data.meshes.new("Grille")
mesh.from_pydata(points, [], faces)
mesh.update()
tree = BVHTree.FromPolygons([v.co for v in mesh.vertices], faces)
height = np.full((size,size),-6.0)
normal = np.zeros((size,size,3))
normal[:,:,2] = 1
dx, dy = pitch*4/size, pitch*2*sqrt(3)/size
for v in range(size):
    for u in range(size):
        hit, n, _, _ = tree.ray_cast(((u+.5)*dx,(v+.5)*dy,10),(0,0,-1))
        if hit is not None:
            height[v,u] = hit.z
            normal[v,u] = n
# Estimate local occlusion by integrating the horizon in eight azimuths.
ao = np.ones_like(height)
for x,y in [(1,0),(1,1),(0,1),(-1,1),(-1,0),(-1,-1),(0,-1),(1,-1)]:
    slope = np.zeros_like(height)
    for distance in (1,2,4,8,16,24,32):
        dz = np.roll(height,(distance*y,distance*x),(0,1))-height
        slope = np.maximum(slope,dz/(distance*np.hypot(dx*x,dy*y)))
    ao -= slope**2/(1+slope**2)/8
metal = height > 0
orm = np.stack((ao,np.where(metal,.31+.16*(1-normal[:,:,2]),.87),.78*metal),axis=-1)


def chunk(tag, data):
    return struct.pack(">I",len(data))+tag+data+struct.pack(">I",zlib.crc32(tag+data))


def save(name, data):
    # Linear RGB8, +Y tangents. Do not apply a display transform to data maps.
    rows = np.rint(np.clip(data,0,1)*255).astype("uint8")[::-1]
    raw = b"".join(b"\0"+row.tobytes() for row in rows)
    header = struct.pack(">IIBBBBB",size,size,8,2,0,0,0)
    (target/name).write_bytes(b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",header)+
        chunk(b"IDAT",zlib.compress(raw,9))+chunk(b"IEND",b""))


assert normal[:,:,2].min() > 0 and .1 < metal.mean() < .45
save("grille_normal.png",normal*.5+.5)
save("grille_orm.png",orm)
print(len(mesh.polygons)*2, "triangles,", metal.mean(), "coverage")
