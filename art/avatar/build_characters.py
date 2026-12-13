"""Refine the licensed, existing character rigs for Roleplay's outdoor scenes."""
from math import exp, sin
from pathlib import Path
import runpy
import sys

import bpy

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "avatar/assets"
UNIFORMS = ROOT / "modules/coffee_shop/assets/uniforms"
RIG_SOURCE = ROOT.parents[1] / "blender" / "barista_rig_53.blend"
OUT.mkdir(parents=True, exist_ok=True)
UNIFORMS.mkdir(parents=True, exist_ok=True)
RPG = runpy.run_path(str(Path(__file__).with_name("build_rpg.py")))


def polish(mesh, colors, subdivision):
    for material in mesh.data.materials:
        shader = material.node_tree.nodes.get("Principled BSDF")
        alpha = shader.inputs["Alpha"]
        for link in list(alpha.links):
            material.node_tree.links.remove(link)
        alpha.default_value = 1.0
        color, roughness = colors.get(material.name.split(".")[0], (None, None))
        if color is not None:
            material.diffuse_color = (*color, 1)
            shader.inputs["Base Color"].default_value = material.diffuse_color
            shader.inputs["Roughness"].default_value = roughness
        if material.name.startswith("Skin"):
            shader.inputs["Subsurface Weight"].default_value = 0.07
    for face in mesh.data.polygons:
        face.use_smooth = True
    surface = mesh.modifiers.new("Smooth skin and clothing topology", "SUBSURF")
    surface.levels = subdivision
    surface.render_levels = subdivision
    # Resolve the refined surface ahead of armature deformation.
    while list(mesh.modifiers).index(surface) > 0:
        bpy.context.view_layer.objects.active = mesh
        bpy.ops.object.modifier_move_up(modifier=surface.name)
    bpy.context.view_layer.objects.active = mesh
    bpy.ops.object.modifier_apply(modifier=surface.name)


def exporter(output):
    bpy.ops.export_scene.gltf(
        filepath=str(output), export_format="GLB",
        export_apply=False, export_animation_mode="ACTIONS",
        export_optimize_animation_size=True, export_extras=False,
    )


def refine_face(mesh, skin, hair):
    material_vertices = {}
    for face in mesh.data.polygons:
        material_vertices.setdefault(face.material_index, set()).update(face.vertices)
    for index in material_vertices.get(skin, ()):
        co = mesh.data.vertices[index].co
        if not (4.26 < co.z < 4.72):
            continue
        jaw = exp(-((co.z - 4.35) / .13) ** 2)
        co.x *= 1 - .07 * jaw
        if co.y < .02 and abs(co.x) < .070 and 4.39 < co.z < 4.49:
            nose = exp(-((co.x / .047) ** 2 + ((co.z - 4.45) / .048) ** 2))
            co.y -= .020 * nose
    for index in material_vertices.get(hair, ()):
        co = mesh.data.vertices[index].co
        crown = max(0.0, min(1.0, (co.z - 4.43) / .37))
        co.x *= 1 - .10 * (1 - crown)
        co.z += crown * (.027 * sin(15 * co.x + 5 * co.y) - .012)


def weighted_panel(name, rows, fabric, rig, chest_weights, subdivisions=8):
    vertices = []
    for z, width, center, curvature in rows:
        for column in range(subdivisions + 1):
            side = 2 * column / subdivisions - 1
            vertices.append((side * width, center - curvature * side * side, z))
    stride = subdivisions + 1
    faces = [
        (row * stride + n, row * stride + n + 1, (row + 1) * stride + n + 1, (row + 1) * stride + n)
        for row in range(len(rows) - 1) for n in range(subdivisions)
    ]
    return garment_piece(name, vertices, faces, fabric, rig, chest_weights)


def garment_piece(name, vertices, faces, fabric, rig, chest_weights):
    data = bpy.data.meshes.new(name)
    # The base rig faces -Y in Blender, which exports as +Z in Godot.
    data.from_pydata([(x, -front, z) for x, front, z in vertices], [], [tuple(reversed(face)) for face in faces])
    data.update()
    piece = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(piece)
    piece.parent = rig
    piece.data.materials.append(fabric)
    groups = {name: piece.vertex_groups.new(name=name) for name in ("Torso", "Hips", "UpperLeg.L", "UpperLeg.R")}
    for vertex in data.vertices:
        weights = chest_weights(vertex.co)
        for bone, value in weights.items():
            if value > 0.0001:
                groups[bone].add([vertex.index], value, "REPLACE")
    for face in data.polygons:
        face.use_smooth = True
    armature = piece.modifiers.new("Garment skin", "ARMATURE")
    armature.object = rig
    return piece


def chest(_position):
    return {"Torso": 1.0}


def apron_weights(position):
    chest_weight = min(1.0, max(0.0, (position.z - 2.69) / .42))
    thigh = min(.78, max(0.0, (2.50 - position.z) / .66))
    left = min(1.0, max(0.0, .5 + position.x / .72))
    return {
        "Torso": chest_weight, "Hips": 1.0 - chest_weight - thigh,
        "UpperLeg.L": thigh * left, "UpperLeg.R": thigh * (1.0 - left),
    }


def collar(rig, fabric):
    for side in (-1, 1):
        outline = [(side * .105, .345, 3.99), (side * .237, .303, 3.995),
                   (side * .275, .405, 3.835), (side * .115, .428, 3.849)]
        garment_piece("Polo collar", outline, [(0, 1, 2, 3)], fabric, rig, chest)
    weighted_panel("Polo button placket", [(3.95, .043, .434, 0), (3.62, .043, .443, 0)], fabric, rig, chest, 2)


def add_apron(rig):
    green = RPG["material"]("Deep evergreen cotton twill", (.026, .112, .069), .87)
    pocket = RPG["material"]("Seamed evergreen pocket", (.034, .133, .078), .88)
    binding = RPG["material"]("Apron binding", (.014, .057, .037), .80)
    weighted_panel("GreenApron", [
        (3.72, .300, .458, .063), (3.57, .322, .479, .085),
        (3.22, .381, .470, .093), (2.93, .490, .459, .099),
        (2.70, .494, .458, .10), (2.45, .497, .473, .102),
        (2.17, .494, .483, .096), (1.94, .468, .478, .077),
    ], green, rig, apron_weights)
    weighted_panel("Apron patch pocket", [
        (2.64, .295, .479, .059), (2.59, .295, .486, .060),
        (2.31, .290, .497, .060), (2.29, .268, .500, .066),
    ], pocket, rig, apron_weights)
    weighted_panel("Pocket top binding", [
        (2.645, .298, .482, .060), (2.605, .298, .487, .061),
    ], binding, rig, apron_weights)
    for side in (-1, 1):
        vertices = []
        for x, y, z in ((.235,.411,3.68), (.237,.270,3.897), (.212,.066,4.023),
                        (.229,-.116,3.942), (.266,-.228,3.745)):
            vertices.extend([(side * (x-.039), y, z), (side * (x+.039), y, z)])
        garment_piece("Apron shoulder strap", vertices,
                      [(n, n+1, n+3, n+2) for n in range(0, 8, 2)], binding, rig, chest)
        vertices = []
        for x, y in ((.443,.367), (.540,.18), (.530,-.091), (.388,-.306), (.042,-.346)):
            vertices.extend([(side*x, y, 2.93), (side*x, y, 2.835)])
        garment_piece("Apron waist tie", vertices,
                      [(n, n+1, n+3, n+2) for n in range(0, 8, 2)], binding, rig, apron_weights)


bpy.ops.wm.open_mainfile(filepath=str(RIG_SOURCE if RIG_SOURCE.is_file() else ROOT / "art/avatar/barista_source.blend"))
mesh = next(node for node in bpy.context.scene.objects if node.type == "MESH")
rig = next(node for node in bpy.context.scene.objects if node.type == "ARMATURE")
skin = mesh.data.materials.find("Skin")
pants = mesh.data.materials.find("Pants")
hair = mesh.data.materials.find("Hair")
shoes = RPG["material"]("Everyday leather sneakers", (.193, .177, .145), .68)
sole = RPG["material"]("Crepe rubber sneaker soles", (.66, .603, .50), .79)
mesh.data.materials.append(shoes)
mesh.data.materials.append(sole)
leg_groups = {
    group.index for group in mesh.vertex_groups
    if any(key in group.name.lower() for key in ("leg", "foot", "toe"))
}
for face in mesh.data.polygons:
    if face.center.z < .174:
        face.material_index = mesh.data.materials.find(sole.name if face.center.z < .054 else shoes.name)
        continue
    if face.material_index != skin:
        continue
    total_leg_weight = sum(
        binding.weight
        for corner in face.vertices
        for binding in mesh.data.vertices[corner].groups
        if binding.group in leg_groups
    )
    if total_leg_weight > len(face.vertices) * .60:
        face.material_index = pants
refine_face(mesh, skin, hair)
polish(mesh, {
    "Skin": ((.43, .250, .164), .63),
    "Shirt": ((.22, .37, .52), .84),
    "Pants": ((.123, .095, .068), .86),
    "Socks": ((.050, .055, .060), .87),
    "Shoes": ((.036, .030, .024), .55),
    "Eyes": ((.058, .041, .032), .16),
    "Hair": ((.040, .027, .018), .71),
}, subdivision=2)
RPG["add_actions"](rig)
collar_material = RPG["material"]("Slate blue pique collar", (.18, .30, .44), .86)
collar(rig, collar_material)
exporter(OUT / "player.glb")

for name, color in {
    "Shirt": (.040, .047, .052), "Pants": (.062, .066, .066),
    "Everyday leather sneakers": (.111, .101, .087), collar_material.name: (.035, .042, .048),
}.items():
    fabric = bpy.data.materials[name]
    fabric.diffuse_color = (*color, 1)
    fabric.node_tree.nodes.get("Principled BSDF").inputs["Base Color"].default_value = fabric.diffuse_color
add_apron(rig)
exporter(UNIFORMS / "bartender.glb")
RPG["props"](("backpack",))
if "--player-only" in sys.argv:
    sys.exit(0)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(
    filepath=str(ROOT / "modules/coffee_shop/assets/models/characters/Female_Casual.fbx"),
)
mesh = next(node for node in bpy.context.scene.objects if node.type == "MESH")
polish(mesh, {
    "Skin": ((.23, .131, .082), .63),
    "Shirt": ((.28, .23, .17), .77),
    "Pants": ((.055, .080, .067), .80),
    "Hair": ((.035, .023, .017), .55),
    "HairBase": ((.037, .025, .020), .55),
    "Eyes": ((.049, .035, .022), .19),
}, subdivision=1)
exporter(OUT / "store_manager.glb")

