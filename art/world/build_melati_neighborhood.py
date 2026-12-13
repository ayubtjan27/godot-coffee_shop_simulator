"""Model a walkable Indonesian neighborhood in Blender and export it for Godot."""
from math import pi
from pathlib import Path
from random import Random
from collections import Counter

import bpy
import numpy as np
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "world/assets/melati_neighborhood.glb"
rng = Random(171)
collision_counts = Counter()
bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, color, roughness=.8, metallic=0):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = mat.diffuse_color
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    return mat


asphalt = material("Basalt asphalt", (.066, .077, .082), .91)
paint = material("Warm white lane paint", (.85, .81, .68), .83)
stone = material("Light concrete and curbstone", (.52, .48, .39))
dark = material("Charcoal curb and steel", (.058, .072, .070), .68)
brick = material("Muted red terracotta", (.31, .126, .068))
turf = material("Tropical lawn", (.105, .179, .061), .95)
soil = material("Planting soil", (.145, .112, .069), .96)
wood = material("Weathered teak", (.238, .127, .058))
bark = material("Rain tree bark", (.145, .102, .068))
cream = material("Ivory lime plaster", (.70, .60, .44))
green = material("Sage lime plaster", (.268, .374, .266))
glass = material("Tinted shop glazing", (.07, .137, .145), .22, .32)
amber = material("Warm shop interiors", (.48, .303, .134), .48)
leaf = [material(f"Rain tree leaves {i}", rgb, .88) for i, rgb in enumerate(
    [(.062, .143, .043), (.101, .204, .051), (.146, .248, .075), (.076, .174, .063)]
)]

size = 160
samples = np.random.default_rng(19).normal(0, .105, (size, size))
grain = bpy.data.images.new("Melati asphalt aggregate", size, size, alpha=False)
pixels = np.ones((size, size, 4), dtype=np.float32)
pixels[:, :, :3] = np.maximum(.01, (1 + samples[:, :, None]) * np.array([.066, .077, .082]))
grain.pixels.foreach_set(pixels.ravel())
grain.pack()
texture = asphalt.node_tree.nodes.new("ShaderNodeTexImage")
texture.image = grain
asphalt.node_tree.links.new(texture.outputs["Color"], asphalt.node_tree.nodes.get("Principled BSDF").inputs["Base Color"])


def at(x, height, z):
    return x, -z, height


def box(name, point, dimensions, mat, bevel=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=at(*point))
    obj = bpy.context.object
    obj.name = name
    width, height, depth = dimensions
    obj.dimensions = (width, depth, height)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if mat:
        obj.data.materials.append(mat)
    if bevel:
        edge = obj.modifiers.new("Soft edge", "BEVEL")
        edge.width, edge.segments = bevel, 2
        obj.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
    return obj


def collision(name, point, dimensions):
    collision_counts[name] += 1
    box(f"{name} {collision_counts[name]}-colonly", point, dimensions, None)


def tube(name, start, end, radius, mat, top_ratio=1):
    a, b = Vector(at(*start)), Vector(at(*end))
    direction = b - a
    bpy.ops.mesh.primitive_cone_add(vertices=9, radius1=radius, radius2=radius * top_ratio,
                                   depth=direction.length, location=(a + b) / 2)
    obj = bpy.context.object
    obj.name = name
    obj.rotation_euler = direction.to_track_quat("Z", "Y").to_euler()
    obj.data.materials.append(mat)
    for face in obj.data.polygons:
        face.use_smooth = len(face.vertices) == 4


def canopy(x, height, z, width, rise, depth, mat):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=1, location=at(x, height, z))
    obj = bpy.context.object
    obj.name = "Tropical canopy"
    obj.scale = (width, depth, rise)
    for vert in obj.data.vertices:
        vert.co *= rng.uniform(.91, 1.09)
    obj.data.materials.append(mat)
    for face in obj.data.polygons:
        face.use_smooth = True


def tree(x, z, height):
    tube("Rain tree trunk", (x, .1, z), (x + .14, height * .79, z), .17, bark, .36)
    collision("Rain tree trunk", (x, 1.02, z), (.36, 2, .36))
    for j in range(6):
        dx, dz = rng.uniform(-1.62, 1.62), rng.uniform(-1.48, 1.48)
        branch = (x + dx, height * (.74 + .041 * j), z + dz)
        tube("Rain tree limb", (x + .06, height * .50, z), branch, .071, bark, .20)
        canopy(*branch, rng.uniform(.96, 1.44), rng.uniform(.62, .96), rng.uniform(.96, 1.43), leaf[j % 4])
        for k in range(3):
            x1 = branch[0] + rng.uniform(-1, 1)
            z1 = branch[2] + rng.uniform(-1, 1)
            canopy(x1, branch[1] + rng.uniform(-.25, .45), z1, .70, .49, .69, leaf[(j + k) % 4])


def pavement(name, x1, x2, z1, z2, surface, top=.065):
    slab = box(name, ((x1 + x2) / 2, top - .019, (z1 + z2) / 2), (x2 - x1, .038, z2 - z1), surface)
    if surface == asphalt:
        for uv in slab.data.uv_layers.active.data:
            uv.uv.x *= max(1.0, (x2 - x1) / 3.0)
            uv.uv.y *= max(1.0, (z2 - z1) / 3.0)


for cx in (19.5, 44):
    pavement("Two-lane asphalt", cx - 3.65, cx + 3.65, 5.85, 41.65, asphalt, .048)
    pavement("Connection over shared sidewalk", cx - 3.55, cx + 3.55, 6.03, 7.98, asphalt, .105)
    for side in (-1, 1):
        for start, end in ((8.25, 9), (15.0, 34.01), (41.8, 43.5)):
            edge = cx + 4.46 * side
            pavement("Concrete sidewalk", edge - .74, edge + .74, start, end, stone)
        for n in range(15):
            z = 15.15 + n * 1.20
            box("Black and white curb", (cx + 3.72 * side, .078, z), (.15, .133, 1.18), stone if n % 2 == 0 else dark, .016)
    for z in (18, 23, 28, 32):
        box("Broken centerline", (cx, .052, z), (.095, .006, 1.66), paint)

for cz in (11.2, 38):
    pavement("Connecting asphalt", 15.9, 47.65, cz - 3.65, cz + 3.65, asphalt, .049)
    for edge in (cz - 4.46, cz + 4.46):
        pavement("Cross-street sidewalk", 24.55, 39, edge - .72, edge + .72, stone)
    for x in (26, 30.5, 35.5, 38):
        box("Broken centerline", (x, .054, cz), (1.65, .006, .095), paint)

for x in (19.5, 44):
    for stripe in range(8):
        box("Zebra crossing", (x - 2.8 + stripe * .8, .054, 15.4), (.44, .009, 1.48), paint)

pavement("Walk from Central Hall", 7.9, 15.55, 7.02, 9.11, stone, .097)
pavement("Melati Park lawn", 24.4, 39.2, 16.05, 33.2, turf, .058)
pavement("Park entrance walkway", 23.2, 39.1, 19.05, 20.68, brick, .08)
pavement("Central promenade", 30.6, 32.78, 15.63, 34.0, stone, .082)
pavement("Park rear walkway", 24.02, 39.1, 29.07, 30.86, brick, .081)
pavement("Shaded west walkway", 24.52, 25.94, 19.9, 30.03, brick, .073)
for x, z in ((26.5, 17.45), (27.2, 23.85), (36.2, 23.05), (26.5, 32), (37.0, 31.95), (38.1, 17.45)):
    tree(x, z, rng.uniform(4.1, 5.6))
for x in (28.05, 37.04):
    pavement("Ornamental planting bed", x - 1.45, x + 1.45, 26.03, 27.62, soil, .085)
    for n in range(7):
        canopy(x - 1.15 + n * .4, .42, 26.6 + .18 * (n % 2), .39, .37, .44, leaf[n % 4])
    for dx in (-.58, .58):
        box("Bench support", (x + dx, .25, 22.95), (.1, .37, .40), dark, .021)
    for dz in (-.17, -.057, .057, .17):
        box("Bench seat slat", (x, .46, 22.95 + dz), (1.59, .061, .093), wood, .012)
    for y in (.65, .77):
        box("Bench back slat", (x, y, 23.16), (1.59, .091, .042), wood, .012)


def pitched_roof(x, z, width, depth, wall_height, rise):
    coords = []
    for end in (-depth / 2, depth / 2):
        coords.extend([at(x - width / 2, wall_height, z + end), at(x, wall_height + rise, z + end),
                       at(x + width / 2, wall_height, z + end)])
    mesh = bpy.data.meshes.new("Clay pitched roof")
    mesh.from_pydata(coords, [], [(0, 3, 4, 1), (1, 4, 5, 2), (0, 1, 2), (3, 5, 4)])
    mesh.update()
    roof = bpy.data.objects.new("Clay pitched roof", mesh)
    bpy.context.collection.objects.link(roof)
    roof.data.materials.append(brick)
    solidify = roof.modifiers.new("Roof thickness", "SOLIDIFY")
    solidify.thickness = .083
    for n in range(10):
        depth_offset = (n / 9 - .5) * depth * .96
        tube("Clay roof seam", (x - width / 2, wall_height + .035, z + depth_offset),
             (x, wall_height + rise + .037, z + depth_offset), .028, brick)
        tube("Clay roof seam", (x, wall_height + rise + .037, z + depth_offset),
             (x + width / 2, wall_height + .035, z + depth_offset), .028, brick)


def shop(x, z, facade_mat, awning):
    box("Ruko structural volume", (x, 3.29, z), (6.15, 6.58, 5.85), facade_mat, .045)
    collision("Ruko wall", (x, 3.30, z), (6.16, 6.59, 5.84))
    box("Ruko coping", (x, 6.60, z), (6.42, .19, 6.12), stone, .045)
    for opening_z in (z - 1.69, z, z + 1.69):
        for y, h in ((1.39, 2.58), (4.52, 1.82)):
            box("Commercial window reveal", (x + 3.088, y, opening_z), (.071, h, 1.49), dark, .026)
            box("Commercial glazing", (x + 3.132, y + .025, opening_z), (.036, h - .14, 1.32), glass, .011)
            box("Commercial window mullion", (x + 3.157, y, opening_z), (.035, h - .10, .044), dark)
    box("Ruko canopy", (x + 3.43, 2.92, z), (.91, .14, 5.99), awning, .042)
    box("Ruko fascia", (x + 3.136, 3.35, z), (.11, .43, 5.83), dark, .024)
    box("Ruko reception plinth", (x + 3.27, .22, z), (.69, .38, 5.85), stone, .034)


def house(x, z, facade_mat):
    box("House plaster walls", (x, 1.77, z), (6.06, 3.54, 5.20), facade_mat, .048)
    collision("House wall", (x, 1.77, z), (6.03, 3.54, 5.20))
    pitched_roof(x, z, 6.77, 5.97, 3.51, 1.39)
    box("House door frame", (x - 3.07, 1.16, z - .67), (.108, 2.27, 1.01), dark, .021)
    box("House timber door", (x - 3.136, 1.14, z - .67), (.041, 2.13, .89), wood, .020)
    box("House window sill", (x - 3.086, .94, z + 1.07), (.28, .095, 1.56), stone, .015)
    box("House window casing", (x - 3.08, 1.66, z + 1.07), (.103, 1.40, 1.48), dark, .017)
    box("House window", (x - 3.140, 1.68, z + 1.07), (.037, 1.27, 1.31), glass, .017)
    box("House porch eave", (x - 3.62, 2.66, z), (1.34, .15, 5.12), wood, .030)
    pavement("Paved residential porch", x - 4.34, x - 2.95, z - 2.49, z + 2.49, stone, .091)
    pavement("Walk to residential porch", 48.12, x - 4.0, z - .98, z + .05, brick, .073)
    for zz in (z - 2.39, z + 2.33):
        box("Porch post", (x - 4.0, 1.35, zz), (.145, 2.66, .145), stone, .016)


shop(11.13, 17.6, cream, wood)
shop(11.13, 24.2, green, brick)
for at_z, color in ((18.5, cream), (26.5, green), (33.0, stone)):
    house(54.2, at_z, color)
pavement("Residential planting strip", 47.8, 57.3, 14.3, 36.35, turf, .045)
for xc, zc in ((50, 14.83), (59, 20.3), (49.42, 30.3), (12.4, 30.56)):
    tree(xc, zc, rng.uniform(3.9, 4.7))

for x, z in ((15.5, 15.9), (23.84, 32.8), (39.75, 17.2), (47.90, 33.5)):
    tube("Streetlight column", (x, .05, z), (x, 4.64, z), .07, dark, .70)
    tube("Streetlight arm", (x, 4.64, z), (x + .70, 4.68, z), .045, dark, .54)
    box("LED streetlight", (x + .72, 4.64, z), (.31, .081, .142), cream, .033)


# Batch nearby pieces into mesh chunks while keeping simplified physics meshes distinct.
batch = {}
for obj in list(bpy.context.scene.objects):
    if obj.type != "MESH" or obj.name.endswith("-colonly"):
        continue
    key = (int(obj.location.x // 12), int(obj.location.y // 12))
    batch.setdefault(key, []).append(obj)
for key, objects in batch.items():
    if len(objects) < 2:
        continue
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.join()
    bpy.context.object.name = f"Melati block {key[0]} {key[1]}"

bpy.ops.export_scene.gltf(filepath=str(OUTPUT), export_format="GLB", export_apply=True, export_animations=False)
