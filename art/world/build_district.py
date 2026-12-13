"""Build the district and export its GLB using Blender 5.3."""
from pathlib import Path
import sys
from math import cos, pi, sin
from random import Random

import bpy
import bmesh
import numpy as np
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
CITY = ROOT / "world" / "assets"
bpy.ops.wm.open_mainfile(filepath=str(ROOT / "art/world/district_base.blend"))
detail = bpy.data.collections.new("district_architecture")
bpy.context.scene.collection.children.link(detail)
collisions = bpy.data.collections.new("district_collision")
bpy.context.scene.collection.children.link(collisions)
rng = Random(52)
asset_groups = {}


def material(name, color, roughness, metal=0.0, glow=0.0):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    for key, value in (
        ("Base Color", mat.diffuse_color), ("Roughness", roughness),
        ("Metallic", metal), ("Emission Color", mat.diffuse_color),
        ("Emission Strength", glow),
    ):
        bsdf.inputs[key].default_value = value
    return mat


def grain_material(name, color, roughness, scale):
    mat = material(name, color, roughness)
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    grid = np.random.default_rng(36).random((256, 256)).astype(np.float32)
    layers = (grid + np.roll(grid, 1, axis=0) + np.roll(grid, 1, axis=1)) / 3
    bump = (layers - 0.5) * scale
    variation = np.repeat((0.80 + layers * 0.30)[..., None], 3, axis=2)
    albedo_data = np.clip(np.array(color)[None, None, :] ** (1 / 2.2) * variation, 0, 1)
    normal_data = np.stack((
        0.5 + np.roll(bump, 1, axis=1) - bump,
        0.5 + np.roll(bump, 1, axis=0) - bump,
        np.full_like(bump, 1),
    ), axis=2)
    rough_data = np.repeat(np.clip(roughness + (layers - 0.5) * .19, 0, 1)[..., None], 3, axis=2)
    for suffix, data, color_space, target in (
        ("albedo", albedo_data, "sRGB", "Base Color"),
        ("roughness", rough_data, "Non-Color", "Roughness"),
        ("normal", normal_data, "Non-Color", "Normal"),
    ):
        image = bpy.data.images.new(f"{name}_{suffix}", width=256, height=256)
        image.colorspace_settings.name = color_space
        rgba = np.concatenate((data, np.ones_like(data[..., :1])), axis=2).astype(np.float32)
        image.pixels.foreach_set(rgba.ravel())
        image.pack()
        texture = nodes.new("ShaderNodeTexImage")
        texture.image = image
        if target == "Normal":
            normal = nodes.new("ShaderNodeNormalMap")
            links.new(texture.outputs["Color"], normal.inputs["Color"])
            links.new(normal.outputs["Normal"], bsdf.inputs["Normal"])
        else:
            links.new(texture.outputs["Color"], bsdf.inputs[target])
    return mat


def move_to(obj, collection):
    for current in list(obj.users_collection):
        current.objects.unlink(obj)
    collection.objects.link(obj)


def assign(obj, mat):
    obj.data.materials.clear()
    obj.data.materials.append(mat)


def box(name, pos, size, mat=None, bevel=0.0, collection=detail):
    bpy.ops.mesh.primitive_cube_add(size=1, location=pos)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if mat:
        assign(obj, mat)
    if bevel:
        edge = obj.modifiers.new("Rounded edges", "BEVEL")
        edge.width = bevel
        edge.segments = 2
        obj.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
    move_to(obj, collection)
    return obj


def cylinder(name, pos, radius, depth, mat, sides=12):
    bpy.ops.mesh.primitive_cylinder_add(vertices=sides, radius=radius, depth=depth, location=pos)
    obj = bpy.context.object
    obj.name = name
    assign(obj, mat)
    for poly in obj.data.polygons:
        poly.use_smooth = len(poly.vertices) == 4
    move_to(obj, detail)
    return obj


def lettering(body, pos, size, mat):
    curve = bpy.data.curves.new(body, "FONT")
    curve.body = body
    curve.size = size
    curve.align_x = "CENTER"
    curve.align_y = "CENTER"
    curve.extrude = .008
    obj = bpy.data.objects.new(body, curve)
    obj.location = pos
    obj.rotation_euler.x = pi / 2
    detail.objects.link(obj)
    obj.data.materials.append(mat)
    return obj


def collider(name, pos, size):
    obj = box("Physics_" + name, pos, size, collection=collisions)
    obj.display_type = "WIRE"
    obj.hide_render = True
    obj.hide_set(True)
    return obj


def tile_uv(obj, meters):
    if not obj.data.uv_layers:
        obj.data.uv_layers.new()
    uv = obj.data.uv_layers.active.data
    for poly in obj.data.polygons:
        axis = max(range(3), key=lambda value: abs(poly.normal[value]))
        u_axis, v_axis = [value for value in range(3) if value != axis]
        for loop_index in poly.loop_indices:
            coord = obj.matrix_world @ obj.data.vertices[obj.data.loops[loop_index].vertex_index].co
            uv[loop_index].uv = (coord[u_axis] / meters, coord[v_axis] / meters)


black = material("Graphite powder coated steel", (.045, .056, .055), .46, .64)
brass = material("Brushed champagne bronze", (.39, .23, .10), .32, .70)
amber = material("Warm recessed lighting", (.95, .55, .22), .55, 0, 2.15)
warm_white = material("Opal glass lettering", (1.0, .88, .65), .46, 0, 1.4)
dark_glass = material("Low-e smoke glass", (.075, .12, .135), .27, .47)
shop_glass = material("Coffee Shop display glazing", (.16, .21, .22), .19, .10)
shop_glass.node_tree.nodes.get("Principled BSDF").inputs["Alpha"].default_value = .24
office_glass = material("City curtain wall", (.095, .17, .19), .35, .52)
office_lit = material("Occupied office", (.49, .36, .22), .43, .04, .55)
walnut = grain_material("Smoked walnut and terracotta", (.27, .123, .068), .64, .48)
concrete = grain_material("Warm sandblasted concrete", (.46, .42, .35), .79, .36)
limestone = grain_material("Light limestone", (.56, .49, .35), .78, .28)
asphalt = grain_material("Asphalt aggregate", (.072, .078, .083), .92, .46)
plaster = grain_material("Honed concrete facade", (.28, .31, .31), .68, .20)
pave = material("Warm white paving inlay", (.70, .65, .54), .82)
leaf_materials = [material(f"Canopy {i}", color, .92) for i, color in enumerate((
    (.09, .17, .09), (.14, .24, .11), (.19, .29, .13)))]

terrain = bpy.data.collections["open_world_terrain"]
# Ground-level cut above the Coffee Shop basement driveway, in district coordinates.
ramp_cut = (15.47, 20.94, 44.10, 69.55)
for obj in list(terrain.objects):
    if obj.name.startswith(("RoadNorth", "RoadEast")):
        assign(obj, asphalt)
        tile_uv(obj, 3.8)
    elif obj.name.startswith(("Sidewalk", "CentralPlaza")):
        assign(obj, concrete)
        tile_uv(obj, 2.5)
    elif obj.name == "CityGround":
        assign(obj, plaster)
        tile_uv(obj, 15)
    elif obj.name.startswith(("CityBlock_", "DesertRock_")):
        collider(obj.name, tuple(obj.location), tuple(obj.dimensions * .96))
    elif obj.name.startswith("Windows_"):
        assign(obj, office_glass)
    if obj.name in ("CityGround","RegionalGround"):
        x0, x1, y0, y1 = ramp_cut
        cutter = box("Basement grading volume", ((x0+x1)/2, (y0+y1)/2, -.24),
                     (x1-x0, y1-y0, 3))
        cut = obj.modifiers.new("Coffee Shop ramp opening", "BOOLEAN")
        cut.operation = "DIFFERENCE"
        cut.object = cutter
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=cut.name)
        bpy.data.objects.remove(cutter, do_unlink=True)
        surface = bmesh.new()
        surface.from_mesh(obj.data)
        bottom = [face for face in surface.faces if face.normal.z < -.95]
        bmesh.ops.delete(surface, geom=bottom, context="FACES_ONLY")
        surface.to_mesh(obj.data)
        surface.free()

for name in ("building_starter_hub", "building_coffee_shop"):
    collection = bpy.data.collections[name]
    for obj in list(collection.objects):
        bpy.data.objects.remove(obj, do_unlink=True)


def wall(name, pos, size, mat, solid=True, trim=.04):
    obj = box(name, pos, size, mat, trim)
    if mat in (walnut, concrete, limestone, plaster):
        tile_uv(obj, 1.9 if mat == walnut else 2.8)
    if solid:
        collider(name, pos, size)
    return obj


def building_shell(name, x, y, width, length, height, mat):
    front, back = y - length / 2, y + length / 2
    wall(name + " floor", (x, y, .01), (width + .2, length + .12, .13), concrete)
    wall(name + " roof", (x, y, height), (width + .60, length + .55, .35), plaster)
    for side in [-1, 1]:
        wall(name + " side", (x + side * width / 2, y, height / 2), (.26, length, height), mat)
    wall(name + " rear", (x, back, height / 2), (width, .27, height), mat)
    return front


def facade(name, x, front, width, height, facade_mat, window_mat):
    bay_width = (width - 2.55) / 2
    for side in [-1, 1]:
        center = x + side * (1.275 + bay_width / 2)
        wall(name + " bay", (center, front, 1.58), (bay_width, .23, 3.16), window_mat)
        for j in range(5):
            mullion = x + side * (1.275 + j * bay_width / 4)
            box(name + " mullion", (mullion, front - .16, 1.58), (.075, .15, 3.16), black, .012)
        box(name + " sill", (center, front - .18, .57), (bay_width, .26, .085), brass, .01)
        box(name + " transom", (center, front - .18, 2.55), (bay_width, .23, .072), black, .01)
    wall(name + " header", (x, front, (height + 3.16) * .5), (width, .28, height - 3.16), facade_mat)


# The hub is centred on the regional terrain origin. Its doors face the plaza.
hub = building_shell("Civic hall", 0, 0, 11.8, 10.2, 5.6, limestone)
facade("Civic hall", 0, hub, 11.8, 5.6, limestone, dark_glass)
wall("Civic colonnade beam", (0, hub - .75, 4.07), (12.5, 1.93, .34), limestone)
for x in [-5.67, -3.60, 3.60, 5.67]:
    cylinder("Fluted arcade column", (x, hub - 1.5, 1.98), .21, 3.96, limestone, 16)
    collider("Civic column", (x, hub - 1.5, 1.98), (.34, .34, 3.96))
    box("Civic column plinth", (x, hub - 1.5, .14), (.54, .54, .28), concrete, .03)
lettering("CENTRAL HALL", (0, hub - .17, 4.71), .46, black)
for x in [-3.5, 3.5]:
    box("Civic indirect light", (x, hub + 1.0, 3.10), (4, .20, .045), amber)
    box("Civic light slot", (x, 3.6, 2.0), (3.2, .10, .36), amber)
box("Civic rear desk", (-3.10, 3.55, .55), (3.65, .62, 1.03), walnut, .08)
collider("Civic desk", (-3.10, 3.55, .55), (3.65, .62, 1.03))
# An open rear exit gives new players a direct view toward the coffee district.
rear = bpy.data.objects.get("Civic hall rear")
rear_col = bpy.data.objects.get("Physics_Civic hall rear")
for obj in (rear, rear_col):
    bpy.data.objects.remove(obj, do_unlink=True)
for x in [-3.6, 3.6]:
    wall("Civic rear wing", (x, 5.1, 2.78), (4.6, .27, 5.52), limestone)
wall("Civic rear lintel", (0, 5.1, 4.45), (3.0, .27, 2.18), limestone)
lettering("COFFEE SHOP", (0, 4.91, 4.41), .34, black)

# The menu uses this set, while the city loads the working Coffee Shop.
civic_details = set(detail.objects)
cafe = building_shell("Coffee Shop", 28, 18, 13.9, 11, 6.05, walnut)
facade("Coffee Shop", 28, cafe, 13.9, 6.05, walnut, shop_glass)
for x in np.arange(21.15, 35.1, .28):
    box("Coffee facade vertical fins", (x, cafe - .19, 4.71), (.095, .12, 2.65), walnut, .014)
box("Coffee entrance sign", (28, cafe - .30, 4.57), (7.55, .21, 1.035), black, .07)
lettering("COFFEE SHOP", (28, cafe - .422, 4.63), .56, warm_white)
lettering("SIMULATOR", (28, cafe - .428, 4.20), .19, warm_white)
box("Cantilevered canopy", (28, cafe - 1.04, 3.16), (14.35, 2.35, .20), black, .085)
box("Canopy lighting", (28, cafe - 1.48, 3.055), (12, .045, .025), amber)
for x in [21.8, 34.2]:
    wall("Stone entry planter", (x, cafe - 1.6, .41), (1.58, .98, .82), concrete, True, .09)
for x in [23.0, 33.0]:
    box("Display backlight", (x, cafe + .56, 1.66), (2.75, .09, 2.30), office_lit)
    for level in [.77, 1.34, 1.91, 2.48]:
        box("Oak display shelving", (x, cafe + .18, level), (2.65, .30, .054), walnut, .012)
        for i in range(6):
            radius = rng.uniform(.047, .074)
            canister_height = rng.uniform(.13, .24)
            column = x - .98 + .36 * i
            cylinder("Display coffee canister", (column, cafe + .14, level + .03 + canister_height / 2), radius, canister_height, black if i % 3 != 0 else walnut, 10)
            cylinder("Display brass lid", (column, cafe + .14, level + .045 + canister_height), radius * 1.04, .023, brass, 10)
for x in [24.4, 31.6]:
    box("Reception pendant track", (x, 16.4, 3.25), (2.05, .18, .07), amber)
wall("Reception cabinet", (31.7, 16.4, .55), (2.8, .70, 1.10), walnut)
wall("Staff door", (28, 19.66, 1.30), (2.35, .2, 2.61), black)
box("Door light", (28, 19.52, 2.74), (2.55, .13, .044), amber)
lettering("BAR & CAFE", (28, 19.53, 2.31), .19, warm_white)
for obj in set(detail.objects) - civic_details:
    asset_groups[obj.name] = "Coffee Shop Preview"


def tree(x, y, height):
    cylinder("Urban tree trunk", (x, y, height * .37), .15, height * .74, walnut)
    collider("Tree trunk", (x, y, height * .30), (.28, .28, height * .60))
    for i in range(8):
        angle = i * 2.399963
        radius = rng.uniform(.20, 1.38)
        bpy.ops.mesh.primitive_ico_sphere_add(
            subdivisions=2, radius=1,
            location=(x + radius * cos(angle), y + radius * sin(angle), height - .16 * i),
        )
        crown = bpy.context.object
        crown.name = "Urban tree canopy"
        crown.scale = (rng.uniform(.85, 1.34), rng.uniform(.88, 1.30), rng.uniform(.86, 1.44))
        assign(crown, leaf_materials[i % 3])
        move_to(crown, detail)
        for face in crown.data.polygons:
            face.use_smooth = True


for x, y, height in [
    (18.2, 11.4, 5.2), (37.7, 13.4, 5.7), (15.6, 22, 6.1), (42.0, 10.0, 5.3),
    (46.3, 21.4, 6.7), (-11.2, 14.8, 5.2), (-13.1, 17.7, 6.1), (-10.9, -13.2, 5.6),
    (-12.2, -24.6, 6.1), (11.2, -12.4, 6.0), (17.5, -19.0, 6.8), (-26, 7.5, 6.3),
]:
    prior = set(detail.objects)
    tree(x, y, height)
    if x in (42.0, 46.3):
        for obj in set(detail.objects) - prior:
            asset_groups[obj.name] = "Coffee Shop Road Trees"
    elif x == 37.7:
        for obj in set(detail.objects) - prior:
            asset_groups[obj.name] = "Coffee Entrance Tree"

for x in [-23, -13, 13, 23]:
    for y in [-5, 5]:
        box("Pedestrian crossing", (x, y, .063), (2.8, .32, .014), pave)
for i in range(8):
    box("Coffee district crossing", (15.0, -5.16 + 1.46 * i, .068), (2.6, .68, .014), pave)
for x in [10.2, 19.3, 25.2]:
    box("East plaza walkway", (x, 10, .03), (6.1, 2.80, .055), concrete, .01)

for x in [-77, 77]:
    avenue = box("Outer district avenue", (x, 4.0, .02), (8.5, 154, .045), asphalt)
    tile_uv(avenue, 3.8)
    for side in [-1, 1]:
        pavement = box("Outer district sidewalk", (x + side * 5.2, 4.0, .03), (1.8, 154, .06), concrete)
        tile_uv(pavement, 2.8)
for y in [-70, 82]:
    avenue = box("Outer cross street", (0, y, .027), (163, 8.0, .04), asphalt)
    tile_uv(avenue, 3.8)

rock = bpy.data.materials["DesertRock"]
for side in [-1, 1]:
    for i in range(13):
        along = (i - 6) * 97 + rng.uniform(-16, 16)
        for x, y in [(side * 581, along), (along, side * 581)]:
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=1, location=(x, y, 0))
            ridge = bpy.context.object
            ridge.name = "Regional rolling ridge"
            ridge.scale = (rng.uniform(37, 56), rng.uniform(37, 56), rng.uniform(10, 21))
            ridge.rotation_euler.z = rng.uniform(0, pi)
            assign(ridge, rock)
            move_to(ridge, terrain)
            for face in ridge.data.polygons:
                face.use_smooth = True

for building in [obj for obj in terrain.objects if obj.name.startswith("CityBlock_")]:
    x, y, h = building.location
    wall_height = float(building.dimensions.z)
    for i, level in enumerate(np.arange(2.5, wall_height - 1, 3.15)):
        coping = box("Tower floor coping", (x, y - 5.54, level + 1.05), (12.2, .20, .12), limestone)
        asset_groups[coping.name] = f"Detail_{building.name}"
        for j in range(5):
            glazing = office_lit if rng.random() < .24 else office_glass
            glazed = box("Office bay glazing", (x - 4.70 + j * 2.35, y - 5.65, level), (1.88, .12, 1.52), glazing)
            asset_groups[glazed.name] = f"Detail_{building.name}"

for col in bpy.data.collections:
    if not col.name.startswith("building_") or not col.objects:
        continue
    for obj in col.objects:
        if obj.name.startswith("MainBody"):
            collider(obj.name, tuple(obj.location), tuple(obj.dimensions * .99))

# Broad ground collision and simple outer limits sit below the visible landscape.
for x0, x1, y0, y1 in [
    (-600, ramp_cut[0], -600, 600), (ramp_cut[1], 600, -600, 600),
    (ramp_cut[0], ramp_cut[1], -600, ramp_cut[2]),
    (ramp_cut[0], ramp_cut[1], ramp_cut[3], 600),
]:
    collider("Regional ground", ((x0+x1)/2, (y0+y1)/2, -.482), (x1-x0, y1-y0, 1))
threshold = collider("Coffee Shop threshold ramp", (28, 12.28, .015), (2.43, 1.10, .06))
threshold.rotation_euler.x = .08
for edge in [-598.5, 598.5]:
    collider("East west limit", (edge, 0, 4), (1, 1200, 10))
    collider("North south limit", (0, edge, 4), (1200, 1, 10))


def consolidate_details():
    """Batch non-interactive facade meshes by spatial tile at export time."""
    grouped = {}
    for obj in list(detail.objects):
        if obj.type == "MESH":
            pos = obj.location
            key = asset_groups.get(obj.name, f"District tile {int(pos.x // 24)} {int(pos.y // 24)}")
            grouped.setdefault(key, []).append(obj)
    for name, objects in grouped.items():
        if len(objects) < 2:
            continue
        bpy.ops.object.select_all(action="DESELECT")
        for obj in objects:
            obj.select_set(True)
        bpy.context.view_layer.objects.active = objects[0]
        bpy.ops.object.convert(target="MESH")
        bpy.ops.object.join()
        bpy.context.object.name = name


if "--export-only" not in sys.argv:
    bpy.context.preferences.filepaths.save_version = 0
    authoring_file = ROOT / "art/world/district.blend"
    staging_file = authoring_file.with_name("district_export.blend")
    bpy.ops.wm.save_as_mainfile(filepath=str(staging_file))
    staging_file.replace(authoring_file)
consolidate_details()
for obj in collisions.objects:
    obj.hide_set(False)
    obj.hide_render = False
    obj.name += "-colonly"
CITY.mkdir(exist_ok=True, parents=True)
bpy.ops.export_scene.gltf(
    filepath=str(CITY / "district.glb"),
    export_format="GLB",
    export_apply=True,
    export_extras=False,
)

