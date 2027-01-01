"""Stamp an original coastal plate and interchangeable digits in Blender 4.5.9."""
from math import cos, sin, pi, hypot
from pathlib import Path
import bpy

assert bpy.app.version == (4, 5, 9)
bpy.ops.wm.read_factory_settings(use_empty=True)
TARGET = Path(__file__).resolve().parents[3] / "game/vehicles/models/registration.glb"
points, faces, colors = [], [], []
INK, STEEL, WHITE = "102446", "adb4bb", "fff5db"


def finish(name):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([(x/1000, -z/1000, y/1000) for x,y,z in points], [], faces)
    attr = mesh.color_attributes.new(name="Color", type="BYTE_COLOR", domain="POINT")
    for entry, code in zip(attr.data, colors):
        entry.color_srgb = [v / 255 for v in bytes.fromhex(code)] + [1]
    mesh.update()
    bpy.context.collection.objects.link(bpy.data.objects.new(name, mesh))
    points.clear()
    faces.clear()
    colors.clear()


def rim(x, y, layers, steps=5, cap=True):
    # Half extents, corner radius, depth and surface colour in millimetres.
    n = 4*(steps+1)
    for row, (w,h,r,z,color) in enumerate(layers):
        start = len(points)
        for corner, (sx,sy) in enumerate([(1,1),(-1,1),(-1,-1),(1,-1)]):
            for k in range(steps+1):
                a = (corner+k/steps)*pi/2
                points.append((x+sx*(w-r)+r*cos(a), y+sy*(h-r)+r*sin(a), z))
                colors.append(color)
        if row:
            for i in range(n):
                a, b = start+i, start+(i+1)%n
                faces.append((a-n,b-n,b,a))
    if cap:
        faces.append(tuple(range(start,start+n)))


def stamp(path, width=12, color=INK, z=4):
    # Bevelled continuous strokes. Bisect the tangent at each corner.
    base = len(points)
    for i, (x,y) in enumerate(path):
        first, last = path[max(0,i-1)], path[min(i+1,len(path)-1)]
        dx, dy = last[0]-first[0], last[1]-first[1]
        f = width / (2*hypot(dx,dy))
        for side, height in [(1.23,0),(1,1.6),(-1,1.6),(-1.23,0)]:
            points.append((x-dy*f*side, y+dx*f*side, z+height))
            colors.append(color)
        if i:
            for j in range(3):
                a = base + 4*i+j
                faces.append((a-4,a-3,a+1,a))


def letter(key, x, y, scale=1, weight=12, ink=INK):
    for path in strokes[key]:
        stamp([(x+scale*u,y+scale*v) for u,v in path],weight,ink)


bowl = [(-24,-41),(-24,40),(12,40),(20,37),(24,29),(24,12),(20,5),(12,1),(-24,1)]
strokes = {
    "P":[bowl], "R":[bowl, [(-3,1),(27,-41)]],
    "0":[[(-24,0),(-24,26),(-21,35),(-13,40),(13,40),(21,35),(24,26),
          (24,-26),(21,-35),(13,-40),(-13,-40),(-21,-35),(-24,-26),(-24,1)]],
    "1":[[(-18,24),(2,40),(2,-40)],[(-18,-40),(22,-40)]],
    "2":[[(-24,20),(-23,31),(-16,39),(12,40),(21,35),(24,23),(20,12),
          (-21,-26),(-24,-40),(26,-40)]],
    "3":[[(-25,40),(23,40),(0,7),(15,6),(23,-2),(24,-26),(19,-36),
          (12,-40),(-13,-40),(-22,-35),(-24,-25)]],
    "4":[[(14,-41),(14,41),(-25,-14),(29,-14)]],
    "5":[[(24,40),(-21,40),(-23,2),(-10,8),(13,8),(22,1),(24,-25),
          (20,-35),(12,-40),(-14,-40),(-24,-30)]],
    "6":[[(18,42),(-16,12),(-23,-2),(-23,-27),(-18,-36),(-11,-40),
          (12,-40),(21,-35),(24,-25),(24,-7),(18,1),(10,4),(-11,4),(-21,0)]],
    "A":[[(-26,-40),(0,40),(26,-40)],[(-16,-12),(16,-12)]],
    "C":[[(23,27),(15,39),(-12,39),(-23,28),(-23,-28),(-12,-39),(15,-39),(23,-27)]],
    "I":[[(0,40),(0,-40)]],
    "F":[[(-23,-40),(-23,40),(24,40)],[(-23,4),(14,4)]],
}

strokes.update({
    "D":[[(-23,-40),(-23,40),(8,40),(22,27),(22,-25),(8,-40),(-23,-40)]],
    "E":[[(24,40),(-23,40),(-23,-40),(24,-40)],[(-23,0),(15,0)]],
    "G":[[(23,27),(15,39),(-12,39),(-23,28),(-23,-28),(-12,-39),
          (15,-39),(23,-27),(23,-4),(2,-4)]],
    "T":[[(-27,40),(27,40)],[(0,40),(0,-41)]],
})


def series(name, prefix, enamel, accent):
    rim(0,0,[(250,83,16,-32,"10131a"),(250,83,16,-3,"19202c"),
             (247,80,14,1,"465065"),(242,75,12,2,"111723"),(240,73,11,3,STEEL),
             (238,71,10,5,enamel),(234,67,8,6,INK),(231,64,7,4,enamel)])
    for x in (-214,214):
        rim(x,0,[(10,10,9,4,INK),(8,8,7,6,STEEL),(6,6,5,8,"e4e3df")],3)
        rim(x,0,[(4,1,0.7,8.3,INK)],1)
        rim(x,0,[(1,4,0.7,8.4,INK)],1)
    for i, key in enumerate(name):
        letter(key,(i-(len(name)-1)/2)*14,54,.15,2.4,accent)
    for x in (-130,130):
        rim(x,54,[(69,1.4,1,4.3,accent)],1)
    for key,x in zip(prefix+"0",(-145,-69,69)):
        letter(key,x,-7)
    if name == "PACIFIC":
        rim(0,-5,[(16,16,15.8,4.4,"e86929")])
        for i in range(3):
            rim(0,-9-5*i,[(18-i*2,1.6,1,4.9,"177385")],2)
    elif name == "RIDGE":
        stamp([(-24,-19),(-4,13),(17,-19)],6,accent)
        stamp([(-2,-19),(11,0),(25,-19)],5,INK)
    else:
        for y in (-15,-2,11):
            stamp([(x,y+3*sin(x*.145)) for x in range(-21,22,3)],5,accent)
    finish(name)


series("PACIFIC","PR",WHITE,"ad3521")
series("RIDGE","RG","ffb849","792611")
series("TIDE","TD","94e1d9","135883")
for i in range(1,7):
    letter(str(i),145,-7)
    finish("Digit"+str(i))
bpy.ops.export_scene.gltf(filepath=str(TARGET),export_format="GLB",export_vertex_color="ACTIVE",
                          export_animations=False,export_cameras=False)
