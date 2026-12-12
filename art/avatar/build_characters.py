"""Refine the licensed, existing character rigs for Roleplay's outdoor scenes."""
from pathlib import Path
import runpy
import sys

import bpy

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "avatar/assets"
OUT.mkdir(parents=True, exist_ok=True)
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


def export(file_name):
    bpy.ops.export_scene.gltf(
        filepath=str(OUT / file_name), export_format="GLB",
        export_apply=False, export_animation_mode="ACTIONS",
        export_optimize_animation_size=True, export_extras=False,
    )


bpy.ops.wm.open_mainfile(filepath=str(ROOT / "art/avatar/barista_source.blend"))
mesh = next(node for node in bpy.context.scene.objects if node.type == "MESH")
skin = mesh.data.materials.find("Skin")
pants = mesh.data.materials.find("Pants")
leg_groups = {
    group.index for group in mesh.vertex_groups
    if any(key in group.name.lower() for key in ("leg", "foot", "toe"))
}
for face in mesh.data.polygons:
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
polish(mesh, {
    "Skin": ((.37, .205, .127), .58),
    "Shirt": ((.082, .14, .16), .78),
    "Pants": ((.052, .064, .072), .83),
    "Socks": ((.050, .055, .060), .87),
    "Shoes": ((.036, .030, .024), .55),
    "Eyes": ((.058, .041, .032), .16),
    "Hair": ((.031, .023, .019), .54),
}, subdivision=2)
RPG["add_actions"](next(node for node in bpy.context.scene.objects if node.type == "ARMATURE"))
export("player.glb")
RPG["props"]()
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
export("store_manager.glb")

