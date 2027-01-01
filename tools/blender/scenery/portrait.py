"""Portraits of the race cars in Cycles, for the title picture and the billboards.

Usage: portrait.py <car.glb> <asphalt.jpg> <out.png> <shot> [width height samples]
The GLB is a finished car written by the game, with materials named after their shaders."""
import math
import random
import sys

import bpy
from mathutils import Vector

SHOTS = {
    # Camera, target, lens, colour of the paint, and the lights: place, size, colour, power.
    "title": dict(eye=(2.9, -4.9, 0.36), aim=(-1.35, 0.4, 0.78), lens=34, paint=(0.012, 0.012, 0.014), fog=0.020,
                  lights=[((-4.5, 5.0, 2.6), 4.0, (1.0, 0.05, 0.02), 700), ((5.5, 2.5, 3.4), 2.0, (0.30, 0.52, 1.0), 260),
                          ((0.0, 0.5, 5.5), 1.2, (0.75, 0.85, 1.0), 110)], world=(0.0015, 0.002, 0.004), sparks=150, shift=0.2),
    "side": dict(eye=(7.2, -1.0, 0.9), aim=(0, 0, 0.62), lens=46, paint=(0.42, 0.012, 0.012), fog=0.0,
                 lights=[((4, 0, 5.0), 6.0, (1, 0.95, 0.9), 900), ((6, 6, 2), 3.0, (1.0, 0.45, 0.2), 500)],
                 world=(0.05, 0.03, 0.04), sparks=0),
    "tail": dict(eye=(-2.6, -5.4, 1.0), aim=(0.1, 0, 0.62), lens=42, paint=(0.02, 0.09, 0.30), fog=0.0,
                 lights=[((-4, -4, 4.0), 4.0, (1, 1, 1), 700), ((5, 3, 3), 3.0, (0.3, 0.7, 1.0), 700)],
                 world=(0.02, 0.05, 0.09), sparks=0),
}


def glossy(look, color, rough, metal=0.0, coat=0.0, glow=None):
    look.use_nodes = True
    node = look.node_tree.nodes.get("Principled BSDF")
    if node is None:
        look.node_tree.nodes.clear()
        node = look.node_tree.nodes.new("ShaderNodeBsdfPrincipled")
        out = look.node_tree.nodes.new("ShaderNodeOutputMaterial")
        look.node_tree.links.new(node.outputs[0], out.inputs[0])
    for link in list(look.node_tree.links):
        if link.to_node == node:
            look.node_tree.links.remove(link)
    node.inputs["Base Color"].default_value = (*color, 1)
    node.inputs["Roughness"].default_value = rough
    node.inputs["Metallic"].default_value = metal
    node.inputs["Coat Weight"].default_value = coat
    node.inputs["Coat Roughness"].default_value = 0.03
    node.inputs["Alpha"].default_value = 1.0
    if glow:
        node.inputs["Emission Color"].default_value = (*glow[0], 1)
        node.inputs["Emission Strength"].default_value = glow[1]
    return node


def dress(shot):
    for thing in list(bpy.data.objects):
        if thing.type != "MESH":
            continue
        for look in thing.data.materials:
            name = look.name
            if name.startswith(("S_contact", "S_lamp_halo")):
                thing.hide_render = True
            elif "Glaz" in thing.name or name.startswith("S_glass"):
                glossy(look, (0.004, 0.004, 0.006), 0.03, coat=1.0)
            elif name.startswith("S_paint"):
                arches(look, glossy(look, shot["paint"], 0.24, 0.35, 1.0))
            elif name.startswith("S_tail_lamp"):
                glossy(look, (0.25, 0.0, 0.0), 0.2, glow=((1.0, 0.006, 0.002), 1.9))
            elif name.startswith("S_wheel"):
                node = glossy(look, (0.10, 0.10, 0.11), 0.28, 0.9)
                tree = look.node_tree
                place, split, rubber = (tree.nodes.new(n) for n in
                                        ("ShaderNodeUVMap", "ShaderNodeSeparateXYZ", "ShaderNodeMath"))
                rubber.operation = "LESS_THAN"
                rubber.inputs[1].default_value = 0.5
                mix = tree.nodes.new("ShaderNodeMixShader")
                tyre = tree.nodes.new("ShaderNodeBsdfDiffuse")
                tyre.inputs[0].default_value = (0.012, 0.012, 0.012, 1)
                out = next(n for n in tree.nodes if n.type == "OUTPUT_MATERIAL")
                tree.links.new(place.outputs[0], split.inputs[0])
                tree.links.new(split.outputs[0], rubber.inputs[0])
                tree.links.new(rubber.outputs[0], mix.inputs[0])
                tree.links.new(node.outputs[0], mix.inputs[1])
                tree.links.new(tyre.outputs[0], mix.inputs[2])
                tree.links.new(mix.outputs[0], out.inputs[0])
            elif name.startswith(("S_gt_trim", "S_underbody")):
                glossy(look, (0.012, 0.012, 0.013), 0.42)
            elif name.startswith("C_ffffff"):
                thing.hide_render = True
            else:
                code = name[2:8]
                rgb = [int(code[i:i + 2], 16) / 255 for i in (0, 2, 4)]
                if min(rgb) > 0.75:
                    glossy(look, (0.004, 0.004, 0.006), 0.03, coat=1.0)
                elif rgb[0] > 0.55 and rgb[1] < 0.2:
                    glossy(look, shot["paint"], 0.24, 0.35, 1.0)
                else:
                    glossy(look, [c ** 2.2 for c in rgb], 0.35, 0.3)


def arches(look, node):
    """The game cuts the wheel arches in its shader. Do the same with transparency."""
    tree = look.node_tree
    place, split = tree.nodes.new("ShaderNodeNewGeometry"), tree.nodes.new("ShaderNodeSeparateXYZ")
    tree.links.new(place.outputs["Position"], split.inputs[0])

    def calc(kind, a, b):
        step = tree.nodes.new("ShaderNodeMath")
        step.operation = kind
        for index, value in enumerate((a, b)):
            if isinstance(value, float):
                step.inputs[index].default_value = value
            else:
                tree.links.new(value, step.inputs[index])
        return step.outputs[0]

    z = calc("SUBTRACT", split.outputs[2], 0.345)
    holes = []
    for axle in (1.31, -1.33):
        y = calc("SUBTRACT", split.outputs[1], axle)
        holes.append(calc("LESS_THAN", calc("ADD", calc("MULTIPLY", y, y), calc("MULTIPLY", z, z)), 0.405 ** 2))
    sides = calc("GREATER_THAN", calc("ABSOLUTE", split.outputs[0], 0.0), 0.6)
    cut = calc("MULTIPLY", calc("MAXIMUM", holes[0], holes[1]), sides)
    mix, clear = tree.nodes.new("ShaderNodeMixShader"), tree.nodes.new("ShaderNodeBsdfTransparent")
    out = next(n for n in tree.nodes if n.type == "OUTPUT_MATERIAL")
    tree.links.new(cut, mix.inputs[0])
    tree.links.new(node.outputs[0], mix.inputs[1])
    tree.links.new(clear.outputs[0], mix.inputs[2])
    tree.links.new(mix.outputs[0], out.inputs[0])


def road(picture):
    """Wet asphalt: the photograph as colour and bumps, puddles from noise."""
    bpy.ops.mesh.primitive_plane_add(size=120)
    look = bpy.data.materials.new("Road")
    look.use_nodes = True
    nodes, links = look.node_tree.nodes, look.node_tree.links
    main = nodes["Principled BSDF"]
    place, scale = nodes.new("ShaderNodeTexCoord"), nodes.new("ShaderNodeMapping")
    scale.inputs["Scale"].default_value = (30, 30, 30)
    image = nodes.new("ShaderNodeTexImage")
    image.image = bpy.data.images.load(picture)
    links.new(place.outputs["UV"], scale.inputs[0])
    links.new(scale.outputs[0], image.inputs[0])
    dark = nodes.new("ShaderNodeMixRGB")
    dark.blend_type = "MULTIPLY"
    dark.inputs[0].default_value = 1
    dark.inputs[2].default_value = (0.10, 0.10, 0.11, 1)
    links.new(image.outputs[0], dark.inputs[1])
    links.new(dark.outputs[0], main.inputs["Base Color"])
    noise, ramp = nodes.new("ShaderNodeTexNoise"), nodes.new("ShaderNodeValToRGB")
    noise.inputs["Scale"].default_value = 0.8
    noise.inputs["Detail"].default_value = 5
    links.new(place.outputs["Object"], noise.inputs["Vector"])
    ramp.color_ramp.elements[0].position, ramp.color_ramp.elements[1].position = 0.42, 0.62
    ramp.color_ramp.elements[0].color = (0.03, 0.03, 0.03, 1)
    ramp.color_ramp.elements[1].color = (0.42, 0.42, 0.42, 1)
    links.new(noise.outputs[0], ramp.inputs[0])
    links.new(ramp.outputs[0], main.inputs["Roughness"])
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Distance"].default_value = 0.012
    links.new(image.outputs[0], bump.inputs["Height"])
    links.new(ramp.outputs[0], bump.inputs["Strength"])
    links.new(bump.outputs[0], main.inputs["Normal"])
    bpy.context.object.data.materials.append(look)


def sparks(count):
    """Streaks of hot metal thrown back from under the car."""
    rng = random.Random(3)
    look = bpy.data.materials.new("Spark")
    glossy(look, (1, 0.5, 0.1), 0.5, glow=((1.0, 0.36, 0.07), 90))
    for _ in range(count):
        start = Vector((rng.uniform(0.55, 0.95), -2.0 + rng.uniform(-0.3, 0.3), 0.05))
        way = Vector((rng.uniform(-0.25, 0.9), -rng.uniform(0.6, 2.4), rng.uniform(0.02, 0.75)))
        far = rng.random() ** 1.6
        a = start + way * far * 1.4 - Vector((0, 0, 0.55 * far * far))
        b = a + way.normalized() * rng.uniform(0.03, 0.22)
        if a.z < 0.01:
            continue
        curve = bpy.data.curves.new("Spark", "CURVE")
        curve.dimensions = "3D"
        curve.bevel_depth = rng.uniform(0.0006, 0.0020)
        line = curve.splines.new("POLY")
        line.points.add(1)
        line.points[0].co, line.points[1].co = (*a, 1), (*b, 1)
        curve.materials.append(look)
        bpy.context.scene.collection.objects.link(bpy.data.objects.new("Spark", curve))


def main():
    car, asphalt, target, name = sys.argv[1:5]
    width, height, samples = (int(v) for v in (sys.argv[5:8] or (960, 540, 64)))
    shot = SHOTS[name]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=car)
    dress(shot)
    road(asphalt)
    sparks(shot["sparks"])
    scene = bpy.context.scene
    scene.world = bpy.data.worlds.new("World")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs[0].default_value = (*shot["world"], 1)
    for place, size, color, power in shot["lights"]:
        light = bpy.data.objects.new("Light", bpy.data.lights.new("Light", "AREA"))
        light.data.size, light.data.color, light.data.energy = size, color, power
        light.location = place
        light.rotation_euler = (Vector((0, 0, 0.5)) - Vector(place)).to_track_quat("-Z", "Y").to_euler()
        light.visible_camera = False
        scene.collection.objects.link(light)
    if shot["fog"]:
        bpy.ops.mesh.primitive_cube_add(size=50, location=(0, 0, 24))
        look = bpy.data.materials.new("Fog")
        look.use_nodes = True
        tree = look.node_tree
        tree.nodes.clear()
        out, fog = tree.nodes.new("ShaderNodeOutputMaterial"), tree.nodes.new("ShaderNodeVolumePrincipled")
        fog.inputs["Density"].default_value = shot["fog"]
        tree.links.new(fog.outputs[0], out.inputs["Volume"])
        bpy.context.object.data.materials.append(look)
    camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    camera.location = shot["eye"]
    camera.rotation_euler = (Vector(shot["aim"]) - Vector(shot["eye"])).to_track_quat("-Z", "Y").to_euler()
    camera.data.lens = shot["lens"]
    # The menu stands on the right, so the car moves to the left.
    camera.data.shift_x = shot.get("shift", 0.0)
    scene.collection.objects.link(camera)
    scene.camera = camera
    scene.render.engine = "CYCLES"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - High Contrast"
    scene.render.resolution_x, scene.render.resolution_y = width, height
    scene.render.filepath = target
    bpy.ops.render.render(write_still=True)


main()
