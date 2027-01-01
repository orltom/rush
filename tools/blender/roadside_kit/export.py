"""Generate the Coastal roadside kit and export it for Godot.

Run from the repository root with the pinned Blender version:

    blender --background --factory-startup --python-exit-code 1 \
        --python tools/blender/roadside_kit/export.py

Pass `-- --out <folder>` to write a second export elsewhere and compare the
two `manifest.json` files. All geometry is original and derives from SEED.

Conventions for every object in the kit: metres, Z up in Blender (the glTF
exporter converts to Y up), origin on the ground plane, applied transforms.
"""

import hashlib
import json
import math
import random
import sys
import tempfile
from dataclasses import dataclass, field
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Vector, noise

SEED = 123
BLENDER = (4, 5, 9)
ROOT = Path(__file__).resolve().parents[3]
DEFAULT_OUT = ROOT / "game/tracks/pacific_coast/art/roadside_kit"
ROAD_PX = 512
OFFSET = Vector((SEED * 0.37, SEED * 0.11, SEED * 0.23))
UP = Vector((0, 0, 1))


@dataclass
class Rock:
    """One rock model. Sizes in metres, Z up, origin on the ground."""

    name: str
    half_extents: Vector
    lift_m: float
    buried_m: float
    seed: int
    planes: int
    sharpness: float
    # Three joint sets as (normal, blocks per metre). They split the mass into blocks.
    joints: tuple
    block_depth: float
    ledge_depth: float
    triangles: int
    texture_px: int
    cuts: list = field(default_factory=list)


ROCKS = (
    # Rounded boulder for banks and scree.
    Rock(
        "Boulder",
        Vector((2.6, 2.0, 1.7)),
        1.0,
        0.4,
        SEED,
        15,
        34.0,
        ((0.25, 0.1, 0.96, 0.45), (0.9, 0.3, 0.2, 0.3), (-0.3, 0.9, 0.15, 0.3)),
        0.035,
        0.04,
        1800,
        512,
    ),
    # Tall jointed pinnacle for buttresses and sea stacks.
    Rock(
        "Crag",
        Vector((2.7, 2.4, 5.0)),
        4.2,
        0.8,
        SEED + 11,
        20,
        46.0,
        ((0.12, 0.2, 0.97, 0.36), (0.93, 0.33, -0.1, 0.5), (-0.36, 0.92, 0.12, 0.55)),
        0.075,
        0.03,
        3200,
        1024,
    ),
    # Wide bedded face that stands proud of the slope.
    Rock(
        "Bluff",
        Vector((5.4, 2.8, 3.6)),
        2.9,
        0.7,
        SEED + 23,
        22,
        40.0,
        ((0.22, 0.08, 0.97, 0.62), (0.97, 0.2, -0.12, 0.3), (-0.2, 0.96, 0.18, 0.34)),
        0.06,
        0.075,
        3200,
        1024,
    ),
)


def smoothstep(low: float, high: float, value: float) -> float:
    t = min(1.0, max(0.0, (value - low) / (high - low)))
    return t * t * (3.0 - 2.0 * t)


def prepare(rock: Rock) -> None:
    """Random planes chisel flat faces. Most follow the joint sets of the rock."""
    rng = random.Random(rock.seed)
    normals = [Vector(joint[:3]).normalized() for joint in rock.joints]
    for index in range(rock.planes):
        loose = Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1))).normalized()
        if rock.name == "Boulder" or index % 4 == 0:
            normal = loose
        else:
            normal = (normals[index % 3] * rng.choice((-1, 1)) + loose * 0.32).normalized()
        rock.cuts.append((normal, rng.uniform(0.5, 1.0)))


def block_hash(cell: tuple) -> float:
    digest = hashlib.sha256(repr(cell).encode()).digest()
    return digest[0] / 127.5 - 1.0


def rock_radius(rock: Rock, direction: Vector, detail: bool) -> float:
    total = math.exp(-rock.sharpness * 1.2)
    for normal, distance in rock.cuts:
        facing = direction.dot(normal)
        if facing > 0.05:
            total += math.exp(-rock.sharpness * distance / facing)
    radius = -math.log(total) / rock.sharpness
    shift = OFFSET + Vector((rock.seed, 0, 0))
    radius *= 1.0 + 0.13 * noise.fractal(direction * 1.3 + shift, 1.0, 2.0, 3)
    extents = rock.half_extents
    point = Vector((direction.x * extents.x, direction.y * extents.y, direction.z * extents.z))
    point *= radius
    # Joints break the surface into offset blocks with crisp steps between them.
    warp = 0.35 * noise.noise(point * 0.22 + shift)
    cell = tuple(
        math.floor(point.dot(Vector(joint[:3]).normalized()) * joint[3] + warp + index * 0.37)
        for index, joint in enumerate(rock.joints)
    )
    radius *= 1.0 + rock.block_depth * block_hash((rock.seed,) + cell)
    # Beds along the first joint set leave ledges that match the strata of the cliff.
    bed = point.dot(Vector(rock.joints[0][:3]).normalized()) * rock.joints[0][3] * 2.3
    bed += 0.7 * noise.noise(direction * 2.0 + shift)
    ledge = abs((bed % 1.0) - 0.5) * 2.0
    depth = rock.ledge_depth * (0.6 + 0.8 * noise.noise(direction * 1.7 - shift))
    radius *= 1.0 + max(depth, 0.0) * (smoothstep(0.15, 0.4, ledge) - 0.5)
    if detail:
        ridged = noise.ridged_multi_fractal(direction * 5.0 + shift, 1.0, 2.0, 4, 1.0, 2.0)
        radius *= 1.0 + 0.02 * (min(ridged, 3.0) - 1.5)
        radius *= 1.0 + 0.012 * noise.fractal(direction * 19.0 + shift, 1.0, 2.0, 3)
    return radius


def rock_mesh(rock: Rock, name: str, subdivisions: int, detail: bool) -> bpy.types.Object:
    mesh_data = bmesh.new()
    bmesh.ops.create_icosphere(mesh_data, subdivisions=subdivisions, radius=1.0)
    extents = rock.half_extents
    for vertex in mesh_data.verts:
        direction = vertex.co.normalized()
        point = direction * rock_radius(rock, direction, detail)
        point = Vector(
            (point.x * extents.x, point.y * extents.y, point.z * extents.z + rock.lift_m)
        )
        # The buried skirt hides the contact line on uneven ground.
        point.z = max(point.z, -rock.buried_m)
        vertex.co = point
    mesh = bpy.data.meshes.new(name)
    mesh_data.to_mesh(mesh)
    mesh_data.free()
    for polygon in mesh.polygons:
        polygon.use_smooth = True
    item = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(item)
    return item


def activate(target: bpy.types.Object, others: tuple = ()) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    for item in others:
        item.select_set(True)
    target.select_set(True)
    bpy.context.view_layer.objects.active = target


def reduce_and_unwrap(item: bpy.types.Object, triangles: int) -> None:
    activate(item)
    modifier = item.modifiers.new("Decimate", "DECIMATE")
    modifier.ratio = triangles / len(item.data.polygons)
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.012)
    bpy.ops.object.mode_set(mode="OBJECT")
    weather(item)


def weather(item: bpy.types.Object) -> None:
    """Vertex colours darken the base with soil and warm the tops with lichen and dust.

    Godot multiplies them with the baked colour. They tie a rock to the ground it stands in.
    """
    mesh = item.data
    layer = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    for vertex in mesh.vertices:
        point = vertex.co
        patch = 0.5 + 0.5 * noise.noise(point * 0.6 + OFFSET)
        soil = 1.0 - smoothstep(-0.3 + 0.4 * patch, 0.5 + 1.1 * patch, point.z)
        top = smoothstep(0.45, 0.85, vertex.normal.z) * smoothstep(0.25, 0.7, patch)
        color = Vector((1.0, 1.0, 1.0))
        color = color.lerp(Vector((0.9, 0.86, 0.68)), 0.5 * top)
        color = color.lerp(Vector((0.6, 0.56, 0.52)), 0.75 * soil)
        layer.data[vertex.index].color = (color.x, color.y, color.z, 1.0)
    mesh.color_attributes.active_color = layer


def source_material() -> bpy.types.Material:
    """Procedural stone on the detailed rock. Only its bakes reach the game."""
    material = bpy.data.materials.new("RockSource")
    material.use_nodes = True
    nodes = material.node_tree.nodes
    links = material.node_tree.links
    shader = nodes["Principled BSDF"]
    coordinates = nodes.new("ShaderNodeTexCoord")
    geometry = nodes.new("ShaderNodeNewGeometry")

    def add(kind: str, **inputs: float) -> bpy.types.Node:
        node = nodes.new(kind)
        for key, value in inputs.items():
            node.inputs[key].default_value = value
        return node

    def ramp(source, stops: list[tuple[float, tuple]]) -> bpy.types.Node:
        node = nodes.new("ShaderNodeValToRGB")
        elements = node.color_ramp.elements
        while len(elements) < len(stops):
            elements.new(0.5)
        for element, (position, color) in zip(elements, stops):
            element.position = position
            element.color = (*color, 1.0)
        links.new(source, node.inputs["Fac"])
        return node

    def mix(factor, first, second, blend: str = "MIX") -> bpy.types.Node:
        node = nodes.new("ShaderNodeMix")
        node.data_type = "RGBA"
        node.blend_type = blend
        for socket, value in ((node.inputs[0], factor), (node.inputs[6], first), (node.inputs[7], second)):
            if isinstance(value, bpy.types.NodeSocket):
                links.new(value, socket)
            else:
                socket.default_value = value
        return node

    # Bedding planes follow the same tilt as the geometry.
    tilt = nodes.new("ShaderNodeMapping")
    tilt.inputs["Rotation"].default_value = (0.1, -0.26, 0.4)
    tilt.inputs["Scale"].default_value = (0.35, 0.35, 2.6)
    links.new(coordinates.outputs["Object"], tilt.inputs["Vector"])
    beds = add("ShaderNodeTexNoise", Scale=1.6, Detail=5.0, Roughness=0.6)
    links.new(tilt.outputs["Vector"], beds.inputs["Vector"])
    mottle = add("ShaderNodeTexNoise", Scale=2.4, Detail=7.0, Roughness=0.62)
    links.new(coordinates.outputs["Object"], mottle.inputs["Vector"])
    grain = add("ShaderNodeTexNoise", Scale=34.0, Detail=6.0, Roughness=0.7)
    links.new(coordinates.outputs["Object"], grain.inputs["Vector"])
    # Sparse joints stretched along the beds read as fractures, not as dried mud.
    joints = nodes.new("ShaderNodeMapping")
    joints.inputs["Rotation"].default_value = (0.1, -0.26, 0.4)
    joints.inputs["Scale"].default_value = (1.0, 0.75, 0.3)
    links.new(coordinates.outputs["Object"], joints.inputs["Vector"])
    cracks = add("ShaderNodeTexVoronoi", Scale=0.85, Randomness=1.0)
    cracks.feature = "DISTANCE_TO_EDGE"
    links.new(joints.outputs["Vector"], cracks.inputs["Vector"])

    strata = ramp(
        beds.outputs["Fac"],
        [
            (0.30, (0.19, 0.145, 0.115)),
            (0.46, (0.33, 0.25, 0.185)),
            (0.56, (0.245, 0.19, 0.15)),
            (0.72, (0.40, 0.305, 0.215)),
        ],
    )
    warm = ramp(
        mottle.outputs["Fac"], [(0.32, (0.72, 0.74, 0.80)), (0.7, (1.12, 1.0, 0.86))]
    )
    stone = mix(1.0, strata.outputs["Color"], warm.outputs["Color"], "MULTIPLY")
    speckle = ramp(grain.outputs["Fac"], [(0.3, (0.72, 0.72, 0.72)), (0.72, (1.2, 1.2, 1.2))])
    stone = mix(1.0, stone.outputs[2], speckle.outputs["Color"], "MULTIPLY")
    # Pointiness darkens crevices and lifts worn edges.
    worn = ramp(
        geometry.outputs["Pointiness"],
        [(0.44, (0.5, 0.5, 0.5)), (0.5, (1.0, 1.0, 1.0)), (0.58, (1.38, 1.34, 1.26))],
    )
    stone = mix(1.0, stone.outputs[2], worn.outputs["Color"], "MULTIPLY")
    fissure = ramp(cracks.outputs["Distance"], [(0.0, (0.5, 0.48, 0.47)), (0.05, (1.0, 1.0, 1.0))])
    stone = mix(1.0, stone.outputs[2], fissure.outputs["Color"], "MULTIPLY")

    # Lichen and moss settle on faces that look up.
    up = nodes.new("ShaderNodeSeparateXYZ")
    links.new(geometry.outputs["Normal"], up.inputs["Vector"])
    patches = add("ShaderNodeTexNoise", Scale=5.5, Detail=6.0, Roughness=0.66)
    links.new(coordinates.outputs["Object"], patches.inputs["Vector"])
    cover = add("ShaderNodeMath")
    cover.operation = "MULTIPLY"
    links.new(ramp(up.outputs["Z"], [(0.25, (0, 0, 0)), (0.8, (1, 1, 1))]).outputs["Color"], cover.inputs[0])
    links.new(ramp(patches.outputs["Fac"], [(0.5, (0, 0, 0)), (0.62, (1, 1, 1))]).outputs["Color"], cover.inputs[1])
    moss = mix(grain.outputs["Fac"], (0.045, 0.055, 0.022, 1.0), (0.13, 0.13, 0.05, 1.0))
    stone = mix(cover.outputs["Value"], stone.outputs[2], moss.outputs[2])
    lichen_noise = add("ShaderNodeTexNoise", Scale=11.0, Detail=4.0, Roughness=0.55)
    links.new(coordinates.outputs["Object"], lichen_noise.inputs["Vector"])
    lichen = ramp(lichen_noise.outputs["Fac"], [(0.66, (0, 0, 0)), (0.7, (0.55, 0.55, 0.55))])
    stone = mix(lichen.outputs["Color"], stone.outputs[2], (0.42, 0.38, 0.25, 1.0))
    links.new(stone.outputs[2], shader.inputs["Base Color"])

    rough = ramp(mottle.outputs["Fac"], [(0.3, (0.97, 0.97, 0.97)), (0.75, (0.8, 0.8, 0.8))])
    links.new(rough.outputs["Color"], shader.inputs["Roughness"])

    relief = mix(0.35, grain.outputs["Fac"], fissure.outputs["Color"])
    bump = add("ShaderNodeBump", Strength=0.55, Distance=0.035)
    links.new(relief.outputs[2], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], shader.inputs["Normal"])
    return material


def new_image(name: str, color_space: str, size: int) -> bpy.types.Image:
    image = bpy.data.images.new(name, size, size, alpha=False)
    image.colorspace_settings.name = color_space
    return image


def pixels(image: bpy.types.Image) -> np.ndarray:
    data = np.empty(image.size[0] * image.size[1] * 4, dtype=np.float32)
    image.pixels.foreach_get(data)
    return data.reshape(image.size[1], image.size[0], 4)


def store(image: bpy.types.Image, data: np.ndarray, path: Path) -> None:
    image.pixels.foreach_set(data.astype(np.float32).ravel())
    image.filepath_raw = str(path)
    image.file_format = "PNG"
    image.save()


def bake_rock(
    rock: Rock, low: bpy.types.Object, high: bpy.types.Object, scratch: Path
) -> bpy.types.Material:
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.seed = SEED
    scene.cycles.use_denoising = False
    source = bpy.data.materials.get("RockSource") or source_material()
    high.data.materials.append(source)
    size = rock.texture_px
    label = rock.name.lower()

    material = bpy.data.materials.new("Rock" + rock.name)
    material.use_nodes = True
    material.use_backface_culling = True
    nodes = material.node_tree.nodes
    links = material.node_tree.links
    low.data.materials.append(material)
    target = nodes.new("ShaderNodeTexImage")
    nodes.active = target
    activate(low, (high,))

    def bake(name: str, kind: str, color_space: str, samples: int, **options) -> bpy.types.Image:
        image = new_image(label + "_" + name, color_space, size)
        target.image = image
        scene.cycles.samples = samples
        bpy.ops.object.bake(
            type=kind,
            use_selected_to_active=True,
            cage_extrusion=0.3,
            max_ray_distance=0.8,
            margin=9,
            **options,
        )
        return image

    albedo = bake("albedo", "DIFFUSE", "sRGB", 8, pass_filter={"COLOR"})
    normal = bake("normal", "NORMAL", "Non-Color", 8)
    roughness = bake("roughness", "ROUGHNESS", "Non-Color", 8)
    occlusion = bake("occlusion", "AO", "Non-Color", 96)

    # Rays that start inside the detail mesh bake as black patches. Limit the range.
    shade = np.clip(pixels(occlusion)[:, :, 0], 0.62, 1.0)
    color = pixels(albedo)
    # Ambient occlusion only dims ambient light in Godot. Keep part of it in the colour.
    color[:, :, :3] *= (0.55 + 0.45 * shade)[:, :, None]
    store(albedo, color, scratch / (label + "_albedo.png"))
    packed = np.ones((size, size, 4), dtype=np.float32)
    packed[:, :, 0] = shade
    packed[:, :, 1] = pixels(roughness)[:, :, 0]
    packed[:, :, 2] = 0.0
    surface = new_image(label + "_orm", "Non-Color", size)
    store(surface, packed, scratch / (label + "_orm.png"))
    store(normal, pixels(normal), scratch / (label + "_normal.png"))

    # Occlusion, roughness and metallic share one texture as glTF expects.
    shader = nodes["Principled BSDF"]
    target.image = albedo
    links.new(target.outputs["Color"], shader.inputs["Base Color"])
    normal_texture = nodes.new("ShaderNodeTexImage")
    normal_texture.image = normal
    normal_map = nodes.new("ShaderNodeNormalMap")
    links.new(normal_texture.outputs["Color"], normal_map.inputs["Color"])
    links.new(normal_map.outputs["Normal"], shader.inputs["Normal"])
    surface_texture = nodes.new("ShaderNodeTexImage")
    surface_texture.image = surface
    channels = nodes.new("ShaderNodeSeparateColor")
    links.new(surface_texture.outputs["Color"], channels.inputs["Color"])
    links.new(channels.outputs["Green"], shader.inputs["Roughness"])
    links.new(channels.outputs["Blue"], shader.inputs["Metallic"])
    group = bpy.data.node_groups.get("glTF Material Output")
    if group is None:
        group = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        group.interface.new_socket(
            name="Occlusion", in_out="INPUT", socket_type="NodeSocketFloat"
        )
    output = nodes.new("ShaderNodeGroup")
    output.node_tree = group
    links.new(channels.outputs["Red"], output.inputs["Occlusion"])
    return material


class Plant:
    """Collects coloured triangles with soft, mostly upward normals."""

    def __init__(self, name: str) -> None:
        self.name = name
        self.points: list[Vector] = []
        self.normals: list[Vector] = []
        self.colors: list[tuple] = []
        self.faces: list[tuple] = []

    def vertex(self, point: Vector, normal: Vector, color: tuple) -> int:
        self.points.append(point)
        self.normals.append(normal.normalized())
        self.colors.append((*color, 1.0))
        return len(self.points) - 1

    def strip(self, rows: list[tuple[Vector, Vector, Vector, tuple]]) -> None:
        """Each row holds centre, half width, normal and colour. A zero width ends in a tip."""
        last = None
        for center, half, normal, color in rows:
            if half.length < 1e-5:
                row = (self.vertex(center, normal, color),)
            else:
                row = (
                    self.vertex(center - half, normal, color),
                    self.vertex(center + half, normal, color),
                )
            if last and len(row) == 2:
                self.faces.append((last[0], last[1], row[1], row[0]))
            elif last:
                self.faces.append((last[0], last[1], row[0]))
            last = row

    def tube(self, spine: list[Vector], radii: list[float], color: tuple, sides: int = 6) -> None:
        last = None
        for index, (center, radius) in enumerate(zip(spine, radii)):
            ahead = spine[min(index + 1, len(spine) - 1)] - spine[max(index - 1, 0)]
            first = ahead.cross(Vector((0, 1, 0))).normalized()
            second = ahead.cross(first).normalized()
            ring = []
            for step in range(sides):
                angle = math.tau * step / sides
                outward = first * math.cos(angle) + second * math.sin(angle)
                ring.append(self.vertex(center + outward * radius, outward, color))
            if last:
                for step in range(sides):
                    following = (step + 1) % sides
                    self.faces.append((last[step], last[following], ring[following], ring[step]))
            last = ring

    def build(self, material: bpy.types.Material) -> bpy.types.Object:
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata([tuple(point) for point in self.points], [], self.faces)
        attribute = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        for index, color in enumerate(self.colors):
            attribute.data[index].color = color
        for polygon in mesh.polygons:
            polygon.use_smooth = True
        mesh.normals_split_custom_set_from_vertices([tuple(normal) for normal in self.normals])
        mesh.materials.append(material)
        plant = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(plant)
        return plant


def blend(first: tuple, second: tuple, factor: float) -> tuple:
    return tuple(a + (b - a) * factor for a, b in zip(first, second))


def leaf(plant: "Plant", rng: random.Random, center: Vector, outward: Vector, size: float,
         color: tuple, shade: tuple) -> None:
    """One pointed leaf spray, tilted around its own axis so no two align."""
    tangent = outward.cross(UP)
    tangent = tangent.normalized() if tangent.length > 1e-4 else Vector((1, 0, 0))
    along = (UP * 0.8 + outward * 0.6 + tangent * rng.uniform(-0.7, 0.7)).normalized()
    across = along.cross(outward + tangent * rng.uniform(-0.5, 0.5)).normalized()
    normal = outward + UP * 0.6
    dark = blend(color, shade, 0.2)
    pale = blend(color, (0.4, 0.38, 0.22), 0.12)
    tail = plant.vertex(center - along * size * 1.5, normal, dark)
    left = plant.vertex(center - across * size, normal, color)
    right = plant.vertex(center + across * size, normal, color)
    tip = plant.vertex(center + along * size * 1.7, normal, pale)
    # Godot darkens back faces. Wind every leaf so that its front looks outwards.
    if (across * size).cross(along).dot(outward + UP * 0.3) > 0.0:
        plant.faces.append((tail, right, tip, left))
    else:
        plant.faces.append((tail, left, tip, right))


def grass_patch() -> "Plant":
    """A drift of dry bunch grass. Clumps of arching blades cover about two metres."""
    rng = random.Random(SEED + 1)
    plant = Plant("GrassPatch")
    clumps = [
        (Vector((rng.uniform(-0.75, 0.75), rng.uniform(-0.55, 0.55), 0)), rng.uniform(0.6, 1.0))
        for _ in range(9)
    ]
    for index in range(126):
        home, vigour = clumps[index % len(clumps)]
        angle = rng.uniform(0, math.tau)
        outward = Vector((math.cos(angle), math.sin(angle), 0))
        side = Vector((-outward.y, outward.x, 0))
        root = home + outward * rng.uniform(0.0, 0.2) - UP * 0.08
        height = rng.uniform(0.4, 0.95) * vigour
        reach = rng.uniform(0.15, 0.6) * height
        width = rng.uniform(0.02, 0.036)
        green = rng.random() < 0.18
        base = (0.07, 0.085, 0.035) if green else blend((0.17, 0.13, 0.055), (0.25, 0.2, 0.09), rng.random())
        tip = (0.2, 0.22, 0.09) if green else blend((0.5, 0.4, 0.19), (0.72, 0.62, 0.33), rng.random())
        rows = []
        for step in range(3):
            t = step / 2
            center = root + UP * height * (t - 0.22 * t * t) + outward * reach * t * t
            taper = 0.0 if step == 2 else 1.0 - 0.45 * t
            normal = UP * 0.8 + outward * (0.3 + 0.5 * t)
            rows.append((center, side * width * taper, normal, blend(base, tip, t**0.8)))
        plant.strip(rows)
    return plant


def rosette() -> Plant:
    """Agave-like rosette with folded, pointed leaves."""
    rng = random.Random(SEED + 2)
    plant = Plant("Rosette")
    count = 21
    for leaf in range(count):
        ring = leaf / (count - 1)
        angle = leaf * 2.399963 + rng.uniform(-0.2, 0.2)
        outward = Vector((math.cos(angle), math.sin(angle), 0))
        side = Vector((-outward.y, outward.x, 0))
        elevation = math.radians(78 - 58 * ring + rng.uniform(-6, 6))
        length = rng.uniform(0.6, 0.85) * (0.7 + 0.3 * ring)
        width = rng.uniform(0.075, 0.1)
        green = blend((0.12, 0.18, 0.145), (0.19, 0.25, 0.17), rng.random())
        last_left = last_right = last_mid = None
        for step in range(6):
            t = step / 5
            droop = elevation - 0.5 * t * t
            axis = outward * math.cos(droop) + UP * math.sin(droop)
            center = outward * 0.04 - UP * 0.05 + (outward * math.cos(elevation) + UP * math.sin(elevation)) * length * t
            center -= UP * 0.16 * length * t * t
            lift = (UP - axis * UP.dot(axis)).normalized()
            profile = math.sin(math.pi * min(1.0, 0.12 + t * 0.88) ** 0.7)
            half = side * width * profile
            color = blend(green, (0.30, 0.27, 0.15), t**3)
            edge = blend(color, (0.42, 0.45, 0.33), 0.5)
            normal = lift + outward * 0.2
            if step == 5:
                tip = plant.vertex(center, normal, color)
                plant.faces.append((last_left, last_mid, tip))
                plant.faces.append((last_mid, last_right, tip))
                break
            left = plant.vertex(center - half + lift * 0.035 * profile, normal - side * 0.5, edge)
            mid = plant.vertex(center, normal, color)
            right = plant.vertex(center + half + lift * 0.035 * profile, normal + side * 0.5, edge)
            if last_mid is not None:
                plant.faces.append((last_left, last_mid, mid, left))
                plant.faces.append((last_mid, last_right, right, mid))
            last_left, last_mid, last_right = left, mid, right
    return plant


def canopy(plant: "Plant", rng: random.Random, middle: Vector, radius: Vector, leaves: int,
           size: tuple, low: tuple, high: tuple, shade: tuple, accent: float = 0.0) -> None:
    """A leafy dome. A dark core closes the gaps between the leaf sprays."""

    def dome(outward: Vector, shell: float) -> Vector:
        lump = 1.0 + 0.3 * noise.noise(outward * 2.2 + middle + OFFSET)
        offset = Vector((outward.x * radius.x, outward.y * radius.y, outward.z * radius.z))
        return middle + offset * shell * lump

    rings = []
    for level in range(3):
        rise = level / 3
        spread = math.sqrt(1.0 - rise * rise)
        ring = []
        for step in range(7):
            angle = math.tau * step / 7
            outward = Vector((math.cos(angle) * spread, math.sin(angle) * spread, rise))
            ring.append(plant.vertex(dome(outward, 0.74) - UP * 0.05, outward + UP, blend(shade, low, 0.6)))
        rings.append(ring)
    crown = plant.vertex(dome(UP, 0.74), UP, blend(shade, low, 0.8))
    for step in range(7):
        following = (step + 1) % 7
        for lower, upper in zip(rings, rings[1:]):
            plant.faces.append((lower[step], lower[following], upper[following], upper[step]))
        plant.faces.append((rings[-1][step], rings[-1][following], crown))
    for _ in range(leaves):
        angle = rng.uniform(0, math.tau)
        rise = rng.uniform(0.03, 1.0) ** 0.7
        shell = rng.uniform(0.62, 1.0)
        spread = math.sqrt(1.0 - rise * rise * 0.9)
        outward = Vector((math.cos(angle) * spread, math.sin(angle) * spread, rise))
        if rise > 0.5 and shell > 0.86 and rng.random() < accent:
            color = blend((0.30, 0.17, 0.09), (0.46, 0.33, 0.19), rng.random())
        else:
            lit = (0.35 + 0.65 * (shell - 0.62) / 0.38) * (0.3 + 0.7 * rise)
            depth = min(1.0, lit * rng.uniform(0.75, 1.15))
            color = blend(low, high, depth)
        leaf(plant, rng, dome(outward, shell), outward, rng.uniform(*size), color, shade)


def scrub() -> "Plant":
    """Sage scrub of three merged mounds with rust seed heads."""
    rng = random.Random(SEED + 3)
    plant = Plant("Scrub")
    shade = (0.032, 0.038, 0.022)
    lobes = (
        (Vector((0.0, 0.0, 0.0)), Vector((0.8, 0.7, 0.62)), 120),
        (Vector((0.62, 0.3, -0.04)), Vector((0.55, 0.5, 0.42)), 70),
        (Vector((-0.5, -0.42, -0.04)), Vector((0.6, 0.5, 0.48)), 80),
    )
    for middle, radius, leaves in lobes:
        canopy(
            plant, rng, middle, radius, leaves, (0.07, 0.11),
            (0.10, 0.125, 0.06), (0.30, 0.31, 0.17), shade, 0.3,
        )
    return plant


def cypress() -> "Plant":
    """Wind-shaped coastal cypress with flat canopy tiers on a leaning trunk."""
    rng = random.Random(SEED + 4)
    plant = Plant("Cypress")
    bark = (0.07, 0.052, 0.04)
    shade = (0.012, 0.022, 0.014)
    spine = []
    for step in range(8):
        t = step / 7
        spine.append(
            Vector((1.7 * t**1.6 + 0.12 * math.sin(t * 9.0), 0.25 * math.sin(t * 5.0), -0.4 + 6.0 * t))
        )
    plant.tube(spine, [0.34 * (1.0 - 0.72 * step / 7) for step in range(8)], bark)
    # Tiers lean with the trunk. Each is wider than it is tall.
    tiers = (
        (7, Vector((0.5, 0.1, 0.35)), Vector((2.5, 2.0, 0.85)), 150),
        (6, Vector((-1.6, 0.9, 0.1)), Vector((1.7, 1.4, 0.65)), 90),
        (5, Vector((1.9, -1.2, 0.2)), Vector((1.9, 1.5, 0.7)), 100),
        (4, Vector((-1.3, -1.5, 0.15)), Vector((1.5, 1.2, 0.6)), 70),
        (4, Vector((2.3, 1.3, 0.0)), Vector((1.4, 1.2, 0.58)), 70),
    )
    for joint, reach, radius, leaves in tiers:
        middle = spine[joint] + reach
        plant.tube([spine[joint], (spine[joint] + middle) * 0.5 - UP * 0.15, middle], [0.1, 0.07, 0.04], bark)
        canopy(
            plant, rng, middle, radius, leaves, (0.16, 0.26),
            (0.022, 0.045, 0.026), (0.10, 0.17, 0.075), shade,
        )
    return plant


def foliage_material() -> bpy.types.Material:
    material = bpy.data.materials.new("CoastFoliage")
    material.use_nodes = True
    material.use_backface_culling = False
    nodes = material.node_tree.nodes
    shader = nodes["Principled BSDF"]
    tint = nodes.new("ShaderNodeVertexColor")
    tint.layer_name = "Color"
    material.node_tree.links.new(tint.outputs["Color"], shader.inputs["Base Color"])
    shader.inputs["Roughness"].default_value = 0.88
    return material


def tile_noise(rng: np.random.Generator, cells: int, size: int) -> np.ndarray:
    """Bilinear value noise that repeats at the texture edge."""
    grid = rng.random((cells, cells), dtype=np.float32)
    position = np.arange(size, dtype=np.float32) * cells / size
    index = position.astype(int)
    fraction = position - index
    fraction = fraction * fraction * (3 - 2 * fraction)
    following = (index + 1) % cells
    top = grid[index][:, index] * (1 - fraction) + grid[index][:, following] * fraction
    bottom = grid[following][:, index] * (1 - fraction) + grid[following][:, following] * fraction
    return top * (1 - fraction[:, None]) + bottom * fraction[:, None]


def road_detail(path: Path) -> None:
    """Tileable asphalt detail. RG normal (OpenGL), B roughness, A aggregate tint."""
    rng = np.random.default_rng(SEED)
    cells = 104
    size = ROAD_PX
    offsets = rng.random((cells, cells, 2), dtype=np.float32)
    lift = rng.random((cells, cells), dtype=np.float32)
    tint = rng.random((cells, cells), dtype=np.float32)
    grid = (np.arange(size, dtype=np.float32) + 0.5) * cells / size
    x, y = np.meshgrid(grid, grid)
    nearest = np.full((size, size), 9.0, dtype=np.float32)
    second = np.full((size, size), 9.0, dtype=np.float32)
    stone_lift = np.zeros((size, size), dtype=np.float32)
    stone_tint = np.zeros((size, size), dtype=np.float32)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            cell_x = np.floor(x).astype(int) + dx
            cell_y = np.floor(y).astype(int) + dy
            wrapped_x = cell_x % cells
            wrapped_y = cell_y % cells
            point = offsets[wrapped_y, wrapped_x]
            distance = np.hypot(cell_x + point[:, :, 0] - x, cell_y + point[:, :, 1] - y)
            closer = distance < nearest
            second = np.where(closer, nearest, np.minimum(second, distance))
            stone_lift = np.where(closer, lift[wrapped_y, wrapped_x], stone_lift)
            stone_tint = np.where(closer, tint[wrapped_y, wrapped_x], stone_tint)
            nearest = np.where(closer, distance, nearest)
    # Flat-topped stones sit in a slightly lower, rougher binder.
    stone = np.clip((second - nearest) * 3.2, 0.0, 1.0) ** 0.6
    stone *= 0.45 + 0.55 * stone_lift
    binder = 0.6 * tile_noise(rng, 64, size) + 0.4 * tile_noise(rng, 160, size)
    swell = tile_noise(rng, 6, size)
    height = 0.62 * stone + 0.2 * binder + 0.5 * swell
    slope_x = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 2.4
    slope_y = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 2.4
    length = np.sqrt(slope_x**2 + slope_y**2 + 1.0)
    data = np.empty((size, size, 4), dtype=np.float32)
    data[:, :, 0] = 0.5 - 0.5 * slope_x / length
    data[:, :, 1] = 0.5 - 0.5 * slope_y / length
    data[:, :, 2] = np.clip(0.95 - 0.3 * stone + 0.08 * (binder - 0.5), 0.0, 1.0)
    data[:, :, 3] = np.where(stone > 0.3, stone_tint, 0.5)
    image = bpy.data.images.new("road_detail", size, size, alpha=True)
    image.colorspace_settings.name = "Non-Color"
    image.alpha_mode = "CHANNEL_PACKED"
    store(image, data, path)


def describe(item: bpy.types.Object) -> dict:
    mesh = item.data
    mesh.calc_loop_triangles()
    points = np.empty(len(mesh.vertices) * 3, dtype=np.float32)
    mesh.vertices.foreach_get("co", points)
    corners = points.reshape(-1, 3)
    faces = np.empty(len(mesh.loop_triangles) * 3, dtype=np.int32)
    mesh.loop_triangles.foreach_get("vertices", faces)
    digest = hashlib.sha256(np.round(corners, 4).tobytes() + faces.tobytes()).hexdigest()
    return {
        "triangles": len(mesh.loop_triangles),
        "vertices": len(mesh.vertices),
        "min_m": [round(float(value), 3) for value in corners.min(axis=0)],
        "max_m": [round(float(value), 3) for value in corners.max(axis=0)],
        "materials": [material.name for material in mesh.materials],
        "uv_layers": [layer.name for layer in mesh.uv_layers],
        "geometry_sha256": digest,
    }


def main() -> None:
    if bpy.app.version != BLENDER:
        raise SystemExit("Use Blender %d.%d.%d for a reproducible export" % BLENDER)
    arguments = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    out = Path(arguments[arguments.index("--out") + 1]).resolve() if "--out" in arguments else DEFAULT_OUT
    manifest_folder = out if "--out" in arguments else Path(__file__).resolve().parent
    out.mkdir(parents=True, exist_ok=True)
    noise.seed_set(SEED)
    for item in list(bpy.data.objects):
        bpy.data.objects.remove(item)

    foliage = foliage_material()
    kit = []
    with tempfile.TemporaryDirectory() as scratch:
        for rock in ROCKS:
            prepare(rock)
            low = rock_mesh(rock, rock.name, 6, False)
            reduce_and_unwrap(low, rock.triangles)
            high = rock_mesh(rock, rock.name + "Detail", 8, True)
            bake_rock(rock, low, high, Path(scratch))
            bpy.data.objects.remove(high)
            kit.append(low)
        kit += [plant.build(foliage) for plant in (grass_patch(), rosette(), scrub(), cypress())]
        bpy.ops.object.select_all(action="DESELECT")
        for item in kit:
            item.select_set(True)
        bpy.ops.export_scene.gltf(
            filepath=str(out / "coast_kit.glb"),
            export_format="GLB",
            use_selection=True,
            export_yup=True,
            export_apply=True,
            export_tangents=True,
            export_materials="EXPORT",
            export_vertex_color="ACTIVE",
            export_image_format="JPEG",
            export_image_quality=90,
            export_animations=False,
            export_cameras=False,
            export_lights=False,
            export_extras=False,
        )
    road_detail(out / "road_detail.png")

    manifest = {
        "blender": bpy.app.version_string,
        "seed": SEED,
        "objects": {item.name: describe(item) for item in kit},
        "textures_px": {**{rock.name: rock.texture_px for rock in ROCKS}, "road_detail": ROAD_PX},
    }
    (manifest_folder / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    print("EXPORTED", out)
    print(json.dumps(manifest, indent=2))


main()
