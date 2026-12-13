"""Author the Coffee Shop lift, secured stair, upper floors and parking level."""
from math import atan2
from pathlib import Path
from itertools import count

import bpy

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "world/assets/coffee_public_access.glb"
bpy.ops.wm.read_factory_settings(use_empty=True)
collision_ids = count()


def material(name, rgb, roughness=.78, metal=0, emission=0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*rgb, 1)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metal
    shader.inputs["Emission Color"].default_value = (*rgb, 1)
    shader.inputs["Emission Strength"].default_value = emission
    return mat


stone = material("Warm honed terrazzo", (.48, .42, .32), .59)
wall = material("Warm mineral plaster", (.56, .54, .47))
steel = material("Brushed elevator stainless", (.38, .44, .45), .31, .78)
dark = material("Graphite powder coat", (.046, .063, .063), .59, .32)
oak = material("Roasted oak", (.255, .139, .068), .61)
green = material("Coffee Shop enamel", (.053, .208, .149), .47)
foliage = material("Roof garden leaves", (.098, .259, .079), .76)
yellow = material("Traffic safety ochre", (.68, .43, .052), .73)
concrete = material("Concrete parking finish", (.253, .273, .275))
light = material("Neutral opal luminaire", (.92, .87, .73), .34, emission=1.75)
blue = material("Lift blue indicator", (.052, .34, .51), .30, emission=1.4)


def at(x, y, z):
    return x, -z, y


def empty(name, point):
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.location = at(*point)
    return obj


def box(name, point, size, mat, *, radius=.023, collision=False, parent=None, pitch=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=at(*point))
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = (size[0], size[2], size[1])
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.rotation_euler.x = pitch
    if mat:
        obj.data.materials.append(mat)
    if radius:
        bevel = obj.modifiers.new("Soft machined edges", "BEVEL")
        bevel.width, bevel.segments = radius, 2
        obj.modifiers.new("Weighted face normals", "WEIGHTED_NORMAL")
    if parent:
        obj.parent = parent
    if collision:
        box(f"{name} {next(collision_ids)}-colonly", point, size, None,
            radius=0, pitch=pitch)
    return obj


def slab(name, x0, x1, z0, z1, height, mat=stone):
    box(name, ((x0+x1)/2, height-.10, (z0+z1)/2),
        (x1-x0, .20, z1-z0), mat, collision=True)


def partition(name, x, y, z, width, depth, height=2.60, mat=wall):
    box(name, (x, y+height/2, z), (width, height, depth), mat, collision=True)


cx, cz = 5.75, 3.66
door_x = 4.72
floors = (-3.18, 0, 3.20, 6.42, 9.72, 13.05)
opening = 1.42
for i, y in enumerate(floors):
    for side, letter in [(-1, "A"), (1, "B")]:
        z = cz + side * (opening/2 + .12)
        partition("Lift portal pier", door_x, y, z, .17, .24, 2.44, steel)
        root = empty(f"Landing{i}{letter}", (door_x, y, cz))
        box("Sliding brushed panel", (0, 1.09, side*.354), (.092, 2.18, .708), steel, parent=root)
        box("Panel seam edge", (-.049, 1.09, side*.023), (.025, 2.15, .025), dark, parent=root)
    partition("Lift header", door_x, y+2.19, cz, .18, 1.83, .27, dark)
    box("Cabin call plate", (door_x-.102, y+1.25, cz+.84), (.042, .29, .12), dark)
    box("Cabin call indicator", (door_x-.126, y+1.28, cz+.84), (.012, .055, .057), blue)
shaft_height = floors[-1] + 2.62 + 3.35
for z in (2.64, 4.68):
    partition("Concrete shaft side", cx, -3.35, z, 2.06, .13, shaft_height, dark)
partition("Concrete shaft back", 6.73, -3.35, cz, .14, 2.02, shaft_height, dark)
for y, top in zip(floors, floors[1:]):
    partition("Lift shaft apron", door_x, y+2.44, cz, .16, 1.84, top-y-2.44, wall)

cabin = empty("PublicCabin", (cx, 0, cz))
for name, point, size, mat in [
    ("Cabin terrazzo floor", (0,-.068,0), (1.99,.135,1.93), stone),
    ("Rear satin wall", (.90,1.12,0), (.087,2.28,1.91), steel),
    ("Cabin left side", (0,1.12,-.925), (1.95,2.28,.074), steel),
    ("Cabin right side", (0,1.12,.925), (1.95,2.28,.074), steel),
    ("Cabin headliner", (0,2.25,0), (1.98,.095,1.95), dark),
    ("Cabin recessed light", (0,2.19,0), (1.07,.035,.93), light),
    ("Cabin handrail", (.81,1.03,0), (.12,.055,1.53), oak),
    ("Cabin key panel", (.25,1.23,.876), (.24,.44,.041), dark),
]:
    box(name, point, size, mat, parent=cabin)

# The staffed floor has its own staircase and two secure entries.
upper = 6.42
for i in range(18):
    y = 3.20 + (i+1)*(upper-3.20)/18
    box("Oak staff stair tread", (-5.79,y-.085,-1.38+(i+.5)*.28), (1.35,.17,.295), oak)
dz, dy = 5.04, upper-3.20
box("Staff stair ramp-colonly", (-5.79,(3.20+upper)/2-.065,-1.38+dz/2),
    (1.35,.13,(dz*dz+dy*dy)**.5), None, radius=0, pitch=-atan2(dy,dz))
for side in (-1,1):
    x = -5.79 + side*.685
    box("Staff stair rail", (x,(3.20+upper)/2+.84,-1.38+dz/2),
        (.075,.083,(dz*dz+dy*dy)**.5), dark, pitch=-atan2(dy,dz))
    for n in range(4):
        box("Staff stair baluster", (x,3.20+.45+n*dy/3,-1.37+n*1.67), (.045,.90,.045), dark)
    partition("Staff stair guard", x, upper, 1.06, .09, 5.18, 1.06, dark)
partition("Staff stair end guard", -5.79, upper, -1.50, 1.46, .09, 1.08, dark)
for name, x, y, z, width in [
    ("StaffStairDoor", -5.79, 3.20, -1.53, 1.43),
    ("StaffRoomDoor", -4.88, upper, -1.93, 1.20),
]:
    leaf = empty(name, (x,y,z))
    box("Veneered staff door", (0,1.10,0), (width,2.20,.086), oak, parent=leaf)
    box("Staff door handle", (width*.34,1.01,.074), (.20,.038,.080), steel, parent=leaf)
    for side in (-1,1):
        box("Staff door frame", (x+side*(width/2+.035),y+1.10,z), (.06,2.24,.14), dark)
    box("Staff door lintel", (x,y+2.25,z), (width+.12,.10,.14), dark)

# Floor three fits around the secured stairs. Floors four and five only have a lift well.
slab("Staff north slab", -6.91,6.91,-7.02,-1.52,upper)
slab("Staff west strip", -6.91,-6.50,-1.52,3.67,upper)
slab("Staff central slab", -5.07,6.91,-1.52,2.59,upper)
slab("Staff south corridor", -5.07,4.72,2.59,3.67,upper)
slab("Staff south slab", -6.91,4.72,3.67,4.91,upper)
for level in floors[4:]:
    slab("Upper central slab", -6.91,6.91,-7.02,2.59,level)
    slab("Lift approach slab", -6.91,4.72,2.59,4.91,level)
    slab("Lift outer slab", 4.72,6.91,4.73,4.91,level)
for level in floors[3:5]:
    facade = material(f"Terracotta gallery {level}", (.34,.158,.084), .77)
    for x in (-6.91,6.91):
        if level == floors[4] and x < 0:
            for front, back in [(-7.02,-4.02),(-2.17,4.91)]:
                partition("West wall around manager lift",x,level,(front+back)/2,.19,back-front,3.27,facade)
        else:
            partition("Gallery facade side",x,level,-1.03,.19,11.90,3.27,facade)
    partition("Solid weather backing",0,level,4.88,13.90,.15,3.26,oak)
    for i in range(35):
        x = -6.64 + i*.39
        box("Terracotta facade fins", (x,level+1.69,5.08), (.115,3.13,.27), facade, radius=.026)
roof = floors[-1]
for z in (-7.02,4.93):
    partition("Rooftop guard", 0, roof, z, 13.86, .16, 1.12, green)
for x in (-6.92,6.92):
    partition("Rooftop guard", x, roof, -1.04, .16, 11.94, 1.12, green)
for x in (2.53,6.69):
    partition("Public rooftop passage side", x, roof, 3.80, .14, 2.20, 2.63)
partition("Public rooftop passage rear", 3.62, roof, 4.81, 2.15, .12, 2.63)
slab("Public rooftop passage canopy",2.46,6.76,2.58,4.92,roof+2.87)
box("Passage strip lighting", (3.61,roof+2.56,3.63), (.075,.037,1.74), light)

for z in (-6.66,):
    partition("Staff break room back", -3.78, upper, z, 5.78, .15)
for x in (-6.61,-.90):
    partition("Staff break room flank", x, upper, -4.28, .15, 4.75)
for a,b in [(-6.62,-5.49),(-4.27,-.84)]:
    partition("Staff break room entry wall", (a+b)/2, upper, -1.93, b-a, .15)
partition("Staff door top panel", -4.88, 8.62, -1.93, 1.22, .15, .40)
box("Staff break bench", (-4.1,6.66,-6.27),(4.20,.43,.59),oak,collision=True)
for n in range(6):
    box("Personal oak locker", (-6.21,7.37,-5.93+n*.53), (.55,1.88,.48), green, collision=True)
    box("Locker pull", (-5.91,7.49,-5.93+n*.53), (.058,.15,.035), steel)
for x in (-4.50,-1.28):
    box("Break-room ceiling light", (x,8.87,-4.34), (.66,.06,1.45), light)

for x in (-2.74,1.37):
    z = -.76
    for offset in (-.61,.61):
        box("Roof bench steel legs", (x+offset,roof+.19,z), (.075,.36,.40), dark)
    for offset in (-.18,-.06,.06,.18):
        box("Oiled seat slat", (x,roof+.42,z+offset), (1.61,.055,.093), oak)
    box(f"Roof bench {next(collision_ids)}-colonly", (x,roof+.225,z),
        (1.62,.45,.47), None, radius=0)

for x,z in [(-1.16,4.18), (1.35,4.18), (5.93,-5.35), (3.61,-6.2), (.91,-6.2)]:
    box("Roof garden pot", (x,roof+.25,z), (.75,.49,.58), green, collision=True)
    for offset, pitch in [(-.19,-.27),(0,.22),(.19,-.33)]:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=6, location=at(x+offset,roof+.64,z))
        frond = bpy.context.object
        frond.name = "Oval rubber-plant foliage"
        frond.scale = (.112,.21,.30)
        frond.rotation_euler.x = pitch + offset
        frond.data.materials.append(foliage)
        for polygon in frond.data.polygons:
            polygon.use_smooth = True

# B1 shares its west aisle with the vehicle tunnel.
b1 = floors[0]
slab("Basement ground slab", -6.73,6.75,-6.77,4.74,b1,concrete)
slab("Basement ceiling west", -6.74,4.64,-6.77,4.75,-.37,concrete)
slab("Basement ceiling far east", 4.64,6.75,-6.77,2.59,-.37,concrete)
partition("Basement east retaining flank", 6.68, b1, -1.02, .18, 11.48, 2.68, concrete)
for z0, z1 in [(-6.76,-5.35),(3.40,4.75)]:
    partition("Basement west return wall", -6.72, b1, (z0+z1)/2, .18, z1-z0, 2.68, concrete)
for z in (-6.72,4.70):
    partition("Basement retaining end", 0, b1, z, 13.5, .18, 2.68, concrete)
for x in (-5.51,-2.93,-.35,2.23,4.81):
    box("White parking stall stripe", (x,b1+.004,-4.25), (.08,.009,3.76), stone, radius=0)
for x in (-4.23,-1.64,.94,3.52):
    box("Wheel stop", (x,b1+.067,-5.92), (1.55,.134,.18), yellow, collision=True)
for z in (-4.92,-.02,3.82):
    for x in (-4,0,3.6):
        box("Underground ceiling light", (x,-.64,z), (1.40,.06,.15), light)

bpy.ops.export_scene.gltf(filepath=str(OUTPUT), export_format="GLB", export_apply=True, export_animations=False)
