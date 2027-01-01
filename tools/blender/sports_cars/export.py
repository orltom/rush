"""Build the original Pacific sports cars with Blender 4.5.9, in metres."""
from math import cos, sin, pi, copysign
from pathlib import Path
import bpy

assert bpy.app.version == (4, 5, 9)
bpy.ops.wm.read_factory_settings(use_empty=True)
TARGET = Path(__file__).resolve().parents[3] / "game/vehicles/models"
N = 128


def part(name, points, faces, finish):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([(x, -z, y) for x, y, z in points], [], faces)
    mesh.update()
    for face in mesh.polygons:
        face.use_smooth = True
    material = bpy.data.materials.get(finish) or bpy.data.materials.new(finish)
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def ring(row, i, body=False):
    y, width, nose, tail, power = row
    a = i * 2 * pi / N
    x, z = (copysign(abs(t) ** power, t) for t in (cos(a), sin(a)))
    if body:
        # Haunches peak above the axles. Keep the lamp and exhaust seats continuous.
        swell = abs(x) ** 5 * sin(abs(z) * pi * 0.82) ** 2
        y += swell * max(0, min(0.092, (y - 0.46) * 0.35))
        width += swell * 0.026
    return x * width, y, z * (tail if z >= 0 else nose)


def loft(name, rows, finish, body=False):
    points = [ring(row, i, body) for row in rows for i in range(N)]
    faces = []
    for r in range(len(rows) - 1):
        for i in range(N):
            a, b = r * N + i, r * N + (i + 1) % N
            faces.append((a, a + N, b + N, b))
    top = len(points) - N
    faces.append(tuple(reversed(range(top, top + N))))
    return part(name, points, faces, finish)


# Sweep closed profiles across the deck. Each station is (x, y, z).
def sweep(name, stations, profile, finish):
    points, faces = [], []
    n = len(profile)
    for x, y, z, scale in stations:
        for dy, dz in profile:
            points.append((x, y + dy*scale, z + dz*scale))
    for i in range(len(stations)-1):
        for j in range(n):
            a, b = i*n+j, i*n+(j+1)%n
            faces.append((a, b, b+n, a+n))
    faces.extend([tuple(reversed(range(n))), tuple(range(len(points)-n, len(points)))])
    return part(name, points, faces, finish)


def surround(glass, sail, pillar):
    # Rear sail panels and windscreen surround follow the same stations as the glass.
    for side in (-1, 1):
        for label, start, count in [("Sail", 6, sail), ("Pillar", -15, pillar)]:
            points, faces = [], []
            for r, row in enumerate(glass):
                for k in range(count):
                    i = start + k
                    x, y, z = ring(row, i if side == 1 else N//2-i)
                    points.append((x*1.014, y+.004, z*1.009))
                    if k and r:
                        a = len(points)-1
                        faces.append((a-count-1, a-1, a, a-count)[::side])
            part(label + ("L" if side < 0 else "R"), points, faces, "Enamel")


def flank(side, name, rows, finish):
    pts, quads = [], []
    for z, x, bottom, top in rows:
        for f, bulge in [(0,0),(.1,.014),(.8,.019),(1,0)]:
            pts.append((side*(x+bulge), bottom+(top-bottom)*f, z))
    for a in range(len(pts)-4):
        if a%4 != 3:
            quads.append((a,a+1,a+5,a+4)[::side])
    part(name+("L" if side < 0 else "R"), pts, quads, finish)


def balanced():
    # Height, half beam, nose reach, tail reach, corner exponent.
    loft("Body", [
        (.16,.86,1.91,1.91,.25), (.20,.94,2.05,1.98,.25),
        (.27,.96,2.11,2.05,.25), (.36,.97,2.13,2.10,.25),
        (.44,.99,2.14,2.135,.26), (.49,.99,2.14,2.14,.27),
        (.55,.98,2.13,2.125,.29), (.62,.965,2.10,2.08,.31),
        (.675,.98,2.06,2.055,.32), (.705,1.00,2.02,2.052,.33),
        (.76,1.014,1.94,2.061,.35), (.82,1.015,1.84,2.086,.37),
        (.855,1.006,1.74,2.10,.39), (.88,.986,1.64,2.112,.41),
        (.896,.975,1.54,2.116,.43), (.91,.95,1.44,2.098,.45),
        (.924,.91,1.34,1.97,.48), (.934,.85,1.24,1.79,.52),
        (.937,.75,1.12,1.64,.55)
    ], "Enamel", True)

    glass = [(.91,.866,1.19,1.77,.62), (.99,.847,1.06,1.62,.64),
             (1.08,.815,.91,1.41,.66), (1.17,.77,.73,1.17,.68),
             (1.25,.706,.53,.89,.7), (1.29,.663,.39,.70,.72)]
    loft("Glazing", glass, "Glass")
    loft("Canopy", [(1.242,.72,.56,.93,.7), (1.271,.709,.50,.84,.7),
                    (1.305,.648,.39,.68,.73), (1.328,.52,.24,.50,.78),
                    (1.337,.32,.09,.35,.8)], "Enamel")
    surround(glass, 11, 3)
    # A rolled trailing edge with a recessed centre and upturned tips.
    sweep("Ducktail", [(x, .935+.087*x*x, 2.04-.29*x**4, 1-.64*x**6)
                       for x in (i/32 for i in range(-30,31))],
          [(-.065,-.13),(-.018,-.14),(.035,.045),(.03,.069),(.006,.069),(-.053,.024)],
          "Enamel")
    sweep("CarbonLip", [(x, .935+.087*x*x, 2.04-.29*x**4, 1-.64*x**6)
                        for x in (i/32 for i in range(-30,31))],
          [(.032,.012),(.052,.078),(.045,.094),(.025,.09)], "Carbon")

    # Recessed side blades ahead of the rear axle, with painted leading shoulders.
    for side in (-1, 1):
        flank(side, "CarbonScoop", [(.05,1,.385,.39),(.49,1.012,.34,.58),
                              (.73,1.025,.32,.713),(.82,1.025,.34,.74)], "Carbon")
        flank(side, "Shoulder", [(.75,1.012,.305,.335),(.83,1.055,.31,.762),
                           (.89,1.052,.43,.80),(1.13,1.005,.76,.905),
                           (1.55,.976,.79,.92),(1.76,.93,.82,.87)], "Enamel")
        flank(side, "CarbonSill", [(-.99,.956,.24,.29),(-.84,1,.21,.275),
                             (.5,1.02,.206,.3),(.92,1.035,.225,.34)], "Carbon")

    # Angled vanes across the lower rear glass, leaving the top clear.
    for k in range(3):
        y, z = .991+k*.055, 1.62-k*.116
        sweep("CarbonVane"+str(k), [(x,y,z-.55*x*x,1-.6*x*x)
              for x in (i/32 for i in range(-19,20))],
              [(-.008,-.043),(.018,-.038),(.009,.078),(-.003,.08)], "Carbon")


def power():
    # Long bonnet, near-vertical rear valance and a recessed light panel.
    loft("Body", [
        (.17,.9,1.98,1.94,.23),(.225,.96,2.09,2.04,.23),
        (.35,.982,2.11,2.11,.24),(.43,.99,2.14,2.14,.24),
        (.51,.998,2.14,2.145,.24),(.59,.985,2.14,2.105,.25),
        (.645,.99,2.13,2.115,.25),(.68,1.002,2.115,2.14,.26),
        (.704,1.014,2.09,2.09,.27),(.75,1.014,2.08,2.08,.27),
        (.888,1.012,1.94,2.083,.28),(.916,1.01,1.87,2.13,.29),
        (.944,.987,1.76,2.125,.3),(.962,.96,1.67,2.105,.33),
        (.975,.87,1.54,1.93,.36),(.979,.74,1.32,1.74,.4)
    ], "Enamel", True)
    glass = [(.942,.865,.92,1.85,.48),(1.055,.824,.747,1.665,.51),
             (1.235,.765,.44,1.28,.54),(1.33,.728,.28,1.048,.56),
             (1.357,.692,.20,.97,.58)]
    loft("Glazing",glass,"Glass")
    surround(glass, 14, 3)
    loft("Canopy",[(1.302,.744,.34,1.132,.56),(1.344,.728,.27,1.035,.58),
                   (1.374,.69,.199,.94,.58),(1.393,.597,.133,.83,.61),
                   (1.398,.45,.09,.73,.62)],"Enamel")
    stations = [(x,.981+.064*x*x,2.04-.17*x**6,1-.6*x**8)
                for x in (i/32 for i in range(-30,31))]
    sweep("Fastback",stations,[(-.05,-.18),(.012,-.09),(.076,.055),
                               (.061,.092),(-.04,.043)],"Enamel")
    sweep("CarbonEdge",stations,[(.055,.008),(.085,.049),(.084,.096),
                                 (.065,.1)],"Carbon")
    for side in (-1,1):
        flank(side,"Ridge",[(-1.67,.943,.755,.79),(-1.21,1.005,.781,.868),
              (-.7,1.009,.774,.844),(.32,1.007,.736,.82),(.92,1.02,.76,.913),
              (1.34,1.014,.82,.98),(1.86,.98,.78,.91)],"Enamel")
        flank(side,"CarbonRocker",[(-.99,.945,.225,.24),(-.86,1.006,.186,.276),
              (.62,1.014,.188,.28),(.93,1.023,.24,.46)],"Carbon")
        # Gill blades behind the front arch.
        for i in range(3):
            z = -.82 + i*.101
            flank(side,"CarbonGill"+str(i),[(z,1.004,.622,.65),
                  (z+.045,1.006,.452,.65),(z+.09,.996,.43,.446)],"Carbon")


def handling():
    # Forward cockpit. The two rear buttresses straddle a vented mid-engine cover.
    loft("Body", [
        (.142,.86,1.93,1.91,.3),(.21,.925,2.065,2.035,.31),
        (.312,.954,2.106,2.098,.32),(.39,.958,2.124,2.12,.33),
        (.50,.971,2.124,2.135,.34),(.574,.953,2.064,2.11,.35),
        (.624,.98,2.0,2.117,.36),(.677,1.01,1.95,2.111,.365),
        (.713,1.014,1.824,2.068,.37),(.81,1.014,1.61,2.062,.37),
        (.874,1.001,1.45,2.079,.39),(.9,.987,1.296,2.096,.4),
        (.924,.953,1.23,2.071,.42),(.931,.87,1.06,1.96,.44),
        (.935,.74,.98,1.80,.5)
    ],"Enamel",True)
    glass = [(.86,.846,1.566,1.063,.58),(.972,.8,1.374,.935,.6),
             (1.096,.738,1.09,.752,.63),(1.19,.679,.844,.541,.66),
             (1.23,.632,.709,.421,.67)]
    loft("Glazing",glass,"Glass")
    surround(glass, 8, 3)
    loft("CarbonRoof",[(1.165,.694,.905,.602,.67),(1.21,.67,.817,.51,.68),
                       (1.245,.607,.685,.409,.68),(1.263,.47,.559,.29,.7)],"Carbon")
    for side in (-1,1):
        # Sweep a triangular fairing aft of each side window.
        rails = [(.18,.62,1.217,.989),(.43,.61,1.214,.956),
                 (.652,.604,1.173,.923),(1.15,.63,1.074,.931),
                 (1.69,.693,.972,.918),(1.83,.71,.94,.911)]
        pts, quads = [], []
        for z,x,high,low in rails:
            for dx,t in [(-.13,0),(-.041,.96),(.01,1),(.063,.954),(.195,0)]:
                pts.append(((x+dx)*side,low+(high-low)*t,z))
        for i in range(len(pts)-5):
            if i%5 != 4:
                quads.append((i,i+5,i+6,i+1)[::side])
        part("Fairing"+str(side),pts,quads,"Enamel")
        flank(side,"CarbonIntake", [(-.34,.964,.33,.345),(.46,.995,.28,.60),
              (.754,1.008,.31,.738),(.916,1.021,.59,.808)],"Carbon")
        flank(side,"AirBlade",[(-.58,.952,.259,.278),(.49,1.002,.224,.299),
              (.697,1.038,.239,.371),(.868,1.043,.418,.798),
              (1.0,1.014,.655,.859),(1.46,.992,.798,.882)],"Enamel")
    sweep("CarbonDeck",[(-.53,.941,1.34,1),(.53,.941,1.34,1)],
          [(-.03,-.48),(.004,-.48),(.004,.48),(-.03,.48)],"Carbon")
    for i in range(6):
        sweep("Slot"+str(i),[(-.54,.945,1.09+.122*i,1),(.54,.945,1.09+.122*i,1)],
              [(0,-.047),(.026,-.04),(.015,.035),(.003,.045)],"Enamel")
    # A curved airfoil with tapered supports, replacing the box wing.
    sweep("CarbonAirfoil", [(x,1.094+.071*x*x,1.93-.13*x*x,1-.5*x**4)
           for x in (i/32 for i in range(-29,30))],
          [(0,-.132),(.019,-.123),(.031,-.081),(.036,.102),
           (.05,.14),(.026,.14),(-.008,-.042)],"Carbon")
    for side in (-1,1):
        x = side*.534
        sweep("Strut"+str(side),[(x-.018,0,0,1),(x+.018,0,0,1)],
              [(.903,1.685),(1.122,1.88),(1.126,1.97),(.913,1.84)],"Enamel")


def arches():
    # Follow the actual shell rather than a fixed-width hoop. Paint carries the
    # same wheel cutout and suspension motion as the body.
    from mathutils.bvhtree import BVHTree
    body = bpy.data.objects["Body"].data
    tree = BVHTree.FromPolygons([v.co for v in body.vertices],
                                [list(p.vertices) for p in body.polygons])
    pts, quads = [], []
    for axle in (-1.31,1.33):
        for sign in (-1,1):
            for i in range(33):
                a = i*pi/32
                for r, offset in [(.393,-.036),(.394,.007),(.403,.013),(.422,.008),(.446,-.004)]:
                    y, z = .345+r*sin(a), axle+r*cos(a)
                    hit, _, _, _ = tree.ray_cast((2,-z,y),(-1,0,0))
                    pts.append((sign*(hit.x+offset),y,z))
                if i:
                    for j in range(len(pts)-5,len(pts)-1):
                        quads.append((j-5,j,j+1,j-4)[::sign])
    part("ArchLips",pts,quads,"Enamel")


def lower_trim():
    # Merge both rolled tips into one mesh. The dark core is recessed.
    pts, faces = [], []
    for sign in (-1,1):
        for row,(radius,z) in enumerate([(.061,2.036),(.067,2.165),(.063,2.179),
                                          (.053,2.179),(.049,2.168),(.049,2.116)]):
            start = len(pts)
            for i in range(32):
                a = i*pi/16
                pts.append((sign*.64+radius*cos(a),.311+radius*sin(a),z))
            if row:
                for i in range(32):
                    a,b = start+i,start+(i+1)%32
                    faces.append((a-32,b-32,b,a))
    part("Exhaust",pts,faces,"Alloy")
    pts, faces = [], []
    for x in (-.439,-.217,.217,.439):
        n = len(pts)
        for edge in (x-.009,x+.009):
            for y,z in [(.199,1.71),(.136,2.075),(.167,2.164),(.274,2.146),(.249,1.84)]:
                pts.append((edge,y,z))
        faces.extend([tuple(range(n,n+5)),tuple(reversed(range(n+5,n+10)))])
        for i in range(5):
            a,b = n+i,n+(i+1)%5
            faces.append((a,b,b+5,a+5))
    part("CarbonDiffuser",pts,faces,"Carbon")


def interior(name):
    # Rounded seat backs, adjustable head restraints and a parcel shelf.
    height = {"balanced_gt":1.219,"power":1.281,"handling":1.147}[name]
    seat_z = {"power":.517,"handling":.042}.get(name,.287)
    pts, faces = [], []
    for x in (-.37,.37):
        for rows in [[(.78,.24,.09),(.986,.228,.092),(height-.139,.173,.059)],
                     [(height-.137,.103,.054),(height-.109,.127,.062),
                      (height-.024,.114,.06),(height,.085,.046)]]:
            for k,(y,w,d) in enumerate(rows):
                start = len(pts)
                for i in range(16):
                    a = i*pi/8
                    pts.append((x+w*cos(a),y,seat_z+.21*(y-.91)+d*sin(a)))
                if k:
                    for i in range(16):
                        a,b = start+i,start+(i+1)%16
                        faces.append((a-16,a,b,b-16))
            faces.append(tuple(reversed(range(start,start+16))))
    part("Seats",pts,faces,"Leather")


for build, name in [(balanced,"balanced_gt"),(power,"power"),(handling,"handling")]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    build()
    arches()
    interior(name)
    lower_trim()
    bpy.ops.export_scene.gltf(filepath=str(TARGET / (name+".glb")), export_format="GLB",
                              export_yup=True, export_animations=False, export_cameras=False)
