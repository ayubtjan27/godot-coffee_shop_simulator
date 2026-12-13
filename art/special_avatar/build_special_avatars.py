"""Build the 5 Special Avatars (Ayub Tjan, Balto, Dr. Rio, Mom Illa, Sara Gabriella)
using Blender 5.3, MPFB2 + Rigify (humanoids) and Realistic Organic Mesh + Rigify Quadruped (Balto).
Saves .blend sources to art/special_avatar/source/ and exports runtime .glb files to avatar/special_avatars/.
"""
import math
import os
import sys
from pathlib import Path

import bpy
import bmesh
import numpy as np
from mathutils import Euler, Matrix, Quaternion, Vector

from bl_ext.blender_org.mpfb.services.humanservice import HumanService
from bl_ext.blender_org.mpfb.services.locationservice import LocationService
from bl_ext.blender_org.mpfb.services.targetservice import TargetService
from bl_ext.blender_org.mpfb.services.rigservice import RigService

ROOT = Path(__file__).resolve().parents[2]
SRC_DIR = ROOT / "art" / "special_avatar" / "source"
OUT_DIR = ROOT / "avatar" / "special_avatars"
SRC_DIR.mkdir(parents=True, exist_ok=True)
OUT_DIR.mkdir(parents=True, exist_ok=True)
USER_DATA = Path(LocationService.get_user_data())


def clear_scene():
    if bpy.context.mode != "OBJECT":
        try:
            bpy.ops.object.mode_set(mode="OBJECT")
        except Exception:
            pass
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for act in list(bpy.data.actions):
        bpy.data.actions.remove(act)
    for mesh in list(bpy.data.meshes):
        if mesh.users == 0:
            bpy.data.meshes.remove(mesh)
    for arm in list(bpy.data.armatures):
        if arm.users == 0:
            bpy.data.armatures.remove(arm)
    for mat in list(bpy.data.materials):
        if mat.users == 0:
            bpy.data.materials.remove(mat)
    for col in list(bpy.data.collections):
        if col != bpy.context.scene.collection and col.users == 0:
            bpy.data.collections.remove(col)
    bpy.context.scene.render.fps = 24


def make_pbr_material(name, base_rgb, roughness=0.72, metallic=0.0, coat=0.0, sss=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.diffuse_color = (*base_rgb, 1.0)
    nodes = mat.node_tree.nodes
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*base_rgb, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Coat Weight" in bsdf.inputs and coat > 0.0:
        bsdf.inputs["Coat Weight"].default_value = coat
    if "Subsurface Weight" in bsdf.inputs and sss > 0.0:
        bsdf.inputs["Subsurface Weight"].default_value = sss
    return mat


def make_textured_fabric_material(name, base_rgb, accent_rgb, pattern="plain", roughness=0.78, metallic=0.0, seed=42):
    mat = make_pbr_material(name, base_rgb, roughness=roughness, metallic=metallic)
    size = 256
    rng = np.random.default_rng(seed)
    u = np.linspace(0.0, 1.0, size, dtype=np.float32)
    uu, vv = np.meshgrid(u, u)
    base = np.array(base_rgb, dtype=np.float32)
    accent = np.array(accent_rgb, dtype=np.float32)
    weave = 0.03 * (np.sin(uu * 180.0) * np.cos(vv * 180.0)) + rng.normal(0.0, 0.018, (size, size)).astype(np.float32)

    if pattern == "brocade_gold":
        # Indonesian floral/batik brocade motif for Mom Illa's maroon blazer
        swirl1 = np.sin(uu * 12.0 * math.pi + 1.8 * np.sin(vv * 8.0 * math.pi))
        swirl2 = np.cos(vv * 12.0 * math.pi + 1.8 * np.cos(uu * 8.0 * math.pi))
        petal = np.clip((swirl1 * swirl2 - 0.18) * 2.4, 0.0, 1.0)
        border = np.clip(np.sin(uu * 24.0 * math.pi) * np.sin(vv * 24.0 * math.pi), 0.0, 1.0) * 0.35
        mask = np.clip(petal + border, 0.0, 1.0)[..., None]
        rgb = np.clip(base[None, None, :] * (1.0 + weave[..., None]) * (1.0 - 0.65 * mask) + accent[None, None, :] * (0.72 * mask), 0.0, 1.0)
    elif pattern == "herringbone":
        zig = np.sin((uu * 96.0 + np.abs((vv * 48.0) % 2.0 - 1.0) * 3.14) * math.pi)
        mask = (0.5 + 0.5 * zig)[..., None] * 0.16
        rgb = np.clip(base[None, None, :] * (1.0 + weave[..., None]) + (accent - base)[None, None, :] * mask, 0.0, 1.0)
    else:
        rgb = np.clip(base[None, None, :] * (1.0 + weave[..., None]), 0.0, 1.0)

    rgba = np.ones((size, size, 4), dtype=np.float32)
    rgba[:, :, :3] = rgb
    img = bpy.data.images.new(name + "_Albedo", width=size, height=size, alpha=False)
    img.pixels.foreach_set(rgba.ravel())
    img.pack()

    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = img
    links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    return mat


def fix_mpfb_materials_for_gl_compat(obj, skin_tint=None, hair_rgb=None):
    """Ensure all MPFB materials pack textures cleanly and render crisp in Godot gl_compatibility."""
    is_hair_or_brow = any(k in obj.name.lower() for k in ("short", "bob", "long", "ponytail", "braid", "afro", "eyebrow", "eyelash"))
    for slot in obj.material_slots:
        mat = slot.material
        if not mat or not mat.node_tree:
            continue
        nodes = mat.node_tree.nodes
        links = mat.node_tree.links
        bsdf = nodes.get("Principled BSDF")
        if not bsdf:
            continue
        for n in nodes:
            if n.type == "TEX_IMAGE" and n.image:
                try:
                    if max(n.image.size[0], n.image.size[1]) > 1024:
                        n.image.scale(min(1024, n.image.size[0]), min(1024, n.image.size[1]))
                    if not n.image.packed_file:
                        n.image.pack()
                except Exception:
                    pass
        if is_hair_or_brow:
            # Use ALPHA CLIP / MASK so hair/brows don't sort-glitch in mobile gl_compatibility
            if hasattr(mat, "surface_render_method"):
                mat.surface_render_method = "DITHERED"
            mat.use_backface_culling = False
            if hair_rgb is not None:
                # Tint hair color cleanly via Multiply/Mix or direct base color if needed
                for n in nodes:
                    if n.type == "MIX_RGB" or n.type == "MIX":
                        pass
                bsdf.inputs["Roughness"].default_value = 0.56
                # Insert a tint multiplier before Base Color if an image is linked
                base_in = bsdf.inputs["Base Color"]
                if base_in.is_linked:
                    src_socket = base_in.links[0].from_socket
                    links.remove(base_in.links[0])
                    mix = nodes.new("ShaderNodeMix")
                    mix.data_type = "RGBA"
                    mix.blend_type = "MULTIPLY"
                    mix.inputs["Factor"].default_value = 0.88
                    mix.inputs["B"].default_value = (*hair_rgb, 1.0)
                    links.new(src_socket, mix.inputs["A"])
                    links.new(mix.outputs["Result"], base_in)
                else:
                    base_in.default_value = (*hair_rgb, 1.0)
        elif skin_tint is not None and any(k in mat.name.lower() for k in ("body", "skin", "ears", "lips", "face", "nipple", "nails")):
            bsdf.inputs["Roughness"].default_value = 0.58
            if "Subsurface Weight" in bsdf.inputs:
                bsdf.inputs["Subsurface Weight"].default_value = 0.08
            base_in = bsdf.inputs["Base Color"]
            if base_in.is_linked:
                src_socket = base_in.links[0].from_socket
                links.remove(base_in.links[0])
                mix = nodes.new("ShaderNodeMix")
                mix.data_type = "RGBA"
                mix.blend_type = "MULTIPLY"
                mix.inputs["Factor"].default_value = skin_tint[3]
                mix.inputs["B"].default_value = (skin_tint[0], skin_tint[1], skin_tint[2], 1.0)
                links.new(src_socket, mix.inputs["A"])
                links.new(mix.outputs["Result"], base_in)
            # Make sure skin is strictly opaque
            alpha_in = bsdf.inputs["Alpha"]
            for l in list(alpha_in.links):
                links.remove(l)
            alpha_in.default_value = 1.0


def split_suit_top_bottom_materials(suit_obj, top_mat, bottom_mat, belt_mat=None, split_z=0.92, inner_top_mat=None):
    """Split a full-body MPFB suit mesh cleanly by height/region into separate PBR materials for shirt/blazer and trousers."""
    suit_obj.data.materials.clear()
    suit_obj.data.materials.append(top_mat)       # 0
    suit_obj.data.materials.append(bottom_mat)    # 1
    if belt_mat:
        suit_obj.data.materials.append(belt_mat)  # 2
    if inner_top_mat:
        suit_obj.data.materials.append(inner_top_mat)  # 3 (or 2 if no belt)
    inner_idx = suit_obj.data.materials.find(inner_top_mat.name) if inner_top_mat else -1
    belt_idx = suit_obj.data.materials.find(belt_mat.name) if belt_mat else -1

    for poly in suit_obj.data.polygons:
        c = suit_obj.matrix_world @ poly.center
        if belt_idx >= 0 and (split_z - 0.032) <= c.z <= (split_z + 0.022):
            poly.material_index = belt_idx
        elif c.z < split_z:
            poly.material_index = 1
        else:
            # Check center chest V-zone for inner blouse/shirt under blazer
            if inner_idx >= 0 and abs(c.x) < 0.068 and c.y < -0.08 and c.z > split_z + 0.06 and c.z < split_z + 0.44:
                poly.material_index = inner_idx
            else:
                poly.material_index = 0


def bind_accessory_to_rig(obj, rig, bone_weights):
    """Parent a 3D accessory mesh to the Rigify armature with smooth vertex group weights."""
    mat_world = obj.matrix_world.copy()
    obj.parent = rig
    obj.matrix_world = mat_world
    for bname, weight in bone_weights.items():
        vg = obj.vertex_groups.get(bname) or obj.vertex_groups.new(name=bname)
        all_Indices = [v.index for v in obj.data.vertices]
        if all_Indices:
            vg.add(all_Indices, weight, "REPLACE")
    for poly in obj.data.polygons:
        poly.use_smooth = True
    mod = obj.modifiers.new("Armature", "ARMATURE")
    mod.object = rig
    return obj


def bind_spatially_weighted_garment(obj, rig, candidate_bones):
    """Weight a multi-bone garment (like Dr. Rio's open lab coat or Ayub's crossbody strap) smoothly to nearest deform bones."""
    mat_world = obj.matrix_world.copy()
    obj.parent = rig
    obj.matrix_world = mat_world

    bone_segments = []
    for bname in candidate_bones:
        if bname in rig.data.bones:
            b = rig.data.bones[bname]
            h = rig.matrix_world @ b.head_local
            t = rig.matrix_world @ b.tail_local
            bone_segments.append((bname, h, t))

    vgroups = {bname: (obj.vertex_groups.get(bname) or obj.vertex_groups.new(name=bname)) for bname, _, _ in bone_segments}

    for v in obj.data.vertices:
        p = obj.matrix_world @ v.co
        dists = []
        for bname, h, t in bone_segments:
            ab = t - h
            ab_len2 = ab.length_squared
            proj = max(0.0, min(1.0, (p - h).dot(ab) / ab_len2)) if ab_len2 > 1e-6 else 0.0
            closest = h + ab * proj
            d = max(0.008, (p - closest).length)
            dists.append((bname, d))
        dists.sort(key=lambda item: item[1])
        top = dists[:3]
        inv = [1.0 / (d ** 2.4) for _, d in top]
        s = sum(inv)
        for (bname, _), w in zip(top, inv):
            vgroups[bname].add([v.index], w / s, "REPLACE")

    for poly in obj.data.polygons:
        poly.use_smooth = True
    mod = obj.modifiers.new("Armature", "ARMATURE")
    mod.object = rig
    return obj


def add_rounded_part(name, loc, dims, mat, bevel=0.006, rot_deg=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = (dims[0] * 0.5, dims[1] * 0.5, dims[2] * 0.5)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if any(rot_deg):
        obj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    if bevel > 0:
        bev = obj.modifiers.new("Bevel", "BEVEL")
        bev.width = bevel
        bev.segments = 2
        bpy.ops.object.modifier_apply(modifier=bev.name)
    obj.data.materials.append(mat)
    return obj


def add_ayub_accessories(rig):
    """Crossbody black sling strap + pouch + minimalist black wristwatch matching IMG_3847.jpg."""
    strap_mat = make_pbr_material("Ayub_SlingStrap", (0.045, 0.048, 0.052), roughness=0.62)
    buckle_mat = make_pbr_material("Ayub_MatteBuckle", (0.12, 0.13, 0.14), roughness=0.35, metallic=0.75)
    # Curve tube around torso from left shoulder (x=+0.11, y=-0.02, z=1.41) across chest & back to right hip (x=-0.16, y=-0.04, z=0.98)
    curve_data = bpy.data.curves.new("SlingCurve", type="CURVE")
    curve_data.dimensions = "3D"
    curve_data.bevel_depth = 0.013
    curve_data.bevel_resolution = 3
    spline = curve_data.splines.new("POLY")
    pts = [
        (0.115, -0.02, 1.425),
        (0.065, -0.145, 1.31),
        (-0.020, -0.165, 1.19),
        (-0.115, -0.135, 1.07),
        (-0.165, -0.025, 0.98),
        (-0.120, 0.115, 1.08),
        (-0.015, 0.140, 1.22),
        (0.085, 0.105, 1.35),
        (0.115, -0.02, 1.425),
    ]
    spline.points.add(len(pts) - 1)
    for i, (x, y, z) in enumerate(pts):
        spline.points[i].co = (x, y, z, 1.0)
    strap_obj = bpy.data.objects.new("Ayub_CrossbodyStrap", curve_data)
    bpy.context.scene.collection.objects.link(strap_obj)
    bpy.ops.object.select_all(action="DESELECT")
    strap_obj.select_set(True)
    bpy.context.view_layer.objects.active = strap_obj
    bpy.ops.object.convert(target="MESH")
    strap_obj = bpy.context.active_object
    strap_obj.scale = (1.0, 0.42, 1.0)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    strap_obj.data.materials.append(strap_mat)
    bind_spatially_weighted_garment(strap_obj, rig, ["DEF-spine.001", "DEF-spine.002", "DEF-spine.003", "DEF-shoulder.L"])

    pouch = add_rounded_part("Ayub_SlingPouch", (-0.175, 0.02, 0.97), (0.065, 0.16, 0.12), strap_mat, bevel=0.012, rot_deg=(0, 8, -12))
    bind_accessory_to_rig(pouch, rig, {"DEF-spine.001": 0.7, "DEF-spine.002": 0.3})
    buckle = add_rounded_part("Ayub_StrapBuckle", (0.03, -0.158, 1.26), (0.034, 0.016, 0.042), buckle_mat, bevel=0.004, rot_deg=(12, 0, -36))
    bind_accessory_to_rig(buckle, rig, {"DEF-spine.003": 1.0})

    # Watch on left wrist
    hand_head = rig.matrix_world @ rig.data.bones["DEF-hand.L"].head_local
    watch = add_rounded_part("Ayub_Wristwatch", (hand_head.x - 0.01, hand_head.y, hand_head.z + 0.015), (0.046, 0.052, 0.024), buckle_mat, bevel=0.005)
    bind_accessory_to_rig(watch, rig, {"DEF-forearm.L.001": 0.7, "DEF-hand.L": 0.3})


def add_dr_rio_accessories(rig):
    """Open white medical doctor coat, navy tie, medical stethoscope, and DR. RIO ID badge."""
    coat_mat = make_textured_fabric_material("DrRio_MedicalCoat", (0.93, 0.94, 0.96), (0.88, 0.90, 0.93), pattern="plain", roughness=0.68, seed=71)
    tie_mat = make_pbr_material("DrRio_NavyTie", (0.07, 0.11, 0.22), roughness=0.58)
    tube_mat = make_pbr_material("DrRio_StethoTube", (0.05, 0.055, 0.06), roughness=0.45)
    chrome_mat = make_pbr_material("DrRio_StethoChrome", (0.78, 0.80, 0.83), roughness=0.22, metallic=0.92)
    badge_mat = make_pbr_material("DrRio_IDBadge", (0.86, 0.91, 0.97), roughness=0.35)

    # Tailored open medical coat skirt & front panels (wraps around back & sides, open in front)
    bm = bmesh.new()
    rows = [
        (1.40, 0.185, 0.130),
        (1.26, 0.190, 0.148),
        (1.10, 0.182, 0.142),
        (0.95, 0.192, 0.148),
        (0.76, 0.205, 0.156),
        (0.58, 0.215, 0.164),
    ]
    # Angles from front-left lapel (+52 deg from -Y) around +X, +Y (back), -X to front-right lapel (-52 deg from -Y)
    angles = [math.radians(-90.0 + 36.0 + i * (288.0 / 18.0)) for i in range(19)]
    grid = []
    for z, rx, ry in rows:
        ring = []
        for ang in angles:
            x = math.cos(ang) * rx
            y = math.sin(ang) * ry
            ring.append(bm.verts.new((x, y, z)))
        grid.append(ring)
    for r in range(len(grid) - 1):
        for c in range(len(angles) - 1):
            bm.faces.new((grid[r][c], grid[r][c + 1], grid[r + 1][c + 1], grid[r + 1][c]))
    coat_mesh = bpy.data.meshes.new("DrRio_WhiteLabCoatMesh")
    bm.to_mesh(coat_mesh)
    bm.free()
    coat_obj = bpy.data.objects.new("DrRio_WhiteLabCoat", coat_mesh)
    bpy.context.scene.collection.objects.link(coat_obj)
    solid = coat_obj.modifiers.new("Solidify", "SOLIDIFY")
    solid.thickness = 0.008
    bpy.context.view_layer.objects.active = coat_obj
    coat_obj.select_set(True)
    bpy.ops.object.modifier_apply(modifier=solid.name)
    coat_obj.data.materials.append(coat_mat)
    bind_spatially_weighted_garment(
        coat_obj,
        rig,
        ["DEF-spine", "DEF-spine.001", "DEF-spine.002", "DEF-spine.003", "DEF-thigh.L", "DEF-thigh.R"],
    )

    # Navy necktie
    tie = add_rounded_part("DrRio_Necktie", (0.0, -0.156, 1.22), (0.052, 0.014, 0.34), tie_mat, bevel=0.004, rot_deg=(5, 0, 0))
    bind_accessory_to_rig(tie, rig, {"DEF-spine.002": 0.4, "DEF-spine.003": 0.6})

    # Stethoscope draped over neck
    curve_data = bpy.data.curves.new("StethoCurve", type="CURVE")
    curve_data.dimensions = "3D"
    curve_data.bevel_depth = 0.0055
    curve_data.bevel_resolution = 3
    sp = curve_data.splines.new("NURBS")
    spts = [
        (0.105, -0.145, 1.23),
        (0.112, -0.095, 1.36),
        (0.082, 0.055, 1.45),
        (0.0, 0.092, 1.46),
        (-0.082, 0.055, 1.45),
        (-0.112, -0.095, 1.36),
        (-0.102, -0.150, 1.22),
    ]
    sp.points.add(len(spts) - 1)
    for i, (x, y, z) in enumerate(spts):
        sp.points[i].co = (x, y, z, 1.0)
    stetho = bpy.data.objects.new("DrRio_Stethoscope", curve_data)
    bpy.context.scene.collection.objects.link(stetho)
    bpy.ops.object.select_all(action="DESELECT")
    stetho.select_set(True)
    bpy.context.view_layer.objects.active = stetho
    bpy.ops.object.convert(target="MESH")
    stetho = bpy.context.active_object
    stetho.data.materials.append(tube_mat)
    bind_accessory_to_rig(stetho, rig, {"DEF-spine.003": 0.75, "DEF-spine.004": 0.25})

    bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.019, depth=0.010, location=(-0.102, -0.156, 1.21))
    chestpiece = bpy.context.active_object
    chestpiece.name = "DrRio_StethoChestpiece"
    chestpiece.rotation_euler = (math.radians(82), 0, 0)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    chestpiece.data.materials.append(chrome_mat)
    bind_accessory_to_rig(chestpiece, rig, {"DEF-spine.003": 1.0})

    badge = add_rounded_part("DrRio_DoctorBadge", (0.092, -0.158, 1.24), (0.054, 0.008, 0.038), badge_mat, bevel=0.002)
    bind_accessory_to_rig(badge, rig, {"DEF-spine.003": 1.0})


def add_mom_illa_accessories(rig):
    """Gold cross necklace, brass Church Usher pin, pearl earrings, and white jade bangle."""
    gold_mat = make_pbr_material("MomIlla_Gold", (0.83, 0.66, 0.24), roughness=0.26, metallic=0.88)
    jade_mat = make_pbr_material("MomIlla_WhiteJade", (0.86, 0.91, 0.87), roughness=0.22, coat=0.5)
    pearl_mat = make_pbr_material("MomIlla_Pearl", (0.95, 0.93, 0.89), roughness=0.18, coat=0.6)

    # Small gold cross pendant on chest + Usher pin
    cross_v = add_rounded_part("MomIlla_CrossV", (0.0, -0.135, 1.265), (0.006, 0.005, 0.028), gold_mat, bevel=0.001)
    cross_h = add_rounded_part("MomIlla_CrossH", (0.0, -0.135, 1.270), (0.018, 0.005, 0.006), gold_mat, bevel=0.001)
    pin = add_rounded_part("MomIlla_UsherPin", (0.078, -0.145, 1.245), (0.048, 0.007, 0.016), gold_mat, bevel=0.002)
    for part in (cross_v, cross_h, pin):
        bind_accessory_to_rig(part, rig, {"DEF-spine.003": 1.0})

    # Jade bracelet on left wrist
    hand_l = rig.matrix_world @ rig.data.bones["DEF-hand.L"].head_local
    bpy.ops.mesh.primitive_torus_add(major_radius=0.031, minor_radius=0.006, major_segments=24, minor_segments=10, location=(hand_l.x, hand_l.y, hand_l.z + 0.015))
    bangle = bpy.context.active_object
    bangle.name = "MomIlla_JadeBangle"
    bangle.rotation_euler = (0, math.radians(55), 0)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    bangle.data.materials.append(jade_mat)
    bind_accessory_to_rig(bangle, rig, {"DEF-forearm.L.001": 0.75, "DEF-hand.L": 0.25})

    # Pearl stud earrings attached to head bone
    head_bone = rig.data.bones["DEF-spine.006"]
    head_base = rig.matrix_world @ head_bone.head_local
    for side, sx in (("L", 0.072), ("R", -0.072)):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.0055, location=(sx, head_base.y - 0.018, head_base.z + 0.052))
        ear = bpy.context.active_object
        ear.name = f"MomIlla_PearlEarring_{side}"
        ear.data.materials.append(pearl_mat)
        bind_accessory_to_rig(ear, rig, {"DEF-spine.006": 1.0})


def add_sara_accessories(rig):
    """Tortoiseshell round-oval glasses, Embassy of Brazil-ASEAN navy lanyard + ID card, silver watch."""
    frame_mat = make_pbr_material("Sara_TortoiseGlasses", (0.19, 0.10, 0.05), roughness=0.28, coat=0.4)
    lanyard_mat = make_pbr_material("Sara_NavyLanyard", (0.07, 0.12, 0.24), roughness=0.62)
    card_mat = make_pbr_material("Sara_DiplomatID", (0.91, 0.94, 0.96), roughness=0.30)
    silver_mat = make_pbr_material("Sara_SilverWatch", (0.78, 0.80, 0.83), roughness=0.24, metallic=0.90)

    # Locate eye height accurately from eye bone in rig
    eye_l = rig.matrix_world @ rig.data.bones["DEF-eye.L"].head_local if "DEF-eye.L" in rig.data.bones else Vector((0.032, -0.095, 1.545))
    gz = eye_l.z
    gy = eye_l.y - 0.020
    parts = []
    for side, sx in (("L", abs(eye_l.x)), ("R", -abs(eye_l.x))):
        bpy.ops.mesh.primitive_torus_add(major_radius=0.021, minor_radius=0.0024, major_segments=24, minor_segments=8, location=(sx, gy, gz))
        rim = bpy.context.active_object
        rim.rotation_euler = (math.radians(90), 0, 0)
        rim.scale = (1.08, 1.0, 0.92)
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
        rim.data.materials.append(frame_mat)
        parts.append(rim)
        temple = add_rounded_part(f"Sara_Temple_{side}", (sx * 1.62, gy + 0.045, gz + 0.002), (0.003, 0.088, 0.004), frame_mat, bevel=0.0008)
        parts.append(temple)
    bridge = add_rounded_part("Sara_GlassesBridge", (0.0, gy - 0.002, gz + 0.003), (0.018, 0.004, 0.0035), frame_mat, bevel=0.0008)
    parts.append(bridge)

    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    glasses = bpy.context.active_object
    glasses.name = "Sara_Eyeglasses"
    bind_accessory_to_rig(glasses, rig, {"DEF-spine.006": 1.0})

    # Diplomatic Lanyard + ID Card
    curve_data = bpy.data.curves.new("SaraLanyardCurve", type="CURVE")
    curve_data.dimensions = "3D"
    curve_data.bevel_depth = 0.0045
    curve_data.bevel_resolution = 2
    sp = curve_data.splines.new("POLY")
    lpts = [
        (0.0, -0.150, 1.13),
        (0.058, -0.132, 1.29),
        (0.064, 0.040, 1.40),
        (0.0, 0.072, 1.41),
        (-0.064, 0.040, 1.40),
        (-0.058, -0.132, 1.29),
        (0.0, -0.150, 1.13),
    ]
    sp.points.add(len(lpts) - 1)
    for i, (x, y, z) in enumerate(lpts):
        sp.points[i].co = (x, y, z, 1.0)
    lan = bpy.data.objects.new("Sara_DiplomaticLanyard", curve_data)
    bpy.context.scene.collection.objects.link(lan)
    bpy.ops.object.select_all(action="DESELECT")
    lan.select_set(True)
    bpy.context.view_layer.objects.active = lan
    bpy.ops.object.convert(target="MESH")
    lan = bpy.context.active_object
    lan.data.materials.append(lanyard_mat)
    bind_accessory_to_rig(lan, rig, {"DEF-spine.002": 0.35, "DEF-spine.003": 0.65})

    id_card = add_rounded_part("Sara_EmbassyIDCard", (0.0, -0.154, 1.09), (0.050, 0.006, 0.072), card_mat, bevel=0.002)
    bind_accessory_to_rig(id_card, rig, {"DEF-spine.002": 0.7, "DEF-spine.003": 0.3})

    hand_l = rig.matrix_world @ rig.data.bones["DEF-hand.L"].head_local
    watch = add_rounded_part("Sara_Wristwatch", (hand_l.x - 0.008, hand_l.y, hand_l.z + 0.015), (0.040, 0.044, 0.020), silver_mat, bevel=0.004)
    bind_accessory_to_rig(watch, rig, {"DEF-forearm.L.001": 0.75, "DEF-hand.L": 0.25})


def set_fk_mode_human(rig):
    for pname in ("upper_arm_parent.L", "upper_arm_parent.R", "thigh_parent.L", "thigh_parent.R"):
        if pname in rig.pose.bones and "IK_FK" in rig.pose.bones[pname]:
            rig.pose.bones[pname]["IK_FK"] = 1.0


def reset_pose(rig):
    for pb in rig.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
        pb.rotation_euler = (0.0, 0.0, 0.0)
        pb.scale = (1.0, 1.0, 1.0)


def rot_pb(rig, bname, rx_deg=0.0, ry_deg=0.0, rz_deg=0.0):
    if bname not in rig.pose.bones:
        return
    pb = rig.pose.bones[bname]
    pb.rotation_mode = "QUATERNION"
    pb.rotation_quaternion = Euler(
        (math.radians(rx_deg), math.radians(ry_deg), math.radians(rz_deg)), "XYZ"
    ).to_quaternion()


def loc_pb(rig, bname, dx=0.0, dy=0.0, dz=0.0):
    if bname not in rig.pose.bones:
        return
    rig.pose.bones[bname].location = (dx, dy, dz)


def pose_human_clip(rig, clip_kind, t):
    """Smooth procedural human biomechanics verified against Rigify FK local axes:
    - upper_arm_fk.L Z=-25 (R Z=+25) lowers A-pose arms naturally to sides.
    - upper_arm_fk +X swings forward (-Y), -X swings backward (+Y).
    - thigh_fk -X swings forward (-Y), +X swings backward (+Y).
    - shin_fk +X bends knee backward (+Y).
    - spine_fk +X bends torso forward (-Y).
    """
    reset_pose(rig)
    ph = t * math.tau
    s = math.sin(ph)
    c = math.cos(ph)

    # The MPFB rest pose has an outward leg angle and pre-bent elbows.
    arm_down_l = -26.0
    arm_down_r = 26.0
    relaxed_l, relaxed_r = -35.0, 35.0
    leg_l, leg_r = 5.6, -5.6

    if clip_kind == "Idle":
        breath = math.sin(ph)
        loc_pb(rig, "torso", 0.0, 0.0, 0.004 * breath)
        rot_pb(rig, "spine_fk.002", 1.4 * breath, 0.0, 0.8 * math.sin(ph * 0.5))
        rot_pb(rig, "head", -1.2 * breath, 1.8 * math.sin(ph), 0.0)
        rot_pb(rig, "upper_arm_fk.L", -2.0 + 1.5 * breath, 0.0, relaxed_l)
        rot_pb(rig, "upper_arm_fk.R", -2.0 - 1.2 * breath, 0.0, relaxed_r)
        rot_pb(rig, "forearm_fk.L", -31.0 + 1.5 * breath, 0.0, 0.0)
        rot_pb(rig, "forearm_fk.R", -31.0 + 1.5 * breath, 0.0, 0.0)
        rot_pb(rig, "thigh_fk.L", 4.0, 0.0, leg_l)
        rot_pb(rig, "thigh_fk.R", 4.0, 0.0, leg_r)

    elif clip_kind == "Walk":
        bob = abs(c) * 0.018
        loc_pb(rig, "torso", 0.012 * s, 0.0, -0.012 + bob)
        rot_pb(rig, "torso", 2.0, -3.5 * s, 1.8 * s)
        rot_pb(rig, "spine_fk.002", 2.5, 4.2 * s, 0.0)
        rot_pb(rig, "head", -1.5, -2.0 * s, 0.0)
        # Left leg forward when s > 0 (thigh -X = forward!)
        rot_pb(rig, "thigh_fk.L", -23.0 * s - 3.0 * max(0.0, c), 0.0, leg_l)
        rot_pb(rig, "thigh_fk.R", 23.0 * s - 3.0 * max(0.0, -c), 0.0, leg_r)
        knee_l = 34.0 * max(0.0, -c) + 10.0 * max(0.0, s)
        knee_r = 34.0 * max(0.0, c) + 10.0 * max(0.0, -s)
        rot_pb(rig, "shin_fk.L", knee_l, 0.0, 0.0)
        rot_pb(rig, "shin_fk.R", knee_r, 0.0, 0.0)
        rot_pb(rig, "foot_fk.L", -10.0 * s + 8.0 * max(0.0, -c), 0.0, 0.0)
        rot_pb(rig, "foot_fk.R", 10.0 * s + 8.0 * max(0.0, c), 0.0, 0.0)
        # Opposite arm swing (+X = forward)
        rot_pb(rig, "upper_arm_fk.L", -24.0 * s - 3.0, 0.0, relaxed_l)
        rot_pb(rig, "upper_arm_fk.R", 24.0 * s - 3.0, 0.0, relaxed_r)
        rot_pb(rig, "forearm_fk.L", -30.0 + 12.0 * max(0.0, -s), 0.0, 0.0)
        rot_pb(rig, "forearm_fk.R", -30.0 + 12.0 * max(0.0, s), 0.0, 0.0)

    elif clip_kind == "Run":
        bob = 0.036 * math.cos(2.0 * ph)
        loc_pb(rig, "torso", 0.015 * s, 0.0, -0.028 + bob)
        rot_pb(rig, "torso", 8.5, -6.0 * s, 2.5 * s)
        rot_pb(rig, "spine_fk.002", 6.0, 7.5 * s, 0.0)
        rot_pb(rig, "head", -9.0, -3.0 * s, 0.0)
        rot_pb(rig, "thigh_fk.L", -40.0 * s - 6.0 * max(0.0, c), 0.0, leg_l)
        rot_pb(rig, "thigh_fk.R", 40.0 * s - 6.0 * max(0.0, -c), 0.0, leg_r)
        rot_pb(rig, "shin_fk.L", 64.0 * max(0.0, -c) + 16.0, 0.0, 0.0)
        rot_pb(rig, "shin_fk.R", 64.0 * max(0.0, c) + 16.0, 0.0, 0.0)
        rot_pb(rig, "upper_arm_fk.L", -38.0 * s - 8.0, 0.0, relaxed_l + 3.0)
        rot_pb(rig, "upper_arm_fk.R", 38.0 * s - 8.0, 0.0, relaxed_r - 3.0)
        rot_pb(rig, "forearm_fk.L", 19.0 - 13.0 * s, 0.0, 3.0)
        rot_pb(rig, "forearm_fk.R", 19.0 + 13.0 * s, 0.0, -3.0)

    elif clip_kind in ("Sitting", "DrinkCoffee_Sit"):
        breath = math.sin(ph)
        loc_pb(rig, "torso", 0.0, 0.08, -0.37)
        rot_pb(rig, "spine_fk.001", 3.0 + 1.2 * breath, 0.0, 0.0)
        rot_pb(rig, "thigh_fk.L", -86.0, 0.0, 3.0)
        rot_pb(rig, "thigh_fk.R", -86.0, 0.0, -3.0)
        rot_pb(rig, "shin_fk.L", 86.0, 0.0, 0.0)
        rot_pb(rig, "shin_fk.R", 86.0, 0.0, 0.0)
        rot_pb(rig, "upper_arm_fk.L", 18.0, 0.0, arm_down_l + 5.0)
        rot_pb(rig, "forearm_fk.L", 42.0, 0.0, 12.0)
        if clip_kind == "DrinkCoffee_Sit":
            # Smooth sip cycle: raise cup in right hand toward mouth and lower
            sip = math.sin(t * math.pi) ** 2
            rot_pb(rig, "upper_arm_fk.R", 24.0 + 34.0 * sip, 0.0, arm_down_r - 6.0)
            rot_pb(rig, "forearm_fk.R", 48.0 + 48.0 * sip, -15.0 * sip, -18.0 * sip)
            rot_pb(rig, "head", -4.0 * sip, 2.5 * math.sin(ph), 0.0)
        else:
            rot_pb(rig, "upper_arm_fk.R", 18.0, 0.0, arm_down_r - 5.0)
            rot_pb(rig, "forearm_fk.R", 42.0, 0.0, -12.0)

    elif clip_kind == "Jump":
        lift = math.sin(t * math.pi) ** 2
        landing = max(0.0, math.sin(math.pi * (t - 0.74) / 0.26)) if t > 0.74 else 0.0
        swing = 27.0 * math.sin(2.0 * math.pi * t) * math.sin(math.pi * t)
        loc_pb(rig, "torso", 0.0, 0.0, -0.06 * landing)
        rot_pb(rig, "spine_fk.002", 7.0 * landing, 0.0, 0.0)
        rot_pb(rig, "thigh_fk.L", -26.0 * lift - 12.0 * landing, 0.0, leg_l)
        rot_pb(rig, "thigh_fk.R", -13.0 * lift - 12.0 * landing, 0.0, leg_r)
        rot_pb(rig, "shin_fk.L", 38.0 * lift + 26.0 * landing, 0.0, 0.0)
        rot_pb(rig, "shin_fk.R", 49.0 * lift + 26.0 * landing, 0.0, 0.0)
        rot_pb(rig, "upper_arm_fk.L", swing + 11.0 * lift, 0.0, relaxed_l + 5.0 * lift)
        rot_pb(rig, "upper_arm_fk.R", swing - 8.0 * lift, 0.0, relaxed_r - 5.0 * lift)
        rot_pb(rig, "forearm_fk.L", -31.0 + 31.0 * lift, 0.0, 0.0)
        rot_pb(rig, "forearm_fk.R", -31.0 + 39.0 * lift, 0.0, 0.0)

    elif clip_kind in ("RpgHoldIdle", "RpgHoldWalk"):
        if clip_kind.endswith("Walk"):
            pose_human_clip(rig, "Walk", t)
        else:
            pose_human_clip(rig, "Idle", t)
        rot_pb(rig, "upper_arm_fk.R", 28.0 + (4.0 * s if clip_kind.endswith("Walk") else 1.5 * s), 0.0, arm_down_r - 4.0)
        rot_pb(rig, "forearm_fk.R", 52.0, 0.0, -10.0)

    elif clip_kind in ("RpgCrouchIdle", "RpgCrouchWalk"):
        walk_amp = 1.0 if clip_kind.endswith("Walk") else 0.0
        loc_pb(rig, "torso", 0.01 * s * walk_amp, 0.04, -0.32 + 0.018 * abs(c) * walk_amp)
        rot_pb(rig, "spine_fk.001", 20.0, 0.0, 0.0)
        rot_pb(rig, "spine_fk.002", 12.0, 3.0 * s * walk_amp, 0.0)
        rot_pb(rig, "head", -24.0, 0.0, 0.0)
        rot_pb(rig, "thigh_fk.L", -56.0 - 18.0 * s * walk_amp, 0.0, 0.0)
        rot_pb(rig, "thigh_fk.R", -56.0 + 18.0 * s * walk_amp, 0.0, 0.0)
        rot_pb(rig, "shin_fk.L", 68.0 + 14.0 * max(0.0, -c) * walk_amp, 0.0, 0.0)
        rot_pb(rig, "shin_fk.R", 68.0 + 14.0 * max(0.0, c) * walk_amp, 0.0, 0.0)
        rot_pb(rig, "upper_arm_fk.L", 16.0 - 10.0 * s * walk_amp, 0.0, arm_down_l + 6.0)
        rot_pb(rig, "upper_arm_fk.R", 16.0 + 10.0 * s * walk_amp, 0.0, arm_down_r - 6.0)
        rot_pb(rig, "forearm_fk.L", 34.0, 0.0, 6.0)
        rot_pb(rig, "forearm_fk.R", 34.0, 0.0, -6.0)

    elif clip_kind in ("RpgProneIdle", "RpgProneWalk"):
        walk_amp = 1.0 if clip_kind.endswith("Walk") else 0.0
        loc_pb(rig, "torso", 0.02 * s * walk_amp, 0.12, -0.72)
        rot_pb(rig, "torso", 78.0, 0.0, 0.0)
        rot_pb(rig, "head", -54.0, 4.0 * s * walk_amp, 0.0)
        rot_pb(rig, "thigh_fk.L", 10.0 - 12.0 * s * walk_amp, 0.0, 5.0)
        rot_pb(rig, "thigh_fk.R", 10.0 + 12.0 * s * walk_amp, 0.0, -5.0)
        rot_pb(rig, "shin_fk.L", 14.0 + 18.0 * max(0.0, s) * walk_amp, 0.0, 0.0)
        rot_pb(rig, "shin_fk.R", 14.0 + 18.0 * max(0.0, -s) * walk_amp, 0.0, 0.0)
        rot_pb(rig, "upper_arm_fk.L", 68.0 + 16.0 * s * walk_amp, 0.0, -10.0)
        rot_pb(rig, "upper_arm_fk.R", 68.0 - 16.0 * s * walk_amp, 0.0, 10.0)
        rot_pb(rig, "forearm_fk.L", 46.0, 0.0, 18.0)
        rot_pb(rig, "forearm_fk.R", 46.0, 0.0, -18.0)

    elif clip_kind in ("RpgUse", "RpgPut", "RpgDrop", "RpgThrow", "Wave"):
        pose_human_clip(rig, "Idle", t)
        bell = math.sin(t * math.pi)
        if clip_kind == "RpgUse":
            rot_pb(rig, "upper_arm_fk.R", 54.0 * bell + 12.0, 0.0, arm_down_r - 8.0)
            rot_pb(rig, "forearm_fk.R", 82.0 * bell + 20.0, 0.0, -18.0 * bell)
        elif clip_kind in ("RpgPut", "RpgDrop"):
            loc_pb(rig, "torso", 0.0, 0.0, -0.14 * bell)
            rot_pb(rig, "spine_fk.001", 22.0 * bell, 0.0, 0.0)
            rot_pb(rig, "thigh_fk.L", -24.0 * bell, 0.0, 0.0)
            rot_pb(rig, "thigh_fk.R", -24.0 * bell, 0.0, 0.0)
            rot_pb(rig, "shin_fk.L", 28.0 * bell, 0.0, 0.0)
            rot_pb(rig, "shin_fk.R", 28.0 * bell, 0.0, 0.0)
            rot_pb(rig, "upper_arm_fk.R", 44.0 * bell + 8.0, 0.0, arm_down_r)
            rot_pb(rig, "forearm_fk.R", 26.0 * bell + 10.0, 0.0, 0.0)
        elif clip_kind == "RpgThrow":
            swing = math.sin(t * math.tau)
            rot_pb(rig, "spine_fk.002", -12.0 * swing, -18.0 * swing, 0.0)
            rot_pb(rig, "upper_arm_fk.R", -35.0 * swing + 35.0, 0.0, arm_down_r + 12.0 * bell)
            rot_pb(rig, "forearm_fk.R", 45.0 * (1.0 - t) + 15.0, 0.0, 0.0)
        elif clip_kind == "Wave":
            wave = math.sin(t * math.tau * 2.0)
            rot_pb(rig, "upper_arm_fk.R", 65.0, 0.0, 12.0)
            rot_pb(rig, "forearm_fk.R", 68.0, 0.0, -12.0 + 16.0 * wave)


def author_human_animations(rig, include_rpg=True, include_female_aliases=False, locomotion_only=False):
    set_fk_mode_human(rig)
    if not rig.animation_data:
        rig.animation_data_create()
    for track in rig.animation_data.nla_tracks:
        track.mute = True

    control_names = [
        b for b in (
            "torso", "spine_fk.001", "spine_fk.002", "head",
            "upper_arm_fk.L", "upper_arm_fk.R", "forearm_fk.L", "forearm_fk.R",
            "thigh_fk.L", "thigh_fk.R", "shin_fk.L", "shin_fk.R", "foot_fk.L", "foot_fk.R",
        ) if b in rig.pose.bones
    ]

    clip_defs = [
        ("Idle", 48, 8),
        ("Walk", 24, 12),
        ("Run", 18, 12),
        ("Jump", 22, 14),
        ("Sitting", 48, 6),
        ("DrinkCoffee_Sit", 64, 8),
        ("Wave", 36, 9),
    ]
    if include_rpg:
        clip_defs.extend([
            ("RpgHoldIdle", 48, 6),
            ("RpgHoldWalk", 24, 6),
            ("RpgCrouchIdle", 48, 6),
            ("RpgCrouchWalk", 28, 7),
            ("RpgProneIdle", 48, 6),
            ("RpgProneWalk", 32, 8),
            ("RpgUse", 20, 6),
            ("RpgPut", 22, 6),
            ("RpgDrop", 28, 7),
            ("RpgThrow", 18, 6),
        ])

    prefixes = ["HumanArmature|Man_"]
    if include_female_aliases:
        prefixes.append("HumanArmature|Female_")

    for clip_kind, total_frames, step_count in clip_defs:
        if locomotion_only and clip_kind not in {"Idle", "Walk", "Run", "Jump", "RpgHoldIdle", "RpgHoldWalk"}:
            continue
        for prefix in prefixes:
            if prefix == "HumanArmature|Female_" and clip_kind.startswith("Rpg"):
                continue
            full_name = prefix + clip_kind
            if locomotion_only:
                old_track = rig.animation_data.nla_tracks.get(full_name)
                if old_track:
                    old_action = old_track.strips[0].action
                    rig.animation_data.nla_tracks.remove(old_track)
                    if not old_action.users:
                        bpy.data.actions.remove(old_action)
            act = bpy.data.actions.new(full_name)
            rig.animation_data.action = act
            if hasattr(act, "slots"):
                slot = act.slots.new("OBJECT", rig.name) if len(act.slots) == 0 else act.slots[0]
                rig.animation_data.action_slot = slot

            frames = sorted(set([1] + [max(1, round(1 + (total_frames - 1) * (i / step_count))) for i in range(1, step_count)] + [total_frames]))
            for f in frames:
                t = (f - 1) / max(1, total_frames - 1)
                bpy.context.scene.frame_set(f)
                pose_human_clip(rig, clip_kind, t)
                for bname in control_names:
                    pb = rig.pose.bones[bname]
                    pb.rotation_mode = "QUATERNION"
                    if bname == "torso":
                        pb.keyframe_insert(data_path="location", frame=f)
                    pb.keyframe_insert(data_path="rotation_quaternion", frame=f)

            track = rig.animation_data.nla_tracks.new()
            track.name = full_name
            strip = track.strips.new(full_name, 1, act)
            strip.name = full_name
            track.mute = True

    # Leave neutral standing pose on frame 1 and unmute tracks right before glTF export
    rig.animation_data.action = None
    reset_pose(rig)
    pose_human_clip(rig, "Idle", 0.0)
    bpy.context.scene.frame_set(1)


def apply_safe_pre_armature_modifiers(basemesh):
    """Apply MASK modifiers on basemesh so hidden torso/leg faces under clothing are physically stripped (0 clipping, smaller GLB)."""
    bpy.ops.object.select_all(action="DESELECT")
    basemesh.select_set(True)
    bpy.context.view_layer.objects.active = basemesh
    # Move MASK modifiers above ARMATURE so we can apply them cleanly
    mask_names = [m.name for m in basemesh.modifiers if m.type == "MASK"]
    for mname in mask_names:
        while list(basemesh.modifiers).index(basemesh.modifiers[mname]) > 0:
            bpy.ops.object.modifier_move_up(modifier=mname)
        try:
            bpy.ops.object.modifier_apply(modifier=mname)
        except Exception:
            pass
    # Remove duplicate "Armature PV" if present so only single clean Armature modifier remains
    for m in list(basemesh.modifiers):
        if m.type == "ARMATURE" and "PV" in m.name:
            basemesh.modifiers.remove(m)


def save_blend_and_export_glb(rig, slug):
    blend_path = SRC_DIR / f"{slug}.blend"
    glb_path = OUT_DIR / f"{slug}.glb"

    # Unmute all NLA tracks so Blender glTF exporter exports every NLA track as its own named Animation
    if rig.animation_data:
        rig.animation_data.action = None
        for tr in rig.animation_data.nla_tracks:
            tr.mute = False

    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path), compress=True)

    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    export_meshes = []
    for o in bpy.data.objects:
        if o.type == "MESH" and not o.name.startswith("WGT-"):
            o.select_set(True)
            export_meshes.append(o.name)

    bpy.ops.export_scene.gltf(
        filepath=str(glb_path),
        export_format="GLB",
        use_selection=True,
        export_def_bones=True,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_force_sampling=True,
        export_optimize_animation_size=True,
        export_extras=False,
    )
    print(f"[SPECIAL_AVATAR] Built {slug}: meshes={len(export_meshes)}, blend={blend_path.name}, glb={glb_path.name} ({glb_path.stat().st_size / 1024:.1f} KB)")


def build_human_character(cfg):
    clear_scene()
    macro = TargetService.get_default_macro_info_dict()
    for k, v in cfg["macro"].items():
        macro[k] = v

    basemesh = HumanService.create_human(
        mask_helpers=True,
        detailed_helpers=False,
        extra_vertex_groups=True,
        feet_on_ground=True,
        scale=cfg.get("scale", 0.105),
        macro_detail_dict=macro,
    )
    basemesh.name = cfg["slug"] + "_Body"

    # Optional subtle facial target refinements from MPFB2 target packs
    for target_rel, val in cfg.get("targets", []):
        tpath = USER_DATA / "targets" / target_rel
        if tpath.is_file():
            try:
                TargetService.load_target(basemesh, str(tpath), weight=val, name=tpath.stem)
            except Exception:
                pass
    if TargetService.has_any_shapekey(basemesh):
        TargetService.bake_targets(basemesh)

    skin_path = str(USER_DATA / "skins" / cfg["skin"])
    HumanService.set_character_skin(skin_path, basemesh, skin_type="MAKESKIN")

    # 1. Attach MPFB2 Rigify metarig first so all subsequent assets auto-weight cleanly
    metarig = HumanService.add_builtin_rig(basemesh, "rigify.human", import_weights=True)

    # 2. Equip eyes, eyebrows, eyelashes, teeth, hair, suit, shoes
    equipped = {}
    for slot_key, rel_path, asset_type in cfg["assets"]:
        full = str(USER_DATA / rel_path)
        obj = HumanService.add_mhclo_asset(
            full,
            basemesh,
            asset_type=asset_type,
            subdiv_levels=0,
            material_type="MAKESKIN",
            set_up_rigging=True,
            interpolate_weights=True,
        )
        equipped[slot_key] = obj

    # 3. Generate full Rigify rig & remove metarig
    rig = RigService.generate_rigify_rig(metarig, name=cfg["slug"] + "_Rig", meta_rig_action="delete")
    rig.name = "HumanArmature"

    # 4. Refine materials & PBR clothing colors matching reference photos
    for o in bpy.data.objects:
        if o.type == "MESH" and not o.name.startswith("WGT-"):
            fix_mpfb_materials_for_gl_compat(
                o,
                skin_tint=cfg.get("skin_tint"),
                hair_rgb=cfg.get("hair_rgb"),
            )

    if "suit" in equipped and cfg.get("suit_style"):
        st = cfg["suit_style"]
        split_suit_top_bottom_materials(
            equipped["suit"],
            top_mat=st["top_mat"](),
            bottom_mat=st["bottom_mat"](),
            belt_mat=st["belt_mat"]() if st.get("belt_mat") else None,
            split_z=st.get("split_z", 0.94),
            inner_top_mat=st["inner_mat"]() if st.get("inner_mat") else None,
        )

    if "shoes" in equipped and cfg.get("shoe_rgb"):
        smat = make_pbr_material(cfg["slug"] + "_Shoes", cfg["shoe_rgb"], roughness=cfg.get("shoe_roughness", 0.48))
        equipped["shoes"].data.materials.clear()
        equipped["shoes"].data.materials.append(smat)

    apply_safe_pre_armature_modifiers(basemesh)

    # 5. Character-specific realistic 3D accessories
    if cfg.get("accessories_fn"):
        cfg["accessories_fn"](rig)

    # 6. Author smooth animations
    author_human_animations(
        rig,
        include_rpg=cfg.get("include_rpg", False),
        include_female_aliases=cfg.get("is_female", False),
    )

    save_blend_and_export_glb(rig, cfg["slug"])


# ==============================================================================
# BALTO — Realistic Organic Dog Mesh + PBR Fur Coat + Rigify Quadruped (animals.wolf)
# ==============================================================================

def make_balto_fur_material():
    """Procedural PBR fur coat texture matching Balto's reference photos:
    White chest/legs/underbelly/muzzle blaze + warm chestnut-tan ears, eye patches, back saddle, and tail base.
    Using 3D world/object position mapping baked into UV / generated texture + fine fur normal map!
    """
    mat = bpy.data.materials.new("Balto_PBR_Fur")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = 0.80
    if "Sheen Weight" in bsdf.inputs:
        bsdf.inputs["Sheen Weight"].default_value = 0.35

    size = 512
    rng = np.random.default_rng(2026)
    u = np.linspace(0.0, 1.0, size, dtype=np.float32)
    uu, vv = np.meshgrid(u, u)

    # Fur strand directional micro-texture
    strands = (
        0.50 * np.sin(uu * 220.0 + 3.0 * np.sin(vv * 28.0))
        + 0.30 * np.sin(uu * 430.0 + vv * 45.0)
        + rng.normal(0.0, 0.22, (size, size)).astype(np.float32)
    )
    fur_var = np.clip(0.93 + 0.08 * strands, 0.80, 1.08)

    # Top half of UV atlas = Warm Chestnut Tan, Bottom-left = Pure Cream White, Bottom-right = Dark Ear Tip Chestnut
    white_coat = np.array([0.92, 0.90, 0.86], dtype=np.float32)
    chestnut = np.array([0.48, 0.22, 0.085], dtype=np.float32)
    dark_ear = np.array([0.20, 0.095, 0.042], dtype=np.float32)

    albedo = np.zeros((size, size, 4), dtype=np.float32)
    albedo[:, :, 3] = 1.0
    # Smooth gradient zones in V so seams blend softly like natural fur
    t_tan = np.clip((vv - 0.44) / 0.12, 0.0, 1.0)[..., None]
    t_dark = np.clip((vv - 0.80) / 0.10, 0.0, 1.0)[..., None]
    rgb = white_coat[None, None, :] * (1.0 - t_tan) + chestnut[None, None, :] * t_tan
    rgb = rgb * (1.0 - t_dark) + dark_ear[None, None, :] * t_dark
    albedo[:, :, :3] = np.clip(rgb * fur_var[..., None], 0.0, 1.0)

    img = bpy.data.images.new("Balto_Fur_Albedo", width=size, height=size, alpha=False)
    img.pixels.foreach_set(albedo.ravel())
    img.pack()

    # Normal map for realistic fur strands (strict anti-Roblox)
    dx = np.roll(strands, -1, axis=1) - strands
    dy = np.roll(strands, -1, axis=0) - strands
    norm = np.ones((size, size, 4), dtype=np.float32)
    norm[:, :, 0] = np.clip(0.5 + dx * 0.14, 0.0, 1.0)
    norm[:, :, 1] = np.clip(0.5 + dy * 0.14, 0.0, 1.0)
    norm[:, :, 2] = 1.0
    nimg = bpy.data.images.new("Balto_Fur_Normal", width=size, height=size, alpha=False)
    nimg.colorspace_settings.name = "Non-Color"
    nimg.pixels.foreach_set(norm.ravel())
    nimg.pack()

    tex_c = nodes.new("ShaderNodeTexImage")
    tex_c.image = img
    links.new(tex_c.outputs["Color"], bsdf.inputs["Base Color"])

    tex_n = nodes.new("ShaderNodeTexImage")
    tex_n.image = nimg
    nmap = nodes.new("ShaderNodeNormalMap")
    nmap.inputs["Strength"].default_value = 0.55
    links.new(tex_n.outputs["Color"], nmap.inputs["Color"])
    links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def assign_balto_coat_uvs(dog_mesh):
    """Map every vertex of Balto's organic body to white / chestnut / dark-ear fur regions matching reference photos."""
    if not dog_mesh.data.uv_layers:
        dog_mesh.data.uv_layers.new(name="FurUV")
    uv_layer = dog_mesh.data.uv_layers.active.data
    verts = dog_mesh.data.vertices

    for poly in dog_mesh.data.polygons:
        for li in poly.loop_indices:
            vi = dog_mesh.data.loops[li].vertex_index
            co = verts[vi].co  # Facing -Y: y < 0 is head/chest, y > 0 is rump/tail, z is height
            u_coord = (co.y + 0.45) * 1.1 + co.x * 0.5
            # Default: white coat (v = 0.20)
            v_coord = 0.20

            # 1. Ear flaps & head sides (chestnut patches around both eyes & ears, leaving white center blaze |x| < 0.026!)
            if co.y < -0.14 and co.z > 0.31:
                if abs(co.x) > 0.072 and co.z < 0.47:
                    v_coord = 0.90  # Dark brown tips of floppy ears
                elif abs(co.x) > 0.027 and co.y > -0.345:
                    v_coord = 0.64  # Chestnut eye & ear patches (white blaze down center!)
            # 2. Chestnut saddle patches on back/hips & base of tail (leaving white chest, legs, belly, and fluffy white tail tip!)
            elif -0.05 < co.y < 0.28 and co.z > 0.27:
                saddle = (co.z - 0.27) + 0.06 * math.cos((co.y - 0.11) * 14.0)
                if saddle > 0.015:
                    v_coord = 0.64
            elif co.y >= 0.28 and co.z < 0.42:
                v_coord = 0.62  # Base of tail chestnut, upper curved plume pure white!

            uv_layer[li].uv = (u_coord % 1.0, v_coord)


def build_lofted_tube(bm, sections, cap_start=True, cap_end=True, ring_verts=14):
    """Create smooth anatomical lofted limb/torso/muzzle/tail mesh in bmesh."""
    rings = []
    for cx, cy, cz, rx, ry, rz, tilt_x in sections:
        rot = Euler((math.radians(tilt_x), 0.0, 0.0), "XYZ").to_matrix()
        ring = []
        for i in range(ring_verts):
            ang = (i / ring_verts) * math.tau
            local = Vector((math.cos(ang) * rx, math.sin(ang) * ry, math.sin(ang) * rz))
            # Elliptical cross-section oriented perpendicular to main axis
            if abs(tilt_x) > 45.0:
                # Nearly horizontal (torso/muzzle): cross section in X-Z plane
                local = Vector((math.cos(ang) * rx, 0.0, math.sin(ang) * rz))
                p = Vector((cx, cy, cz)) + rot @ Euler((-math.pi * 0.5, 0, 0)).to_matrix() @ local
                # Simpler direct X-Z ring tilted slightly:
                p = Vector((cx + math.cos(ang) * rx, cy + math.sin(ang) * ry, cz + math.sin(ang) * rz))
            else:
                p = Vector((cx + math.cos(ang) * rx, cy + math.sin(ang) * ry, cz))
            ring.append(bm.verts.new(p))
        rings.append(ring)

    for r in range(len(rings) - 1):
        for i in range(ring_verts):
            ni = (i + 1) % ring_verts
            bm.faces.new((rings[r][i], rings[r][ni], rings[r + 1][ni], rings[r + 1][i]))
    if cap_start:
        c0 = sum((v.co for v in rings[0]), Vector()) / ring_verts
        vc0 = bm.verts.new(c0)
        for i in range(ring_verts):
            ni = (i + 1) % ring_verts
            bm.faces.new((vc0, rings[0][ni], rings[0][i]))
    if cap_end:
        c1 = sum((v.co for v in rings[-1]), Vector()) / ring_verts
        vc1 = bm.verts.new(c1)
        for i in range(ring_verts):
            ni = (i + 1) % ring_verts
            bm.faces.new((vc1, rings[-1][i], rings[-1][ni]))


def add_organic_chain(bm, points_radii, ring_verts=14):
    """Build a smoothly oriented tubular anatomical structure along an arbitrary 3D curve (cx, cy, cz, rx, rb)."""
    rings = []
    n = len(points_radii)
    for idx, (cx, cy, cz, rx, rb) in enumerate(points_radii):
        center = Vector((cx, cy, cz))
        if idx == 0:
            tangent = (Vector(points_radii[1][:3]) - center).normalized()
        elif idx == n - 1:
            tangent = (center - Vector(points_radii[idx - 1][:3])).normalized()
        else:
            tangent = (Vector(points_radii[idx + 1][:3]) - Vector(points_radii[idx - 1][:3])).normalized()
        ref = Vector((1.0, 0.0, 0.0)) if abs(tangent.x) < 0.9 else Vector((0.0, 1.0, 0.0))
        binorm = tangent.cross(ref).normalized()
        side = binorm.cross(tangent).normalized()
        ring = []
        for i in range(ring_verts):
            ang = (i / ring_verts) * math.tau
            p = center + side * (math.cos(ang) * rx) + binorm * (math.sin(ang) * rb)
            ring.append(bm.verts.new(p))
        rings.append(ring)

    for r in range(len(rings) - 1):
        for i in range(ring_verts):
            ni = (i + 1) % ring_verts
            bm.faces.new((rings[r][i], rings[r][ni], rings[r + 1][ni], rings[r + 1][i]))

    for end_idx, rev in ((0, True), (-1, False)):
        ring = rings[end_idx]
        ctr = sum((v.co for v in ring), Vector()) / ring_verts
        t = (Vector(points_radii[1][:3]) - Vector(points_radii[0][:3])).normalized() if end_idx == 0 else (Vector(points_radii[-1][:3]) - Vector(points_radii[-2][:3])).normalized()
        r_avg = (points_radii[end_idx][3] + points_radii[end_idx][4]) * 0.25
        v_cap = bm.verts.new(ctr + (-t if end_idx == 0 else t) * r_avg)
        for i in range(ring_verts):
            ni = (i + 1) % ring_verts
            if rev:
                bm.faces.new((v_cap, ring[ni], ring[i]))
            else:
                bm.faces.new((v_cap, ring[i], ring[ni]))


def build_balto():
    """Build Balto using Rigify Quadruped (animals.wolf) fitted to Balto's compact agile mixed-breed proportions."""
    clear_scene()

    # 1. Create Rigify Wolf metarig and scale/fit it to Balto's real mixed-breed dog proportions (~0.52m head height)
    bpy.ops.object.armature_wolf_metarig_add()
    wmeta = bpy.context.active_object
    wmeta.scale = (0.56, 0.54, 0.52)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Adjust wolf metarig tail & ears in Edit Mode so tail curves cheerfully upward and ears droop charmingly like Balto!
    bpy.ops.object.mode_set(mode="EDIT")
    eb = wmeta.data.edit_bones
    # Curve tail upward into a cheerful plume (spine -> spine.001 should NOT be touched; in wolf metarig tail is spine.008..? Wait: let's check tail bone positions!)
    for b in eb:
        # Tail bones sit behind hips (y > 0.22)
        if b.head.y > 0.22 and "spine" not in b.name:
            pass
    # Find tail chain (bones whose head.y > 0.25 and not leg bones)
    tail_bones = sorted([b for b in eb if b.head.y > 0.24 and not any(k in b.name for k in ("thigh", "shin", "foot", "toe", "pelvis", "palm", "pinky", "ring", "middle", "index"))], key=lambda b: b.head.y)
    if tail_bones:
        base_pos = tail_bones[0].head.copy()
        t_pts = [
            base_pos,
            base_pos + Vector((0.0, 0.055, 0.055)),
            base_pos + Vector((0.0, 0.085, 0.125)),
            base_pos + Vector((0.0, 0.065, 0.190)),
            base_pos + Vector((0.0, 0.025, 0.225)),
        ]
        for idx, tb in enumerate(tail_bones[:4]):
            tb.head = t_pts[idx]
            tb.tail = t_pts[idx + 1]
            if idx + 1 < len(tail_bones):
                tail_bones[idx + 1].head = tb.tail

    bpy.ops.object.mode_set(mode="OBJECT")

    # Read exact anatomical joint coordinates from fitted metarig so mesh wraps the skeleton 100% accurately!
    bones_info = {b.name: (b.head_local.copy(), b.tail_local.copy()) for b in wmeta.data.bones}

    # Generate Rigify Quadruped rig!
    bpy.ops.object.select_all(action="DESELECT")
    wmeta.select_set(True)
    bpy.context.view_layer.objects.active = wmeta
    bpy.ops.pose.rigify_generate()
    wrig = bpy.context.active_object
    wrig.name = "BaltoArmature"
    bpy.data.objects.remove(wmeta, do_unlink=True)

    # 2. Construct high-detail subdivided organic dog mesh aligned directly to Balto's skeleton
    bm = bmesh.new()

    sh_y = bones_info["front_thigh.L"][0].y
    sh_z = bones_info["front_thigh.L"][0].z
    hip_y = bones_info["thigh.L"][0].y
    hip_z = bones_info["thigh.L"][0].z
    head_base = bones_info["spine.006"][0] if "spine.006" in bones_info else Vector((0.0, sh_y - 0.08, sh_z + 0.12))
    skull_ctr = head_base + Vector((0.0, -0.055, 0.045))

    # Torso, chest, neck, cranium, and tapered friendly muzzle
    add_organic_chain(bm, [
        (0.0, skull_ctr.y - 0.115, skull_ctr.z - 0.018, 0.026, 0.024),  # Snout tip
        (0.0, skull_ctr.y - 0.070, skull_ctr.z - 0.008, 0.036, 0.032),  # Muzzle bridge
        (0.0, skull_ctr.y - 0.020, skull_ctr.z + 0.018, 0.064, 0.058),  # Forehead / cranium front
        (0.0, skull_ctr.y + 0.032, skull_ctr.z + 0.012, 0.068, 0.062),  # Cranium back / cheeks
        (0.0, sh_y - 0.045, sh_z + 0.075, 0.066, 0.072),                # Ruff / fluffy neck
        (0.0, sh_y + 0.015, sh_z + 0.015, 0.086, 0.098),                # Deep chest
        (0.0, (sh_y + hip_y) * 0.5, (sh_z + hip_z) * 0.5 + 0.01, 0.082, 0.090),  # Ribcage
        (0.0, hip_y - 0.045, hip_z + 0.012, 0.072, 0.078),              # Waist / Tuck-up
        (0.0, hip_y + 0.025, hip_z + 0.008, 0.074, 0.076),              # Pelvis / Rump
    ], ring_verts=18)

    # Four anatomical legs + paws touching Z=0
    for side_sgn, suffix in ((1.0, ".L"), (-1.0, ".R")):
        # Front leg
        ft_h, ft_t = bones_info["front_thigh" + suffix]
        fs_h, fs_t = bones_info["front_shin" + suffix]
        ff_h, ff_t = bones_info["front_foot" + suffix]
        add_organic_chain(bm, [
            (ft_h.x, ft_h.y, ft_h.z + 0.01, 0.042, 0.048),
            (ft_t.x, ft_t.y, ft_t.z, 0.030, 0.034),
            (fs_t.x, fs_t.y, fs_t.z, 0.022, 0.024),
            (ff_t.x, ff_t.y - 0.010, max(0.018, ff_t.z), 0.026, 0.022),
            (ff_t.x, ff_t.y - 0.032, 0.014, 0.028, 0.015),
        ], ring_verts=12)

        # Rear leg
        rt_h, rt_t = bones_info["thigh" + suffix]
        rs_h, rs_t = bones_info["shin" + suffix]
        rf_h, rf_t = bones_info["foot" + suffix]
        add_organic_chain(bm, [
            (rt_h.x, rt_h.y, rt_h.z + 0.01, 0.046, 0.054),
            (rt_t.x, rt_t.y, rt_t.z, 0.033, 0.038),
            (rs_t.x, rs_t.y, rs_t.z, 0.023, 0.026),
            (rf_t.x, rf_t.y - 0.010, max(0.018, rf_t.z), 0.026, 0.022),
            (rf_t.x, rf_t.y - 0.032, 0.014, 0.028, 0.015),
        ], ring_verts=12)

        # Charming semi-floppy Spaniel/Terrier ears!
        ex = side_sgn * 0.058
        add_organic_chain(bm, [
            (ex, skull_ctr.y + 0.010, skull_ctr.z + 0.046, 0.022, 0.012),
            (ex * 1.38, skull_ctr.y + 0.004, skull_ctr.z + 0.050, 0.030, 0.011),
            (ex * 1.66, skull_ctr.y - 0.006, skull_ctr.z + 0.018, 0.032, 0.010),
            (ex * 1.72, skull_ctr.y - 0.014, skull_ctr.z - 0.028, 0.024, 0.008),
        ], ring_verts=10)

    # Fluffy curved plume tail
    t_base = Vector((0.0, hip_y + 0.040, hip_z + 0.022))
    add_organic_chain(bm, [
        (0.0, t_base.y, t_base.z, 0.024, 0.024),
        (0.0, t_base.y + 0.055, t_base.z + 0.055, 0.034, 0.034),
        (0.0, t_base.y + 0.085, t_base.z + 0.125, 0.040, 0.038),
        (0.0, t_base.y + 0.065, t_base.z + 0.190, 0.032, 0.032),
        (0.0, t_base.y + 0.025, t_base.z + 0.225, 0.016, 0.016),
    ], ring_verts=12)

    dog_mesh_data = bpy.data.meshes.new("Balto_BodyMesh")
    bm.to_mesh(dog_mesh_data)
    bm.free()
    dog_obj = bpy.data.objects.new("Balto_Body", dog_mesh_data)
    bpy.context.scene.collection.objects.link(dog_obj)

    # Smooth subdivision for organic muscle & fur silhouette (strict anti-Roblox)
    sub = dog_obj.modifiers.new("OrganicSubsurf", "SUBSURF")
    sub.levels = 1
    sub.render_levels = 1
    bpy.ops.object.select_all(action="DESELECT")
    dog_obj.select_set(True)
    bpy.context.view_layer.objects.active = dog_obj
    bpy.ops.object.modifier_apply(modifier=sub.name)

    fur_mat = make_balto_fur_material()
    dog_obj.data.materials.append(fur_mat)
    assign_balto_coat_uvs(dog_obj)

    # Weight Balto's body smoothly to all DEF-* bones of the Rigify Quadruped rig
    def_bone_names = [b.name for b in wrig.data.bones if b.use_deform]
    bind_spatially_weighted_garment(dog_obj, wrig, def_bone_names)

    # 3. Expressive glossy black nose, dark amber-brown eyes, and Balto's teal-orange collar + brass "BALTO" tag!
    nose_mat = make_pbr_material("Balto_WetNose", (0.025, 0.025, 0.028), roughness=0.18, coat=0.7)
    eye_mat = make_pbr_material("Balto_WarmEyes", (0.09, 0.045, 0.018), roughness=0.08, coat=1.0)
    collar_mat = make_textured_fabric_material("Balto_TealOrangeCollar", (0.16, 0.44, 0.42), (0.88, 0.38, 0.14), pattern="brocade_gold", roughness=0.55, seed=99)
    buckle_mat = make_pbr_material("Balto_OrangeBuckle", (0.90, 0.36, 0.12), roughness=0.38)
    brass_mat = make_pbr_material("Balto_BrassMedal", (0.82, 0.64, 0.22), roughness=0.25, metallic=0.88)

    head_def = "DEF-spine.006" if "DEF-spine.006" in wrig.data.bones else def_bone_names[0]
    neck_def = "DEF-spine.004" if "DEF-spine.004" in wrig.data.bones else head_def

    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=12, radius=0.017, location=(0.0, skull_ctr.y - 0.122, skull_ctr.z - 0.012))
    nose = bpy.context.active_object
    nose.name = "Balto_Nose"
    nose.scale = (1.15, 0.85, 0.88)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    nose.data.materials.append(nose_mat)
    bind_accessory_to_rig(nose, wrig, {head_def: 1.0})

    for side, sx in (("L", 0.029), ("R", -0.029)):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=12, radius=0.0115, location=(sx, skull_ctr.y - 0.048, skull_ctr.z + 0.018))
        eye = bpy.context.active_object
        eye.name = f"Balto_Eye_{side}"
        eye.data.materials.append(eye_mat)
        bind_accessory_to_rig(eye, wrig, {head_def: 1.0})

    collar_loc = (0.0, sh_y - 0.038, sh_z + 0.062)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.072, minor_radius=0.011, major_segments=28, minor_segments=10, location=collar_loc)
    collar = bpy.context.active_object
    collar.name = "Balto_Collar"
    collar.rotation_euler = (math.radians(48), 0, 0)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    collar.data.materials.append(collar_mat)
    bind_accessory_to_rig(collar, wrig, {neck_def: 0.7, head_def: 0.3})

    buckle = add_rounded_part("Balto_CollarBuckle", (0.028, collar_loc[1] - 0.055, collar_loc[2] - 0.042), (0.026, 0.016, 0.020), buckle_mat, bevel=0.003)
    bind_accessory_to_rig(buckle, wrig, {neck_def: 0.8, head_def: 0.2})

    bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.016, depth=0.004, location=(0.0, collar_loc[1] - 0.058, collar_loc[2] - 0.068))
    medal = bpy.context.active_object
    medal.name = "Balto_NameMedal"
    medal.rotation_euler = (math.radians(85), 0, 0)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    medal.data.materials.append(brass_mat)
    bind_accessory_to_rig(medal, wrig, {neck_def: 0.85, head_def: 0.15})

    # 4. Author smooth quadruped animations: Balto_Idle, Balto_Sit, Balto_Walk, Balto_Run, Balto_Follow
    for pname in ("front_thigh_parent.L", "front_thigh_parent.R", "thigh_parent.L", "thigh_parent.R"):
        if pname in wrig.pose.bones and "IK_FK" in wrig.pose.bones[pname]:
            wrig.pose.bones[pname]["IK_FK"] = 1.0

    if not wrig.animation_data:
        wrig.animation_data_create()

    tail_ctrls = [b.name for b in wrig.pose.bones if ("tail" in b.name.lower() or b.name in ("spine_fk.008", "spine_fk.009", "spine_fk.010")) and not b.name.startswith(("DEF-", "MCH-", "ORG-", "VIS_"))]
    quad_controls = [
        b for b in (
            "torso", "head", "neck",
            "front_thigh_fk.L", "front_thigh_fk.R", "front_shin_fk.L", "front_shin_fk.R",
            "thigh_fk.L", "thigh_fk.R", "shin_fk.L", "shin_fk.R",
            *tail_ctrls,
        ) if b in wrig.pose.bones
    ]

    def pose_balto_clip(kind, t):
        reset_pose(wrig)
        ph = t * math.tau
        s = math.sin(ph)
        c = math.cos(ph)

        if kind == "Balto_Idle":
            loc_pb(wrig, "torso", 0.0, 0.0, 0.005 * s)
            rot_pb(wrig, "head", 3.0 * s, 4.0 * math.sin(ph), 2.0 * c)
            for tc in tail_ctrls:
                rot_pb(wrig, tc, 0.0, 14.0 * math.sin(ph * 2.0), 10.0 * math.sin(ph * 2.0))

        elif kind == "Balto_Sit":
            # Rear hindquarters lowered comfortably onto park grass, front legs straight & proud!
            loc_pb(wrig, "torso", 0.0, 0.03, -0.095)
            rot_pb(wrig, "torso", -26.0, 0.0, 0.0)
            rot_pb(wrig, "head", 22.0 + 2.5 * s, 3.0 * c, 0.0)
            rot_pb(wrig, "front_thigh_fk.L", 22.0, 0.0, 0.0)
            rot_pb(wrig, "front_thigh_fk.R", 22.0, 0.0, 0.0)
            rot_pb(wrig, "thigh_fk.L", -52.0, 0.0, 6.0)
            rot_pb(wrig, "thigh_fk.R", -52.0, 0.0, -6.0)
            rot_pb(wrig, "shin_fk.L", 64.0, 0.0, 0.0)
            rot_pb(wrig, "shin_fk.R", 64.0, 0.0, 0.0)
            for tc in tail_ctrls:
                rot_pb(wrig, tc, -10.0, 10.0 * s, 8.0 * s)

        elif kind in ("Balto_Walk", "Balto_Follow"):
            amp = 26.0 if kind == "Balto_Walk" else 31.0
            loc_pb(wrig, "torso", 0.0, 0.0, 0.012 * abs(c))
            rot_pb(wrig, "torso", 1.8 * c, 0.0, 2.0 * s)
            rot_pb(wrig, "head", -2.5 * c + (4.0 if kind == "Balto_Follow" else 0.0), 3.0 * s, 0.0)
            # Diagonal trot: Front-Left (+X = forward) paired with Rear-Right (-X = forward!)
            rot_pb(wrig, "front_thigh_fk.L", amp * s, 0.0, 0.0)
            rot_pb(wrig, "front_thigh_fk.R", -amp * s, 0.0, 0.0)
            rot_pb(wrig, "front_shin_fk.L", -20.0 * max(0.0, c), 0.0, 0.0)
            rot_pb(wrig, "front_shin_fk.R", -20.0 * max(0.0, -c), 0.0, 0.0)
            rot_pb(wrig, "thigh_fk.L", amp * s, 0.0, 0.0)
            rot_pb(wrig, "thigh_fk.R", -amp * s, 0.0, 0.0)
            rot_pb(wrig, "shin_fk.L", 22.0 * max(0.0, -c), 0.0, 0.0)
            rot_pb(wrig, "shin_fk.R", 22.0 * max(0.0, c), 0.0, 0.0)
            for tc in tail_ctrls:
                rot_pb(wrig, tc, 4.0, 16.0 * s, 12.0 * s)

        elif kind == "Balto_Run":
            # Rotary gallop: front pair and rear pair bound in phase offset
            loc_pb(wrig, "torso", 0.0, 0.0, 0.032 * s)
            rot_pb(wrig, "torso", 10.0 * c, 0.0, 0.0)
            rot_pb(wrig, "head", -8.0 * c, 0.0, 0.0)
            rot_pb(wrig, "front_thigh_fk.L", 40.0 * s, 0.0, 0.0)
            rot_pb(wrig, "front_thigh_fk.R", 40.0 * math.sin(ph - 0.45), 0.0, 0.0)
            rot_pb(wrig, "front_shin_fk.L", -30.0 * max(0.0, c), 0.0, 0.0)
            rot_pb(wrig, "front_shin_fk.R", -30.0 * max(0.0, math.cos(ph - 0.45)), 0.0, 0.0)
            rot_pb(wrig, "thigh_fk.L", 42.0 * s, 0.0, 0.0)
            rot_pb(wrig, "thigh_fk.R", 42.0 * math.sin(ph - 0.45), 0.0, 0.0)
            rot_pb(wrig, "shin_fk.L", 32.0 * max(0.0, -c), 0.0, 0.0)
            rot_pb(wrig, "shin_fk.R", 32.0 * max(0.0, -math.cos(ph - 0.45)), 0.0, 0.0)
            for tc in tail_ctrls:
                rot_pb(wrig, tc, -12.0 + 8.0 * s, 6.0 * c, 0.0)

    for clip_name, total_frames, steps in [
        ("Balto_Idle", 48, 8),
        ("Balto_Sit", 48, 8),
        ("Balto_Walk", 24, 6),
        ("Balto_Run", 16, 6),
        ("Balto_Follow", 22, 6),
    ]:
        act = bpy.data.actions.new(clip_name)
        wrig.animation_data.action = act
        if hasattr(act, "slots"):
            slot = act.slots.new("OBJECT", wrig.name) if len(act.slots) == 0 else act.slots[0]
            wrig.animation_data.action_slot = slot
        frames = sorted(set([1] + [max(1, round(1 + (total_frames - 1) * (i / steps))) for i in range(1, steps)] + [total_frames]))
        for f in frames:
            t = (f - 1) / max(1, total_frames - 1)
            bpy.context.scene.frame_set(f)
            pose_balto_clip(clip_name, t)
            for bname in quad_controls:
                pb = wrig.pose.bones[bname]
                pb.rotation_mode = "QUATERNION"
                if bname == "torso":
                    pb.keyframe_insert(data_path="location", frame=f)
                pb.keyframe_insert(data_path="rotation_quaternion", frame=f)
        track = wrig.animation_data.nla_tracks.new()
        track.name = clip_name
        strip = track.strips.new(clip_name, 1, act)
        strip.name = clip_name
        track.mute = True

    wrig.animation_data.action = None
    pose_balto_clip("Balto_Idle", 0.0)
    bpy.context.scene.frame_set(1)
    save_blend_and_export_glb(wrig, "balto")


def main():
    only = None
    if "--" in sys.argv:
        extra = sys.argv[sys.argv.index("--") + 1:]
        if extra:
            only = set(extra)

    human_configs = [
        {
            "slug": "ayub_tjan",
            "scale": 0.104,
            "is_female": False,
            "include_rpg": True,
            "macro": {
                "gender": 1.0, "age": 0.33, "muscle": 0.47, "weight": 0.51,
                "proportions": 0.50, "height": 0.53,
                "race": {"asian": 0.84, "caucasian": 0.16, "african": 0.0},
            },
            "targets": [
                ("cheek/elvs_chipmunk_cheeks_high_1.target", 0.16),
                ("nose/habanero_nostril_alar_rounding.target", 0.18),
            ],
            "skin": "young_asian_male/young_asian_male.mhmat",
            "skin_tint": (0.98, 0.92, 0.86, 0.45),
            "hair_rgb": (0.045, 0.042, 0.040),
            "assets": [
                ("eyes", "eyes/low-poly/low-poly.mhclo", "Eyes"),
                ("brows", "eyebrows/eyebrow002/eyebrow002.mhclo", "Eyebrows"),
                ("teeth", "teeth/teeth_base/teeth_base.mhclo", "Teeth"),
                ("hair", "hair/short02/short02.mhclo", "Hair"),
                ("suit", "clothes/male_casualsuit01/male_casualsuit01.mhclo", "Clothes"),
                ("shoes", "clothes/shoes02/shoes02.mhclo", "Clothes"),
            ],
            "suit_style": {
                "split_z": 0.93,
                "top_mat": lambda: make_textured_fabric_material("Ayub_WhiteCrewTee", (0.91, 0.90, 0.87), (0.86, 0.85, 0.82), "plain", roughness=0.80, seed=11),
                "bottom_mat": lambda: make_textured_fabric_material("Ayub_BlackChinos", (0.075, 0.080, 0.088), (0.09, 0.095, 0.105), "plain", roughness=0.84, seed=12),
            },
            "shoe_rgb": (0.86, 0.84, 0.79),
            "shoe_roughness": 0.56,
            "accessories_fn": add_ayub_accessories,
        },
        {
            "slug": "dr_rio",
            "scale": 0.107,
            "is_female": False,
            "include_rpg": False,
            "macro": {
                "gender": 1.0, "age": 0.72, "muscle": 0.48, "weight": 0.54,
                "proportions": 0.52, "height": 0.58,
                "race": {"asian": 0.44, "caucasian": 0.44, "african": 0.12},
            },
            "targets": [
                ("cheek/elvs_jowls_1.target", 0.14),
                ("nose/habanero_nostril_alar_rounding.target", 0.22),
            ],
            "skin": "middleage_caucasian_male/middleage_caucasian_male.mhmat",
            "skin_tint": (0.76, 0.58, 0.45, 0.72),
            "hair_rgb": (0.68, 0.70, 0.73),
            "assets": [
                ("eyes", "eyes/low-poly/low-poly.mhclo", "Eyes"),
                ("brows", "eyebrows/eyebrow004/eyebrow004.mhclo", "Eyebrows"),
                ("teeth", "teeth/teeth_base/teeth_base.mhclo", "Teeth"),
                ("hair", "hair/short04/short04.mhclo", "Hair"),
                ("suit", "clothes/male_elegantsuit01/male_elegantsuit01.mhclo", "Clothes"),
                ("shoes", "clothes/shoes01/shoes01.mhclo", "Clothes"),
            ],
            "suit_style": {
                "split_z": 0.96,
                "top_mat": lambda: make_textured_fabric_material("DrRio_CrispWhiteShirt", (0.92, 0.93, 0.95), (0.88, 0.90, 0.93), "plain", roughness=0.72, seed=21),
                "bottom_mat": lambda: make_textured_fabric_material("DrRio_CharcoalSlacks", (0.19, 0.21, 0.23), (0.24, 0.26, 0.28), "herringbone", roughness=0.78, seed=22),
                "belt_mat": lambda: make_pbr_material("DrRio_BrownLeatherBelt", (0.20, 0.10, 0.05), roughness=0.40),
            },
            "shoe_rgb": (0.24, 0.12, 0.06),
            "shoe_roughness": 0.36,
            "accessories_fn": add_dr_rio_accessories,
        },
        {
            "slug": "mom_illa",
            "scale": 0.100,
            "is_female": True,
            "include_rpg": False,
            "macro": {
                "gender": 0.0, "age": 0.67, "muscle": 0.42, "weight": 0.55,
                "proportions": 0.52, "height": 0.45, "cupsize": 0.52, "firmness": 0.45,
                "race": {"asian": 0.48, "caucasian": 0.42, "african": 0.10},
            },
            "targets": [
                ("cheek/elvs_chipmunk_cheeks_high_1.target", 0.18),
            ],
            "skin": "onlytheghosts_middle_aged_eurasian_female/onlytheghosts_middle_aged_eurasian_female.mhmat",
            "skin_tint": (0.86, 0.69, 0.55, 0.55),
            "hair_rgb": (0.11, 0.08, 0.06),
            "assets": [
                ("eyes", "eyes/low-poly/low-poly.mhclo", "Eyes"),
                ("brows", "eyebrows/eyebrow006/eyebrow006.mhclo", "Eyebrows"),
                ("lashes", "eyelashes/eyelashes01/eyelashes01.mhclo", "Eyelashes"),
                ("teeth", "teeth/teeth_base/teeth_base.mhclo", "Teeth"),
                ("hair", "hair/bob01/bob01.mhclo", "Hair"),
                ("suit", "clothes/female_elegantsuit01/female_elegantsuit01.mhclo", "Clothes"),
                ("shoes", "clothes/shoes03/shoes03.mhclo", "Clothes"),
            ],
            "suit_style": {
                "split_z": 0.90,
                "top_mat": lambda: make_textured_fabric_material("MomIlla_MaroonBrocadeBlazer", (0.38, 0.095, 0.125), (0.78, 0.58, 0.24), "brocade_gold", roughness=0.70, seed=31),
                "inner_mat": lambda: make_pbr_material("MomIlla_IvoryBlouse", (0.91, 0.87, 0.79), roughness=0.74),
                "bottom_mat": lambda: make_textured_fabric_material("MomIlla_BlackTrousers", (0.08, 0.085, 0.092), (0.10, 0.11, 0.12), "plain", roughness=0.80, seed=32),
            },
            "shoe_rgb": (0.07, 0.07, 0.075),
            "shoe_roughness": 0.35,
            "accessories_fn": add_mom_illa_accessories,
        },
        {
            "slug": "sara_gabriella",
            "scale": 0.102,
            "is_female": True,
            "include_rpg": False,
            "macro": {
                "gender": 0.0, "age": 0.33, "muscle": 0.46, "weight": 0.47,
                "proportions": 0.56, "height": 0.50, "cupsize": 0.50, "firmness": 0.62,
                "race": {"asian": 0.45, "caucasian": 0.43, "african": 0.12},
            },
            "targets": [
                ("cheek/elvs_high_chubby_cheekbones_1.target", 0.20),
                ("nose/habanero_nostril_alar_rounding.target", 0.15),
            ],
            "skin": "toigo_light_skin_female_bronze_with_makeup/toigo_light_skin_female_bronze_with_makeup.mhmat",
            "skin_tint": (0.82, 0.64, 0.49, 0.52),
            "hair_rgb": (0.055, 0.045, 0.040),
            "assets": [
                ("eyes", "eyes/low-poly/low-poly.mhclo", "Eyes"),
                ("brows", "eyebrows/eyebrow009/eyebrow009.mhclo", "Eyebrows"),
                ("lashes", "eyelashes/eyelashes02/eyelashes02.mhclo", "Eyelashes"),
                ("teeth", "teeth/teeth_base/teeth_base.mhclo", "Teeth"),
                ("hair", "hair/bob02/bob02.mhclo", "Hair"),
                ("suit", "clothes/female_elegantsuit01/female_elegantsuit01.mhclo", "Clothes"),
                ("shoes", "clothes/shoes04/shoes04.mhclo", "Clothes"),
            ],
            "suit_style": {
                "split_z": 0.92,
                "top_mat": lambda: make_textured_fabric_material("Sara_DiplomatCharcoalBlazer", (0.20, 0.22, 0.24), (0.27, 0.29, 0.31), "herringbone", roughness=0.72, seed=41),
                "inner_mat": lambda: make_pbr_material("Sara_DarkNavyBlouse", (0.08, 0.10, 0.14), roughness=0.72),
                "bottom_mat": lambda: make_textured_fabric_material("Sara_TailoredBlackPants", (0.075, 0.082, 0.095), (0.10, 0.11, 0.12), "plain", roughness=0.78, seed=42),
                "belt_mat": lambda: make_pbr_material("Sara_SlimLeatherBelt", (0.06, 0.06, 0.065), roughness=0.35),
            },
            "shoe_rgb": (0.08, 0.08, 0.085),
            "shoe_roughness": 0.34,
            "accessories_fn": add_sara_accessories,
        },
    ]

    for cfg in human_configs:
        if only and cfg["slug"] not in only:
            continue
        build_human_character(cfg)

    if not only or "balto" in only:
        build_balto()


if __name__ == "__main__":
    if "--locomotion-only" in sys.argv:
        bpy.context.preferences.filepaths.save_version = 0
        for slug in ("ayub_tjan", "dr_rio", "mom_illa", "sara_gabriella"):
            bpy.ops.wm.open_mainfile(filepath=str(SRC_DIR / f"{slug}.blend"))
            rig = bpy.data.objects["HumanArmature"]
            female_aliases = "HumanArmature|Female_Idle" in rig.animation_data.nla_tracks
            include_rpg = "HumanArmature|Man_RpgHoldWalk" in rig.animation_data.nla_tracks
            author_human_animations(rig, include_rpg, female_aliases, locomotion_only=True)
            save_blend_and_export_glb(rig, slug)
    else:
        main()
