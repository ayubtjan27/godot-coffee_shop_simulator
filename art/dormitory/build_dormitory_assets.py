"""Build Dormitory (4-Floor Kosan with 60 rooms, Ayub's Room 101 interior, Rooftop laundry),
8 Realistic Indonesian Modular House Variants (for 50-100 house MultiMesh housing complex),
and the Connecting Rear Road + Elevated Toll Viaduct + 200m Outer Road in Blender 5.3.
Saves .blend sources to art/dormitory/source/ and exports runtime .glb assets to assets/dormitory/.
"""
import json
import math
from collections import Counter
from pathlib import Path
from random import Random

import bpy
import bmesh
import numpy as np
from mathutils import Euler, Matrix, Vector

ROOT = Path(__file__).resolve().parents[2]
SRC_DIR = ROOT / "art" / "dormitory" / "source"
OUT_DIR = ROOT / "assets" / "dormitory"
SRC_DIR.mkdir(parents=True, exist_ok=True)
OUT_DIR.mkdir(parents=True, exist_ok=True)


def clear_scene():
    if bpy.context.mode != "OBJECT":
        try:
            bpy.ops.object.mode_set(mode="OBJECT")
        except Exception:
            pass
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for mesh in list(bpy.data.meshes):
        if mesh.users == 0:
            bpy.data.meshes.remove(mesh)
    for mat in list(bpy.data.materials):
        if mat.users == 0:
            bpy.data.materials.remove(mat)
    for img in list(bpy.data.images):
        if img.users == 0:
            bpy.data.images.remove(img)


def godot_to_blender(x, y, z):
    """Godot (x, y_up, z) -> Blender (x, -z, y_up) so glTF export places meshes at exact Godot coordinates."""
    return (x, -z, y)


def pbr_mat(name, rgb, roughness=0.78, metallic=0.0, emission=0.0, alpha=1.0, grain_seed=None, grain_amp=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.diffuse_color = (*rgb, alpha)
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*rgb, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission
    if alpha < 1.0:
        bsdf.inputs["Alpha"].default_value = alpha
        if hasattr(mat, "surface_render_method"):
            mat.surface_render_method = "BLENDED"

    if grain_seed is not None and grain_amp > 0.0:
        sz = 192
        rng = np.random.default_rng(grain_seed)
        noise = rng.normal(0.0, grain_amp, (sz, sz)).astype(np.float32)
        smooth = (noise + np.roll(noise, 1, 0) + np.roll(noise, 1, 1)) / 3.0
        px = np.ones((sz, sz, 4), dtype=np.float32)
        px[:, :, :3] = np.clip(np.array(rgb, dtype=np.float32)[None, None, :] * (1.0 + smooth[..., None]), 0.0, 1.0)
        img = bpy.data.images.new(name + "_Tex", width=sz, height=sz, alpha=False)
        img.pixels.foreach_set(px.ravel())
        img.pack()
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = img
        links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    return mat


def add_box(name, center_g, size_g, mat=None, bevel=0.0, rot_y_deg=0.0, rot_x_deg=0.0):
    """Create a box in Godot coordinates: center_g=(x, y, z), size_g=(sx, sy, sz)."""
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=godot_to_blender(*center_g))
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = (size_g[0], size_g[2], size_g[1])
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if rot_x_deg != 0.0 or rot_y_deg != 0.0:
        # Godot +X pitch corresponds to Blender +X pitch; Godot +Y yaw corresponds to Blender +Z yaw
        obj.rotation_euler = Euler((math.radians(rot_x_deg), 0.0, math.radians(rot_y_deg)), "XYZ")
    if mat is not None:
        obj.data.materials.append(mat)
    if bevel > 0.0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        bpy.ops.object.modifier_apply(modifier=mod.name)
    return obj


def road_strip(name, points, width, material=None, offset=0.0, height=0.0, close_sides=False, texture_size=8.0):
    vertices, faces, uv_coordinates = [], [], []
    distance = 0.0
    for i, (x, y, z) in enumerate(points):
        before, after = points[max(0, i - 1)], points[min(len(points) - 1, i + 1)]
        tangent = Vector((after[0] - before[0], after[2] - before[2])).normalized()
        lateral = Vector((-tangent.y, tangent.x))
        if i:
            distance += math.dist(points[i - 1], points[i])
        for side in (-width / 2, width / 2):
            lane = offset + side
            vertices.append(godot_to_blender(x + lateral.x * lane, y + height, z + lateral.y * lane))
            uv_coordinates.append(((side + width / 2) / texture_size, distance / texture_size))
        if i:
            end = 2 * i
            faces.append((end - 2, end - 1, end + 1, end))
    if close_sides:
        edge = len(vertices)
        vertices.extend((x, y, z - 0.32) for x, y, z in vertices[:edge])
        uv_coordinates.extend(uv_coordinates[:edge])
        for i in range(0, edge - 2, 2):
            faces.extend([(i, i + edge, i + edge + 2, i + 2), (i + 1, i + 3, i + edge + 3, i + edge + 1)])
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    if material is not None:
        obj.data.materials.append(material)
        uv = mesh.uv_layers.new()
        for loop in mesh.loops:
            uv.data[loop.index].uv = uv_coordinates[loop.vertex_index]
    return obj


def add_pitched_roof(name, center_g, width_x, depth_z, ridge_h, mat, hip_ratio=0.0):
    """Create a realistic gabled or hipped Indonesian tiled roof (never blocky!).
    center_g is at the base plane of the roof (x, y_eave, z). Ridge runs along X or Z depending on aspect.
    """
    cx, cy, cz = center_g
    hx = width_x * 0.5
    hz = depth_z * 0.5
    hip = hx * hip_ratio
    bm = bmesh.new()
    # Base 4 corners in Blender space (x, -z, y)
    v0 = bm.verts.new(godot_to_blender(cx - hx, cy, cz - hz))
    v1 = bm.verts.new(godot_to_blender(cx + hx, cy, cz - hz))
    v2 = bm.verts.new(godot_to_blender(cx + hx, cy, cz + hz))
    v3 = bm.verts.new(godot_to_blender(cx - hx, cy, cz + hz))
    r0 = bm.verts.new(godot_to_blender(cx - hx + hip, cy + ridge_h, cz))
    r1 = bm.verts.new(godot_to_blender(cx + hx - hip, cy + ridge_h, cz))

    bm.faces.new((v0, v1, r1, r0))  # North slope
    bm.faces.new((v2, v3, r0, r1))  # South slope
    bm.faces.new((v3, v0, r0))      # West gable/hip
    bm.faces.new((v1, v2, r1))      # East gable/hip
    bm.faces.new((v0, v3, v2, v1))  # Soffit underside

    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(mat)
    return obj


def add_cylinder_g(name, center_g, radius, height, mat, vertices=16, rot_deg=(0, 0, 0)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=height, location=godot_to_blender(*center_g))
    obj = bpy.context.active_object
    obj.name = name
    if any(rot_deg):
        obj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
    if mat:
        obj.data.materials.append(mat)
    for poly in obj.data.polygons:
        poly.use_smooth = len(poly.vertices) == 4
    return obj


def add_tree_g(prefix, x, z, h, trunk_mat, leaf_mats, rng, with_col=False, col_counter=None):
    add_cylinder_g(f"{prefix}_Trunk", (x, h * 0.36, z), 0.18, h * 0.72, trunk_mat, vertices=10)
    if with_col and col_counter is not None:
        col_counter["tree"] += 1
        add_box(f"TreeCol_{col_counter['tree']}-colonly", (x, 1.1, z), (0.42, 2.2, 0.42), None)
    for i in range(4):
        ang = i * (math.tau / 4.0) + rng.uniform(-0.3, 0.3)
        dx = math.cos(ang) * rng.uniform(0.7, 1.35)
        dz = math.sin(ang) * rng.uniform(0.7, 1.35)
        cy = h * rng.uniform(0.68, 0.94)
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=1.0, location=godot_to_blender(x + dx, cy, z + dz))
        crown = bpy.context.active_object
        crown.name = f"{prefix}_Crown_{i}"
        crown.scale = (rng.uniform(1.1, 1.7), rng.uniform(1.1, 1.7), rng.uniform(0.75, 1.15))
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        crown.data.materials.append(leaf_mats[i % len(leaf_mats)])
        for poly in crown.data.polygons:
            poly.use_smooth = True


def batch_visual_meshes(group_size_m=36.0, prefix="Segment"):
    """Join non-collision visual meshes spatially into chunks for minimal draw calls on Android."""
    buckets = {}
    for obj in list(bpy.context.scene.objects):
        if obj.type != "MESH" or obj.name.endswith("-colonly"):
            continue
        key = (int(obj.location.x // group_size_m), int(obj.location.y // group_size_m))
        buckets.setdefault(key, []).append(obj)
    for idx, (key, objs) in enumerate(buckets.items()):
        if len(objs) <= 1:
            continue
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        bpy.ops.object.join()
        bpy.context.active_object.name = f"{prefix}_{idx}"


# ==============================================================================
# 1. VIADUCT CORRIDOR, 200M OUTER ROAD & HOUSING COMPLEX ROADS/GATES
# ==============================================================================

def build_kalimalang(asphalt, paving, line, concrete, steel, turf, col_box):
    # The return carriageway and turn run alongside the existing Kalimalang viaduct.
    u_turn = [
        (-37.5 - 12.5 * math.cos(math.pi * index / 24), .068, -275.0 - 12.5 * math.sin(math.pi * index / 24))
        for index in range(25)
    ]
    southbound = [(-25.0, .068, -275.0), (-25.0, .068, -220.0), (-25.0, .068, -180.0), (-25.0, .068, -158.0)]
    approach = [southbound[-1], (-24.6, .068, -154.1), (-23.4, .068, -150.9),
                (-21.2, .068, -148.5), (-18.1, .068, -146.7), (-14.0, .068, -146.0)]
    bridge = [approach[-1], (-9.0, .32, -146.0), (-3.0, 1.16, -146.0), (4.0, 2.31, -146.0),
              (11.0, 3.46, -146.0), (18.0, 4.48, -146.0), (23.0, 4.79, -146.0), (31.0, 4.79, -146.0),
              (37.0, 4.32, -146.0), (44.0, 3.23, -146.0), (51.0, 2.09, -145.7), (57.0, 1.13, -144.4),
              (62.0, .36, -142.0), (65.5, .068, -137.6)]
    exit_road = [bridge[-1], (66.9, .068, -132.5), (66.2, .068, -127.0), (63.5, .068, -122.5),
                 (58.0, .068, -117.6), (52.6, .068, -112.1), (48.0, .068, -105.7),
                 (45.8, .068, -99.5), (45.3, .045, -94.0), (45.3, .045, -90.0)]

    for name, points, width in (
        ("PutaranLagoon", [(-50.0, .068, -268.0)] + u_turn + southbound[1:], 8.4),
        ("TikunganGalaxy", approach + bridge[1:] + exit_road[1:], 8.8),
    ):
        road_strip(name, points, width, asphalt, close_sides=True)
        road_strip(name + "Deck-colonly", points, width + 2.8, height=-.011)
        for side in (-1.0, 1.0):
            road_strip(name + "Sidewalk", points, 1.43, paving, offset=side * (width / 2 + .65), height=.07)
            road_strip(name + "EdgeLine", points, .10, line, offset=side * (width / 2 - .36), height=.015)
    elevated = bridge[2:-1]
    for side in (-1.0, 1.0):
        road_strip("FlyoverGalaxyConcreteRail", elevated, .32, concrete, offset=side * 5.67, height=.30, close_sides=True)
        road_strip("FlyoverGalaxyGuardrail", elevated, .15, steel, offset=side * 5.67, height=.89, close_sides=True)
        for x, y, z in elevated:
            add_box("FlyoverGalaxyRailPost", (x, y + .48, z + side * 5.67), (.22, .95, .23), steel, bevel=.025)
        for first, second in zip(elevated, elevated[1:]):
            dx, dz = second[0] - first[0], second[2] - first[2]
            col_box("FlyoverGalaxyBarrier", ((first[0] + second[0]) / 2, (first[1] + second[1]) / 2 + .46,
                    (first[2] + second[2]) / 2 + side * 5.67), (math.hypot(dx, dz) + .22, 1.15, .24),
                    -math.degrees(math.atan2(dz, dx)))

    add_box("TolJakartaMotorway", (26.5, .025, -162.0), (14.4, .055, 101.0), asphalt)
    for side in (-1, 1):
        add_box("TolJakartaEdge", (26.5 + side * 6.75, .061, -162.0), (.16, .012, 101.0), line)
        add_box("TolJakartaFence", (26.5 + side * 7.4, .41, -162.0), (.15, .80, 101.0), concrete, bevel=.015)
    col_box("TolJakartaFloor", (26.5, -.08, -162.0), (14.4, .19, 101.0))
    for x in (17.25, 35.75):
        add_box("GalaxyBridgePier", (x, 2.15, -146.0), (1.15, 4.3, 3.2), concrete, bevel=.085)
        add_box("GalaxyBridgeBearing", (x, 4.13, -146.0), (1.8, .22, 8.9), concrete, bevel=.042)
        col_box("GalaxyBridgePier", (x, 2.12, -146.0), (1.15, 4.24, 3.2))

    water = pbr_mat("KalimalangWater", (.075, .147, .132), roughness=.38, metallic=.2, grain_seed=194, grain_amp=.10)
    add_box("KalimalangCanal", (-40.7, .016, -212.0), (8.2, .04, 207.0), water)
    for bank in (-44.9, -36.5):
        add_box("KalimalangStoneBank", (bank, .024, -212.0), (.32, .085, 207.0), concrete, bevel=.025)
    glass = pbr_mat("LagoonGlass", (.10, .24, .29), roughness=.39, metallic=.34)
    plaster = pbr_mat("LagoonWarmStone", (.52, .51, .44), roughness=.81)
    add_box("LagoonLandscapedForecourt", (1.0, .033, -194.0), (40.0, .066, 52.0), turf, bevel=.02)
    col_box("LagoonGround", (1.0, -.05, -194.0), (40.0, .13, 52.0))
    add_box("LagoonDropoffPodium", (1.8, .30, -197.0), (29.0, .60, 26.0), paving, bevel=.075)
    col_box("LagoonPodium", (1.8, .30, -197.0), (29.0, .60, 26.0))
    for tx, tz, floors in [(-3.5, -199.5, 14), (8.5, -207.0, 17)]:
        height = floors * 2.84
        add_box("LagoonTowerGlass", (tx, .64 + height / 2, tz), (8.4, height, 9.8), glass, bevel=.18)
        col_box("LagoonTower", (tx, .64 + height / 2, tz), (8.4, height, 9.8))
        for floor in range(floors):
            add_box("LagoonTowerSlab", (tx, 1.60 + floor * 2.84, tz), (8.76, .20, 10.08), plaster, bevel=.035)
        for offset in (-3.6, -1.6, 1.6, 3.6):
            add_box("LagoonTowerMullion", (tx + offset, .64 + height / 2, tz), (.24, height, 9.95), plaster, bevel=.025)

    route = [(-96.0, .068, -181.0), (-96.0, .068, -175.0), (-57.5, .068, -175.0),
             (-50.0, .068, -175.0), (-50.0, .068, -230.0)] + u_turn + southbound[1:]
    route += approach[1:] + bridge[1:] + exit_road[1:]
    route += [(45.3, .05, -53.0), (45.3, .05, -16.0), (38.0, .05, -16.0), (28.0, .05, -16.0), (28.0, .05, -22.45)]
    roads = [
        ("Gang Kosan", "local", route[:3]),
        ("Jalan Kalimalang", "avenue", [(-50.0, .068, -98.5), (-50.0, .068, -316.5)]),
        ("Putaran Lagoon", "collector", u_turn),
        ("Jalan Kalimalang", "avenue", southbound),
        ("Belokan Galaxy", "collector", approach),
        ("Jalan Tol Arah Jakarta", "arterial", [(26.5, .025, -212.5), (26.5, .025, -111.5)]),
        ("Flyover Galaxy", "bridge", bridge),
        ("Jalan Taman Galaksi Raya", "avenue", exit_road),
    ]
    data = {
        "route": [[round(value, 3) for value in point] for point in route],
        "places": [
            {"name": "Lagoon", "point": [4.0, -186.0]},
            {"name": "Putaran Lagoon", "point": [-37.5, -287.5]},
            {"name": "Flyover Galaxy", "point": [26.0, -146.0]},
        ],
        "roads": [
            {"name": name, "kind": kind, "points": [[round(x, 3), round(z, 3)] for x, _, z in points]}
            for name, kind, points in roads
        ],
    }
    (ROOT / "world" / "geo" / "kalimalang_route.json").write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")


def build_viaduct_and_roads():
    clear_scene()
    rng = Random(202612)
    cols = Counter()

    def col_box(tag, center_g, size_g, rot_y_deg=0.0):
        cols[tag] += 1
        return add_box(f"{tag}_{cols[tag]}-colonly", center_g, size_g, None, 0.0, rot_y_deg=rot_y_deg)

    asphalt = pbr_mat("Dorm_Asphalt", (0.072, 0.082, 0.086), roughness=0.90, grain_seed=101, grain_amp=0.09)
    paving = pbr_mat("Dorm_SidewalkPaving", (0.50, 0.47, 0.40), roughness=0.84, grain_seed=102, grain_amp=0.06)
    curb_w = pbr_mat("Dorm_CurbWhite", (0.72, 0.69, 0.60), roughness=0.80)
    curb_b = pbr_mat("Dorm_CurbBlack", (0.06, 0.07, 0.075), roughness=0.76)
    curb_y = pbr_mat("Dorm_CurbYellow", (0.78, 0.58, 0.12), roughness=0.76)
    line_w = pbr_mat("Dorm_RoadPaint", (0.82, 0.80, 0.70), roughness=0.80)
    line_teal = pbr_mat("Dorm_TurquoiseEdge", (0.08, 0.36, 0.34), roughness=0.78)
    concrete = pbr_mat("Dorm_ViaductConcrete", (0.38, 0.38, 0.35), roughness=0.82, grain_seed=103, grain_amp=0.07)
    girder_mat = pbr_mat("Dorm_ViaductGirder", (0.26, 0.27, 0.26), roughness=0.84)
    pier_red = pbr_mat("Dorm_PierRedBand", (0.62, 0.14, 0.10), roughness=0.72)
    pier_white = pbr_mat("Dorm_PierWhiteBand", (0.84, 0.82, 0.78), roughness=0.74)
    steel = pbr_mat("Dorm_GalvanizedGuardrail", (0.45, 0.48, 0.50), roughness=0.42, metallic=0.68)
    turf = pbr_mat("Dorm_TropicalGrass", (0.11, 0.20, 0.07), roughness=0.94, grain_seed=104, grain_amp=0.08)
    terracotta = pbr_mat("Dorm_TerracottaRoof", (0.44, 0.17, 0.09), roughness=0.76)
    cream_wall = pbr_mat("Dorm_GateCreamPlaster", (0.78, 0.73, 0.62), roughness=0.82)
    andesite = pbr_mat("Dorm_GateAndesite", (0.19, 0.20, 0.21), roughness=0.86, grain_seed=105, grain_amp=0.10)
    lamp_glow = pbr_mat("Dorm_StreetLamp", (1.0, 0.84, 0.56), roughness=0.35, emission=2.2)
    trunk_mat = pbr_mat("Dorm_TreeBark", (0.16, 0.11, 0.07), roughness=0.90)
    leaf_mats = [
        pbr_mat("Dorm_Leaf0", (0.08, 0.18, 0.06), roughness=0.88),
        pbr_mat("Dorm_Leaf1", (0.12, 0.24, 0.07), roughness=0.88),
        pbr_mat("Dorm_Leaf2", (0.16, 0.27, 0.09), roughness=0.88),
    ]

    # --- A. Pedestrian & Road Link behind Coffee Shop (safe north of z=-94.5, clear of all Codex parking z>=-77.2!) ---
    # 1) Northward link from end of Jalan Taman Galaksi Raya (x=45.3, z=-90.5..-98.0) and Central Hall north road (x=0, z=-90..-98)
    add_box("EastAvenueLink", (45.3, 0.018, -94.5), (8.0, 0.036, 9.0), asphalt)
    add_box("EastSidewalkLink", (40.45, 0.04, -94.5), (1.7, 0.08, 9.0), paving)
    add_box("CentralNorthLink", (0.0, 0.018, -94.5), (10.0, 0.036, 9.0), asphalt)

    # Local access ends by Central Hall. The landscaped strip supports older checkpoints.
    add_box("RearConnectorAsphalt", (22.5, .020, -98.5), (53.5, .040, 8.4), asphalt)
    col_box("RearConnectorFloor", (22.5, -.04, -98.5), (53.5, .12, 12.6))
    add_box("KalimalangLandscapeBuffer", (-25.0, .027, -98.5), (39.0, .054, 14.0), turf)
    col_box("LandscapeBufferGround", (-25.0, -.04, -98.5), (39.0, .12, 14.0))
    for side_z in (-93.4, -103.6):
        add_box("RearConnectorSidewalk", (22.5, .045, side_z), (53.5, .09, 1.8), paving)
    for i in range(21):
        cx = -2.5 + i * 2.4
        add_box("RearConnectorDash", (cx, 0.044, -98.5), (1.3, 0.008, 0.12), line_w)
    for i in range(43):
        cx = -2.5 + i * 1.18
        cmat = curb_w if i % 2 == 0 else curb_b
        add_box("RearCurbS", (cx, 0.075, -94.22), (1.15, 0.13, 0.15), cmat)
        add_box("RearCurbN", (cx, 0.075, -102.78), (1.15, 0.13, 0.15), cmat)

    # --- B. Outer Arterial Road turning RIGHT (-Z, Northbound) for 215 meters (z=-98.5 to z=-315.0) ---
    outer_x = -50.0
    outer_z_start = -94.5
    outer_z_end = -316.5
    outer_len = abs(outer_z_end - outer_z_start)
    outer_z_mid = (outer_z_start + outer_z_end) * 0.5

    add_box("OuterRoadAsphalt", (outer_x, 0.022, outer_z_mid), (9.6, 0.044, outer_len), asphalt)
    col_box("OuterRoadFloor", (outer_x, -0.04, outer_z_mid), (15.0, 0.12, outer_len + 2.0))

    # Left & Right sidewalks along the 215m road (with openings on left for Complex South Gate z=-175 and North Gate z=-265)
    for za, zb in [(-95.0, -170.2), (-179.8, -260.2), (-269.8, -316.0)]:
        add_box("OuterLeftSidewalk", (-55.8, 0.048, (za + zb) * 0.5), (2.0, 0.096, abs(zb - za)), paving)
    for za, zb in [(-95.0, -271.0), (-295.0, -316.0)]:
        add_box("OuterRightSidewalk", (-44.2, .048, (za + zb) / 2), (2.0, .096, abs(zb - za)), paving)

    # Turquoise bike/shoulder line & center dashed markings (matching video frames 01, 05, 07!)
    for z in range(-102, -314, 4):
        add_box("OuterCenterDash", (outer_x, 0.048, float(z)), (0.13, 0.008, 1.8), line_w)
    add_box("OuterTealLineL", (-54.2, 0.047, outer_z_mid), (0.12, 0.006, outer_len - 4.0), line_teal)

    # Alternating Black-White (and Yellow-Black near turn) Concrete Curbs + Galvanized Steel Guardrail on right verge
    for idx in range(180):
        cz = -96.0 - idx * 1.22
        is_turn = cz > -112.0
        mat_even = curb_y if is_turn else curb_w
        cmat = mat_even if idx % 2 == 0 else curb_b
        if not -294.0 < cz < -271.0:
            add_box("OuterCurbR", (-45.12, 0.08, cz), (0.16, 0.14, 1.19), cmat)
        if not (-179.8 < cz < -170.2 or -269.8 < cz < -260.2):
            add_box("OuterCurbL", (-54.88, 0.08, cz), (0.16, 0.14, 1.19), cmat)

    # Lush green roadside verge & W-beam galvanized guardrail beside Elevated Toll Viaduct (matching video frame 03 & 05!)
    add_box("ViaductGreenVerge", (-33.9, 0.027, outer_z_mid), (2.8, 0.054, outer_len + 12.0), turf)
    for za, zb in [(-102.0, -272.0), (-295.0, -312.0)]:
        add_box("SteelGuardrailBeam", (-43.0, .56, (za + zb) / 2), (.10, .24, abs(zb - za)), steel)
    for gz in range(-102, -314, -4):
        if not -295 < gz < -272:
            add_box("GuardrailPost", (-42.95, 0.34, float(gz)), (0.08, 0.68, 0.08), steel)

    # --- C. Elevated Tollway Viaduct (Jalan Tol Layang) running overhead/alongside at x=-38.5 ---
    viaduct_x = -38.5
    deck_y = 7.35
    add_box("TollViaductDeck", (viaduct_x, deck_y, outer_z_mid), (10.4, 0.58, outer_len + 18.0), concrete, bevel=0.04)
    for gx in (viaduct_x - 3.6, viaduct_x - 1.2, viaduct_x + 1.2, viaduct_x + 3.6):
        add_box("TollBoxGirder", (gx, deck_y - 0.58, outer_z_mid), (0.72, 0.62, outer_len + 18.0), girder_mat, bevel=0.03)
    for px in (viaduct_x - 5.05, viaduct_x + 5.05):
        add_box("TollParapetWall", (px, deck_y + 0.68, outer_z_mid), (0.30, 0.92, outer_len + 18.0), concrete, bevel=0.03)

    # Massive concrete piers every 22m with iconic Indonesian Red-White warning bands (video frame 05!)
    for pz in range(-100, -322, -22):
        add_box("TollPierFooting", (viaduct_x, 0.22, float(pz)), (3.4, 0.44, 2.8), girder_mat, bevel=0.05)
        add_box("TollPierStemLower", (viaduct_x, 1.85, float(pz)), (2.1, 2.9, 1.7), concrete, bevel=0.06)
        add_box("TollPierBandRed", (viaduct_x, 3.65, float(pz)), (2.14, 0.70, 1.74), pier_red, bevel=0.02)
        add_box("TollPierBandWhite", (viaduct_x, 4.25, float(pz)), (2.14, 0.50, 1.74), pier_white, bevel=0.02)
        add_box("TollPierStemUpper", (viaduct_x, 5.25, float(pz)), (2.1, 1.5, 1.7), concrete, bevel=0.06)
        add_box("TollPierCapital", (viaduct_x, 6.42, float(pz)), (8.6, 0.86, 2.1), concrete, bevel=0.08)
        col_box("TollPierCol", (viaduct_x, 3.2, float(pz)), (2.2, 6.4, 1.8))

    # Streetlights & tropical rain trees along the 215m road and rear connector
    for lz in range(-110, -315, -26):
        add_cylinder_g("StreetPole", (-44.8, 3.1, float(lz)), 0.08, 6.2, steel, vertices=8)
        add_box("StreetArm", (-46.0, 6.1, float(lz)), (2.5, 0.09, 0.09), steel)
        add_box("StreetLumin", (-47.1, 6.02, float(lz)), (0.55, 0.10, 0.26), lamp_glow)
        if not -295 < lz + 9 < -271:
            add_tree_g("RoadTree", -33.7, float(lz) + 9.0, rng.uniform(5.6, 7.2), trunk_mat, leaf_mats, rng, with_col=True, col_counter=cols)

    for tx in range(30, -45, -18):
        add_tree_g("RearTree", float(tx), -106.2, rng.uniform(5.2, 6.6), trunk_mat, leaf_mats, rng, with_col=True, col_counter=cols)

    # --- D. Housing Complex Ground, Gateways (Gapura Griya Galaxy), Security Post & Internal Street Grid (Left of Outer Road: x < -56) ---
    complex_center = (-146.0, 0.008, -218.0)
    add_box("HousingComplexLawnBase", complex_center, (182.0, 0.016, 196.0), turf)
    col_box("HousingComplexGroundCol", (-146.0, -0.05, -218.0), (186.0, 0.12, 200.0))

    # East-West avenues inside complex:
    # Boulevard 1 (South Main Gate -> Dormitory & Block A/B): z = -175.0, x from -54.8 to -226.0
    # Avenue 2 (Middle Street Block C/D): z = -225.0, x from -68.0 to -226.0
    # Boulevard 3 (North Gate Street Block E/F): z = -265.0, x from -54.8 to -226.0
    # Avenue 4 (North Perimeter Street): z = -302.0, x from -68.0 to -226.0
    # Avenue 0 (South Perimeter Street): z = -135.0, x from -68.0 to -226.0
    ew_streets = [
        (-135.0, -68.0, -226.0, 6.0),
        (-175.0, -54.5, -226.0, 7.2),
        (-225.0, -68.0, -226.0, 6.2),
        (-265.0, -54.5, -226.0, 6.8),
        (-302.0, -68.0, -226.0, 6.0),
    ]
    for sz, xa, xb, w in ew_streets:
        xm = (xa + xb) * 0.5
        ln = abs(xb - xa)
        add_box("ComplexStreetEW", (xm, 0.024, sz), (ln, 0.044, w), asphalt)
        add_box("ComplexWalkEW_N", (xm, 0.044, sz - w * 0.5 - 0.65), (ln, 0.08, 1.3), paving)
        add_box("ComplexWalkEW_S", (xm, 0.044, sz + w * 0.5 + 0.65), (ln, 0.08, 1.3), paving)

    # North-South cross streets at x = -70.0, x = -126.0, x = -176.0, x = -224.0
    for sx in (-70.0, -126.0, -176.0, -224.0):
        add_box("ComplexStreetNS", (sx, 0.025, -218.5), (6.2, 0.044, 173.0), asphalt)

    # Indonesian Housing Complex Gate (Gapura Komplek + Pos Satpam) at South Main Gate (-57.5, 0, -175.0) & North Gate (-57.5, 0, -265.0)
    for gname, gz in (("MainGate", -175.0), ("NorthGate", -265.0)):
        for side_s in (-1.0, 1.0):
            pz = gz + side_s * 4.8
            add_box(f"{gname}_PillarBase", (-57.5, 0.6, pz), (1.5, 1.2, 1.5), andesite, bevel=0.04)
            add_box(f"{gname}_PillarUpper", (-57.5, 2.7, pz), (1.15, 3.0, 1.15), cream_wall, bevel=0.03)
            col_box(f"{gname}_PillarCol", (-57.5, 2.1, pz), (1.5, 4.2, 1.5))
        add_box(f"{gname}_ArchBeam", (-57.5, 4.45, gz), (1.35, 0.72, 11.4), andesite, bevel=0.04)
        add_pitched_roof(f"{gname}_GapuraRoof", (-57.5, 4.81, gz), 2.1, 12.4, 1.05, terracotta, hip_ratio=0.18)

    # Guardhouse (Pos Satpam) beside Main Gate
    add_box("Guardhouse_Body", (-61.5, 1.45, -168.4), (3.2, 2.7, 2.8), cream_wall, bevel=0.03)
    add_box("Guardhouse_Window", (-59.86, 1.55, -168.4), (0.10, 1.1, 1.8), pbr_mat("GuardGlass", (0.10, 0.18, 0.22), roughness=0.18, metallic=0.35))
    add_pitched_roof("Guardhouse_Roof", (-61.5, 2.80, -168.4), 4.0, 3.6, 0.85, terracotta, hip_ratio=0.25)
    col_box("Guardhouse_Col", (-61.5, 1.5, -168.4), (3.3, 3.0, 2.9))

    # Neighborhood Mini Park inside Complex (across from Kosan at x=-96, z=-155)
    add_box("ComplexParkPath", (-96.0, 0.045, -155.0), (24.0, 0.08, 12.0), paving)
    add_box("ComplexParkGrass", (-96.0, 0.055, -155.0), (20.0, 0.09, 8.6), turf)
    for bx in (-101.0, -91.0):
        add_box("ParkBenchSeat", (bx, 0.46, -158.2), (1.8, 0.08, 0.52), pbr_mat("TeakBench", (0.28, 0.15, 0.07), roughness=0.65), bevel=0.015)
        add_box("ParkBenchLegL", (bx - 0.68, 0.23, -158.2), (0.10, 0.44, 0.46), andesite)
        add_box("ParkBenchLegR", (bx + 0.68, 0.23, -158.2), (0.10, 0.44, 0.46), andesite)
        add_tree_g("ComplexParkTree", bx, -152.5, 5.4, trunk_mat, leaf_mats, rng, with_col=True, col_counter=cols)

    build_kalimalang(asphalt, paving, line_w, concrete, steel, turf, col_box)
    bpy.ops.wm.save_as_mainfile(filepath=str(SRC_DIR / "viaduct_corridor.blend"), compress=True)
    batch_visual_meshes(group_size_m=42.0, prefix="ViaductCorridorChunk")
    bpy.ops.export_scene.gltf(
        filepath=str(OUT_DIR / "viaduct_corridor.glb"),
        export_format="GLB",
        export_apply=True,
        export_animations=False,
    )
    print("[DORMITORY] Exported viaduct_corridor.glb")


# ==============================================================================
# 2. 8 MODULAR INDONESIAN HOUSE VARIANTS (FOR 50-100 HOUSE MULTIMESH)
# ==============================================================================

def build_house_variants():
    clear_scene()
    wall_palettes = [
        ("CreamLime", (0.82, 0.77, 0.67)),
        ("WarmWhite", (0.89, 0.88, 0.84)),
        ("SageTropical", (0.62, 0.69, 0.60)),
        ("SandstoneBeige", (0.76, 0.67, 0.55)),
        ("ModernGreige", (0.66, 0.65, 0.62)),
        ("SoftTerracottaPlaster", (0.78, 0.61, 0.52)),
        ("PearlGrey", (0.77, 0.79, 0.80)),
        ("IvoryWarm", (0.86, 0.82, 0.73)),
    ]
    roof_clay = pbr_mat("House_ClayTileRoof", (0.46, 0.18, 0.095), roughness=0.74, grain_seed=201, grain_amp=0.07)
    roof_slate = pbr_mat("House_DarkConcreteTile", (0.15, 0.16, 0.17), roughness=0.72, grain_seed=202, grain_amp=0.06)
    roof_maroon = pbr_mat("House_MaroonTile", (0.31, 0.10, 0.09), roughness=0.70)
    teak = pbr_mat("House_TeakWood", (0.29, 0.15, 0.07), roughness=0.58)
    andesite = pbr_mat("House_NaturalStone", (0.20, 0.21, 0.22), roughness=0.86, grain_seed=203, grain_amp=0.10)
    glass = pbr_mat("House_WindowGlass", (0.09, 0.16, 0.19), roughness=0.18, metallic=0.38)
    frame_dark = pbr_mat("House_AluminumFrame", (0.08, 0.09, 0.10), roughness=0.45, metallic=0.50)
    plinth_mat = pbr_mat("House_ConcretePlinth", (0.46, 0.45, 0.42), roughness=0.85)
    canopy_mat = pbr_mat("House_CarportCanopy", (0.22, 0.24, 0.26), roughness=0.50, metallic=0.35)
    warm_lamp = pbr_mat("House_PorchLight", (1.0, 0.84, 0.55), roughness=0.35, emission=1.8)
    shrub_mat = pbr_mat("House_FrontGardenShrub", (0.11, 0.24, 0.08), roughness=0.88)

    roofs = [roof_clay, roof_slate, roof_clay, roof_slate, roof_maroon, roof_clay, roof_slate, roof_maroon]

    for idx in range(8):
        wname, wrgb = wall_palettes[idx]
        wmat = pbr_mat(f"HouseWall_{wname}", wrgb, roughness=0.82, grain_seed=210 + idx, grain_amp=0.05)
        rmat = roofs[idx]
        two_story = idx in (1, 5, 7)
        w = 7.4 + (idx % 3) * 0.6
        d = 9.2 + ((idx + 1) % 2) * 0.8
        h1 = 3.15
        total_h = h1 + (2.95 if two_story else 0.0)

        # Build each variant around its own origin first, then join into single mesh HouseVariant_{idx} at (0,0,0)!
        parts = []
        parts.append(add_box(f"HV{idx}_Plinth", (0.0, 0.14, 0.0), (w + 0.5, 0.28, d + 1.4), plinth_mat, bevel=0.02))
        parts.append(add_box(f"HV{idx}_MainBody", (0.0, 0.28 + total_h * 0.5, -0.3), (w, total_h, d - 0.8), wmat, bevel=0.03))

        # Architectural front bay / accent stone pillar (anti-Roblox detail)
        bay_x = -w * 0.24 if idx % 2 == 0 else w * 0.24
        parts.append(add_box(f"HV{idx}_FrontBay", (bay_x, 0.28 + h1 * 0.52, d * 0.5 - 0.55), (w * 0.44, h1 * 1.04, 0.9), andesite if idx % 2 == 0 else wmat, bevel=0.03))
        parts.append(add_box(f"HV{idx}_StoneAccent", (-bay_x, 1.5, d * 0.5 - 0.66), (1.15, 2.45, 0.18), andesite, bevel=0.02))

        # Front Teak Door + Frame + Porch Canopy + Warm Porch Lamp
        door_x = -bay_x * 0.35
        fz = d * 0.5 - 0.70
        parts.append(add_box(f"HV{idx}_DoorFrame", (door_x, 1.42, fz + 0.03), (1.12, 2.28, 0.14), teak, bevel=0.015))
        parts.append(add_box(f"HV{idx}_DoorPanel", (door_x, 1.40, fz + 0.07), (0.94, 2.18, 0.08), teak, bevel=0.015))
        parts.append(add_box(f"HV{idx}_PorchSlab", (door_x, 3.05, fz + 0.85), (2.8, 0.14, 1.8), plinth_mat, bevel=0.02))
        parts.append(add_box(f"HV{idx}_PorchLamp", (door_x + 0.78, 2.25, fz + 0.08), (0.14, 0.22, 0.12), warm_lamp))

        # Front & Side Mullioned Glass Windows
        for wx in (bay_x - 0.42, bay_x + 0.42):
            bz = d * 0.5 - 0.09
            parts.append(add_box(f"HV{idx}_WinFrame", (wx, 1.65, bz), (0.72, 1.38, 0.12), frame_dark, bevel=0.01))
            parts.append(add_box(f"HV{idx}_WinGlass", (wx, 1.65, bz + 0.03), (0.58, 1.22, 0.06), glass))

        # Carport canopy & pillars + Low tropical front fence & planter box
        cp_x = -bay_x
        parts.append(add_box(f"HV{idx}_CarportRoof", (cp_x, 2.82, d * 0.5 + 0.55), (3.1, 0.09, 2.7), canopy_mat, bevel=0.015))
        for px_off in (-1.42, 1.42):
            parts.append(add_box(f"HV{idx}_CarportPost", (cp_x + px_off, 1.42, d * 0.5 + 1.75), (0.10, 2.80, 0.10), frame_dark))
        parts.append(add_box(f"HV{idx}_PlanterBox", (bay_x, 0.42, d * 0.5 + 0.45), (2.6, 0.42, 0.65), andesite, bevel=0.02))
        parts.append(add_box(f"HV{idx}_GardenHedge", (bay_x, 0.76, d * 0.5 + 0.45), (2.35, 0.42, 0.48), shrub_mat, bevel=0.08))

        # Second-floor balcony & windows if 2-story
        if two_story:
            parts.append(add_box(f"HV{idx}_BalconySlab", (0.0, 3.38, fz + 0.75), (w * 0.78, 0.16, 1.55), plinth_mat, bevel=0.02))
            parts.append(add_box(f"HV{idx}_BalconyRail", (0.0, 3.95, fz + 1.46), (w * 0.76, 0.96, 0.07), glass))
            parts.append(add_box(f"HV{idx}_BalconyTopBar", (0.0, 4.45, fz + 1.46), (w * 0.78, 0.06, 0.09), frame_dark))
            for wx in (-1.35, 0.0, 1.35):
                parts.append(add_box(f"HV{idx}_UpperWinF", (wx, 4.72, fz + 0.03), (0.95, 1.48, 0.12), frame_dark))
                parts.append(add_box(f"HV{idx}_UpperWinG", (wx, 4.72, fz + 0.06), (0.80, 1.32, 0.06), glass))

        # Pitched / Hipped Indonesian Tile Roof with generous tropical eaves overhang
        hip = 0.24 if idx % 2 == 1 else 0.04
        parts.append(add_pitched_roof(f"HV{idx}_MainRoof", (0.0, 0.26 + total_h, -0.25), w + 1.15, d + 0.45, 1.75 + (idx % 2) * 0.25, rmat, hip_ratio=hip))

        # Join all parts into single clean mesh HouseVariant_{idx} centered at (0,0,0)!
        bpy.ops.object.select_all(action="DESELECT")
        for p in parts:
            p.select_set(True)
        bpy.context.view_layer.objects.active = parts[0]
        bpy.ops.object.join()
        joined = bpy.context.active_object
        joined.name = f"HouseVariant_{idx}"
        # Reset origin strictly to (0,0,0)
        bpy.context.scene.cursor.location = (0.0, 0.0, 0.0)
        bpy.ops.object.origin_set(type="ORIGIN_CURSOR")

    bpy.ops.wm.save_as_mainfile(filepath=str(SRC_DIR / "house_variants.blend"), compress=True)
    bpy.ops.export_scene.gltf(
        filepath=str(OUT_DIR / "house_variants.glb"),
        export_format="GLB",
        export_apply=True,
        export_animations=False,
    )
    print("[DORMITORY] Exported house_variants.glb (8 modular Indonesian house prototypes)")


# ==============================================================================
# 3. 4-FLOOR DORMITORY (KOSAN) — 60 ROOMS (20/FLOOR x 3 FLOORS) + AYUB ROOM 101 + ROOFTOP
# ==============================================================================

def build_dormitory_building():
    """Local coordinates of Dormitory Building (placed at DORM_SITE=(-96.0, 0.0, -198.0) in Godot city-local):
    - Front entrance faces +Z (South toward Complex Main Boulevard z=-175.0) at local z = +16.5.
    - Floors 1, 2, 3 at y = 0.15, 3.35, 6.55 (FLOOR_H = 3.20m).
    - Floor 4 (Rooftop laundry & lounge) at y = 9.75.
    - Each of Floors 1..3 has 10 West rooms (x in [-5.6 .. -1.4]) + 10 East rooms (x in [+1.4 .. +5.6]) = 20 rooms/floor = 60 rooms!
    - Central corridor x in [-1.4 .. +1.4] (2.80m wide!), z in [-13.5 .. +16.5].
    - Room 101 (Ayub Tjan's room) = Floor 1 East front suite: x in [+1.4 .. +5.6], z in [+10.2 .. +14.2] (4.2m x 4.0m full interior!).
      Remaining 9 East rooms on Floor 1 span z in [-13.5 .. +10.2] (each 2.633m wide), while West 10 rooms & Floors 2-3 rooms span z in [-13.5 .. +13.5] (each 2.70m wide).
    - Dog-leg smooth ramp-collision staircase at North end z in [-18.6 .. -13.5], x in [-3.4 .. +3.4].
    """
    clear_scene()
    cols = Counter()

    def col_box(tag, center_g, size_g, rot_x_deg=0.0, rot_y_deg=0.0):
        cols[tag] += 1
        return add_box(f"DormCol_{tag}_{cols[tag]}-colonly", center_g, size_g, None, 0.0, rot_y_deg=rot_y_deg, rot_x_deg=rot_x_deg)

    # PBR Materials
    wall_ext = pbr_mat("Kosan_WarmSandPlaster", (0.83, 0.79, 0.71), roughness=0.80, grain_seed=301, grain_amp=0.05)
    wall_int = pbr_mat("Kosan_CleanIvoryWall", (0.90, 0.88, 0.83), roughness=0.82)
    accent_terra = pbr_mat("Kosan_TerracottaFin", (0.54, 0.24, 0.14), roughness=0.74)
    andesite = pbr_mat("Kosan_AndesiteBase", (0.18, 0.19, 0.20), roughness=0.84, grain_seed=302, grain_amp=0.09)
    tile_corridor = pbr_mat("Kosan_PorcelainTile", (0.76, 0.73, 0.66), roughness=0.34, grain_seed=303, grain_amp=0.03)
    tile_room = pbr_mat("Kosan_WarmCreamCeramic", (0.85, 0.81, 0.73), roughness=0.28)
    rooftop_deck = pbr_mat("Kosan_RooftopTerracottaTile", (0.52, 0.36, 0.26), roughness=0.78, grain_seed=304, grain_amp=0.07)
    teak = pbr_mat("Kosan_TeakDoorWood", (0.31, 0.16, 0.075), roughness=0.52, grain_seed=305, grain_amp=0.08)
    oak = pbr_mat("Kosan_LightOakFurniture", (0.48, 0.33, 0.18), roughness=0.50)
    brass = pbr_mat("Kosan_DoorBrass", (0.76, 0.56, 0.22), roughness=0.28, metallic=0.85)
    dark_steel = pbr_mat("Kosan_BlackSteel", (0.08, 0.09, 0.10), roughness=0.42, metallic=0.65)
    stainless = pbr_mat("Kosan_StainlessRack", (0.72, 0.75, 0.77), roughness=0.26, metallic=0.88)
    glass = pbr_mat("Kosan_TintedWindow", (0.10, 0.18, 0.21), roughness=0.16, metallic=0.32)
    mirror_mat = pbr_mat("Kosan_WardrobeMirror", (0.74, 0.79, 0.82), roughness=0.06, metallic=0.92)
    bed_sheet = pbr_mat("Kosan_CrispLinenSheet", (0.91, 0.90, 0.87), roughness=0.84)
    bed_blanket = pbr_mat("Kosan_NavyDuvet", (0.11, 0.19, 0.32), roughness=0.86)
    warm_light = pbr_mat("Kosan_CeilingLight", (1.0, 0.88, 0.66), roughness=0.30, emission=2.3)
    wash_white = pbr_mat("Kosan_WasherEnamel", (0.90, 0.92, 0.94), roughness=0.28)
    cloth_colors = [
        pbr_mat("Laundry_SkyShirt", (0.36, 0.58, 0.78), roughness=0.85),
        pbr_mat("Laundry_WhiteTee", (0.92, 0.91, 0.88), roughness=0.85),
        pbr_mat("Laundry_SagePolo", (0.34, 0.52, 0.38), roughness=0.85),
        pbr_mat("Laundry_CoralBlouse", (0.78, 0.36, 0.32), roughness=0.85),
        pbr_mat("Laundry_NavyPants", (0.12, 0.16, 0.24), roughness=0.88),
        pbr_mat("Laundry_GoldTowel", (0.82, 0.64, 0.24), roughness=0.90),
    ]

    FLOOR_H = 3.20
    BASE_Y = 0.15

    # Front courtyard, motorcycle parking shelter & entrance steps (z in [+16.5 .. +22.5])
    add_box("FrontCourtyardPaving", (0.0, 0.04, 19.5), (14.6, 0.08, 6.4), tile_corridor)
    col_box("FrontCourtyardCol", (0.0, 0.0, 19.5), (15.0, 0.16, 6.8))
    # Motorcycle parking shelter on West front terrace (x in [-6.4 .. -2.2], z in [+17.2 .. +21.6])
    add_box("MotoParkCanopy", (-4.3, 2.55, 19.4), (4.4, 0.09, 4.4), dark_steel, bevel=0.015)
    for px in (-6.3, -2.3):
        for pz in (17.4, 21.4):
            add_box("MotoParkPost", (px, 1.30, pz), (0.09, 2.50, 0.09), dark_steel)
    for mx in (-5.6, -4.4, -3.2):
        add_box("MotoParkingLine", (mx, 0.085, 19.4), (0.08, 0.008, 2.1), warm_light)

    # Entrance canopy & terrace columns
    add_box("MainEntryCanopy", (0.0, 3.28, 17.8), (4.8, 0.18, 2.8), andesite, bevel=0.02)
    for sx in (-2.05, 2.05):
        add_box("MainEntryPillar", (sx, 1.65, 18.85), (0.36, 3.20, 0.36), andesite, bevel=0.02)
        col_box("MainEntryPillarCol", (sx, 1.65, 18.85), (0.38, 3.20, 0.38))

    # --- Build Floors 1, 2, 3 (each 20 rooms = 60 rooms total!) ---
    for fl in range(3):
        fy = BASE_Y + fl * FLOOR_H
        floor_num = fl + 1

        # Floor slab for main wing (z in [-13.5 .. +16.5], x in [-5.8 .. +5.8])
        add_box(f"F{floor_num}_MainSlab", (0.0, fy - 0.09, 1.5), (11.6, 0.18, 30.0), tile_corridor)
        col_box(f"F{floor_num}_MainSlabCol", (0.0, fy - 0.09, 1.5), (11.6, 0.18, 30.0))

        # Stairwell foyer landing slab at every floor (z in [-15.45 .. -13.5], x in [-3.5 .. +3.5]) so turning into/out of stairs is 100% unobstructed!
        add_box(f"F{floor_num}_StairFoyerSlab", (0.0, fy - 0.09, -14.475), (7.0, 0.18, 1.95), tile_corridor)
        col_box(f"F{floor_num}_StairFoyerSlabCol", (0.0, fy - 0.09, -14.475), (7.0, 0.18, 2.00))
        if fl == 0:
            add_box("F1_StairBaseSlab", (0.0, fy - 0.09, -18.05), (7.2, 0.18, 5.3), tile_corridor)
            col_box("F1_StairBaseSlabCol", (0.0, fy - 0.09, -18.05), (7.2, 0.18, 5.3))

        # Outer West Wall (x = -5.6) & Outer East Wall (x = +5.6) with exterior room windows & tropical terracotta sun-fins
        add_box(f"F{floor_num}_OuterWestWall", (-5.6, fy + 1.52, 1.5), (0.22, 3.04, 30.0), wall_ext)
        col_box(f"F{floor_num}_OuterWestCol", (-5.6, fy + 1.52, 1.5), (0.24, 3.04, 30.0))

        if fl == 0:
            # On Floor 1 East outer wall (x=+5.6), give Room 101 (z in [10.2..14.2]) a real see-through glass window opening!
            add_box("F1_OuterEastRear", (5.6, fy + 1.52, -1.65), (0.22, 3.04, 23.7), wall_ext)
            col_box("F1_OuterEastRearCol", (5.6, fy + 1.52, -1.65), (0.24, 3.04, 23.7))
            add_box("F1_OuterEastFront", (5.6, fy + 1.52, 15.35), (0.22, 3.04, 2.3), wall_ext)
            col_box("F1_OuterEastFrontCol", (5.6, fy + 1.52, 15.35), (0.24, 3.04, 2.3))
            # Below & above window sill in Room 101 (z in [10.2..14.2])
            add_box("F1_R101_WindowSill", (5.6, fy + 0.45, 12.2), (0.22, 0.90, 4.0), wall_ext)
            add_box("F1_R101_WindowHeader", (5.6, fy + 2.64, 12.2), (0.22, 0.80, 4.0), wall_ext)
            add_box("F1_R101_WindowGlass", (5.6, fy + 1.57, 12.2), (0.06, 1.34, 2.4), glass)
            add_box("F1_R101_WinSideA", (5.6, fy + 1.57, 10.6), (0.22, 1.34, 0.8), wall_ext)
            add_box("F1_R101_WinSideB", (5.6, fy + 1.57, 13.8), (0.22, 1.34, 0.8), wall_ext)
            col_box("F1_R101_OuterWallCol", (5.6, fy + 1.52, 12.2), (0.24, 3.04, 4.0))
        else:
            add_box(f"F{floor_num}_OuterEastWall", (5.6, fy + 1.52, 1.5), (0.22, 3.04, 30.0), wall_ext)
            col_box(f"F{floor_num}_OuterEastCol", (5.6, fy + 1.52, 1.5), (0.24, 3.04, 30.0))

        # Front South Facade (z = +16.5): Floor 1 has wide 2.6m main entrance portal; Floors 2 & 3 have corridor balcony window!
        for side_s, sx_a, sx_b in ((-1, -5.7, -1.35), (1, 1.35, 5.7)):
            xm = (sx_a + sx_b) * 0.5
            xw = abs(sx_b - sx_a)
            add_box(f"F{floor_num}_FrontFacade_{side_s}", (xm, fy + 1.52, 16.5), (xw, 3.04, 0.24), wall_ext)
            col_box(f"F{floor_num}_FrontFacadeCol_{side_s}", (xm, fy + 1.52, 16.5), (xw, 3.04, 0.24))
        if fl == 0:
            add_box("F1_EntryHeader", (0.0, fy + 2.72, 16.5), (2.70, 0.64, 0.24), andesite)
        else:
            add_box(f"F{floor_num}_FrontBalconyLow", (0.0, fy + 0.55, 16.5), (2.70, 1.10, 0.22), andesite)
            add_box(f"F{floor_num}_FrontBalconyGlass", (0.0, fy + 1.85, 16.5), (2.60, 1.50, 0.08), glass)
            add_box(f"F{floor_num}_FrontBalconyTop", (0.0, fy + 2.82, 16.5), (2.70, 0.44, 0.22), wall_ext)
            col_box(f"F{floor_num}_FrontCenterCol", (0.0, fy + 1.52, 16.5), (2.70, 3.04, 0.24))

        # Corridor Ceiling Lights (warm recessed LEDs)
        for lz in (-10.0, -3.0, 4.0, 11.0):
            add_box(f"F{floor_num}_CorridorLamp", (0.0, fy + 2.98, lz), (0.65, 0.05, 0.65), warm_light)

        # --- WEST WING CORRIDOR WALL & 10 ROOM DOORS (Rooms X11..X20, x = -1.4) ---
        add_box(f"F{floor_num}_WestCorridorWall", (-1.42, fy + 1.52, 1.5), (0.20, 3.04, 30.0), wall_int)
        col_box(f"F{floor_num}_WestCorridorCol", (-1.42, fy + 1.52, 1.5), (0.22, 3.04, 30.0))
        for r_idx in range(10):
            rz = 12.15 - r_idx * 2.70
            # Door frame + teak door leaf + brass handle + ventilation transom window + brass number plate + exterior window + fin!
            add_box(f"F{floor_num}_W{r_idx}_Frame", (-1.31, fy + 1.10, rz), (0.08, 2.20, 1.04), teak)
            add_box(f"F{floor_num}_W{r_idx}_Door", (-1.29, fy + 1.08, rz), (0.05, 2.12, 0.92), teak, bevel=0.008)
            add_box(f"F{floor_num}_W{r_idx}_Handle", (-1.25, fy + 1.02, rz - 0.34), (0.04, 0.04, 0.12), brass)
            add_box(f"F{floor_num}_W{r_idx}_Vent", (-1.30, fy + 2.42, rz), (0.07, 0.34, 0.92), glass)
            add_box(f"F{floor_num}_W{r_idx}_Plate", (-1.25, fy + 1.62, rz), (0.03, 0.14, 0.26), brass)
            # Exterior window & architectural sun-fin on x = -5.72
            add_box(f"F{floor_num}_W{r_idx}_ExtWin", (-5.72, fy + 1.58, rz), (0.06, 1.24, 1.10), glass)
            add_box(f"F{floor_num}_W{r_idx}_SunFin", (-5.86, fy + 1.58, rz + 1.32), (0.34, 2.85, 0.12), accent_terra)

        # --- EAST WING CORRIDOR WALL & 10 ROOM DOORS (Rooms X01..X10, x = +1.4) ---
        if fl == 0:
            # Floor 1 East Wing: Room 101 (Ayub Tjan's room!) is fully openable with real walk-in doorway at z=+12.2 (opening z in [11.62 .. 12.78])!
            # Wall behind Room 101 doorway (z in [-13.5 .. +11.62]) + front foyer wall (z in [+12.78 .. +16.5]) + doorway header
            add_box("F1_EastCorridorRear", (1.42, fy + 1.52, -0.94), (0.20, 3.04, 25.12), wall_int)
            col_box("F1_EastCorridorRearCol", (1.42, fy + 1.52, -0.94), (0.22, 3.04, 25.12))
            add_box("F1_EastCorridorFront", (1.42, fy + 1.52, 14.64), (0.20, 3.04, 3.72), wall_int)
            col_box("F1_EastCorridorFrontCol", (1.42, fy + 1.52, 14.64), (0.22, 3.04, 3.72))
            add_box("F1_R101_DoorHeader", (1.42, fy + 2.64, 12.20), (0.20, 0.80, 1.16), wall_int)
            col_box("F1_R101_DoorHeaderCol", (1.42, fy + 2.64, 12.20), (0.22, 0.80, 1.16))
            # Door jambs & transom vent for Room 101
            add_box("F1_R101_JambS", (1.42, fy + 1.12, 12.76), (0.24, 2.24, 0.07), teak)
            add_box("F1_R101_JambN", (1.42, fy + 1.12, 11.64), (0.24, 2.24, 0.07), teak)
            add_box("F1_R101_JambTop", (1.42, fy + 2.26, 12.20), (0.24, 0.08, 1.18), teak)
            add_box("F1_R101_NumberPlate", (1.29, fy + 1.65, 13.02), (0.04, 0.16, 0.30), brass)

            # Interior partitions & floor of Ayub Tjan's Room 101 (x in [1.52 .. 5.50], z in [10.20 .. 14.25])
            add_box("R101_CeramicFloor", (3.51, fy + 0.008, 12.22), (3.98, 0.016, 4.04), tile_room)
            add_box("R101_NorthWall", (3.51, fy + 1.52, 10.18), (4.02, 3.04, 0.18), wall_int)
            col_box("R101_NorthWallCol", (3.51, fy + 1.52, 10.18), (4.02, 3.04, 0.20))
            add_box("R101_SouthWall", (3.51, fy + 1.52, 14.26), (4.02, 3.04, 0.18), wall_int)
            col_box("R101_SouthWallCol", (3.51, fy + 1.52, 14.26), (4.02, 3.04, 0.20))
            add_box("R101_CeilingLamp", (3.50, fy + 2.98, 12.20), (0.55, 0.05, 0.55), warm_light)

            # --- FULL REALISTIC INTERIOR FURNITURE IN AYUB TJAN'S ROOM 101 ---
            # 1) Bed (x in [3.25 .. 5.35], z in [10.35 .. 11.65] -> head against East wall x=5.38)
            add_box("R101_BedFrame", (4.30, fy + 0.22, 11.00), (2.06, 0.32, 1.28), teak, bevel=0.02)
            add_box("R101_BedHeadboard", (5.34, fy + 0.68, 11.00), (0.12, 0.96, 1.32), teak, bevel=0.02)
            add_box("R101_Mattress", (4.26, fy + 0.44, 11.00), (1.96, 0.22, 1.20), bed_sheet, bevel=0.04)
            add_box("R101_DuvetBlanket", (3.88, fy + 0.46, 11.00), (1.22, 0.24, 1.22), bed_blanket, bevel=0.04)
            for pz_off in (-0.30, 0.30):
                add_box("R101_Pillow", (5.02, fy + 0.59, 11.00 + pz_off), (0.36, 0.11, 0.48), bed_sheet, bevel=0.035)
            col_box("R101_BedCol", (4.32, fy + 0.34, 11.00), (2.08, 0.66, 1.30))

            # 2) Wardrobe / Closet with Mirror (against South wall at x=4.85, z=13.82)
            add_box("R101_WardrobeBody", (4.85, fy + 1.05, 13.84), (1.16, 2.08, 0.58), teak, bevel=0.02)
            add_box("R101_WardrobeMirror", (4.58, fy + 1.12, 13.54), (0.48, 1.54, 0.02), mirror_mat)
            add_box("R101_WardrobeHandleL", (4.81, fy + 1.05, 13.53), (0.03, 0.18, 0.03), brass)
            add_box("R101_WardrobeHandleR", (4.89, fy + 1.05, 13.53), (0.03, 0.18, 0.03), brass)
            col_box("R101_WardrobeCol", (4.85, fy + 1.05, 13.84), (1.18, 2.10, 0.60))

            # 3) Study Desk, Ergonomic Chair, Desk Lamp & Laptop (against South wall at x=2.85, z=13.82)
            add_box("R101_DeskTop", (2.85, fy + 0.75, 13.82), (1.36, 0.05, 0.66), oak, bevel=0.015)
            add_box("R101_DeskLegL", (2.22, fy + 0.37, 13.82), (0.06, 0.72, 0.60), dark_steel)
            add_box("R101_DeskLegR", (3.48, fy + 0.37, 13.82), (0.06, 0.72, 0.60), dark_steel)
            add_box("R101_LaptopBase", (2.85, fy + 0.79, 13.78), (0.34, 0.015, 0.24), dark_steel, bevel=0.004)
            add_box("R101_LaptopScreen", (2.85, fy + 0.91, 13.91), (0.34, 0.22, 0.014), dark_steel, bevel=0.004, rot_x_deg=-15.0)
            add_box("R101_DeskLampShade", (3.30, fy + 1.12, 13.92), (0.14, 0.10, 0.14), warm_light)
            add_box("R101_DeskLampStem", (3.30, fy + 0.94, 13.96), (0.03, 0.32, 0.03), brass)
            col_box("R101_DeskCol", (2.85, fy + 0.40, 13.82), (1.38, 0.78, 0.68))

            # Desk Chair (pulled slightly out at x=2.85, z=13.18)
            add_box("R101_ChairSeat", (2.85, fy + 0.46, 13.18), (0.48, 0.06, 0.46), dark_steel, bevel=0.015)
            add_box("R101_ChairBack", (2.85, fy + 0.78, 12.96), (0.46, 0.52, 0.06), dark_steel, bevel=0.015)
            add_cylinder_g("R101_ChairPedestal", (2.85, fy + 0.23, 13.18), 0.04, 0.44, stainless, vertices=10)
            col_box("R101_ChairCol", (2.85, fy + 0.48, 13.16), (0.50, 0.92, 0.50))

            # Remaining 9 East Doors on Floor 1 (Rooms 102..110, z from +8.88 down to -12.18, spacing 2.63m)
            for r_idx in range(1, 10):
                rz = 8.88 - (r_idx - 1) * 2.63
                add_box(f"F1_E{r_idx}_Frame", (1.31, fy + 1.10, rz), (0.08, 2.20, 1.04), teak)
                add_box(f"F1_E{r_idx}_Door", (1.29, fy + 1.08, rz), (0.05, 2.12, 0.92), teak, bevel=0.008)
                add_box(f"F1_E{r_idx}_Handle", (1.25, fy + 1.02, rz - 0.34), (0.04, 0.04, 0.12), brass)
                add_box(f"F1_E{r_idx}_Vent", (1.30, fy + 2.42, rz), (0.07, 0.34, 0.92), glass)
                add_box(f"F1_E{r_idx}_Plate", (1.25, fy + 1.62, rz), (0.03, 0.14, 0.26), brass)
                add_box(f"F1_E{r_idx}_ExtWin", (5.72, fy + 1.58, rz), (0.06, 1.24, 1.10), glass)
                add_box(f"F1_E{r_idx}_SunFin", (5.86, fy + 1.58, rz + 1.28), (0.34, 2.85, 0.12), accent_terra)
        else:
            # Floors 2 & 3 East Wing: 10 uniform doors (Rooms 201..210, 301..310)
            add_box(f"F{floor_num}_EastCorridorWall", (1.42, fy + 1.52, 1.5), (0.20, 3.04, 30.0), wall_int)
            col_box(f"F{floor_num}_EastCorridorCol", (1.42, fy + 1.52, 1.5), (0.22, 3.04, 30.0))
            for r_idx in range(10):
                rz = 12.15 - r_idx * 2.70
                add_box(f"F{floor_num}_E{r_idx}_Frame", (1.31, fy + 1.10, rz), (0.08, 2.20, 1.04), teak)
                add_box(f"F{floor_num}_E{r_idx}_Door", (1.29, fy + 1.08, rz), (0.05, 2.12, 0.92), teak, bevel=0.008)
                add_box(f"F{floor_num}_E{r_idx}_Handle", (1.25, fy + 1.02, rz - 0.34), (0.04, 0.04, 0.12), brass)
                add_box(f"F{floor_num}_E{r_idx}_Vent", (1.30, fy + 2.42, rz), (0.07, 0.34, 0.92), glass)
                add_box(f"F{floor_num}_E{r_idx}_Plate", (1.25, fy + 1.62, rz), (0.03, 0.14, 0.26), brass)
                add_box(f"F{floor_num}_E{r_idx}_ExtWin", (5.72, fy + 1.58, rz), (0.06, 1.24, 1.10), glass)
                add_box(f"F{floor_num}_E{r_idx}_SunFin", (5.86, fy + 1.58, rz + 1.32), (0.34, 2.85, 0.12), accent_terra)

        # North rear walls flanking stairwell entry (z = -13.5, opening x in [-3.4 .. +3.4])
        for sx in (-4.6, 4.6):
            add_box(f"F{floor_num}_RearFlank", (sx, fy + 1.52, -13.5), (2.4, 3.04, 0.22), wall_ext)
            col_box(f"F{floor_num}_RearFlankCol", (sx, fy + 1.52, -13.5), (2.4, 3.04, 0.24))

        # --- DOG-LEG STAIRCASE FROM FLOOR fl TO FLOOR fl+1 (Smooth 26.5 deg ramp collision — zero snagging!) ---
        # Stair Foyer at z in [-15.45 .. -13.50], x in [-3.4 .. +3.4].
        # Flight A (West side, x in [-3.3 .. -0.35]): climbs from (y=fy, z=-15.40) Northward to (y=fy+1.60, z=-18.60)
        # Mid-Landing: y=fy+1.60, z in [-20.55 .. -18.60], x in [-3.4 .. +3.4] (depth 1.95m, width 6.8m!)
        # Flight B (East side, x in [+0.35 .. +3.3]): climbs from (y=fy+1.60, z=-18.60) Southward back to (y=fy+3.20, z=-15.40)
        run_len = 3.20
        rise_h = 1.60
        slope_len = math.hypot(run_len, rise_h)
        slope_deg = math.degrees(math.atan2(rise_h, run_len))  # 26.565 deg!

        steps_count = 10
        for st in range(steps_count):
            frac = (st + 0.5) / steps_count
            add_box(f"F{floor_num}_StepA_{st}", (-1.82, fy + rise_h * frac - 0.04, -15.40 - run_len * frac), (2.90, 0.16, run_len / steps_count + 0.03), tile_corridor)
            add_box(f"F{floor_num}_StepB_{st}", (1.82, fy + rise_h + rise_h * frac - 0.04, -18.60 + run_len * frac), (2.90, 0.16, run_len / steps_count + 0.03), tile_corridor)

        # Smooth continuous ramp colliders overlapping landings cleanly!
        col_box(f"F{floor_num}_RampACol", (-1.82, fy + rise_h * 0.5 - 0.08, -17.00), (2.96, 0.18, slope_len + 0.28), rot_x_deg=slope_deg)
        col_box(f"F{floor_num}_RampBCol", (1.82, fy + rise_h * 1.5 - 0.08, -17.00), (2.96, 0.18, slope_len + 0.28), rot_x_deg=-slope_deg)

        # Mid-Landing slab & collider
        add_box(f"F{floor_num}_MidLanding", (0.0, fy + rise_h - 0.09, -19.58), (6.8, 0.18, 1.98), tile_corridor)
        col_box(f"F{floor_num}_MidLandingCol", (0.0, fy + rise_h - 0.09, -19.58), (6.8, 0.18, 2.08))

        # Center stair divider balustrade & enclosing stairwell walls (x=-3.5, x=+3.5, z=-20.60)
        add_box(f"F{floor_num}_StairCenterRail", (0.0, fy + 1.60, -17.00), (0.14, 2.30, 3.10), dark_steel)
        col_box(f"F{floor_num}_StairCenterCol", (0.0, fy + 1.60, -17.00), (0.20, 2.50, 3.10))
        add_box(f"F{floor_num}_StairWallW", (-3.5, fy + 1.60, -17.05), (0.22, 3.20, 7.2), wall_ext)
        col_box(f"F{floor_num}_StairWallWCol", (-3.5, fy + 1.60, -17.05), (0.24, 3.20, 7.2))
        add_box(f"F{floor_num}_StairWallE", (3.5, fy + 1.60, -17.05), (0.22, 3.20, 7.2), wall_ext)
        col_box(f"F{floor_num}_StairWallECol", (3.5, fy + 1.60, -17.05), (0.24, 3.20, 7.2))
        add_box(f"F{floor_num}_StairWallN", (0.0, fy + 1.60, -20.60), (7.2, 3.20, 0.22), wall_ext)
        add_box(f"F{floor_num}_StairWinN", (0.0, fy + 2.20, -20.61), (3.4, 1.20, 0.08), glass)
        col_box(f"F{floor_num}_StairWallNCol", (0.0, fy + 1.60, -20.60), (7.2, 3.20, 0.24))

    # --- FLOOR 4: ROOFTOP LAUNDRY, DRYING AREA & LOUNGE (y = 9.75) ---
    ry = BASE_Y + 3 * FLOOR_H  # 9.75m
    add_box("F4_RooftopSlab", (0.0, ry - 0.10, 1.5), (11.8, 0.20, 30.2), rooftop_deck)
    col_box("F4_RooftopSlabCol", (0.0, ry - 0.10, 1.5), (11.8, 0.20, 30.2))
    add_box("F4_StairFoyerSlab", (0.0, ry - 0.10, -14.475), (7.0, 0.20, 1.95), rooftop_deck)
    col_box("F4_StairFoyerSlabCol", (0.0, ry - 0.10, -14.475), (7.0, 0.20, 2.00))

    # Stairwell Penthouse enclosure on North end (z in [-20.60 .. -13.4]) opening onto Rooftop at z=-13.4!
    add_box("F4_PenthouseWallW", (-3.5, ry + 1.45, -17.05), (0.22, 2.90, 7.2), wall_ext)
    col_box("F4_PenthouseWallWCol", (-3.5, ry + 1.45, -17.05), (0.24, 2.90, 7.2))
    add_box("F4_PenthouseWallE", (3.5, ry + 1.45, -17.05), (0.22, 2.90, 7.2), wall_ext)
    col_box("F4_PenthouseWallECol", (3.5, ry + 1.45, -17.05), (0.24, 2.90, 7.2))
    add_box("F4_PenthouseWallN", (0.0, ry + 1.45, -20.60), (7.2, 2.90, 0.22), wall_ext)
    col_box("F4_PenthouseWallNCol", (0.0, ry + 1.45, -20.60), (7.2, 2.90, 0.24))
    add_box("F4_PenthouseRoof", (0.0, ry + 2.95, -16.90), (7.6, 0.22, 7.8), andesite)
    # Safety guardrails around stairwell drop-off on Floor 4 (Flight A arrives from below on West? No, Flight B arrives at East x in [+0.35..+3.3], while Flight A drops down on West x in [-3.3..-0.35]!)
    # Leave full open landing at z = -13.5..+16.5 so player can walk onto rooftop or back down Flight B cleanly!

    # Perimeter Safety Parapet & Black Steel Railing around entire Floor 4 Rooftop (height 1.22m, collider 1.40m)
    for sx in (-5.75, 5.75):
        add_box("F4_ParapetSide", (sx, ry + 0.34, 1.5), (0.24, 0.68, 30.2), wall_ext)
        add_box("F4_RailTopSide", (sx, ry + 1.16, 1.5), (0.08, 0.06, 30.0), dark_steel)
        add_box("F4_RailMidSide", (sx, ry + 0.92, 1.5), (0.06, 0.04, 30.0), dark_steel)
        col_box("F4_SafetySideCol", (sx, ry + 0.70, 1.5), (0.28, 1.40, 30.2))
    add_box("F4_ParapetFront", (0.0, ry + 0.34, 16.5), (11.7, 0.68, 0.24), wall_ext)
    add_box("F4_RailTopFront", (0.0, ry + 1.16, 16.5), (11.5, 0.06, 0.08), dark_steel)
    add_box("F4_RailMidFront", (0.0, ry + 0.92, 16.5), (11.5, 0.04, 0.06), dark_steel)
    col_box("F4_SafetyFrontCol", (0.0, ry + 0.70, 16.5), (11.7, 1.40, 0.28))
    for sx in (-4.6, 4.6):
        add_box("F4_ParapetRearFlank", (sx, ry + 0.34, -13.5), (2.4, 0.68, 0.24), wall_ext)
        add_box("F4_RailRearFlank", (sx, ry + 1.16, -13.5), (2.4, 0.06, 0.08), dark_steel)
        col_box("F4_SafetyRearFlankCol", (sx, ry + 0.70, -13.5), (2.4, 1.40, 0.28))

    # 1) Rooftop Washing Area (West rear zone: x in [-5.3 .. -3.2], z in [-11.8 .. -6.8])
    add_box("F4_WashCanopy", (-4.4, ry + 2.35, -9.2), (2.4, 0.08, 5.4), dark_steel)
    for wz in (-10.6, -9.4):
        add_box("F4_WashingMachine", (-4.85, ry + 0.44, wz), (0.72, 0.88, 0.68), wash_white, bevel=0.03)
        add_cylinder_g("F4_WasherDrumDoor", (-4.48, ry + 0.46, wz), 0.22, 0.05, glass, vertices=20, rot_deg=(0, 90, 0))
    add_box("F4_WashSinkCounter", (-4.85, ry + 0.42, -7.8), (0.70, 0.84, 1.45), tile_corridor, bevel=0.02)
    col_box("F4_WashZoneCol", (-4.85, ry + 0.45, -9.2), (0.80, 0.92, 4.4))

    # 2) Realistic Clothes Drying Racks (Jemuran Pakaian Realistis: 6 A-frame stainless racks + 24 draped garments!)
    for r_i, (rx, rz) in enumerate([(-3.4, -3.5), (3.4, -3.5), (-3.4, 1.5), (3.4, 1.5), (-3.4, 6.2), (3.4, 6.2)]):
        # Stainless A-frame drying rack
        add_box(f"F4_DryRackBar_{r_i}", (rx, ry + 1.48, rz), (0.05, 0.05, 2.45), stainless)
        add_box(f"F4_DryRackMidBar_{r_i}", (rx, ry + 0.92, rz), (0.42, 0.04, 2.40), stainless)
        for end_z in (rz - 1.18, rz + 1.18):
            add_box(f"F4_DryLegL_{r_i}", (rx - 0.26, ry + 0.75, end_z), (0.04, 1.52, 0.04), stainless)
            add_box(f"F4_DryLegR_{r_i}", (rx + 0.26, ry + 0.75, end_z), (0.04, 1.52, 0.04), stainless)
        col_box(f"F4_DryRackCol_{r_i}", (rx, ry + 0.75, rz), (0.64, 1.52, 2.50))

        # 4 Hanging Realistic Draped Clothes per rack (curved cloth panels + sleeves + wire hanger!)
        for c_i in range(4):
            cz = rz - 0.84 + c_i * 0.56
            cmat = cloth_colors[(r_i * 4 + c_i) % len(cloth_colors)]
            # Hanger hook
            add_box(f"F4_Hanger_{r_i}_{c_i}", (rx, ry + 1.43, cz), (0.38, 0.03, 0.02), stainless)
            # Draped shirt/trouser silhouette (tapered soft-beveled cloth body + 2 angled sleeves so it looks like real fabric, never blocky)
            is_shirt = (r_i + c_i) % 3 != 2
            if is_shirt:
                add_box(f"F4_ClothTorso_{r_i}_{c_i}", (rx, ry + 1.07, cz), (0.40, 0.68, 0.055), cmat, bevel=0.022)
                add_box(f"F4_ClothSleeveL_{r_i}_{c_i}", (rx - 0.24, ry + 1.24, cz), (0.14, 0.26, 0.048), cmat, bevel=0.018)
                add_box(f"F4_ClothSleeveR_{r_i}_{c_i}", (rx + 0.24, ry + 1.24, cz), (0.14, 0.26, 0.048), cmat, bevel=0.018)
            else:
                # Folded trousers over hanger bar
                add_box(f"F4_PantLegL_{r_i}_{c_i}", (rx - 0.10, ry + 1.02, cz), (0.15, 0.78, 0.055), cmat, bevel=0.02)
                add_box(f"F4_PantLegR_{r_i}_{c_i}", (rx + 0.10, ry + 1.02, cz), (0.15, 0.78, 0.055), cmat, bevel=0.02)

    # 3) Rooftop Lounge & Pergola Seating facing Complex & Elevated Tollway (z in [+10.2 .. +15.6])
    for px in (-4.4, 0.0, 4.4):
        for pz in (10.5, 15.2):
            add_box("F4_PergolaPost", (px, ry + 1.35, pz), (0.16, 2.70, 0.16), teak, bevel=0.015)
    for slat in range(9):
        sz = 10.3 + slat * 0.64
        add_box("F4_PergolaSlat", (0.0, ry + 2.74, sz), (9.4, 0.10, 0.14), teak, bevel=0.01)

    # Lounge Teak Benches & Coffee Table overlooking the housing complex and viaduct
    for bx, rot_y in ((-2.4, 0.0), (2.4, 0.0)):
        add_box("F4_LoungeBenchBase", (bx, ry + 0.24, 13.8), (2.2, 0.36, 0.72), teak, bevel=0.02)
        add_box("F4_LoungeCushion", (bx, ry + 0.46, 13.8), (2.1, 0.10, 0.66), bed_sheet, bevel=0.03)
        add_box("F4_LoungeBack", (bx, ry + 0.76, 14.12), (2.1, 0.52, 0.10), teak, bevel=0.02)
        col_box("F4_LoungeBenchCol", (bx, ry + 0.42, 13.8), (2.2, 0.80, 0.76))
    add_cylinder_g("F4_LoungeTableTop", (0.0, ry + 0.52, 13.2), 0.68, 0.06, oak, vertices=24)
    add_cylinder_g("F4_LoungeTableBase", (0.0, ry + 0.25, 13.2), 0.16, 0.48, dark_steel, vertices=16)
    col_box("F4_LoungeTableCol", (0.0, ry + 0.28, 13.2), (1.30, 0.56, 1.30))

    bpy.ops.wm.save_as_mainfile(filepath=str(SRC_DIR / "dormitory_building.blend"), compress=True)
    batch_visual_meshes(group_size_m=18.0, prefix="DormitoryMeshChunk")
    bpy.ops.export_scene.gltf(
        filepath=str(OUT_DIR / "dormitory_building.glb"),
        export_format="GLB",
        export_apply=True,
        export_animations=False,
    )
    print("[DORMITORY] Exported dormitory_building.glb (4 floors, 60 rooms, Room 101 full interior, Rooftop laundry)")

    # --- Export Interactive Room 101 Door Leaf separately with hinge pivot at (0, 0, 0) ---
    clear_scene()
    teak_d = pbr_mat("R101Door_Teak", (0.31, 0.16, 0.075), roughness=0.50, grain_seed=305, grain_amp=0.08)
    brass_d = pbr_mat("R101Door_Brass", (0.76, 0.56, 0.22), roughness=0.26, metallic=0.88)
    # Hinge is at z = 0 (North jamb 11.64), door spans +Z from 0.0 to +1.08m, height 0.0 to 2.20m
    p1 = add_box("R101DoorLeaf", (0.0, 1.10, 0.54), (0.065, 2.20, 1.08), teak_d, bevel=0.01)
    p2 = add_box("R101DoorInsetTop", (0.0, 1.54, 0.54), (0.080, 0.78, 0.82), teak_d, bevel=0.008)
    p3 = add_box("R101DoorInsetBot", (0.0, 0.58, 0.54), (0.080, 0.68, 0.82), teak_d, bevel=0.008)
    p4 = add_box("R101DoorHandleIn", (0.075, 1.02, 0.94), (0.09, 0.035, 0.14), brass_d, bevel=0.006)
    p5 = add_box("R101DoorHandleOut", (-0.075, 1.02, 0.94), (0.09, 0.035, 0.14), brass_d, bevel=0.006)
    bpy.ops.object.select_all(action="DESELECT")
    for p in (p1, p2, p3, p4, p5):
        p.select_set(True)
    bpy.context.view_layer.objects.active = p1
    bpy.ops.object.join()
    door_obj = bpy.context.active_object
    door_obj.name = "Room101Door"
    bpy.context.scene.cursor.location = (0.0, 0.0, 0.0)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")

    bpy.ops.wm.save_as_mainfile(filepath=str(SRC_DIR / "dormitory_room_door.blend"), compress=True)
    bpy.ops.export_scene.gltf(
        filepath=str(OUT_DIR / "dormitory_room_door.glb"),
        export_format="GLB",
        export_apply=True,
        export_animations=False,
    )
    print("[DORMITORY] Exported dormitory_room_door.glb")


if __name__ == "__main__":
    import sys
    bpy.context.preferences.filepaths.save_version = 0
    if "--roads-only" in sys.argv:
        build_viaduct_and_roads()
    else:
        if "--dorm-only" not in sys.argv:
            build_viaduct_and_roads()
            build_house_variants()
        build_dormitory_building()
