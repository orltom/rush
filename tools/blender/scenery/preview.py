"""Render one or more buildings in Blender with the packed surfaces, to judge them quickly.

Usage: preview.py <picture.png> <sheet folder> name..."""
import math
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).parent))
import kit  # noqa: E402
from solid import CLOTH, GLASS, LAMP, LEAVES, STEEL  # noqa: E402


def material(folder):
    """The shader of the game, rebuilt roughly with nodes."""
    look = bpy.data.materials.new("Preview")
    look.use_nodes = True
    nodes, links = look.node_tree.nodes, look.node_tree.links
    out = nodes["Principled BSDF"]
    place, code = nodes.new("ShaderNodeUVMap"), nodes.new("ShaderNodeUVMap")
    place.uv_map, code.uv_map = "UVMap", "Surface"
    split, layer = nodes.new("ShaderNodeSeparateXYZ"), nodes.new("ShaderNodeSeparateXYZ")
    links.new(place.outputs[0], split.inputs[0])
    links.new(code.outputs[0], layer.inputs[0])

    def calc(kind, a, b):
        node = nodes.new("ShaderNodeMath")
        node.operation = kind
        for index, value in enumerate((a, b)):
            if isinstance(value, (int, float)):
                node.inputs[index].default_value = value
            else:
                links.new(value, node.inputs[index])
        if kind == "COMPARE":
            node.inputs[2].default_value = 0.1
        return node.outputs[0]

    fraction = calc("SUBTRACT", split.outputs[1], calc("FLOOR", split.outputs[1], 0))
    fraction = calc("ADD", calc("MULTIPLY", fraction, 0.996), 0.002)
    index = calc("ROUND", layer.outputs[0], 0)
    v = calc("SUBTRACT", 1.0, calc("DIVIDE", calc("SUBTRACT", calc("ADD", index, 1.0), fraction), 11.0))
    joined = nodes.new("ShaderNodeCombineXYZ")
    links.new(split.outputs[0], joined.inputs[0])
    links.new(v, joined.inputs[1])
    pictures = {}
    for kind in ("diff", "normal", "arm"):
        node = nodes.new("ShaderNodeTexImage")
        node.image = bpy.data.images.load(str(Path(folder) / f"town_{kind}.jpg"))
        if kind != "diff":
            node.image.colorspace_settings.name = "Non-Color"
        links.new(joined.outputs[0], node.inputs[0])
        pictures[kind] = node.outputs[0]
    shade = nodes.new("ShaderNodeVertexColor")
    shade.layer_name = "Shade"
    plain = calc("GREATER_THAN", layer.outputs[0], 15.0)
    pick = nodes.new("ShaderNodeMixRGB")
    links.new(plain, pick.inputs[0])
    links.new(pictures["diff"], pick.inputs[1])
    pick.inputs[2].default_value = (0.8, 0.8, 0.8, 1)
    both = nodes.new("ShaderNodeMixRGB")
    both.blend_type = "MULTIPLY"
    both.inputs[0].default_value = 1.0
    links.new(pick.outputs[0], both.inputs[1])
    links.new(shade.outputs[0], both.inputs[2])
    paint = nodes.new("ShaderNodeMixRGB")
    paint.blend_type = "MULTIPLY"
    paint.inputs[2].default_value = (0.92, 0.70, 0.48, 1)
    links.new(calc("GREATER_THAN", shade.outputs[1], 0.8), paint.inputs[0])
    links.new(both.outputs[0], paint.inputs[1])
    wood = nodes.new("ShaderNodeMixRGB")
    wood.blend_type = "MULTIPLY"
    wood.inputs[2].default_value = (0.16, 0.36, 0.32, 1)
    half = calc("COMPARE", shade.outputs[1], 0.5)
    links.new(half, wood.inputs[0])
    links.new(paint.outputs[0], wood.inputs[1])
    glass = nodes.new("ShaderNodeMixRGB")
    links.new(calc("COMPARE", layer.outputs[0], float(GLASS)), glass.inputs[0])
    links.new(wood.outputs[0], glass.inputs[1])
    glass.inputs[2].default_value = (0.03, 0.04, 0.05, 1)
    links.new(glass.outputs[0], out.inputs["Base Color"])
    bump = nodes.new("ShaderNodeNormalMap")
    bump.uv_map = "UVMap"
    links.new(pictures["normal"], bump.inputs["Color"])
    links.new(calc("SUBTRACT", 1.0, plain), bump.inputs["Strength"])
    links.new(bump.outputs[0], out.inputs["Normal"])
    out.inputs["Roughness"].default_value = 0.8
    return look


def main():
    arguments = sys.argv[1:]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    x, look = 0.0, None
    for name in arguments[2:]:
        thing = kit.PIECES[name]().build(name)
        look = look or material(arguments[1])
        thing.data.materials.clear()
        thing.data.materials.append(look)
        thing.location.x = x
        width = thing.dimensions.x
        print(name, "triangles", sum(len(p.vertices) - 2 for p in thing.data.polygons),
              "size", [round(v, 1) for v in thing.dimensions])
        x += width + 0.3
    scene = bpy.context.scene
    bpy.ops.mesh.primitive_plane_add(size=300, location=(0, 0, 0))
    ground = bpy.data.materials.new("Ground")
    ground.use_nodes = True
    ground.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.2, 0.2, 0.2, 1)
    bpy.context.object.data.materials.append(ground)
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy, sun.data.angle = 4.0, 0.02
    sun.rotation_euler = (math.radians(52), 0, math.radians(-38))
    scene.collection.objects.link(sun)
    scene.world = scene.world or bpy.data.worlds.new("World")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.65, 0.85, 1)
    camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    camera.data.lens = 26
    camera.location = (x * 0.30, -max(11.0, x * 0.62), 2.6)
    camera.rotation_euler = (math.radians(97), 0, math.radians(-12))
    scene.collection.objects.link(camera)
    scene.camera = camera
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 24
    scene.cycles.use_denoising = False
    scene.view_settings.view_transform = "AgX"
    scene.render.resolution_x, scene.render.resolution_y = 1600, 900
    scene.render.filepath = arguments[0]
    bpy.ops.render.render(write_still=True)


main()
