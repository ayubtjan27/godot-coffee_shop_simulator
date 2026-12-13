"""Bake waist-up dialogue portraits and Indonesian vowel mouth shapes in Blender."""
from math import cos, exp, sin, tau
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "avatar/assets/portraits"
MODELS = ("Male_LongSleeve", "Male_Shirt", "Male_Suit", "Female_Alternative",
          "Female_Casual", "Female_Dress", "Female_TankTop")
SHAPES = {
    "AA": (.045, .019, 0.000), "EE": (.054, .010, 0.000),
    "OH": (.034, .016, .006), "UU": (.027, .010, .009),
    "FF": (.040, .004, .002),
}


def ensure_uv(mesh):
    if mesh.uv_layers:
        return
    uv = mesh.uv_layers.new(name="Portrait coordinates")
    for loop in mesh.loops:
        position = mesh.vertices[loop.vertex_index].co
        uv.uv[loop.index].vector = (position.x + .5, position.z)


def bake_model(name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if name == "Ratna":
        bpy.ops.import_scene.gltf(filepath=str(ROOT / "avatar/assets/store_manager.glb"))
    else:
        source = ROOT / f"modules/coffee_shop/assets/models/characters/{name}.fbx"
        bpy.ops.import_scene.fbx(filepath=str(source))
    body = max((obj for obj in bpy.context.scene.objects if obj.type == "MESH"),
               key=lambda obj: len(obj.data.vertices))
    rig = next(obj for obj in bpy.context.scene.objects if obj.type == "ARMATURE")
    idle = next((action for action in bpy.data.actions if "Idle" in action.name), None)
    if idle:
        animation = rig.animation_data_create()
        animation.action = idle
        if idle.slots:
            animation.action_slot = idle.slots[0]
        bpy.context.scene.frame_set(round(idle.frame_range[0] + 8.0))
    if len(body.data.vertices) < 8000:
        smooth = body.modifiers.new("Portrait contour subdivision", "SUBSURF")
        smooth.levels = smooth.render_levels = 1
    bpy.context.view_layer.update()
    baked = bpy.data.meshes.new_from_object(body.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    transform = body.matrix_world.copy()
    for vertex in baked.vertices:
        vertex.co = transform @ vertex.co
    floor = min(v.co.z for v in baked.vertices)
    height = max(v.co.z for v in baked.vertices) - floor
    magnitude = 1.73 / height
    for v in baked.vertices:
        v.co.z -= floor
        v.co *= magnitude
    upper_body = bmesh.new()
    upper_body.from_mesh(baked)
    bmesh.ops.delete(upper_body, geom=[v for v in upper_body.verts if v.co.z < .67], context="VERTS")
    upper_body.to_mesh(baked)
    upper_body.free()
    ensure_uv(baked)
    for polygon in baked.polygons:
        polygon.use_smooth = True
    for material in baked.materials:
        shader = material.node_tree.nodes.get("Principled BSDF")
        alpha = shader.inputs["Alpha"]
        for connection in list(alpha.links):
            material.node_tree.links.remove(connection)
        alpha.default_value = 1
        if name == "Ratna" and material.name.startswith("Shirt"):
            shader.inputs["Base Color"].default_value = (.017,.046,.065,1)
        if name == "Ratna" and material.name.startswith("Pants"):
            shader.inputs["Base Color"].default_value = (.023,.028,.031,1)
    for obj in list(bpy.context.scene.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    model = bpy.data.objects.new("Speaker", baked)
    bpy.context.collection.objects.link(model)
    return model


def mouth_setup(model, male):
    mouth_z = 1.515 if male else 1.532
    skin_indices = set()
    for face in model.data.polygons:
        if model.data.materials[face.material_index].name.startswith("Skin"):
            skin_indices.update(face.vertices)
    front_band = [model.data.vertices[i].co for i in skin_indices
                  if abs(model.data.vertices[i].co.z - mouth_z) < .047]
    nose = min(front_band, key=lambda v: v.y)
    mouth_x = nose.x
    bvh = BVHTree.FromPolygons([v.co for v in model.data.vertices],
                               [p.vertices for p in model.data.polygons])
    model.shape_key_add(name="Rest")
    for name, (width, height, purse) in SHAPES.items():
        key = model.shape_key_add(name=name)
        for i in skin_indices:
            v = model.data.vertices[i].co
            x, z = v.x - mouth_x, v.z - mouth_z
            if abs(x) > .095 or abs(z) > .075 or v.y > nose.y + .042:
                continue
            local = exp(-((x / .066)**2 + (z / .045)**2)) * min(1.0,max(0.0,(nose.y + .042 - v.y)/.030))
            key.data[i].co.x += x * (width / .043 - 1) * .42 * local
            key.data[i].co.z -= height * (.73 if z < .001 else -.24) * local
            key.data[i].co.y -= purse * .65 * local

    # A thin, shaded lip opening conforms to the posed face mesh.
    points = 32

    def opening(width, gap, purse):
        values = []
        for index in range(points):
            phase = tau * index / points
            x = mouth_x + cos(phase) * width / 2
            z = mouth_z + (sin(phase) - .48) * gap
            hit, _, _, _ = bvh.ray_cast(Vector((x, -1.0, z)), Vector((0, 1, 0)))
            y = hit.y if hit else nose.y
            values.append((x, y - .0012 - purse, z))
        return values

    cavity = bpy.data.meshes.new("Lip opening")
    rest = opening(.042,.00075,0.0)
    cavity.from_pydata(rest, [], [tuple(reversed(range(points)))])
    cavity.update()
    ensure_uv(cavity)
    lip = bpy.data.objects.new("LipOpening", cavity)
    bpy.context.collection.objects.link(lip)
    dark = bpy.data.materials.new("Warm inner lip shadow")
    dark.use_nodes = True
    dark.use_backface_culling = False
    bsdf = dark.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (.047,.015,.012,1)
    bsdf.inputs["Roughness"].default_value = .71
    cavity.materials.append(dark)
    lip.shape_key_add(name="Rest")
    for name, (width, height, purse) in SHAPES.items():
        key = lip.shape_key_add(name=name)
        for i, co in enumerate(opening(width,height*.61,purse*.37)):
            key.data[i].co = co


def add_manager_pin(model):
    bvh = BVHTree.FromPolygons([v.co for v in model.data.vertices],
                               [p.vertices for p in model.data.polygons])
    x,z = .117,1.20
    contact,_,_,_ = bvh.ray_cast(Vector((x,-1,z)), Vector((0,1,0)))
    if contact is None:
        return
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x,contact.y-.009,z))
    pin = bpy.context.object
    pin.name = "Manager brass pin"
    pin.dimensions = (.056,.014,.024)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bevel = pin.modifiers.new("Rounded pin edge", "BEVEL")
    bevel.width, bevel.segments = .004, 3
    gold = bpy.data.materials.new("Brass identification pin")
    gold.use_nodes = True
    shader = gold.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (.55,.31,.076,1)
    shader.inputs["Metallic"].default_value = .59
    shader.inputs["Roughness"].default_value = .31
    pin.data.materials.append(gold)


OUT.mkdir(parents=True, exist_ok=True)
for model_name in ("Ratna", *MODELS):
    actor = bake_model(model_name)
    mouth_setup(actor, model_name.startswith("Male_"))
    if model_name == "Ratna":
        add_manager_pin(actor)
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{model_name}.glb"),
                              export_format="GLB", export_animations=False,
                              export_morph=True, export_morph_normal=False)
